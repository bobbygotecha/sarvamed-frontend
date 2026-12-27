# Hosting the SarvaMed Partner website

The Partner website is the Partner app (`lib/main_partner.dart`) built for the browser: pharmacy counters use it for their order queue, and the SarvaMed team for the admin screens. It is a folder of static files (`build/web`). Any static host with HTTPS works; below is S3 + CloudFront, the one we plan to use, at **https://partner.sarvamed.xyz**.

## Build

Once per checkout (the `web/` folder is not committed):

```sh
flutter create --platforms=web --project-name sarvamed --org com.sarvamed .
rm -f test/widget_test.dart
bash tool/patch_platforms.sh     # name, icons, colours, no service worker (again after every flutter create)
```

Each release:

```sh
flutter build web --release -t lib/main_partner.dart \
  --dart-define=SARVAMED_APP=partner \
  --dart-define=SARVAMED_API_URL=https://api.sarvamed.xyz/api/v1
# → build/web
```

| Setting | What it does | Default |
|---|---|---|
| `--dart-define=SARVAMED_API_URL=…` | The API the website talks to (with `/api/v1`). | `https://api.sarvamed.xyz/api/v1` |
| `--dart-define=SARVAMED_APP=partner` | The Partner app (needed for every Partner build). | — |
| `--base-href /partner/` | Only when the site is served from a sub-path instead of its own domain. Must start and end with `/`. | `/` |
| `--dart-define=SARVAMED_SAMPLE_DATA=true` | A demo build on sample data, no server (Sign in as Store / Rider / SarvaMed team). Never deploy it to the real domain. | off |
| `--dart-define=SARVAMED_SAMPLE_ROLE=admin` | With sample data: the role picked at first. | `medical` |

CI builds both bundles on every run: artifact `sarvamed-partner-web` (the real API) and `sarvamed-partner-web-sample`, and checks that the bundle is ready to host (manifest name, icons, no service worker).

## What is in `build/web`

| Files | Change every release? |
|---|---|
| `index.html`, `flutter_bootstrap.js`, `flutter.js`, `main.dart.js`, `version.json`, `manifest.json` | yes (not content-hashed) |
| `assets/` (fonts, translations, sounds, images), `icons/`, `favicon.png` | sometimes (not hashed) |
| `canvaskit/` | when Flutter is upgraded |

The site uses `#/` URLs (Flutter's default), so every page is `index.html` and the host needs no rewrite rules.

**No service worker.** `tool/web/flutter_bootstrap.js` loads the app without Flutter's service worker and removes any old one. The browser caches only by the HTTP headers below; API calls (another origin, with a sign-in token) are never cached by the site. A new release shows on the next load once the entry files are revalidated.

The website is installable ("Install app" in Chrome or Edge): manifest name "SarvaMed Partner", navy theme, maskable icons.

## S3 + CloudFront (recommended)

1. **Bucket**: `sarvamed-partner-web` in `ap-south-1`, *Block all public access* on, no static website hosting. CloudFront reads it through **Origin Access Control** (bucket policy allows `s3:GetObject` for the distribution only).
2. **Certificate**: ACM certificate for `partner.sarvamed.xyz` in **us-east-1** (CloudFront needs it there), DNS-validated.
3. **Distribution**: origin = the bucket (OAC), default root object `index.html`, viewer protocol *Redirect HTTP to HTTPS*, alternate domain `partner.sarvamed.xyz` with the certificate, HTTP/2 and HTTP/3, compression on. Cache policy *CachingOptimized* (it honours the origin's `Cache-Control`). Response headers policy: the security headers below.
4. Optional: custom error response 403 and 404 → `/index.html`, status 200 (only matters if someone types a path; `#/` URLs never need it).
5. **DNS**: `partner.sarvamed.xyz` → the distribution (Route 53 alias A/AAAA, or a CNAME at another DNS provider).

### Upload a release (with cache headers)

```sh
B=s3://sarvamed-partner-web
# Long-lived files first
aws s3 sync build/web $B --delete \
  --exclude "index.html" --exclude "flutter_bootstrap.js" --exclude "flutter.js" \
  --exclude "main.dart.js" --exclude "version.json" --exclude "manifest.json" \
  --cache-control "public, max-age=86400"
# Entry files: always revalidated, so a release shows at once
for f in index.html flutter_bootstrap.js flutter.js main.dart.js version.json manifest.json; do
  aws s3 cp build/web/$f $B/$f --cache-control "no-cache"
done
aws cloudfront create-invalidation --distribution-id <ID> --paths "/*"
```

`no-cache` means "check with the server each time" (cheap 304s), not "never store". The invalidation clears CloudFront's own copy of `assets/` that changed in the release.

### Security headers (CloudFront response headers policy)

- `Strict-Transport-Security: max-age=31536000; includeSubDomains`
- `X-Content-Type-Options: nosniff`
- `Referrer-Policy: strict-origin-when-cross-origin`
- `X-Frame-Options: DENY`
- Content-Security-Policy (optional; test first): `default-src 'self'; script-src 'self' 'wasm-unsafe-eval' https://www.gstatic.com; connect-src 'self' https://api.sarvamed.xyz https://*.amazonaws.com https://www.gstatic.com https://fonts.gstatic.com; img-src 'self' data: blob: https://*.amazonaws.com; font-src 'self' https://fonts.gstatic.com; style-src 'self' 'unsafe-inline'; worker-src 'self' blob:`. Flutter loads CanvasKit from `www.gstatic.com` unless built with `--no-web-resources-cdn`; with that flag drop the gstatic entries. Replace `*.amazonaws.com` with the file store's exact host.

## Any other static host

Netlify, Cloudflare Pages, Firebase Hosting, Vercel or nginx all work: publish `build/web`, turn on HTTPS, add the domain, and set the same `Cache-Control` (`no-cache` on the six entry files, `max-age=86400` on the rest). nginx:

```nginx
server {
  listen 443 ssl http2;
  server_name partner.sarvamed.xyz;
  root /srv/partner-web;
  location / { try_files $uri /index.html; add_header Cache-Control "public, max-age=86400"; }
  location ~ ^/(index\.html|flutter_bootstrap\.js|flutter\.js|main\.dart\.js|version\.json|manifest\.json)$ {
    add_header Cache-Control "no-cache";
  }
}
```

HTTPS is required: the browser keeps the sign-in in secure storage only on a secure origin (`http://localhost` is fine for testing).

## CORS the API and the file store need

The website calls the API from another origin, so the **API** must answer CORS (including the `OPTIONS` preflight):

| Header | Value |
|---|---|
| `Access-Control-Allow-Origin` | `https://partner.sarvamed.xyz` (exact origin; add `http://localhost:<port>` only on staging) |
| `Access-Control-Allow-Methods` | `GET, POST, PUT, PATCH, DELETE, OPTIONS` |
| `Access-Control-Allow-Headers` | `Authorization, Content-Type, Accept, Accept-Language, X-Device-Id, Idempotency-Key` |
| `Access-Control-Expose-Headers` | `Retry-After` |
| `Access-Control-Max-Age` | `600` |
| `Vary` | `Origin` |

No cookies are used (the token is a `Bearer` header), so `Access-Control-Allow-Credentials` is not needed. The website does not use `/events` (it polls), so the event stream needs no CORS.

The **file store bucket** (prescriptions and invoices, reached through presigned URLs) needs a CORS rule for the same origin:

```json
[
  {
    "AllowedOrigins": ["https://partner.sarvamed.xyz"],
    "AllowedMethods": ["GET", "PUT", "HEAD"],
    "AllowedHeaders": ["*"],
    "ExposeHeaders": ["ETag"],
    "MaxAgeSeconds": 3000
  }
]
```

`PUT` is for the invoice upload from the counter PC; `GET` lets the prescription viewer load images smoothly (without it the viewer falls back to a plain image, which works but turns less smoothly).

The **website's own bucket** needs no CORS: CloudFront serves it from the same origin as the page.

## Checklist

- [ ] `flutter build web` with `SARVAMED_APP=partner` and the right `SARVAMED_API_URL`, not the sample build
- [ ] Bucket private, CloudFront with OAC, certificate in us-east-1, HTTPS redirect
- [ ] Entry files `no-cache`, the rest `max-age=86400`, invalidation after upload
- [ ] DNS `partner.sarvamed.xyz` → CloudFront
- [ ] API CORS allows `https://partner.sarvamed.xyz`; file store CORS allows GET and PUT from it
- [ ] Open the site, sign in as a store and as an admin, open an order, upload an invoice
