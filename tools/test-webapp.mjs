import {readFileSync} from 'node:fs';
import {test} from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';

const source = readFileSync(new URL('./webapp/sw-template.js', import.meta.url), 'utf8')
  .replace('__REVISION__', 'test').replace('__ASSETS__', JSON.stringify(['/customer/main.dart.js', '/customer/canvaskit/chromium/canvaskit.wasm']));

test('web startup starts directly and shares the rendering engine between both clients', () => {
  const bootstrap = readFileSync(new URL('../customer_app/web/flutter_bootstrap.js', import.meta.url), 'utf8')
    .replace('{{flutter_js}}', '').replace('{{flutter_build_config}}', '');
  let settings;
  vm.runInNewContext(bootstrap, {
    navigator: {serviceWorker: {register: () => new Promise(() => {})}},
    window: {isSecureContext: true},
    _flutter: {loader: {load: value => {settings = value;}}},
  });
  assert.ok(settings);
  assert.equal(settings.serviceWorkerSettings, undefined);
  assert.equal(settings.config.canvasKitBaseUrl, '/customer/canvaskit/');
});

test('fresh HTML delivers the current startup code without a stale cached bootstrap request', () => {
  const html = readFileSync(new URL('../customer_app/web/index.html', import.meta.url), 'utf8');
  assert.ok(html.includes('<script>{{flutter_bootstrap_js}}</script>'));
  assert.equal(html.includes('src="flutter_bootstrap.js"'), false);
});
function worker({offline = false, wasmMime = null} = {}) {
  const handlers = {}, cached = [], deleted = [], fetchOptions = [], lifecycle = {skipWaiting: false, claimed: false};
  const response = {ok: true, type: 'basic', clone() {return this;}};
  const cache = {match: async request => wasmMime && request.url.endsWith('.wasm') ? {headers: {get: () => wasmMime}} : undefined, put: async request => cached.push(request.url), addAll: async () => {}};
  vm.runInNewContext(source, {
    URL, Set, Promise,
    self: {location: {origin: 'https://gtsc.test'}, addEventListener: (name, fn) => handlers[name] = fn,
      skipWaiting: async () => {lifecycle.skipWaiting = true;}, clients: {claim: async () => {lifecycle.claimed = true;}}},
    caches: {open: async () => cache, match: async path => ({offline: path}),
      keys: async () => ['gtsc-static-old', 'gtsc-static-test', 'another-app-cache'], delete: async key => deleted.push(key)},
    fetch: async (request, options) => {fetchOptions.push(options); if (offline) throw Error('offline'); return response;}
  });
  const dispatch = (path, options = {}) => {
    let result;
    handlers.fetch({request: {url: new URL(path, 'https://gtsc.test').href, method: 'GET', mode: 'cors', ...options}, respondWith: value => result = value});
    return result;
  };
  const transition = name => {
    let completion;
    handlers[name]({waitUntil: promise => completion = promise});
    return completion;
  };
  return {dispatch, cached, transition, deleted, lifecycle, fetchOptions};
}

test('an engine cached with the wrong MIME type is fetched again without the HTTP cache', async () => {
  const {dispatch, fetchOptions, cached} = worker({wasmMime: 'text/plain'});
  await dispatch('/customer/canvaskit/chromium/canvaskit.wasm');
  assert.equal(fetchOptions[0].cache, 'reload');
  assert.equal(cached.length, 1);
  const valid = worker({wasmMime: 'application/wasm'});
  await valid.dispatch('/customer/canvaskit/chromium/canvaskit.wasm');
  assert.equal(valid.fetchOptions.length, 0);
});

test('a static update replaces outdated GTSC caches and takes control of open clients', async () => {
  const {transition, deleted, lifecycle} = worker();
  await transition('install');
  await transition('activate');
  assert.equal(lifecycle.skipWaiting, true);
  assert.equal(lifecycle.claimed, true);
  assert.deepEqual(deleted, ['gtsc-static-old']);
});

test('a new static revision fetches compiled scripts without reusing old HTTP-cache bytes', async () => {
  const {dispatch, fetchOptions} = worker();
  await dispatch('/customer/main.dart.js');
  assert.equal(fetchOptions[0].cache, 'reload');
});

test('private, certificate, media and mutation requests never enter service-worker cache', () => {
  const {dispatch} = worker();
  for (const path of ['/api/v1/me', '/api/v1/owner/orders', '/api/v1/reports/download?number=123', '/api/v1/media/1', '/admin/login', '/get_report.php?id=123', 'https://external.test/file.js']) {
    assert.equal(dispatch(path), undefined, path);
  }
  assert.equal(dispatch('/customer/main.dart.js', {method: 'POST'}), undefined);
  assert.equal(dispatch('/customer/unknown-private-file.pdf'), undefined);
});
test('only bundled static files are cached; navigation remains online', async () => {
  const {dispatch, cached} = worker();
  await dispatch('/customer/main.dart.js');
  await dispatch('/owner', {mode: 'navigate'});
  assert.deepEqual(cached, ['https://gtsc.test/customer/main.dart.js']);
});
test('lost connectivity returns the reconnect page rather than private screens', async () => {
  const {dispatch} = worker({offline: true});
  assert.equal((await dispatch('/owner', {mode: 'navigate'})).offline, '/webapp-offline.html');
  assert.equal(dispatch('/api/v1/owner/settings'), undefined);
});
test('install manifest has correct PNG sizes and a same-origin customer start URL', () => {
  const manifest = JSON.parse(readFileSync(new URL('../customer_app/web/manifest.json', import.meta.url)));
  assert.equal(manifest.start_url, '/');
  assert.equal(manifest.display, 'standalone');
  for (const size of [192, 512]) {
    const icon = manifest.icons.find(icon => icon.sizes === `${size}x${size}` && icon.purpose === 'any');
    assert.ok(icon);
    const png = readFileSync(new URL(`../customer_app/web/${icon.src}`, import.meta.url));
    assert.equal(png.readUInt32BE(16), size);
    assert.equal(png.readUInt32BE(20), size);
  }
});
