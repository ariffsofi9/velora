'use strict';

const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {
  assertResponseBytes, MAX_RESPONSE_BYTES, NAMES, DEFAULT_REASONS, safeReason,
} = require('../src/secure-ai-callable-contract');
const {createSecureGroqHandler} = require('../src/secure-groq-handler');
const {createAiQuota} = require('../src/ai-quota');
const {AiTransactionStore} = require('./helpers/ai-transaction-store');
const fixture = JSON.parse(fs.readFileSync(path.join(__dirname, '../../test/fixtures/secure_ai_callable_contract.json')));

test('retained shared contract names and response limits match the fixture', () => {
  assert.deepEqual(NAMES, fixture.names);
  assert.equal(MAX_RESPONSE_BYTES, fixture.maxResponseBytes);
  assert.doesNotThrow(() => assertResponseBytes(fixture.issueResponse));
  assert.doesNotThrow(() => assertResponseBytes(fixture.generateResponse));
});

test('shared safe reasons reject arbitrary private diagnostics', () => {
  for (const entry of fixture.errors) {
    assert.equal(safeReason(entry.code, entry.reason), entry.reason);
  }
  for (const [code, reason] of Object.entries(DEFAULT_REASONS)) {
    assert.equal(safeReason(code, 'PRIVATE_DIAGNOSTIC_SENTINEL'), reason);
  }
});

test('UTF-8 response-data boundary accepts exact limit and rejects one byte over', () => {
  const exact = {padding: 'é'.repeat((MAX_RESPONSE_BYTES - Buffer.byteLength(JSON.stringify({padding: ''}))) / 2)};
  assert.equal(Buffer.byteLength(JSON.stringify(exact)), MAX_RESPONSE_BYTES);
  assert.doesNotThrow(() => assertResponseBytes(exact));
  assert.throws(() => assertResponseBytes({padding: exact.padding + 'a'}));
  assert.doesNotThrow(() => assertResponseBytes({value: '🥐 café'}));
  for (const value of [NaN, undefined, {value: Infinity}, {value: '\ud800'}]) assert.throws(() => assertResponseBytes(value));
});
test('real isolated handler produces shared success fixtures with no network', async () => {
  const store = new AiTransactionStore(); const now = fixture.issueResponse.expiresAt - 300000;
  for (const uid of ['owner', 'staff']) {
    const link = {uid, cafeId: 'a', schemaVersion: 1, status: 'active'};
    store.put(`user_cafe_memberships/${uid}`, link); store.put(`cafes/a/members/${uid}`, {...link, role: uid});
  }
  store.put('cafes/a', {ownerUid: 'owner', schemaVersion: 1, status: 'active'});
  store.put('cafes/a/inventory/item-1', {cafeId: 'a', schemaVersion: 1, name: 'Egg', category: 'Food',
    quantity: 10, unit: 'pcs', expiryDate: new Date(now + 86400000), lifecycleState: 'active'});
  const quota = createAiQuota({store, now: () => now, requirePayloadDigest: true, random: () => fixture.issueResponse.ticketId});
  let calls = 0;
  const handler = createSecureGroqHandler({store, quota, now: () => now, getSecret: () => 'unit-test-placeholder',
    getAccount: async uid => ({uid, disabled: false, emailVerified: true}), transport: async () => {
      calls++; const recipes = structuredClone(fixture.generateResponse.recipes); recipes[0].ingredients[0].itemId = 'i1';
      return new Response(JSON.stringify({choices: [{finish_reason: 'stop', message: {content: JSON.stringify({recipes})}}]}));
    }});

  const auth = {uid: 'staff', token: {email_verified: true, auth_time: Math.floor(now / 1000)}};
  await assert.rejects(handler({data: fixture.issueRequest}), e => e.code === 'unauthenticated');
  await assert.rejects(handler({auth, data: {...fixture.issueRequest, payloadDigest: 'forged'}}), e => e.code === 'invalid-argument');
  await assert.rejects(handler({auth, data: {...fixture.issueRequest, maxRecipes: '1'}}), e => e.code === 'invalid-argument');
  const issued = await handler({auth, data: fixture.issueRequest}); assert.deepEqual(issued, fixture.issueResponse);
  const generated = await handler({auth, data: fixture.generateRequest}); assert.deepEqual(generated, fixture.generateResponse);
  await assert.rejects(handler({auth, data: fixture.generateRequest}), e => e.code === 'already-exists');
  assert.equal(calls, 1);
});
