// Opens the Partner website (sample-data build) in headless Chrome, signs
// in as the sample store and checks the queue and an order open side by
// side. CI runs it after `flutter build web`; it reads the page through
// Flutter's accessibility tree.
//
//   node tool/web_smoke.mjs http://localhost:8080/
import puppeteer from 'puppeteer-core';

const url = process.argv[2] || 'http://localhost:8080/';
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const browser = await puppeteer.launch({
  executablePath: process.env.CHROME || '/usr/bin/google-chrome',
  headless: true,
  args: ['--no-sandbox', '--autoplay-policy=no-user-gesture-required'],
});
const page = await browser.newPage();
await page.setViewport({ width: 1280, height: 800 });
const problems = [];
page.on('console', (m) => {
  console.log(`[console.${m.type()}] ${m.text()}`);
  if (m.type() === 'error') problems.push(m.text());
});
page.on('pageerror', (e) => {
  console.log(`[pageerror] ${e.message}`);
  problems.push(e.message);
});

/** Every label and text Flutter puts in its accessibility tree. */
const texts = () =>
  page.evaluate(() => {
    const out = [];
    for (const n of document.querySelectorAll('flt-semantics, flt-semantics-host *')) {
      const l = n.getAttribute('aria-label');
      if (l) out.push(l);
      for (const c of n.childNodes) if (c.nodeType === 3 && c.textContent.trim()) out.push(c.textContent.trim());
    }
    return out;
  });

async function waitFor(text, timeout = 30000) {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    if ((await texts()).some((t) => t.includes(text))) return;
    await sleep(500);
  }
  console.log('On screen:\n' + (await texts()).join('\n'));
  throw new Error(`"${text}" never showed`);
}

async function tap(text) {
  const box = await page.evaluate((text) => {
    let best = null;
    for (const n of document.querySelectorAll('flt-semantics')) {
      const own = (n.getAttribute('aria-label') || '') + ' ' + [...n.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join(' ');
      if (!own.includes(text)) continue;
      const r = n.getBoundingClientRect();
      if (r.width > 0 && (!best || r.width * r.height < best.w * best.h)) best = { x: r.x + r.width / 2, y: r.y + r.height / 2, w: r.width, h: r.height };
    }
    return best;
  }, text);
  if (!box) throw new Error(`nothing to tap with "${text}"`);
  await page.mouse.click(box.x, box.y);
  await sleep(800);
}

async function type(index, value) {
  await page.waitForFunction((i) => document.querySelectorAll('input, textarea').length > i, { timeout: 20000 }, index);
  const inputs = await page.$$('input, textarea');
  await inputs[index].focus();
  await page.keyboard.type(value, { delay: 30 });
  await sleep(500);
}

try {
  await page.goto(url, { waitUntil: 'networkidle0', timeout: 120000 });
  await sleep(3000);
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await sleep(1500);
  await waitFor('SarvaMed Partner');
  await type(0, '9876543210');
  await tap('Get OTP');
  await waitFor('Enter the code');
  // On the website the code is one plain field in place of the number.
  // The code field (its input is labelled with the hint "Code").
  const field = await page.waitForFunction(() => {
    const i = [...document.querySelectorAll('input, textarea')].find((e) => ((e.getAttribute('aria-label') || '') + ' ' + (e.placeholder || '')).includes('Code'));
    if (!i) return null;
    const r = i.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
  }, { timeout: 20000 });
  const at = await field.jsonValue();
  await page.mouse.click(at.x, at.y);
  await sleep(500);
  await page.keyboard.type('123456', { delay: 30 });
  await sleep(500);
  await tap('Verify and continue');
  await waitFor('Asha Patel', 40000);
  await waitFor('Choose an order');
  console.log('Signed in: the queue shows, with room for an order beside it.');
  await tap('Asha Patel');
  await waitFor('Verify prescription');
  console.log('An order opened beside the queue.');
  await tap('To pack');
  await waitFor('Rider declined');
  console.log('A declined order is marked in the queue.');
} catch (e) {
  console.log(`FAILED: ${e.message}`);
  await browser.close();
  process.exit(1);
}
await browser.close();
const fatal = problems.filter((p) => /Unsupported operation|MissingPluginException|Null check|TypeError|Unexpected null/.test(p));
if (fatal.length) {
  console.log('Errors in the page:\n' + fatal.join('\n'));
  process.exit(1);
}
console.log('Web smoke test passed.');
