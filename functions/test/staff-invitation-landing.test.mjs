import assert from 'node:assert/strict';
import test from 'node:test';
import vm from 'node:vm';
import {createStaffInvitationLanding} from '../https/staff-invitation-landing.mjs';

const address = 'https://invitation.example.invalid/join';
const handle = createStaffInvitationLanding(address);

test('public landing serves only its exact GET/HEAD URL and disallows third-party resources', async () => {
  for (const [url, method, status] of [
    [address, 'GET', 200], [address, 'HEAD', 200], [address, 'POST', 405],
    [address + '?unexpected=1', 'GET', 404], [address + '/', 'GET', 404],
    ['https://other.example.invalid/join', 'GET', 404],
  ]) {
    const res = handle(new Request(url, {method}));
    assert.equal(res.status, status);
    assert.equal(res.headers.get('referrer-policy'), 'no-referrer');
    assert.equal(res.headers.get('cache-control'), 'no-store');
    if (method === 'HEAD') assert.equal(await res.text(), '');
  }
  const res = handle(new Request(address));
  const body = await res.text();
  const scriptNonce = body.match(/<script nonce="([^"]+)">/)[1];
  const policy = res.headers.get('content-security-policy');
  for (const directive of ["default-src 'none'", "form-action 'none'", "frame-ancestors 'none'",
    "script-src 'nonce-" + scriptNonce + "'"]) assert.ok(policy.includes(directive));
  assert.ok(!body.includes('https://'));
  assert.notEqual(handle(new Request(address)).headers.get('content-security-policy'), policy);
});

test('landing scrubs the URL before display, reveals on click and forgets on exit', async () => {
  const html = await handle(new Request(address)).text();
  const script = html.match(/<script nonce="[^"]+">([\s\S]*?)<\/script>/)[1];
  const code = 'a'.repeat(32) + '.' + 'b'.repeat(64);
  for (const mode of ['valid', 'malformed', 'empty', 'scrub failed']) {
    const fragment = mode === 'malformed' ? '#invalid' : mode === 'empty' ? '' : '#invite=' + code;
    const location = {hash: fragment, pathname: '/join'};
    const events = new Map();
    const button = {hidden: true, addEventListener: (type, fn) => events.set(type, fn)};
    const output = {textContent: ''};
    const context = {location, history: {replaceState(state, title, path) {
      assert.equal(state, null);
      assert.equal(path, '/join');
      if (mode === 'scrub failed') throw Error('fixture');
      location.hash = '';
    }}, document: {getElementById: id => id === 'code' ? output : button},
    addEventListener: (type, fn) => events.set(type, fn)};
    vm.runInNewContext(script, context);
    if (mode !== 'scrub failed') assert.ok(!location.hash);
    events.get('DOMContentLoaded')();
    assert.equal(button.hidden, mode !== 'valid');
    assert.equal(output.textContent, '');
    events.get('click')();
    assert.ok(output.textContent === (mode === 'valid' ? code : ''));
    events.get('pagehide')();
    events.get('click')();
    assert.equal(output.textContent, '');
    assert.equal(button.hidden, true);
  }
});
