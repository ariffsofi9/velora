import assert from 'node:assert/strict';
import test from 'node:test';
import vm from 'node:vm';
import {createAccountPublicPages} from '../https/account-public-pages.mjs';
const origin = 'https://fixture.example.test';
const handle = createAccountPublicPages(origin);

test('public association is exact, read-only, and matches the approved APK signer', async () => {
  const url = origin + '/.well-known/assetlinks.json';
  const response = handle(new Request(url));
  assert.equal(response.status, 200);
  const [entry] = await response.json();
  assert.equal(entry.target.package_name, 'com.example.velora');
  assert.equal(entry.target.sha256_cert_fingerprints[0].replaceAll(':','').toLowerCase(),
    'd34d110ba42eb61d5a3643a9e8a9ac49e148e0074ab13268401564498abb403d');
  assert.equal(handle(new Request(url + '?x=1')).status, 404);
  assert.equal(handle(new Request(url, {method: 'POST'})).status, 405);
  assert.equal(await handle(new Request(url, {method: 'HEAD'})).text(), '');
  assert.equal(handle(new Request('https://other.example.test/.well-known/assetlinks.json')), null);
  assert.equal(handle(new Request(origin + '/staff/redeem')), null);
});

test('account action page does not reflect action secrets and requires explicit confirmation', async () => {
  const url = origin + '/account/action?mode=resetPassword&oobCode=fixture-private-code';
  const response = handle(new Request(url));
  const html = await response.text();
  assert.equal(response.headers.get('cache-control'), 'no-store');
  assert.equal(response.headers.get('referrer-policy'), 'no-referrer');
  assert.ok(response.headers.get('content-security-policy').includes("form-action 'none'"));
  assert.ok(!html.includes('fixture-private-code'));
  assert.ok(html.includes('history.replaceState'));
  assert.ok(html.includes('form.onsubmit'));
  assert.ok(html.includes('apply.onclick'));
  assert.ok(html.includes('sdk.verifyPasswordResetCode'));
  assert.ok(html.includes('sdk.confirmPasswordReset'));
  assert.ok(html.includes('sdk.checkActionCode'));
  assert.ok(html.includes('sdk.applyActionCode'));
  new vm.Script(html.match(/<script nonce="[^"]+">([\s\S]*?)<\/script>/)[1]);
  assert.equal(handle(new Request(url, {method: 'POST'})).status, 405);
  assert.equal(await handle(new Request(url, {method: 'HEAD'})).text(), '');
  assert.equal(handle(new Request(origin + '/account/open?x=1')).status, 404);
  assert.ok((await handle(new Request(origin + '/account/open')).text()).includes('Open VELORA'));
});
