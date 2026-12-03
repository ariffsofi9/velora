'use strict';

const assert = require('node:assert/strict');

const {isBuiltin, registerHooks} = require('node:module');
const path = require('node:path');
const {fileURLToPath} = require('node:url');

const {test} = require('node:test');

test('independent REST composition loads only its runtime and shared domain modules', async t => {
  const functionsRoot = path.resolve(__dirname, '..');
  const resolvedFiles = new Set();
  const forbidden = [];
  const denyIo = t.mock.method(globalThis, 'fetch', () => assert.fail('Unexpected network access'));
  const hooks = registerHooks({
    resolve(specifier, context, nextResolve) {
      if (isBuiltin(specifier)) return nextResolve(specifier, context);
      const resolved = nextResolve(specifier, context);
      const relative = resolved.url.startsWith('file:')
        ? path.relative(functionsRoot, fileURLToPath(resolved.url)).replaceAll(path.sep, '/')
        : resolved.url;
      // Keep SDKs, the legacy entry point and feasibility controllers out of
      // the actual transitive module graph, including CommonJS dependencies.
      if (relative === 'src/index.js' ||
          !/^(?:(?:runtime|backend|https|src)\/[^/]+\.(?:js|mjs)|ai1\/recipe-service\.js)$/.test(relative)) {
        forbidden.push(relative);
        assert.fail(`Unexpected REST runtime dependency: ${relative}`);
      }
      resolvedFiles.add(relative);
      return resolved;
    },
  });
  try {
    const {startCloudRun} = await import('../runtime/cloud-run-entry.mjs');
    const {createApplication} = await import('../backend/application.mjs');
    const denyDependency = t.mock.fn(() => assert.fail('Unexpected REST dependency access'));
    const projectId = 'velora-spark-test';
    const origin = 'https://velora.test.invalid';
    const app = createApplication({projectId, publicOrigin: origin, allowedOrigins: [origin],
      transport: denyDependency, accessToken: Object.assign(denyDependency, {projectId})});
    assert.equal(typeof startCloudRun, 'function');
    assert.equal(app.projectId, projectId);
    assert.equal(typeof app.fetch, 'function');
    for (const module of ['runtime/node-entry.mjs', 'backend/application.mjs',
      'src/inventory-stock.js', 'src/mutation-episode.js', 'ai1/recipe-service.js']) {
      assert.ok(resolvedFiles.has(module), `Missing verified module: ${module}`);
    }
    assert.deepEqual(forbidden, []);
    assert.equal(denyDependency.mock.callCount(), 0);
    assert.equal(denyIo.mock.callCount(), 0);
  } finally {
    hooks.deregister();
  }
});
