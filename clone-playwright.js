#!/usr/bin/env node
/**
 * Clone-It (Playwright edition)
 *
 * Clones a website using a real Chromium browser so that JS challenges
 * (e.g. Vercel bot mitigation) are solved transparently. Mirrors HTML pages
 * and downloads every asset they reference (CSS, JS, images, fonts, etc.)
 * via the browser's network layer, then rewrites links/asset URLs so the
 * site works offline.
 *
 * Usage:
 *   node clone-playwright.js <domain> [--max-pages=200] [--headful] [--delay=500]
 *
 * Example:
 *   node clone-playwright.js realtexasplumbing.com --max-pages=300
 *
 * Output: ./projects/<domain>/<domain>/...
 *
 * Requirements:
 *   npm install playwright
 *   npx playwright install chromium
 */

const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const { URL } = require('url');

// ---------- args ----------
const argv = process.argv.slice(2);
if (argv.length === 0 || argv[0].startsWith('-')) {
  console.error('Usage: node clone-playwright.js <domain> [--max-pages=N] [--headful] [--delay=ms]');
  process.exit(1);
}
const domain = argv[0].replace(/^https?:\/\//, '').replace(/\/$/, '');
const opts = Object.fromEntries(
  argv.slice(1).map((a) => {
    const [k, v] = a.replace(/^--/, '').split('=');
    return [k, v ?? true];
  })
);
const MAX_PAGES = parseInt(opts['max-pages'] || '200', 10);
const HEADFUL = !!opts.headful;
const DELAY_MS = parseInt(opts.delay || '500', 10);

const ORIGIN = `https://${domain}`;
const OUT_ROOT = path.resolve(__dirname, 'projects', domain, domain);

// ---------- helpers ----------
function ensureDir(p) {
  fs.mkdirSync(p, { recursive: true });
}

/**
 * Map a URL to a local file path under OUT_ROOT.
 * Pages (HTML) get a .html extension; directory-style URLs become index.html.
 */
function urlToLocalPath(urlStr, isHtml) {
  const u = new URL(urlStr);
  let pathname = decodeURIComponent(u.pathname);
  if (pathname.endsWith('/')) pathname += 'index.html';
  if (isHtml && !/\.html?$/.test(pathname)) pathname += '.html';
  // Append a hash of the query string so distinct query variants don't collide.
  if (u.search) {
    const q = u.search.replace(/[^a-z0-9]/gi, '_').slice(0, 40);
    const ext = path.extname(pathname);
    const base = pathname.slice(0, pathname.length - ext.length);
    pathname = `${base}__${q}${ext}`;
  }
  return path.join(OUT_ROOT, pathname.replace(/^\/+/, ''));
}

/**
 * Compute a relative href from one local file to another.
 */
function relPath(fromFile, toFile) {
  const rel = path.relative(path.dirname(fromFile), toFile);
  return rel.split(path.sep).join('/') || './';
}

function isSameSite(urlStr) {
  try {
    const u = new URL(urlStr);
    return u.hostname === domain || u.hostname === `www.${domain}`;
  } catch {
    return false;
  }
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ---------- main ----------
(async () => {
  ensureDir(OUT_ROOT);

  const browser = await chromium.launch({ headless: !HEADFUL });
  const context = await browser.newContext({
    userAgent:
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 ' +
      '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    viewport: { width: 1440, height: 900 },
  });

  // Track all assets we save (url -> local path) so we can rewrite references.
  const savedAssets = new Map();
  // Pages we've visited and pages still to visit.
  const visited = new Set();
  const queue = [`${ORIGIN}/`];

  // Capture every successful response from the same origin and save asset bytes.
  context.on('response', async (response) => {
    try {
      const url = response.url();
      if (!isSameSite(url)) return;
      if (!response.ok()) return;
      const ct = (response.headers()['content-type'] || '').toLowerCase();
      // Skip HTML — pages are saved by the page loop after rewriting.
      if (ct.includes('text/html')) return;
      if (savedAssets.has(url)) return;
      const buf = await response.body().catch(() => null);
      if (!buf) return;
      const localPath = urlToLocalPath(url, false);
      ensureDir(path.dirname(localPath));
      fs.writeFileSync(localPath, buf);
      savedAssets.set(url, localPath);
    } catch (e) {
      // Some responses (redirects, preflights) can't be read; ignore.
    }
  });

  const page = await context.newPage();

  let count = 0;
  while (queue.length && count < MAX_PAGES) {
    const pageUrl = queue.shift();
    if (visited.has(pageUrl)) continue;
    visited.add(pageUrl);
    count++;

    process.stdout.write(`[${count}/${MAX_PAGES}] ${pageUrl}\n`);
    try {
      await page.goto(pageUrl, { waitUntil: 'networkidle', timeout: 60000 });
    } catch (e) {
      console.warn(`  ! goto failed: ${e.message}`);
      continue;
    }

    // Wait briefly so any Vercel/CF challenge interstitial finishes.
    await sleep(DELAY_MS);

    // Discover internal links to enqueue.
    const links = await page.$$eval('a[href]', (as) => as.map((a) => a.href));
    for (const link of links) {
      if (!isSameSite(link)) continue;
      const cleaned = link.split('#')[0];
      // Skip obvious non-page assets.
      if (/\.(png|jpe?g|gif|svg|webp|ico|css|js|mjs|woff2?|ttf|eot|pdf|zip|mp4|mp3|xml|json)$/i.test(cleaned)) continue;
      if (!visited.has(cleaned) && !queue.includes(cleaned)) queue.push(cleaned);
    }

    // Snapshot the rendered HTML and save it.
    const html = await page.content();
    const localPath = urlToLocalPath(pageUrl, true);
    ensureDir(path.dirname(localPath));
    fs.writeFileSync(localPath, html);
  }

  // ---------- rewrite phase ----------
  // Walk every saved HTML file and rewrite asset URLs + internal links to
  // point to the local mirror so the cloned site works offline.
  console.log('\nRewriting links...');
  const htmlFiles = [];
  (function walk(dir) {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, entry.name);
      if (entry.isDirectory()) walk(full);
      else if (/\.html?$/.test(entry.name)) htmlFiles.push(full);
    }
  })(OUT_ROOT);

  for (const file of htmlFiles) {
    let content = fs.readFileSync(file, 'utf8');

    // Rewrite asset URLs we downloaded.
    for (const [absUrl, localPath] of savedAssets) {
      const rel = relPath(file, localPath);
      // Replace absolute URL occurrences.
      content = content.split(absUrl).join(rel);
      // Replace path-only occurrences (e.g. src="/foo.png").
      try {
        const u = new URL(absUrl);
        const pathOnly = u.pathname + u.search;
        content = content
          .split(`"${pathOnly}"`).join(`"${rel}"`)
          .split(`'${pathOnly}'`).join(`'${rel}'`);
      } catch {}
    }

    // Rewrite internal page links to their local .html counterparts.
    for (const visitedUrl of visited) {
      const target = urlToLocalPath(visitedUrl, true);
      const rel = relPath(file, target);
      content = content.split(visitedUrl).join(rel);
      try {
        const u = new URL(visitedUrl);
        let pathOnly = u.pathname;
        if (pathOnly === '/') continue; // leave root anchors alone
        content = content
          .split(`href="${pathOnly}"`).join(`href="${rel}"`)
          .split(`href='${pathOnly}'`).join(`href='${rel}'`);
      } catch {}
    }

    fs.writeFileSync(file, content);
  }

  await browser.close();
  console.log(`\nDone. Pages: ${visited.size}  Assets: ${savedAssets.size}`);
  console.log(`Output: ${OUT_ROOT}`);
})();
