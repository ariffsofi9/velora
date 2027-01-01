'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {createAiQuota, adminQuotaStore, AiQuotaError} = require('../src/ai-quota');

// Optimistic, versioned snapshots: no callback serialization, reads precede writes,
// commit validates read versions, conflicts rerun callback, failed commits are atomic.
// Model only; this is not Firestore runtime verification.
class Store {
  constructor() { this.docs = new Map(); this.versions = new Map(); this.conflicts = 0; }
  put(p, d) { this.docs.set(p, structuredClone(d)); this.versions.set(p, (this.versions.get(p) ?? 0) + 1); }
  remove(p) { this.docs.delete(p); this.versions.set(p, (this.versions.get(p) ?? 0) + 1); }
  async runTransaction(operation) {
    for (let retry = 0; retry < 100; retry++) {
      const snapshot = structuredClone(this.docs); const versions = new Map(this.versions);
      const reads = new Set(); const writes = new Map(); let writing = false;
      const write = (p, d, create) => {
        writing = true; assert.equal(writes.has(p), false, 'duplicate write');
        assert.equal(snapshot.has(p), !create, 'create/update precondition');
        reads.add(p); writes.set(p, create ? structuredClone(d) : {...snapshot.get(p), ...structuredClone(d)});
      };
      const result = await operation({get: async p => {
        assert.equal(writing, false, 'read after write'); reads.add(p); await Promise.resolve();
        return structuredClone(snapshot.get(p) ?? null);
      }, create: (p, d) => write(p, d, true), update: (p, d) => write(p, d, false),
      delete: p => {
        writing = true; assert.equal(writes.has(p), false); reads.add(p); writes.set(p, null);
      }});
      if (this.beforeCommit) { const hook = this.beforeCommit; this.beforeCommit = null; hook(); }
      if ([...reads].some(p => this.versions.get(p) !== versions.get(p))) { this.conflicts++; continue; }
      if (this.failCommit) throw Error('simulated transaction failure');
      for (const [p, d] of writes) { if (d === null) this.remove(p); else this.put(p, d); }
      return result;
    }
    throw Error('model retry limit');
  }
}
const expected = {expectedCafeId: 'a', expectedMembershipGeneration: 0};
const auth = uid => ({uid, token: {email_verified: true}});
const code = value => error => error instanceof AiQuotaError && error.code === value;
function fixture(options = {}) {
  const store = new Store(); let time = Date.UTC(2026, 10, 6, 12);
  for (const cafeId of ['a', 'b']) {
    const ownerUid = 'owner-' + cafeId;
    store.put(`cafes/${cafeId}`, {schemaVersion: 1, status: 'active', ownerUid});
    for (const uid of [ownerUid, ...Array.from({length: 6}, (_, i) => `${cafeId}-staff-${i}`)]) {
      const link = {uid, cafeId, status: 'active', schemaVersion: 1};
      store.put(`user_cafe_memberships/${uid}`, link);
      store.put(`cafes/${cafeId}/members/${uid}`, {...link, role: uid === ownerUid ? 'owner' : 'staff'});
    }
  }
  const service = (overrides = {}) => createAiQuota({store, now: () => time, ...options, ...overrides});
  const q = service();
  const issue = (uid = 'a-staff-0', exp = expected) => q.issue({auth: auth(uid), expected: exp});
  const admit = (ticketId, uid = 'a-staff-0', exp = expected) => q.admit({auth: auth(uid), expected: exp, ticketId});
  const dispatch = (lease, uid = 'a-staff-0') => q.dispatch({...lease, auth: auth(uid), expected});
  async function cycle(uid = 'a-staff-0', outcome = 'success') {
    const ticket = await issue(uid); const lease = await admit(ticket.ticketId, uid);
    await dispatch(lease, uid); await q.complete({...lease, outcome}); return lease;
  }
  return {store, q, service, issue, admit, dispatch, cycle, advance: ms => { time += ms; }};
}

test('user stops at 20 daily admissions even with an outstanding ticket', async () => {
  const f = fixture();
  const tickets = await Promise.all(Array.from({length: 21}, () => f.issue()));
  for (const ticket of tickets.slice(0, 20)) {
    const lease = await f.admit(ticket.ticketId);
    assert.equal(lease.admitted, true);
    await f.dispatch(lease);
    await f.q.complete({...lease, outcome: 'success'});
  }
  const before = structuredClone(f.store.docs);
  await assert.rejects(f.admit(tickets[20].ticketId), code('resource-exhausted'));
  await assert.rejects(f.issue(), code('resource-exhausted'));
  assert.deepEqual(f.store.docs, before);
  assert.equal(f.store.docs.get('ai_usage_users/a-staff-0').admitted, 20);
});

test('workspace stops at 30 daily admissions across users', async () => {
  const f = fixture();
  const pending = await f.issue('owner-a');
  for (let i = 0; i < 30; i++) await f.cycle(`a-staff-${i % 5}`);
  const before = structuredClone(f.store.docs);
  await assert.rejects(f.admit(pending.ticketId, 'owner-a'), code('resource-exhausted'));
  await assert.rejects(f.issue('owner-a'), code('resource-exhausted'));
  assert.deepEqual(f.store.docs, before);
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 30);
});

test('user stops at 40 daily tickets without consuming admitted usage', async () => {
  const f = fixture();
  for (let i = 0; i < 40; i++) await f.issue();
  const before = structuredClone(f.store.docs);
  await assert.rejects(f.issue(), code('resource-exhausted'));
  assert.deepEqual(f.store.docs, before);
  const usage = f.store.docs.get('ai_usage_users/a-staff-0');
  assert.equal(usage.issued, 40);
  assert.equal(usage.admitted, 0);
});

test('workspace stops at 60 daily tickets across users', async () => {
  const f = fixture();
  for (let i = 0; i < 60; i++) await f.issue(`a-staff-${i % 6}`);
  const before = structuredClone(f.store.docs);
  await assert.rejects(f.issue('owner-a'), code('resource-exhausted'));
  assert.deepEqual(f.store.docs, before);
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').issued, 60);
});

test('parallel admissions on independent service instances allow only one workspace lease', async () => {
  const f = fixture(); const a = await f.issue(); const b = await f.issue('a-staff-1');
  const results = await Promise.allSettled([
    f.admit(a.ticketId), f.service().admit({auth: auth('a-staff-1'), expected, ticketId: b.ticketId}),
  ]);
  assert.equal(results.filter(r => r.status === 'fulfilled').length, 1);
  assert.equal(results.find(r => r.status === 'rejected').reason.code, 'resource-exhausted');
  assert.ok(f.store.conflicts > 0);
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 1);
});
test('duplicates before/after dispatch never double-charge or return dispatch permission', async () => {
  const f = fixture(); const {ticketId} = await f.issue();
  const results = await Promise.all([f.admit(ticketId), f.admit(ticketId)]);
  const lease = results.find(r => r.admitted); const duplicate = results.find(r => !r.admitted);
  assert.equal(duplicate.fence, undefined); await f.dispatch(lease);
  await assert.rejects(f.dispatch(lease), code('failed-precondition'));
  assert.equal((await f.admit(ticketId)).admitted, false);
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 1);
});
test('ticket expires at exactly five minutes, no charge', async () => {
  const f = fixture(); const {ticketId} = await f.issue(); f.advance(300000);
  await assert.rejects(f.admit(ticketId), code('failed-precondition'));
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 0);
});
test('receipt cleanup cannot make a ticket replay dispatchable', async () => {
  const f = fixture(); const lease = await f.cycle();
  f.store.remove(`ai_generation_requests/${lease.ticketId}`);
  await assert.rejects(f.admit(lease.ticketId), code('failed-precondition'));
  f.store.remove(`ai_generation_tickets/${lease.ticketId}`); f.advance(8 * 86400000);
  await assert.rejects(f.admit(lease.ticketId), code('failed-precondition'));
  const next = await f.issue(); assert.notEqual(next.ticketId, lease.ticketId);
});
for (const [label, options] of [
  ['missing Auth', {auth: null, expected}],
  ['unverified Auth', {auth: {uid: 'a-staff-0', token: {}}, expected}],
  ['forged workspace', {auth: auth('a-staff-0'), expected: {...expected, expectedCafeId: 'b'}}],
  ['stale generation', {auth: auth('a-staff-0'), expected: {...expected, expectedMembershipGeneration: 1}}],
  ['client quota fields', {auth: auth('a-staff-0'), expected: {...expected, quota: 100}}],
]) test(label + ' rejected before issuance writes', async () => {
  const f = fixture(); const before = structuredClone(f.store.docs);
  await assert.rejects(f.q.issue(options), AiQuotaError); assert.deepEqual(f.store.docs, before);
});
test('cross-user and cross-workspace ticket reuse denied', async () => {
  const f = fixture(); const {ticketId} = await f.issue();
  await assert.rejects(f.admit(ticketId, 'a-staff-1'), code('permission-denied'));
  await assert.rejects(f.admit(ticketId, 'b-staff-0', {...expected, expectedCafeId: 'b'}), code('permission-denied'));
});
for (const [label, change] of [
  ['revoked', store => store.put('user_cafe_memberships/a-staff-0', {...store.docs.get('user_cafe_memberships/a-staff-0'), status: 'inactive'})],
  ['generation changed', store => { for (const p of ['user_cafe_memberships/a-staff-0', 'cafes/a/members/a-staff-0']) store.put(p, {...store.docs.get(p), membershipGeneration: 1}); }],
  ['Owner generation changed', store => { for (const p of ['user_cafe_memberships/owner-a', 'cafes/a/members/owner-a']) store.put(p, {...store.docs.get(p), membershipGeneration: 1}); }],
  ['role conflict', store => store.put('cafes/a/members/a-staff-0', {...store.docs.get('cafes/a/members/a-staff-0'), role: 'owner'})],
]) test(label + ' invalidates issued ticket and dispatch authority', async () => {
  const f = fixture(); const {ticketId} = await f.issue(); change(f.store);
  await assert.rejects(f.admit(ticketId), AiQuotaError);
  const g = fixture(); const ticket = await g.issue(); const lease = await g.admit(ticket.ticketId); change(g.store);
  await assert.rejects(g.dispatch(lease), AiQuotaError);
});
test('expiry recovers admitted but undispatched work without refund or redispatch', async () => {
  const f = fixture(); const ticket = await f.issue(); const lease = await f.admit(ticket.ticketId);
  await assert.rejects(f.q.recoverExpired(lease), code('failed-precondition'));
  f.advance(120000); assert.equal((await f.q.recoverExpired(lease)).state, 'abandoned');
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').lock, null);
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 1);
  await assert.rejects(f.dispatch(lease), code('failed-precondition'));
  assert.equal((await f.admit(lease.ticketId)).admitted, false);
});
test('expired dispatched request quarantines, never automatically unlocks even after midnight', async () => {
  const f = fixture(); const ticket = await f.issue(); const lease = await f.admit(ticket.ticketId);
  await f.dispatch(lease); f.advance(120000);
  assert.equal((await f.q.recoverExpired(lease)).state, 'quarantined');
  f.advance(86400000); await assert.rejects(f.issue(), code('resource-exhausted'));
  await assert.rejects(f.q.complete({...lease, outcome: 'success'}), code('failed-precondition'));
  assert.ok(f.store.docs.get('ai_usage_workspaces/a').lock);
});
for (const outcome of ['success', 'provider-rejected', 'unknown', 'timeout']) {
  test(outcome + ' consumes quota, uncertainty retains lock', async () => {
    const f = fixture(); const lease = await f.cycle('a-staff-0', outcome);
    assert.equal(f.store.docs.get('ai_usage_users/a-staff-0').admitted, 1);
    const quarantined = ['unknown', 'timeout'].includes(outcome);
    assert.equal(!!f.store.docs.get('ai_usage_workspaces/a').lock, quarantined);
    assert.equal(f.store.docs.get(`ai_generation_requests/${lease.ticketId}`).state, quarantined ? 'quarantined' : 'completed');
  });
}
test('late success is quarantined conservatively', async () => {
  const f = fixture(); const ticket = await f.issue(); const lease = await f.admit(ticket.ticketId);
  await f.dispatch(lease); f.advance(120000);
  assert.equal((await f.q.complete({...lease, outcome: 'success'})).state, 'quarantined');
});
test('stale fence cannot complete or release a successor reservation', async () => {
  const f = fixture(); const first = await f.cycle(); const next = await f.issue(); const lease = await f.admit(next.ticketId);
  await assert.rejects(f.q.complete({...lease, fence: first.fence, outcome: 'success'}), code('failed-precondition'));
  await assert.rejects(f.q.complete({...first, outcome: 'success'}), code('failed-precondition'));
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').lock.fence, lease.fence);
});
test('UTC rollover resets daily counters but cannot replay previous dispatch', async () => {
  const f = fixture(); const first = await f.cycle(); f.advance(86400000);
  const second = await f.cycle(); assert.notEqual(first.ticketId, second.ticketId);
  assert.equal(f.store.docs.get('ai_usage_users/a-staff-0').admitted, 1);
  assert.equal((await f.admit(first.ticketId)).admitted, false);
});
test('membership change in transaction conflict aborts admission without partial charge', async () => {
  const f = fixture(); const {ticketId} = await f.issue();
  f.store.beforeCommit = () => f.store.put('user_cafe_memberships/a-staff-0', {...f.store.docs.get('user_cafe_memberships/a-staff-0'), status: 'inactive'});
  await assert.rejects(f.admit(ticketId), code('permission-denied'));
  assert.ok(f.store.conflicts > 0); assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 0);
  assert.equal(f.store.docs.has(`ai_generation_requests/${ticketId}`), false);
});
test('commit failure leaves ticket and both counters unchanged', async () => {
  const f = fixture(); const {ticketId} = await f.issue(); const before = structuredClone(f.store.docs);
  f.store.failCommit = true; await assert.rejects(f.admit(ticketId)); assert.deepEqual(f.store.docs, before);
});
test('malformed stored counters and locks fail closed', async () => {
  for (const override of [{admitted: -1}, {issued: '0'}, {lock: {}}, {day: Number.MAX_SAFE_INTEGER}]) {
    const f = fixture(); await f.issue();
    f.store.put('ai_usage_workspaces/a', {...f.store.docs.get('ai_usage_workspaces/a'), ...override});
    await assert.rejects(f.issue(), code('failed-precondition'));
  }
});
test('unknown ticket cannot create a receipt, error is fixed and has no payload', async () => {
  const f = fixture(); const before = structuredClone(f.store.docs);
  await assert.rejects(f.admit('a'.repeat(64)), error => error.message === 'AI request cannot proceed.');
  assert.deepEqual(f.store.docs, before);
});
test('unexpected storage exceptions are redacted', async () => {
  const q = createAiQuota({store: {runTransaction() { throw Error('sensitive storage detail'); }}});
  await assert.rejects(q.issue({auth: auth('a-staff-0'), expected}), error =>
    error.code === 'unavailable' && error.message === 'AI request cannot proceed.' &&
    !error.stack.includes('sensitive storage detail'));
});
test('UTC midnight refreshes counters while a still-valid ticket remains usable', async () => {
  const f = fixture(); f.advance(12 * 3600000 - 60000);
  await f.cycle(); const ticket = await f.issue(); f.advance(60000);
  const lease = await f.admit(ticket.ticketId);
  assert.equal(lease.admitted, true);
  assert.equal(f.store.docs.get('ai_usage_users/a-staff-0').admitted, 1);
});
test('dispatch racing expired-reservation recovery cannot authorize a provider call', async () => {
  const f = fixture(); const ticket = await f.issue(); const lease = await f.admit(ticket.ticketId);
  f.advance(120000);
  const results = await Promise.allSettled([f.dispatch(lease), f.q.recoverExpired(lease)]);
  assert.equal(results[0].status, 'rejected');
  assert.equal(results[1].value.state, 'abandoned');
});
test('Admin adapter uses native transactions and never writes outside callback', async () => {
  const ops = []; const adapter = adminQuotaStore({doc: path => path, runTransaction: async fn => fn({
    get: async p => ({exists: true, data: () => ({p})}),
    create: (...args) => ops.push(['create', ...args]), update: (...args) => ops.push(['update', ...args]),
    delete: (...args) => ops.push(['delete', ...args]),
  })});
  await adapter.runTransaction(async tx => { assert.deepEqual(await tx.get('x/y'), {p: 'x/y'}); tx.create('x/z', {n: 1}); tx.update('x/y', {n: 2}); });
  assert.equal(ops.length, 2);
  await adapter.runTransaction(tx => tx.delete('x/z'));
  assert.deepEqual(ops[2], ['delete', 'x/z']);
});
test('cleanup deletes unused tickets only after five-minute lifetime plus seven days', async () => {
  const f = fixture(); const ticket = await f.issue();
  const cleanup = () => f.q.cleanupExpired({ticketIds: [ticket.ticketId]});
  f.advance(7 * 86400000 + 299999);
  assert.equal((await cleanup())[0].state, 'retained');
  f.advance(1); assert.equal((await cleanup())[0].state, 'deleted');
  assert.equal(f.store.docs.has(`ai_generation_tickets/${ticket.ticketId}`), false);
  await assert.rejects(f.admit(ticket.ticketId), code('failed-precondition'));
});
test('cleanup deletes completed pair atomically without changing counters', async () => {
  const f = fixture(); const lease = await f.cycle();
  const user = structuredClone(f.store.docs.get('ai_usage_users/a-staff-0'));
  const workspace = structuredClone(f.store.docs.get('ai_usage_workspaces/a'));
  f.advance(8 * 86400000);
  assert.equal((await f.q.cleanupExpired({ticketIds: [lease.ticketId]}))[0].state, 'deleted');
  assert.equal(f.store.docs.has(`ai_generation_requests/${lease.ticketId}`), false);
  assert.deepEqual(f.store.docs.get('ai_usage_users/a-staff-0'), user);
  assert.deepEqual(f.store.docs.get('ai_usage_workspaces/a'), workspace);
  await assert.rejects(f.admit(lease.ticketId), code('failed-precondition'));
});
test('cleanup of abandoned reservation retains charged quota', async () => {
  const f = fixture(); const ticket = await f.issue(); const lease = await f.admit(ticket.ticketId);
  f.advance(120000); await f.q.recoverExpired(lease); f.advance(8 * 86400000);
  await f.q.cleanupExpired({ticketIds: [lease.ticketId]});
  assert.equal(f.store.docs.get('ai_usage_users/a-staff-0').admitted, 1);
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 1);
});
for (const state of ['admitted', 'dispatched', 'quarantined']) {
  test('cleanup protects ' + state + ' indefinitely', async () => {
    const f = fixture(); const ticket = await f.issue(); const lease = await f.admit(ticket.ticketId);
    if (state !== 'admitted') await f.dispatch(lease);
    if (state === 'quarantined') await f.q.complete({...lease, outcome: 'unknown'});
    f.advance(365 * 86400000); const before = structuredClone(f.store.docs);
    assert.equal((await f.q.cleanupExpired({ticketIds: [lease.ticketId]}))[0].state, 'protected');
    assert.deepEqual(f.store.docs, before);
  });
}
test('cleanup protects a terminal record still referenced by a workspace lock', async () => {
  const f = fixture(); const lease = await f.cycle();
  const receipt = f.store.docs.get(`ai_generation_requests/${lease.ticketId}`);
  f.store.put('ai_usage_workspaces/a', {...f.store.docs.get('ai_usage_workspaces/a'),
    lock: {ticketId: lease.ticketId, fence: receipt.fence, until: receipt.leaseUntil}});
  f.advance(8 * 86400000);
  assert.equal((await f.q.cleanupExpired({ticketIds: [lease.ticketId]}))[0].state, 'protected');
});
test('cleanup retry is idempotent and does not recreate receipts or tickets', async () => {
  const f = fixture(); const lease = await f.cycle(); f.advance(8 * 86400000);
  await f.q.cleanupExpired({ticketIds: [lease.ticketId]}); const before = structuredClone(f.store.docs);
  assert.equal((await f.q.cleanupExpired({ticketIds: [lease.ticketId]}))[0].state, 'missing');
  assert.deepEqual(f.store.docs, before);
});
test('cleanup commit failure cannot delete half a pair', async () => {
  const f = fixture(); const lease = await f.cycle(); f.advance(8 * 86400000);
  const before = structuredClone(f.store.docs); f.store.failCommit = true;
  await assert.rejects(f.q.cleanupExpired({ticketIds: [lease.ticketId]}), code('unavailable'));
  assert.deepEqual(f.store.docs, before);
});
test('cleanup/admission conflict retries against fresh ticket state', async () => {
  const f = fixture(); const ticket = await f.issue(); f.advance(8 * 86400000);
  f.store.beforeCommit = () => {
    // Models an in-flight admission committed after cleanup's stale snapshot.
    // Cleanup must re-read and preserve the now-active record.
    f.store.put(`ai_generation_tickets/${ticket.ticketId}`, {
      ...f.store.docs.get(`ai_generation_tickets/${ticket.ticketId}`), state: 'admitted'});
  };
  assert.equal((await f.q.cleanupExpired({ticketIds: [ticket.ticketId]}))[0].state, 'protected');
  assert.ok(f.store.conflicts > 0);
});
test('real parallel expired-ticket cleanup/admission never admits expired work', async () => {
  const f = fixture(); const ticket = await f.issue(); f.advance(8 * 86400000);
  const results = await Promise.allSettled([
    f.q.cleanupExpired({ticketIds: [ticket.ticketId]}), f.admit(ticket.ticketId),
  ]);
  assert.equal(results[0].value[0].state, 'deleted'); assert.equal(results[1].status, 'rejected');
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 0);
});
test('cleanup ignores caller timestamps and preserves quota at UTC boundary', async () => {
  const f = fixture(); const lease = await f.cycle(); f.advance(12 * 3600000);
  const before = structuredClone(f.store.docs);
  assert.equal((await f.q.cleanupExpired({ticketIds: [lease.ticketId], now: Number.MAX_SAFE_INTEGER}))[0].state, 'retained');
  assert.deepEqual(f.store.docs, before);
});
test('cleanup batch bounded to 10 unique valid IDs before any transaction', async () => {
  const f = fixture();
  for (const ticketIds of [[], Array(11).fill('a'.repeat(64)), ['bad'], ['a'.repeat(64), 'a'.repeat(64)]]) {
    await assert.rejects(f.q.cleanupExpired({ticketIds}), code('invalid-argument'));
  }
});
test('orphan receipt and malformed terminal pair preserved for investigation', async () => {
  const f = fixture(); const lease = await f.cycle(); f.advance(8 * 86400000);
  f.store.remove(`ai_generation_tickets/${lease.ticketId}`);
  assert.equal((await f.q.cleanupExpired({ticketIds: [lease.ticketId]}))[0].state, 'orphan-preserved');
  const g = fixture(); const next = await g.cycle(); g.advance(8 * 86400000);
  g.store.remove(`ai_generation_requests/${next.ticketId}`);
  await assert.rejects(g.q.cleanupExpired({ticketIds: [next.ticketId]}), code('failed-precondition'));
  assert.ok(g.store.docs.has(`ai_generation_tickets/${next.ticketId}`));
});
for (const attempt of ['no evidence', 'untrusted actor', 'stale fence', 'duplicate recovery']) {
  test('no quarantine unlock for ' + attempt, async () => {
    const f = fixture(); const lease = await f.cycle('a-staff-0', 'unknown');
    const before = structuredClone(f.store.docs); f.advance(8 * 86400000);
    // There is no reconciliation/reset API accepting caller/operator claims.
    assert.equal(f.q.reconcileQuarantine, undefined);
    await assert.rejects(f.q.recoverExpired({...lease, auth: auth('outsider'), evidence: attempt}), code('failed-precondition'));
    await assert.rejects(f.q.complete({...lease, outcome: 'success'}), code('failed-precondition'));
    assert.deepEqual(f.store.docs, before);
  });
}
test('new roots are default-denied by static Rules contract; legacy deployment is retired and quota module is network-free', () => {
  const rules = fs.readFileSync(path.join(__dirname, '../../docs/firebase/workspace.firestore.rules'), 'utf8');
  assert.match(rules, /match \/\{document=\*\*\} \{ allow read, write: if false; \}/);
  for (const root of ['ai_usage_users', 'ai_usage_workspaces', 'ai_generation_tickets', 'ai_generation_requests']) {
    assert.equal(rules.includes(`match /${root}/`), false);
  }
  const config = JSON.parse(fs.readFileSync(path.join(__dirname, '../../firebase.json'), 'utf8'));
  assert.equal(Object.hasOwn(config, 'functions'), false);
  const source = fs.readFileSync(path.join(__dirname, '../src/ai-quota.js'), 'utf8');
  assert.doesNotMatch(source, /console\.|fetch\(|GROQ_API_KEY|onCall\(/);
});
test('bound tickets require matching digest transactionally at admission and dispatch', async () => {
  const f = fixture(); const q = createAiQuota({store: f.store, requirePayloadDigest: true});
  const bound = {auth: auth('a-staff-0'), expected, payloadDigest: 'a'.repeat(64)};
  const ticket = await q.issue(bound);
  const mismatch = {...bound, ticketId: ticket.ticketId, payloadDigest: 'b'.repeat(64)};
  await assert.rejects(q.admit(mismatch), code('failed-precondition'));
  const lease = await q.admit({...bound, ticketId: ticket.ticketId});
  await assert.rejects(q.dispatch({...mismatch, ...lease}), code('failed-precondition'));
  await q.dispatch({...bound, ...lease});
  await assert.rejects(q.admit(mismatch), code('failed-precondition'));
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 1);
  assert.equal(f.store.docs.get(`ai_generation_tickets/${ticket.ticketId}`).payloadDigest, bound.payloadDigest);
});
test('binding mode rejects absent/malformed digests and unbound legacy tickets', async () => {
  const f = fixture(); const q = createAiQuota({store: f.store, requirePayloadDigest: true});
  await assert.rejects(q.issue({auth: auth('a-staff-0'), expected}), code('invalid-argument'));
  await assert.rejects(q.issue({auth: auth('a-staff-0'), expected, payloadDigest: 'bad'}), code('invalid-argument'));
  const legacy = await f.issue();
  await assert.rejects(q.admit({auth: auth('a-staff-0'), expected, ticketId: legacy.ticketId,
    payloadDigest: 'a'.repeat(64)}), code('failed-precondition'));
});
test('generic quota instance cannot bypass an existing ticket digest', async () => {
  const f = fixture(); const ticket = await f.q.issue({auth: auth('a-staff-0'), expected, payloadDigest: 'a'.repeat(64)});
  await assert.rejects(f.admit(ticket.ticketId), code('failed-precondition'));
});

for (const outcome of ['timeout', 'unknown', 'unfinished']) {
  test(`REAL issue recovery releases expired ${outcome} lock without replay or refund`, async () => {
    const f = fixture();
    const q = createAiQuota({store: f.store, now: () => Date.UTC(2026, 10, 6, 12) + elapsed, recoverOnIssue: true});
    let elapsed = 0;
    const input = {auth: auth('a-staff-0'), expected};
    const old = await q.issue(input);
    const lease = await q.admit({...input, ticketId: old.ticketId});
    await q.dispatch({...input, ...lease});
    if (outcome !== 'unfinished') await q.complete({...lease, outcome});
    elapsed = 119999;
    await assert.rejects(q.issue(input), code('resource-exhausted'));
    elapsed = 120000;
    const next = await q.issue(input);
    assert.notEqual(next.ticketId, old.ticketId);
    assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 1);
    assert.equal(f.store.docs.get('ai_generation_tickets/' + old.ticketId).state, 'quarantined');
    assert.equal((await q.admit({...input, ticketId: old.ticketId})).admitted, false);
    const successor = await q.admit({...input, ticketId: next.ticketId});
    await assert.rejects(q.complete({...lease, outcome: 'success'}), code('failed-precondition'));
    assert.equal(f.store.docs.get('ai_usage_workspaces/a').lock.fence, successor.fence);
    assert.equal(f.store.docs.get('ai_usage_workspaces/a').admitted, 2);
  });
}


test('VELORA canonical daily quota inspection is read-only', async () => {
  const f = fixture();
  const before = structuredClone(f.store.docs);
  const result = await f.q.inspectDailyQuota({
    auth: auth('a-staff-0'), expected
  });
  assert.equal(result.schemaVersion, 1);
  assert.equal(result.dailyLimit, 20);
  assert.equal(result.remaining, 20);
  assert.equal(result.issuanceAvailable, true);
  assert.deepEqual(f.store.docs, before);
});

test('provider admissions alone do not deduct successful recipe quota', async () => {
  const f = fixture();
  await f.cycle();
  await f.cycle();
  const before = structuredClone(f.store.docs);
  const result = await f.q.inspectDailyQuota({
    auth: auth('a-staff-0'), expected
  });
  assert.equal(result.remaining, 20);
  assert.deepEqual(f.store.docs, before);
});

test('daily quota resets on the next UTC day', async () => {
  const f = fixture();
  await f.cycle();
  const first = await f.q.inspectDailyQuota({
    auth: auth('a-staff-0'), expected
  });
  f.advance(86400000);
  const before = structuredClone(f.store.docs);
  const next = await f.q.inspectDailyQuota({
    auth: auth('a-staff-0'), expected
  });
  assert.equal(first.remaining, 20);
  assert.equal(next.remaining, 20);
  assert.equal(next.resetAt - first.resetAt, 86400000);
  assert.deepEqual(f.store.docs, before);
});

test('workspace admission exhaustion blocks issuance without deducting successful quota', async () => {
  const f = fixture();
  for (let i = 0; i < 30; i++) {
    await f.cycle(`a-staff-${i % 5}`);
  }
  const before = structuredClone(f.store.docs);
  const result = await f.q.inspectDailyQuota({
    auth: auth('owner-a'), expected
  });
  assert.equal(result.remaining, 20);
  assert.equal(result.issuanceAvailable, false);
  assert.deepEqual(f.store.docs, before);
});

test('daily quota separates issuance from admitted usage', async () => {
  const f = fixture();
  for (let i = 0; i < 40; i++) await f.issue();
  const before = structuredClone(f.store.docs);
  const result = await f.q.inspectDailyQuota({
    auth: auth('a-staff-0'), expected
  });
  assert.equal(result.remaining, 20);
  assert.equal(result.issuanceAvailable, false);
  assert.deepEqual(f.store.docs, before);
});

test('daily quota rejects a different workspace', async () => {
  const f = fixture();
  const before = structuredClone(f.store.docs);
  await assert.rejects(f.q.inspectDailyQuota({
    auth: auth('b-staff-0'), expected
  }));
  assert.deepEqual(f.store.docs, before);
});

test('daily quota rejects removed membership', async () => {
  const f = fixture();
  f.store.remove('cafes/a/members/a-staff-0');
  const before = structuredClone(f.store.docs);
  await assert.rejects(f.q.inspectDailyQuota({
    auth: auth('a-staff-0'), expected
  }));
  assert.deepEqual(f.store.docs, before);
});

test('Malaysia quota bounds provider attempts across roles without charging failed results', async () => {
  const f = fixture({workspaceAttemptQuota: true});
  const quota = (uid = 'owner-a', exp = expected) =>
    f.q.inspectDailyQuota({auth: auth(uid), expected: exp});
  f.advance(4 * 60 * 60 * 1000 - 1000);
  for (let index = 0; index < 19; index++) {
    await f.cycle(index % 2 ? 'owner-a' : 'a-staff-0', 'provider-rejected');
  }
  assert.equal((await quota('a-staff-0')).remaining, 20);
  const {ticketId} = await f.issue('owner-a');
  const extra = await f.issue('a-staff-0');
  const lease = await f.admit(ticketId, 'owner-a');
  await f.dispatch(lease, 'owner-a');
  assert.equal((await f.admit(ticketId, 'owner-a')).admitted, false);
  assert.equal((await quota()).remaining, 20);
  assert.equal((await quota()).issuanceAvailable, false);
  assert.equal((await quota()).resetAt, null);
  assert.equal((await quota('owner-b', {expectedCafeId: 'b', expectedMembershipGeneration: 0})).remaining, 20);
  await f.q.complete({...lease, outcome: 'success'});
  await assert.rejects(f.admit(extra.ticketId), code('resource-exhausted'));
  f.advance(1000);
  assert.equal((await quota()).remaining, 20);
  f.advance(24 * 60 * 60 * 1000 - 1000);
  const last = await f.issue();
  const previousDay = await f.admit(last.ticketId);
  await f.dispatch(previousDay);
  f.advance(1000);
  await f.q.complete({...previousDay, outcome: 'success'});
  assert.equal((await quota()).remaining, 20);
});

test('Legacy quota transition holds old spend without starting a successful window', async () => {
  const f = fixture({workspaceAttemptQuota: true});
  f.advance(-5 * 60 * 60 * 1000);
  f.store.put('ai_usage_workspaces/a', {schemaVersion: 1, subject: 'a',
    day: Math.floor(Date.UTC(2026, 10, 6, 7) / 86400000), admitted: 17,
    issued: 18, successful: 19, lock: null});
  const quota = () => f.q.inspectDailyQuota({auth: auth('owner-a'), expected});
  assert.equal((await quota()).remaining, 20);
  assert.equal((await quota()).issuanceAvailable, false);
  await assert.rejects(f.issue(), {reason: 'quota-transition'});
  const previousUtcDay = Math.floor(Date.UTC(2026, 10, 5, 23) / 86400000);
  f.store.put('ai_usage_workspaces/a', {...f.store.docs.get('ai_usage_workspaces/a'), day: previousUtcDay});
  assert.equal((await quota()).remaining, 20);
  assert.equal((await quota()).resetAt, Date.UTC(2026, 10, 6, 16));
  await assert.rejects(f.issue(), {reason: 'quota-transition'});
  f.advance(9 * 60 * 60 * 1000);
  assert.equal((await quota()).issuanceAvailable, true);
  assert.equal((await quota()).resetAt, null);
});

test('mirroring V23 spend into the legacy UTC bucket cannot make rollback safe', async () => {
  const f = fixture({workspaceAttemptQuota: true});
  f.advance(12 * 60 * 60 * 1000 - 1000);
  for (let attempt = 0; attempt < 20; attempt++) {
    await f.cycle(attempt % 2 ? 'owner-a' : 'a-staff-0', 'provider-rejected');
  }
  await assert.rejects(f.issue(), code('resource-exhausted'));

  const workspacePath = 'ai_usage_workspaces/a';
  const workspace = f.store.docs.get(workspacePath);
  f.store.put(workspacePath, {...workspace, admitted: workspace.malaysiaAttempts});

  const legacy = f.service({workspaceAttemptQuota: false});
  const actor = {auth: auth('owner-a'), expected};
  const ticket = await legacy.issue(actor);
  const lease = await legacy.admit({...actor, ticketId: ticket.ticketId});
  assert.equal(lease.admitted, true);
  assert.equal(f.store.docs.get(workspacePath).admitted, 21);
  await legacy.dispatch({...actor, ...lease});
  await legacy.complete({...lease, outcome: 'provider-rejected'});

  f.advance(1000);
  assert.equal((await f.q.inspectDailyQuota(actor)).issuanceAvailable, false);
  const nextTicket = await legacy.issue(actor);
  const nextLease = await legacy.admit({...actor, ticketId: nextTicket.ticketId});
  assert.equal(nextLease.admitted, true);
  await legacy.dispatch({...actor, ...nextLease});
  await legacy.complete({...nextLease, outcome: 'provider-rejected'});
  assert.equal(f.store.docs.get(workspacePath).admitted, 1);
  await assert.rejects(f.issue(), code('resource-exhausted'));
});

test('shared quota admits without a control document and fences concurrent admissions and replay', async () => {
  const f = fixture({workspaceAttemptQuota: true});
  const ownerTicket = await f.issue('owner-a');
  const staffTicket = await f.issue();
  assert.equal(f.store.docs.has('ai_admission_control/current'), false);

  const requests = [
    {ticket: ownerTicket, uid: 'owner-a'},
    {ticket: staffTicket, uid: 'a-staff-0'},
  ];
  const results = await Promise.allSettled(requests.map(({ticket, uid}) =>
    f.admit(ticket.ticketId, uid)));
  const winner = results.findIndex(result => result.status === 'fulfilled');
  assert.notEqual(winner, -1);
  const lease = results[winner].value;
  assert.equal(lease.admitted, true);
  const rejected = results[1 - winner];
  assert.equal(rejected.status, 'rejected');
  assert.equal(rejected.reason.reason, 'workspace-busy');
  assert.equal(f.store.docs.get('ai_usage_workspaces/a').malaysiaAttempts, 1);

  await f.dispatch(lease, requests[winner].uid);
  await f.q.complete({...lease, outcome: 'provider-rejected'});
  const beforeReplay = structuredClone(f.store.docs);
  assert.deepEqual(await f.admit(lease.ticketId, requests[winner].uid),
    {ticketId: lease.ticketId, admitted: false, state: 'completed'});
  assert.deepEqual(f.store.docs, beforeReplay);
});


/* VELORA promotion quota foundation qualification */
{
  const promotionTest = require('node:test');
  const promotionAssert = require('node:assert/strict');
  const {createAiQuota: promotionQuota} = require('../src/ai-quota');

  promotionTest('promotion purpose requires REAL quota mode', async () => {
    const quota = promotionQuota({
      store: {
        runTransaction: async () => {
          throw Error('Unexpected transaction');
        },
      },
    });

    await promotionAssert.rejects(
      quota.issue({
        purpose: 'promotion',
        payloadDigest: 'a'.repeat(64),
      }),
      error => error.code === 'failed-precondition'
    );
  });

  promotionTest('unknown AI ticket purpose is rejected before storage', async () => {
    const quota = promotionQuota({
      store: {
        runTransaction: async () => {
          throw Error('Unexpected transaction');
        },
      },
      workspaceAttemptQuota: true,
    });

    await promotionAssert.rejects(
      quota.issue({
        purpose: 'unknown',
        payloadDigest: 'a'.repeat(64),
      }),
      error => error.code === 'invalid-argument'
    );
  });

  promotionTest('promotion settlement rejects malformed results before storage', async () => {
    const quota = promotionQuota({
      store: {
        runTransaction: async () => {
          throw Error('Unexpected transaction');
        },
      },
      workspaceAttemptQuota: true,
    });

    for (const result of [
      null,
      {},
      {schemaVersion: 1, provider: 'other', recommendations: [{}]},
      {schemaVersion: 1, provider: 'groq', recommendations: []},
      {schemaVersion: 1, provider: 'groq', recommendations: [{},{},{},{}]},
      {schemaVersion: 1, provider: 'groq', recommendations: [{text: 'x'.repeat(9000)}]},
    ]) {
      await promotionAssert.rejects(
        quota.completePromotion({
          ticketId: 'a'.repeat(64),
          payloadDigest: 'b'.repeat(64),
          fence: 'c'.repeat(64),
          result,
        }),
        error => error.code === 'invalid-argument'
      );
    }
  });
}


/* VELORA promotion transactional qualification */
{
  const digest = 'a'.repeat(64);
  const workspacePath = 'ai_usage_workspaces/a';

  function promotionFixture() {
    return fixture({
      workspaceAttemptQuota: true,
      requirePayloadDigest: true,
      recoverOnIssue: true,
    });
  }

  function request(uid = 'owner-a') {
    return {
      auth: auth(uid),
      expected,
      payloadDigest: digest,
      purpose: 'promotion',
    };
  }

  function result() {
    return {
      schemaVersion: 1,
      cafeId: 'a',
      provider: 'groq',
      recommendations: [{
        menuId: 'synthetic-menu',
        title: 'Synthetic recommendation',
      }],
    };
  }

  async function start(f, uid = 'owner-a') {
    const input = request(uid);
    const ticket = await f.q.issue(input);
    const lease = await f.q.admit({
      ...input,
      ticketId: ticket.ticketId,
    });
    assert.equal(lease.admitted, true);

    await f.q.dispatch({...input, ...lease});

    return {...input, ...lease};
  }

  async function remaining(f, uid = 'owner-a') {
    return (await f.q.inspectDailyQuota({
      auth: auth(uid), expected,
    })).remaining;
  }

  test('promotion transaction: Staff owns a separate ticket and cannot inspect or admit an Owner ticket', async () => {
    const f = promotionFixture();
    const owner = request();
    const ownerTicket = await f.q.issue(owner);
    const staff = request('a-staff-0');
    const staffTicket = await f.q.issue(staff);

    assert.notEqual(staffTicket.ticketId, ownerTicket.ticketId);

    const before = structuredClone(f.store.docs);

    await assert.rejects(
      f.q.admit({...staff, ticketId: ownerTicket.ticketId}),
      code('permission-denied')
    );

    await assert.rejects(
      f.q.inspectPromotion({...staff, ticketId: ownerTicket.ticketId}),
      code('permission-denied')
    );

    await assert.rejects(
      f.q.inspectPromotion({...owner, ticketId: staffTicket.ticketId}),
      code('permission-denied')
    );

    assert.deepEqual(f.store.docs, before);
    assert.equal(await remaining(f), await remaining(f, 'a-staff-0'));
  });

  test('promotion transaction: former Owner cannot settle or recover after canonical role change', async () => {
    const f = promotionFixture();
    const input = await start(f);
    const cafe = 'cafes/a';
    const original = cafe + '/members/owner-a';
    const replacement = cafe + '/members/a-staff-0';
    f.store.put(cafe, {...f.store.docs.get(cafe), ownerUid: 'a-staff-0'});
    f.store.put(original, {...f.store.docs.get(original), role: 'staff'});
    f.store.put(replacement, {...f.store.docs.get(replacement), role: 'owner'});
    const before = structuredClone(f.store.docs);
    await assert.rejects(f.q.completePromotion({...input, result: result()}), code('permission-denied'));
    await assert.rejects(f.q.inspectPromotion(input), code('permission-denied'));
    assert.deepEqual(f.store.docs, before);
  });

  test('promotion transaction: successful atomic settlement', async () => {
    const f = promotionFixture();
    const input = await start(f);

    assert.equal(await remaining(f), 20);

    assert.deepEqual(
      await f.q.completePromotion({...input, result: result()}),
      result()
    );

    assert.equal(await remaining(f), 19);

    const usage = f.store.docs.get(workspacePath);
    assert.equal(usage.successWindowCount, 1);
    assert.equal(usage.malaysiaAttempts, 1);
    assert.equal(usage.lock, null);

    const receipt = f.store.docs.get(
      `ai_generation_requests/${input.ticketId}`
    );

    assert.equal(receipt.state, 'completed');
    assert.equal(receipt.outcome, 'success');
    assert.deepEqual(receipt.promotionResult, result());

    assert.equal(
      f.store.docs.has('cafes/a/recipe_history/current'),
      false
    );
  });

  test('promotion transaction: concurrent settlement charges once', async () => {
    const f = promotionFixture();
    const input = await start(f);

    const outcomes = await Promise.all([
      f.q.completePromotion({...input, result: result()}),
      f.service().completePromotion({...input, result: result()}),
    ]);

    assert.deepEqual(outcomes, [result(), result()]);
    assert.equal(await remaining(f), 19);
    assert.equal(
      f.store.docs.get(workspacePath).successWindowCount,
      1
    );
  });

  test('promotion transaction: receipt recovery is read-only', async () => {
    const f = promotionFixture();
    const input = await start(f);

    await f.q.completePromotion({...input, result: result()});

    const before = structuredClone(f.store.docs);

    assert.deepEqual(
      await f.q.inspectPromotion(input),
      {status: 'completed', result: result()}
    );

    assert.deepEqual(f.store.docs, before);
  });

  test('promotion transaction: replay cannot dispatch twice', async () => {
    const f = promotionFixture();
    const input = await start(f);

    await assert.rejects(
      f.q.dispatch(input),
      code('failed-precondition')
    );

    const replay = await f.q.admit(input);
    assert.equal(replay.admitted, false);
    assert.equal(replay.fence, undefined);
    assert.equal(
      f.store.docs.get(workspacePath).malaysiaAttempts,
      1
    );
  });

  test('promotion transaction: recipe cannot admit promotion ticket', async () => {
    const f = promotionFixture();
    const input = request();
    const ticket = await f.q.issue(input);
    const before = structuredClone(f.store.docs);

    await assert.rejects(
      f.q.admit({
        ...input,
        ...ticket,
        purpose: undefined,
      }),
      code('failed-precondition')
    );

    assert.deepEqual(f.store.docs, before);
  });

  test('promotion transaction: promotion cannot admit recipe ticket', async () => {
    const f = promotionFixture();
    const input = request();

    const ticket = await f.q.issue({
      ...input,
      purpose: undefined,
    });

    const before = structuredClone(f.store.docs);

    await assert.rejects(
      f.q.admit({...input, ...ticket}),
      code('failed-precondition')
    );

    assert.deepEqual(f.store.docs, before);
  });

  test('promotion transaction: recipe inspection cannot access promotion', async () => {
    const f = promotionFixture();
    const input = await start(f);

    await assert.rejects(
      f.q.inspectDispatched({
        ...input,
        read: () => {
          throw Error('Unexpected recipe inspection');
        },
      }),
      code('failed-precondition')
    );

    await assert.rejects(
      f.q.inspectTicket({
        ...input,
        read: () => {
          throw Error('Unexpected recipe ticket inspection');
        },
      }),
      code('failed-precondition')
    );
  });

  test('promotion transaction: recipe success path cannot settle promotion', async () => {
    const f = promotionFixture();
    const input = await start(f);
    const before = structuredClone(f.store.docs);

    await assert.rejects(
      f.q.complete({...input, outcome: 'success'}),
      code('failed-precondition')
    );

    assert.deepEqual(f.store.docs, before);
    assert.equal(await remaining(f), 20);
  });

  test('promotion transaction: invalid output preserves success quota', async () => {
    const f = promotionFixture();
    const input = await start(f);

    await f.q.complete({
      ...input,
      outcome: 'invalid-output',
    });

    assert.equal(await remaining(f), 20);
    assert.equal(
      f.store.docs.get(workspacePath).malaysiaAttempts,
      1
    );

    assert.deepEqual(
      await f.q.inspectPromotion(input),
      {status: 'unavailable'}
    );
  });

  test('promotion transaction: cross-user recovery denied', async () => {
    const f = promotionFixture();
    const input = await start(f);

    await f.q.completePromotion({...input, result: result()});

    await assert.rejects(
      f.q.inspectPromotion({
        ...input,
        auth: auth('a-staff-1'),
      }),
      code('permission-denied')
    );
  });

  test('promotion transaction: cross-workspace recovery denied', async () => {
    const f = promotionFixture();
    const input = await start(f);

    await f.q.completePromotion({...input, result: result()});

    await assert.rejects(
      f.q.inspectPromotion({
        ...input,
        auth: auth('owner-b'),
        expected: {
          expectedCafeId: 'b',
          expectedMembershipGeneration: 0,
        },
      }),
      code('permission-denied')
    );
  });

  test('promotion transaction: revoked membership cannot settle', async () => {
    const f = promotionFixture();
    const input = await start(f);

    const memberPath = 'user_cafe_memberships/owner-a';

    f.store.put(memberPath, {
      ...f.store.docs.get(memberPath),
      status: 'inactive',
    });

    const before = structuredClone(f.store.docs);

    await assert.rejects(
      f.q.completePromotion({...input, result: result()}),
      code('permission-denied')
    );

    assert.deepEqual(f.store.docs, before);
    assert.equal(f.store.docs.get(workspacePath).successWindowCount, 0);
  });

  test('promotion transaction: commit failure is atomic', async () => {
    const f = promotionFixture();
    const input = await start(f);
    const before = structuredClone(f.store.docs);

    f.store.failCommit = true;

    await assert.rejects(
      f.q.completePromotion({...input, result: result()}),
      code('unavailable')
    );

    assert.deepEqual(f.store.docs, before);

    f.store.failCommit = false;

    await f.q.completePromotion({...input, result: result()});
    assert.equal(await remaining(f), 19);
  });

  test('promotion transaction: expired lease cannot publish success', async () => {
    const f = promotionFixture();
    const input = await start(f);

    f.advance(120000);

    const before = structuredClone(f.store.docs);

    await assert.rejects(
      f.q.completePromotion({...input, result: result()}),
      code('failed-precondition')
    );

    assert.deepEqual(f.store.docs, before);
    assert.equal(await remaining(f), 20);
  });

  test('promotion transaction: shared recipe and promotion quota', async () => {
    const f = promotionFixture();

    const recipe = {
      ...request('owner-a'),
      purpose: undefined,
    };

    const recipeTicket = await f.q.issue(recipe);
    const promotionTicket = await f.q.issue(request());

    const recipeLease = await f.q.admit({
      ...recipe,
      ...recipeTicket,
    });

    await assert.rejects(
      f.q.admit({
        ...request(),
        ...promotionTicket,
      }),
      code('resource-exhausted')
    );

    await f.q.dispatch({...recipe, ...recipeLease});

    await f.q.complete({
      ...recipeLease,
      outcome: 'success',
    });

    await f.q.inspectTicket({
      ...recipe,
      ...recipeLease,
      resultFence: recipeLease.fence,
      read: async (tx, current, cafe, history, settle) => {
        settle(1);
        tx.update(
          `ai_generation_requests/${recipeLease.ticketId}`,
          {resultSummary: {synthetic: true}}
        );
      },
    });

    assert.equal(await remaining(f), 19);

    const promotionLease = await f.q.admit({
      ...request(),
      ...promotionTicket,
    });

    const promotionInput = {
      ...request(),
      ...promotionLease,
    };

    await f.q.dispatch(promotionInput);

    await f.q.completePromotion({
      ...promotionInput,
      result: result(),
    });

    assert.equal(await remaining(f), 18);
    assert.equal(
      f.store.docs.get(workspacePath).malaysiaAttempts,
      2
    );
    assert.equal(
      f.store.docs.get(workspacePath).successWindowCount,
      2
    );
  });
}

/* V39 Smart Menu shared quota qualification */
{
  const smartDigest = 'a'.repeat(64);

  test('Smart Menu quota allows Staff own ticket but denies cross-user access', async () => {
    const f = fixture({workspaceAttemptQuota: true});

    const staff = {
      auth: auth('a-staff-0'),
      expected,
      purpose: 'smart-menu',
      payloadDigest: smartDigest,
    };

    const ticket = await f.q.issue(staff);

    assert.match(ticket.ticketId, /^[a-f0-9]{64}$/);

    const before = structuredClone(f.store.docs);

    await assert.rejects(
      f.q.admit({
        ...staff,
        auth: auth('owner-a'),
        ticketId: ticket.ticketId,
      }),
      code('permission-denied')
    );

    assert.deepEqual(f.store.docs, before);

    const lease = await f.q.admit({
      ...staff,
      ticketId: ticket.ticketId,
    });

    assert.equal(lease.admitted, true);
  });

  test('Smart Menu all-missing receipt settles and recovers exactly once', async () => {
    const f = fixture({workspaceAttemptQuota: true});
    const bound = {
      auth: auth('owner-a'),
      expected,
      purpose: 'smart-menu',
      payloadDigest: smartDigest,
    };

    const before = await f.q.inspectDailyQuota(bound);
    const ticket = await f.q.issue(bound);
    const request = {...bound, ticketId: ticket.ticketId};
    const lease = await f.q.admit(request);
    const claimed = {...request, ...lease};

    await f.q.dispatch(claimed);

    const result = {
      schemaVersion: 1,
      provider: 'groq',
      cafeId: 'a',
      menuName: 'Croissant',
      ingredients: [],
      missingIngredients: [
        {name: 'Flour', quantity: 60, unit: 'g'},
        {name: 'Butter', quantity: 30, unit: 'g'},
      ],
    };

    assert.deepEqual(
      await f.q.completeSmartMenu({...claimed, result}),
      result
    );

    const after = await f.q.inspectDailyQuota(bound);
    assert.equal(after.remaining, before.remaining - 1);

    assert.deepEqual(
      await f.q.completeSmartMenu({...claimed, result}),
      result
    );

    assert.deepEqual(
      await f.q.inspectSmartMenu(request),
      {status: 'completed', result}
    );

    assert.deepEqual(
      await f.q.inspectSmartMenu(request),
      {status: 'completed', result}
    );

    assert.equal(
      (await f.q.inspectDailyQuota(bound)).remaining,
      after.remaining
    );
  });

  test('Smart Menu shares quota and recovers exactly once', async () => {
    const f = fixture({workspaceAttemptQuota: true});
    const bound = {
      auth: auth('owner-a'),
      expected,
      purpose: 'smart-menu',
      payloadDigest: smartDigest,
    };

    const before = await f.q.inspectDailyQuota(bound);
    const ticket = await f.q.issue(bound);
    const request = {...bound, ticketId: ticket.ticketId};

    await assert.rejects(
      f.q.admit({...request, purpose: 'promotion'}),
      code('failed-precondition')
    );

    const lease = await f.q.admit(request);
    const claimed = {...request, ...lease};

    await f.q.dispatch(claimed);

    await assert.rejects(
      f.q.complete({...claimed, outcome: 'success'}),
      code('failed-precondition')
    );

    const result = {
      schemaVersion: 1,
      provider: 'groq',
      cafeId: 'a',
      menuName: 'Latte',
      ingredients: [
        {itemId: 'milk', quantity: 150, unit: 'ml'},
      ],
      missingIngredients: [],
    };

    await assert.rejects(
      f.q.completeSmartMenu({
        ...claimed,
        result: {...result, ingredients: []},
      }),
      code('invalid-argument')
    );

    assert.equal(
      (await f.q.inspectDailyQuota(bound)).remaining,
      before.remaining
    );

    assert.deepEqual(
      await f.q.completeSmartMenu({...claimed, result}),
      result
    );

    assert.deepEqual(
      await f.q.completeSmartMenu({...claimed, result}),
      result
    );

    assert.deepEqual(
      await f.q.inspectSmartMenu(request),
      {status: 'completed', result}
    );

    assert.equal(
      (await f.q.inspectDailyQuota(bound)).remaining,
      before.remaining - 1
    );

    await assert.rejects(
      f.q.inspectPromotion(request),
      code('failed-precondition')
    );
  });

  test('Smart Menu invalid output does not consume success quota', async () => {
    const f = fixture({workspaceAttemptQuota: true});
    const bound = {
      auth: auth('owner-a'),
      expected,
      purpose: 'smart-menu',
      payloadDigest: smartDigest,
    };

    const before = await f.q.inspectDailyQuota(bound);
    const ticket = await f.q.issue(bound);
    const request = {...bound, ticketId: ticket.ticketId};
    const lease = await f.q.admit(request);
    const claimed = {...request, ...lease};

    await f.q.dispatch(claimed);

    await f.q.complete({
      ...claimed,
      outcome: 'invalid-output',
    });

    assert.equal(
      (await f.q.inspectDailyQuota(bound)).remaining,
      before.remaining
    );

    assert.deepEqual(
      await f.q.inspectSmartMenu(request),
      {status: 'unavailable'}
    );
  });
}
