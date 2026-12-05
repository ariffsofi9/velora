import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import test from 'node:test';
import {createBrevoInvitationDispatch} from '../backend/brevo-invitation-dispatch.mjs';

const message = {to: 'staff@example.test', subject: 'VELORA invitation', text: 'Fixture only'};
const key = 'staff-invitation/' + 'a1'.repeat(16);
const signal = new AbortController().signal;
function adapter(fetchImpl) {
  return createBrevoInvitationDispatch({apiKey: 'fixture-only', sender: 'owner@example.test', fetchImpl});
}

test('Brevo sends a single plain text request with a stable UUID and no tracking consent', async () => {
  const keys = [];
  const dispatch = adapter(async (url, options) => {
    assert.equal(url, 'https://api.brevo.com/v3/smtp/email');
    assert.equal(options.headers['api-key'], 'fixture-only');
    assert.equal(options.method, 'POST');
    assert.equal(options.redirect, 'manual');
    assert.equal(options.signal, signal);
    const body = JSON.parse(options.body);
    keys.push(body.headers.idempotencyKey);
    assert.match(keys.at(-1), /^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/);
    assert.deepEqual(body, {sender: {name: 'VELORA', email: 'owner@example.test'},
      to: [{email: message.to, contactPixelTrackingConsent: false}],
      subject: message.subject, textContent: message.text, headers: {idempotencyKey: keys.at(-1)}});
    return Response.json({messageId: 'fixture-message'}, {status: 201});
  });
  for (const id of [key, key, 'staff-invitation/' + 'b2'.repeat(16)]) {
    assert.equal(await dispatch(message, {idempotencyKey: id, signal}), 'accepted');
  }
  assert.equal(keys.length, 3);
  assert.equal(keys[0], keys[1]);
  assert.notEqual(keys[0], keys[2]);
});

test('Workers fetch reaches Brevo once and leaves upstream redirects unfollowed', async (t) => {
  const runtimeRequire = createRequire(new URL('../feasibility/shared-backend/runtime/package.json', import.meta.url));
  const {Miniflare} = runtimeRequire('miniflare');
  const source = await readFile(new URL('../backend/brevo-invitation-dispatch.mjs', import.meta.url), 'utf8');
  const requests = [];
  const runtime = new Miniflare({
    modules: true,
    compatibilityDate: '2026-06-11',
    compatibilityFlags: ['nodejs_compat', 'enable_request_signal'],
    script: source + `
      const dispatch = createBrevoInvitationDispatch({
        apiKey: 'fixture-only', sender: 'owner@example.test', fetchImpl: (url, init) => fetch(url, init),
      });
      export default { async fetch(request) {
        return Response.json(await dispatch(${JSON.stringify(message)}, {
          idempotencyKey: ${JSON.stringify(key)}, signal: request.signal,
        }));
      } };
    `,
    outboundService: async request => {
      requests.push(request.url);
      if (requests.length === 1) return Response.json({messageId: 'fixture'}, {status: 201});
      return Response.redirect('https://redirect.example.test/blocked', 307);
    },
  });
  t.after(() => runtime.dispose());

  const accepted = await runtime.dispatchFetch('http://localhost/');
  assert.deepEqual(requests, ['https://api.brevo.com/v3/smtp/email']);
  assert.equal(await accepted.json(), 'accepted');

  const redirected = await runtime.dispatchFetch('http://localhost/');
  assert.deepEqual(requests, Array(2).fill('https://api.brevo.com/v3/smtp/email'));
  assert.equal(await redirected.json(), 'unknown');
});

for (const [status, body, expected] of [
  [201, {}, 'unknown'], [201, 'malformed', 'unknown'], [200, {}, 'unknown'],
  [400, {code: 'duplicate_parameter'}, 'unknown'], [400, {code: 'invalid_parameter'}, 'rejected'],
  [401, {}, 'rejected'], [403, {}, 'rejected'], [429, {}, 'rejected'],
  [500, {}, 'unknown'], [503, {}, 'unknown'], [0, {}, 'unknown'],
]) {
  test(`Brevo ${status} (${typeof body === 'string' ? body : body.code ?? 'no code'}) stays ${expected}`, async () => {
    let calls = 0;
    const dispatch = adapter(async () => {
      calls++;
      if (!status) throw Error('synthetic connection failure');
      if (body === 'malformed') return new Response(body, {status});
      return Response.json(body, {status});
    });
    assert.equal(await dispatch(message, {idempotencyKey: key, signal}), expected);
    assert.equal(calls, 1);
  });
}

test('incomplete configuration, invalid key or prior abort never dispatches', async () => {
  assert.throws(() => createBrevoInvitationDispatch({}));
  let calls = 0;
  const dispatch = adapter(() => { calls++; });
  assert.equal(await dispatch(message, {idempotencyKey: 'invalid', signal}), 'not-attempted');
  assert.equal(await dispatch(message, {idempotencyKey: key, signal: AbortSignal.abort()}), 'not-attempted');
  assert.equal(calls, 0);
});

test('HTML invitation preserves plain-text fallback and idempotency', async () => {
  const html = '<p>Fixture invitation</p>';
  const dispatch = adapter(async (url, options) => {
    const body = JSON.parse(options.body);
    assert.equal(body.htmlContent, html);
    assert.equal(body.textContent, message.text);
    assert.equal(body.to[0].contactPixelTrackingConsent, false);
    assert.ok(body.headers.idempotencyKey);
    return Response.json({messageId: 'fixture-html'}, {status: 201});
  });
  assert.equal(await dispatch({...message, html}, {
    idempotencyKey: key, signal,
  }), 'accepted');
});
