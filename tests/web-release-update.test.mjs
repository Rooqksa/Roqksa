import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

const script = readFileSync(new URL('../web/flutter_bootstrap.js', import.meta.url), 'utf8')
  .replace('{{flutter_js}}', '')
  .replace('{{flutter_build_config}}', '_flutter.buildConfig = {builds: [{mainJsPath: "main.dart.js"}]};')
  .replace('{{flutter_service_worker_version}}', '"123"');

function start(remoteCode) {
  const listeners = new Map();
  const buttons = [];
  const requested = [];
  let navigation;
  const base = 'https://rooqksa.pages.dev/';
  const app = {loader: {load: () => {}}};
  const document = {
    baseURI: base,
    hidden: false,
    currentScript: {textContent: script},
    addEventListener: (type, cb) => listeners.set(type, cb),
    createElement: () => ({
      style: {},
      addEventListener(type, cb) { this[type] = cb; },
    }),
    body: {append: button => buttons.push(button)},
  };
  const location = {
    href: base + '?room=1#chat',
    replace: url => { navigation = url; },
  };
  vm.runInNewContext(script, {
    document, URL, location, _flutter: app,
    window: {
      addEventListener: (type, cb) => listeners.set(type, cb),
      setInterval() {},
    },
    fetch: async (url, options) => {
      requested.push([url, options.cache]);
      return {ok: true, text: async () => remoteCode};
    },
  });
  return {app, buttons, requested, trigger: listeners.get('pageshow'), navigation: () => navigation};
}

test('the current build stays open and the entrypoint uses a release-specific URL', async () => {
  const tab = start(script);
  await tab.trigger();
  assert.equal(tab.app.buildConfig.builds[0].mainJsPath, 'https://rooqksa.pages.dev/main.dart.js?roqksa-build=123');
  assert.equal(tab.requested[0][1], 'no-store');
  assert.ok(tab.requested[0][0].searchParams.has('roqksa-release-check'));
  assert.equal(tab.buttons.length, 0);
});

test('a newer build offers refresh without interrupting the current room', async () => {
  const tab = start(script.replace('"123"', '"124"'));
  await tab.trigger();
  assert.equal(tab.navigation(), undefined);
  assert.equal(tab.buttons.length, 1);
  tab.buttons[0].click();
  const next = new URL(tab.navigation());
  assert.equal(next.searchParams.get('room'), '1');
  assert.equal(next.hash, '#chat');
  assert.ok(next.searchParams.has('roqksa-refresh'));
});
