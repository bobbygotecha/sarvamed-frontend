{{flutter_js}}
{{flutter_build_config}}

// SarvaMed Partner website: no service worker. Nothing is cached by the
// browser beyond normal HTTP caching (docs/PARTNER_WEB_DEPLOY.md), so API
// calls always reach the server and a new release shows on the next load.
// Workers left by an older build are removed.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.getRegistrations().then(function (regs) {
    regs.forEach(function (r) { r.unregister(); });
  }).catch(function () {});
}

_flutter.loader.load();
