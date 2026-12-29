'use strict';

const {randomBytes} = require('node:crypto');
const {activeMembershipGeneration} = require('./membership-generation');
const {mutationEpisode, assertMutationEpisode} = require('./mutation-episode');
const DAY = 86400000;
const MALAYSIA_OFFSET = 8 * 60 * 60 * 1000;
const WORKSPACE_ATTEMPT_LIMIT = 20;
const WORKSPACE_SUCCESS_LIMIT = 20;
const TICKET_MS = 300000;
const LEASE_MS = 120000;
const RETAIN_MS = 7 * DAY;
const id = value => typeof value === 'string' && value.length > 0 && value.length <= 128 &&
  !/[\\/\p{Cc}]/u.test(value) && value.trim() === value && !['.', '..'].includes(value);
const nonce = value => typeof value === 'string' && /^[a-f0-9]{64}$/.test(value);
const integer = value => Number.isSafeInteger(value) && value >= 0;
class AiQuotaError extends Error {
  constructor(code, reason) { super('AI request cannot proceed.'); this.code = code; this.reason = reason; }
}
const fail = (code, reason) => { throw new AiQuotaError(code, reason); };
const active = (doc, uid, cafeId) => doc && doc.uid === uid && doc.cafeId === cafeId &&
  doc.status === 'active' && doc.schemaVersion === 1;
const userPath = uid => `ai_usage_users/${uid}`;
const workspacePath = cafeId => `ai_usage_workspaces/${cafeId}`;
const ticketPath = key => `ai_generation_tickets/${key}`;
const receiptPath = key => `ai_generation_requests/${key}`;

async function documents(tx, paths) {
  if (!paths.length) return [];
  if (tx.getMany) return tx.getMany(paths);
  const result = [];
  for (const path of paths) result.push(await tx.get(path));
  return result;
}

async function authority(tx, auth, expected, extraPaths = () => []) {
  if (!id(auth?.uid)) fail('unauthenticated');
  if ((auth.token?.email_verified !== true)) fail('failed-precondition');
  const {episode, payload} = mutationEpisode(expected, AiQuotaError);
  if (Object.keys(payload).length) fail('invalid-argument');
  const uid = auth.uid;
  const mapping = await tx.get(`user_cafe_memberships/${uid}`);
  const cafeId = mapping?.cafeId;
  if (!id(cafeId) || !active(mapping, uid, cafeId)) fail('permission-denied');
  const [cafe, member] = await documents(tx, [`cafes/${cafeId}`, `cafes/${cafeId}/members/${uid}`]);
  const ownerUid = cafe?.ownerUid;
  if (!id(ownerUid) || cafe.status !== 'active' || cafe.schemaVersion !== 1) fail('permission-denied');
  const extra = extraPaths(uid, cafeId);
  const values = await documents(tx, ownerUid === uid ? extra : [
    `user_cafe_memberships/${ownerUid}`, `cafes/${cafeId}/members/${ownerUid}`, ...extra]);
  const [ownerMap, ownerMember] = ownerUid === uid ? [mapping, member] : values;
  const generation = activeMembershipGeneration(mapping, member, uid, cafeId, ownerUid);
  const ownerGeneration = activeMembershipGeneration(ownerMap, ownerMember, ownerUid, cafeId, ownerUid);
  if (generation === null || ownerGeneration === null) fail('permission-denied');
  assertMutationEpisode(episode, cafeId, generation, AiQuotaError);
  return {cafe, current: {uid, cafeId, generation, ownerUid, ownerGeneration},
    records: ownerUid === uid ? values : values.slice(2)};
}

function usage(doc, day, subject) {
  if (!doc) return {schemaVersion: 1, subject, day, admitted: 0, successful: 0, issued: 0, lock: null};
  if (doc.schemaVersion !== 1 || doc.subject !== subject || !integer(doc.day) ||
      !integer(doc.admitted) || !integer(doc.issued) || !Object.hasOwn(doc, 'lock')) fail('failed-precondition');
  if (doc.day > day) fail('failed-precondition');
  if (Object.hasOwn(doc, 'successful') &&
      (!integer(doc.successful) || doc.successful < 0 ||
       doc.successful > 30)) fail('failed-precondition');
  if (doc.lock !== null && (!nonce(doc.lock?.ticketId) || !nonce(doc.lock?.fence) ||
      !integer(doc.lock?.until))) fail('failed-precondition');
  return {...doc, day, admitted: doc.day === day ? doc.admitted : 0,
    successful: doc.day === day ? (doc.successful ?? doc.admitted) : 0,
    issued: doc.day === day ? doc.issued : 0};
}
function workspaceAttempts(doc, time) {
  const day = Math.floor((time + MALAYSIA_OFFSET) / DAY);
  if (doc?.malaysiaDay !== undefined || doc?.malaysiaAttempts !== undefined) {
    if (!integer(doc.malaysiaDay) || doc.malaysiaDay > day ||
        !integer(doc.malaysiaAttempts) || doc.malaysiaAttempts > 60) fail('failed-precondition');
    return {malaysiaDay: day, malaysiaAttempts: doc.malaysiaDay === day ? doc.malaysiaAttempts : 0};
  }
  // Preserve conservative provider accounting for old UTC records.
  return {malaysiaDay: day, malaysiaAttempts: doc?.day === day ? WORKSPACE_ATTEMPT_LIMIT :
    doc?.day === day - 1 ? doc.admitted : 0};
}

function workspaceSuccessWindow(doc, time, attempts) {
  const startedAt = doc?.successWindowStartedAt;
  const count = doc?.successWindowCount;
  if (startedAt === undefined && count === undefined) {
    // The previous writer counted attempts. Preserve its current budget
    // without presenting uncertain historical attempts as successes.
    const transitionUntil = attempts.malaysiaAttempts > 0
      ? (attempts.malaysiaDay + 1) * DAY - MALAYSIA_OFFSET : null;
    return {startedAt: null, count: 0, resetAt: transitionUntil, transitionUntil};
  }
  if (!integer(count) || count > WORKSPACE_SUCCESS_LIMIT ||
      (startedAt === null ? count !== 0 : !integer(startedAt) || startedAt > time ||
        startedAt > Number.MAX_SAFE_INTEGER - DAY || count === 0)) fail('failed-precondition');
  const resetAt = startedAt === null ? null : startedAt + DAY;
  if (resetAt === null || time >= resetAt) {
    return {startedAt: null, count: 0, resetAt: null, transitionUntil: null};
  }
  return {startedAt, count, resetAt, transitionUntil: null};
}

function assertWorkspaceCapacity(window, attempts) {
  if (window.transitionUntil !== null) fail('resource-exhausted', 'quota-transition');
  if (window.count >= WORKSPACE_SUCCESS_LIMIT) fail('resource-exhausted', 'quota-exhausted');
  if (attempts.malaysiaAttempts >= WORKSPACE_ATTEMPT_LIMIT) {
    fail('resource-exhausted', 'provider-attempts-exhausted');
  }
}

function validTicket(ticket, key) {
  if (!ticket || ticket.schemaVersion !== 1 || ticket.ticketId !== key ||
      !id(ticket.uid) || !id(ticket.cafeId) || !id(ticket.ownerUid) ||
      !integer(ticket.generation) || !integer(ticket.ownerGeneration) ||
      !integer(ticket.issuedAt) || (Object.hasOwn(ticket, 'payloadDigest') && !nonce(ticket.payloadDigest)) ||
      ticket.expiresAt !== ticket.issuedAt + TICKET_MS ||
      ticket.retainUntil !== ticket.expiresAt + RETAIN_MS ||
      !['issued', 'admitted', 'dispatched', 'quarantined', 'completed', 'abandoned'].includes(ticket.state)) {
    fail('failed-precondition');
  }
}
function sameAuthority(ticket, current) {
  if (['uid', 'cafeId', 'generation', 'ownerUid', 'ownerGeneration'].some(k => ticket[k] !== current[k])) {
    fail('permission-denied');
  }
}
function validReceipt(receipt, ticket, key) {
  if (!receipt || receipt.schemaVersion !== 1 || receipt.ticketId !== key ||
      receipt.uid !== ticket.uid || receipt.cafeId !== ticket.cafeId ||
      !nonce(receipt.fence) || !integer(receipt.admittedAt) ||
      receipt.leaseUntil !== receipt.admittedAt + LEASE_MS ||
      receipt.retainUntil !== receipt.admittedAt + RETAIN_MS || receipt.state !== ticket.state) {
    fail('failed-precondition');
  }
}

/** Adapter for an already-created Admin Firestore instance. No initialization or I/O on import. */
function adminQuotaStore(db) {
  return {runTransaction: operation => db.runTransaction(native => operation({
    get: async path => { const snap = await native.get(db.doc(path)); return snap.exists ? snap.data() : null; },
    create: (path, data) => native.create(db.doc(path), data),
    update: (path, data) => native.update(db.doc(path), data),
    delete: path => native.delete(db.doc(path)),
    inventory: async (cafeId, limit) => {
      const snapshot = await native.get(db.collection(`cafes/${cafeId}/inventory`).limit(limit));
      return snapshot.docs.map(doc => ({id: doc.id, data: doc.data()}));
    },
  }))};
}

// Trusted backend library only. No provider, callable, credentials, timers or network access.
function createAiQuota({store, now = Date.now, random = () => randomBytes(32).toString('hex'),
  requirePayloadDigest = false, recoverOnIssue = false, workspaceAttemptQuota = false}) {
  const transaction = async operation => {
    try { return await store.runTransaction(operation); }
    catch (error) {
      if (error instanceof AiQuotaError) throw error;
      // Storage/SDK errors may contain document data; never expose their text.
      fail('unavailable');
    }
  };

  const clock = () => {
    const time = now();
    if (!integer(time) || time > Number.MAX_SAFE_INTEGER - RETAIN_MS - TICKET_MS) fail('failed-precondition');
    return time;
  };
  const fresh = () => { const value = random(); if (!nonce(value)) fail('failed-precondition'); return value; };
  const writeUsage = (tx, path, previous, next) => previous ? tx.update(path, next) : tx.create(path, next);
  const checkDigest = (ticket, digest, purpose) => {
    if (ticket.purpose !== purpose) fail('failed-precondition');
    if (['smart-menu', 'promotion'].includes(purpose) && ticket.uid !== ticket.ownerUid) {
      fail('permission-denied');
    }
    if (requirePayloadDigest || Object.hasOwn(ticket, 'payloadDigest') || digest !== undefined) {
      if (!nonce(digest) || !nonce(ticket.payloadDigest) || digest !== ticket.payloadDigest) fail('failed-precondition');
    }
  };

  async function issue({auth, expected, payloadDigest, purpose, read, checkCache = false}) {
    if (purpose !== undefined && !['promotion', 'smart-menu'].includes(purpose)) fail('invalid-argument');
    if (purpose !== undefined && (!workspaceAttemptQuota || !nonce(payloadDigest))) {
      fail('failed-precondition');
    }
    if ((requirePayloadDigest || payloadDigest !== undefined) && !nonce(payloadDigest)) fail('invalid-argument');
    // Generated once outside retryable callback; native create rejects collisions.
    const ticketId = fresh();
    const attempt = allowRecovery => transaction(async tx => {
      const {current, records: [previousUser, previousWorkspace]} = await authority(tx, auth, expected,
        (uid, cafeId) => [userPath(uid), workspacePath(cafeId)]);
      if (['smart-menu', 'promotion'].includes(purpose) && current.uid !== current.ownerUid) {
        fail('permission-denied');
      }
      const time = clock(); const day = Math.floor(time / DAY);
      const up = userPath(current.uid); const wp = workspacePath(current.cafeId);
      const user = usage(previousUser, day, current.uid);
      const workspace = usage(previousWorkspace, day, current.cafeId);
      // Issuance budget is separate from admitted quota: 2x the daily allowance.
      if (workspace.lock) {
        if (checkCache) {
          const decision = await read(tx, current);
          return decision?.status ? decision : {status: 'cache-miss'};
        }
        if (allowRecovery && time >= workspace.lock.until) return {recover: workspace.lock};
        fail('resource-exhausted', 'workspace-busy');
      }
      const prepared = read ? await read(tx, current) : null;
      if (prepared?.status) return prepared;
      const attempts = workspaceAttemptQuota ? workspaceAttempts(previousWorkspace, time) : null;
      if (attempts) assertWorkspaceCapacity(workspaceSuccessWindow(previousWorkspace, time, attempts), attempts);
      if (attempts
        ? user.issued >= 40 || workspace.issued >= 60
        : user.issued >= 40 || workspace.issued >= 60 || user.admitted >= 20 || workspace.admitted >= 30) {
        fail('resource-exhausted', 'quota-exhausted');
      }
      const ticket = {schemaVersion: 1, ticketId, ...current, issuedAt: time,
        expiresAt: time + TICKET_MS, retainUntil: time + TICKET_MS + RETAIN_MS, state: 'issued',
        ...(purpose === undefined ? {} : {purpose}),
        ...(payloadDigest === undefined ? {} : {payloadDigest}),
        ...(prepared ? {promotionContextDigest: prepared.contextDigest} : {})};
      writeUsage(tx, up, previousUser, {...user, issued: user.issued + 1});
      writeUsage(tx, wp, previousWorkspace, {...workspace, ...attempts,
        ...(attempts && previousWorkspace?.successWindowCount === undefined
          ? {successWindowStartedAt: null, successWindowCount: 0} : {}),
        issued: workspace.issued + 1});
      tx.create(ticketPath(ticketId), ticket);
      return {ticketId, expiresAt: ticket.expiresAt};
    });
    const result = await attempt(recoverOnIssue);
    if (!result.recover) return result;
    // Only the verified workspace lock supplies the ticket and fence. The
    // transition rechecks both, the receipt, state and deadline atomically.
    try {
      await transition({...result.recover, action: 'recover', auth, expected});
    } catch (error) {
      if (!(error instanceof AiQuotaError) || error.code !== 'failed-precondition') throw error;
    }
    return attempt(false);
  }

  async function admit({auth, expected, ticketId, payloadDigest, providerCalls, successfulQuota = false, read, purpose, dispatchPromotion = false}) {
    const slots = providerCalls === undefined ? 1 : providerCalls;
    if (!nonce(ticketId) || !(workspaceAttemptQuota ? slots === 1 : [1, 2].includes(slots))) fail('invalid-argument');
    const fence = fresh();
    return transaction(async tx => {
      const {current, cafe, records: [ticket, receipt, oldUser, oldWorkspace]} = await authority(
        tx, auth, expected, (uid, cafeId) => [ticketPath(ticketId), receiptPath(ticketId),
          userPath(uid), workspacePath(cafeId)]);
      const time = clock(); const day = Math.floor(time / DAY);
      validTicket(ticket, ticketId); sameAuthority(ticket, current); checkDigest(ticket, payloadDigest, purpose);
      if (ticket.state !== 'issued') {
        validReceipt(receipt, ticket, ticketId);
        // Replay never returns a dispatch capability or charges again.
        return {ticketId, admitted: false, state: ticket.state};
      }
      if (time >= ticket.expiresAt) fail('failed-precondition', 'ticket-expired');
      if (receipt || time < ticket.issuedAt) fail('failed-precondition');
      const up = userPath(current.uid); const wp = workspacePath(current.cafeId);
      if (!oldUser || !oldWorkspace) fail('failed-precondition');
      const user = usage(oldUser, day, current.uid); const workspace = usage(oldWorkspace, day, current.cafeId);
      if (workspace.lock) fail('resource-exhausted', 'workspace-busy');
      const attempts = workspaceAttemptQuota ? workspaceAttempts(oldWorkspace, time) : null;
      if (attempts) assertWorkspaceCapacity(workspaceSuccessWindow(oldWorkspace, time, attempts), attempts);
      if (!attempts && (user.admitted + slots > 20 || workspace.admitted + slots > 30)) {
        fail('resource-exhausted', 'quota-exhausted');
      }
      const remaining = successfulQuota && !workspaceAttemptQuota
        ? Math.min(20 - user.successful, 30 - workspace.successful)
        : null;
      if (successfulQuota && !workspaceAttemptQuota && remaining <= 0) {
        fail('resource-exhausted', 'quota-exhausted');
      }
      if (dispatchPromotion && (purpose !== 'promotion' || current.uid !== current.ownerUid || !read)) {
        fail('permission-denied');
      }
      const snapshot = read ? await read(tx, current, cafe, time) : undefined;
      if (dispatchPromotion && !snapshot) return {insufficient: true};
      if (dispatchPromotion && snapshot.digest !== ticket.promotionContextDigest) fail('failed-precondition');
      const state = dispatchPromotion ? 'dispatched' : 'admitted';
      const leaseUntil = time + LEASE_MS;
      if (!workspaceAttemptQuota) tx.update(up, {...user, admitted: user.admitted + slots});
      tx.update(wp, {
        ...workspace,
        ...(attempts ? {...attempts, malaysiaAttempts: attempts.malaysiaAttempts + 1,
          ...(oldWorkspace.successWindowCount === undefined
            ? {successWindowStartedAt: null, successWindowCount: 0} : {})}
          : {admitted: workspace.admitted + slots}),
        lock: {ticketId, fence, until: leaseUntil}
      });
      tx.update(ticketPath(ticketId), {state});
      tx.create(receiptPath(ticketId), {schemaVersion: 1, ticketId, uid: current.uid,
        cafeId: current.cafeId, state, fence, admittedAt: time, ...(providerCalls ? {providerCalls} : {}),
        leaseUntil, retainUntil: time + RETAIN_MS});
      return {ticketId, admitted: true, fence, ...(dispatchPromotion ? {snapshot} : {}), ...(successfulQuota ? {remaining} : {})};
    });
  }

  async function transition({ticketId, fence, action, auth, expected, outcome, payloadDigest, admittedCafeId, read, includeRecipeHistory, purpose}) {
    if (!nonce(ticketId) || !nonce(fence)) fail('invalid-argument');
    if (action === 'complete' && !['success', 'provider-rejected', 'invalid-output', 'partial-unknown', 'unknown', 'timeout'].includes(outcome)) {
      fail('invalid-argument');
    }
    return transaction(async tx => {
      const dispatch = action === 'dispatch' ? await authority(tx, auth, expected, (uid, cafeId) =>
        [ticketPath(ticketId), receiptPath(ticketId), workspacePath(cafeId),
          ...(includeRecipeHistory ? [`cafes/${cafeId}/recipe_history/current`] : [])]) : null;
      const batchWorkspace = action === 'complete' && id(admittedCafeId);
      const [ticket, receipt, usageRecord] = dispatch?.records ?? await documents(tx,
        [ticketPath(ticketId), receiptPath(ticketId), ...(batchWorkspace ? [workspacePath(admittedCafeId)] : [])]);
      validTicket(ticket, ticketId);
      if (batchWorkspace && ticket.cafeId !== admittedCafeId) fail('failed-precondition');
      if (action === 'recover' && auth) {
        const {current} = await authority(tx, auth, expected);
        if (ticket.cafeId !== current.cafeId) fail('permission-denied');
      }
      if (action === 'dispatch') {
        sameAuthority(ticket, dispatch.current); checkDigest(ticket, payloadDigest, purpose);
      }
      validReceipt(receipt, ticket, ticketId);
      const wp = workspacePath(ticket.cafeId); const old = dispatch || batchWorkspace ? usageRecord : await tx.get(wp);
      const time = clock(); const workspace = usage(old, Math.floor(time / DAY), ticket.cafeId);
      const lock = workspace.lock;
      if (!old || receipt.fence !== fence || lock?.fence !== fence || lock?.ticketId !== ticketId ||
          lock.until !== receipt.leaseUntil || !(['admitted', 'dispatched'].includes(ticket.state) ||
            (action === 'recover' && recoverOnIssue && auth && ticket.state === 'quarantined')) ||
          time < receipt.admittedAt) fail('failed-precondition');
      let state, snapshot;
      if (action === 'dispatch') {
        if (ticket.state !== 'admitted' || time >= lock.until) fail('failed-precondition');
        if (read) snapshot = await read(tx, dispatch.current, dispatch.cafe, dispatch.records[3]);
        if (clock() >= lock.until) fail('failed-precondition');
        state = 'dispatched';
      } else if (action === 'recover') {
        if (time < lock.until) fail('failed-precondition');
        state = ticket.state === 'admitted' ? 'abandoned' : 'quarantined';
      } else {
        if (ticket.state !== 'dispatched') fail('failed-precondition');
        if (['promotion', 'smart-menu'].includes(ticket.purpose) && outcome === 'success') {
          fail('failed-precondition');
        }
        if (outcome === 'partial-unknown' && time >= lock.until) fail('failed-precondition');
        state = ['unknown', 'timeout', 'partial-unknown'].includes(outcome) || time >= lock.until ? 'quarantined' : 'completed';
      }
      tx.update(ticketPath(ticketId), {state});
      tx.update(receiptPath(ticketId), {state, updatedAt: time,
        ...(action === 'complete' ? {outcome} : {})});
      tx.update(wp, {...workspace, lock: (['completed', 'abandoned'].includes(state) ||
        (action === 'recover' && recoverOnIssue && auth)) ? null : lock});
      return {ticketId, state, dispatch: action === 'dispatch', ...(read ? {snapshot} : {})};
    });
  }
  // Trusted maintenance only: bounded candidate IDs, never caller timestamps or
  // a collection sweep. Each ticket/receipt pair is deleted in one transaction.
  async function cleanupExpired({ticketIds}) {
    if (!Array.isArray(ticketIds) || ticketIds.length < 1 || ticketIds.length > 10 ||
        ticketIds.some(key => !nonce(key)) || new Set(ticketIds).size !== ticketIds.length) {
      fail('invalid-argument');
    }
    const results = [];
    for (const key of ticketIds) {
      results.push(await transaction(async tx => {
        const ticket = await tx.get(ticketPath(key));
        const receipt = await tx.get(receiptPath(key));
        // Missing/orphan records never become new admissions or get guessed at.
        if (!ticket) return {ticketId: key, state: receipt ? 'orphan-preserved' : 'missing'};
        validTicket(ticket, key);
        const time = clock();
        if (!['issued', 'completed', 'abandoned'].includes(ticket.state)) {
          return {ticketId: key, state: 'protected'};
        }
        if (time < ticket.retainUntil) return {ticketId: key, state: 'retained'};
        if (ticket.state === 'issued') {
          if (receipt) fail('failed-precondition');
        } else {
          validReceipt(receipt, ticket, key);
          if (time < receipt.retainUntil) return {ticketId: key, state: 'retained'};
        }
        const existing = await tx.get(workspacePath(ticket.cafeId));
        if (!existing) fail('failed-precondition');
        const workspace = usage(existing, Math.floor(time / DAY), ticket.cafeId);
        if (workspace.lock?.ticketId === key) return {ticketId: key, state: 'protected'};
        // Do not persist the normalized counters or alter another request's lock.
        tx.delete(ticketPath(key));
        if (receipt) tx.delete(receiptPath(key));
        return {ticketId: key, state: 'deleted'};
      }));
    }
    return results;
  }
  // Trusted read-only callback, executed within the same authority transaction.
  // Read-only verification of the same admitted and dispatched request.
  async function inspectDispatched({auth, expected, ticketId, payloadDigest, fence, read}) {
    if (!nonce(ticketId) || !nonce(fence)) fail('invalid-argument');

    return transaction(async tx => {
      const {current, cafe, records: [ticket, receipt, old]} = await authority(
        tx, auth, expected, (uid, cafeId) => [
          ticketPath(ticketId),
          receiptPath(ticketId),
          workspacePath(cafeId),
        ]);

      validTicket(ticket, ticketId);
      sameAuthority(ticket, current);
      checkDigest(ticket, payloadDigest);
      validReceipt(receipt, ticket, ticketId);

      const time = clock();
      const workspace = usage(old, Math.floor(time / DAY), current.cafeId);
      const lock = workspace.lock;

      if (!old || ticket.state !== 'dispatched' ||
          receipt.fence !== fence || lock?.fence !== fence ||
          lock?.ticketId !== ticketId ||
          lock.until !== receipt.leaseUntil ||
          time < receipt.admittedAt || time >= lock.until) {
        fail('failed-precondition');
      }

      const result = read ? await read(tx, current, cafe) : true;
      if (clock() >= lock.until) fail('failed-precondition');
      return result;
    });
  }

  async function inspectTicket({auth, expected, ticketId, payloadDigest, resultFence, read}) {
    if (!nonce(ticketId) || typeof read !== 'function') fail('invalid-argument');
    return transaction(async tx => {
      const {cafe, current, records: [ticket, receipt, history, oldUser, oldWorkspace]} = await authority(tx, auth, expected, (uid, cafeId) =>
        resultFence ? [ticketPath(ticketId), receiptPath(ticketId),
          `cafes/${cafeId}/recipe_history/current`,
          userPath(uid), workspacePath(cafeId)] : [ticketPath(ticketId)]);
      validTicket(ticket, ticketId); sameAuthority(ticket, current); checkDigest(ticket, payloadDigest);
      if (resultFence) {
        validReceipt(receipt, ticket, ticketId);
        if (receipt.fence !== resultFence || receipt.resultSummary !== undefined ||
            !(receipt.state === 'completed' && receipt.outcome === 'success' ||
              receipt.state === 'quarantined' && receipt.outcome === 'partial-unknown')) fail('failed-precondition');
      }
      let settled = false;
      const settleSuccessful = count => {
        if (!resultFence || settled || !integer(count) ||
            count < 0 || count > 3 ||
            !oldUser || !oldWorkspace) fail('failed-precondition');

        if (workspaceAttemptQuota) {
          if (count) {
            const time = clock();
            const attempts = workspaceAttempts(oldWorkspace, time);
            const window = workspaceSuccessWindow(oldWorkspace, time, attempts);
            if (window.transitionUntil !== null || window.count >= WORKSPACE_SUCCESS_LIMIT) {
              fail('resource-exhausted', 'quota-exhausted');
            }
            tx.update(workspacePath(current.cafeId), {
              successWindowStartedAt: window.startedAt ?? time,
              successWindowCount: window.count + 1,
            });
          }
          settled = true;
          return;
        }
        const day = Math.floor(clock() / DAY);
        if (Math.floor(receipt.admittedAt / DAY) !== day ||
            oldUser.day !== day || oldWorkspace.day !== day) {
          fail('aborted');
        }

        const user = usage(oldUser, day, current.uid);
        const workspace = usage(oldWorkspace, day, current.cafeId);

        if (user.successful + count > 20 ||
            workspace.successful + count > 30) {
          fail('resource-exhausted', 'quota-exhausted');
        }

        settled = true;
        if (count > 0) {
          tx.update(userPath(current.uid), {
            successful: user.successful + count
          });
          tx.update(workspacePath(current.cafeId), {
            successful: workspace.successful + count
          });
        }
      };
      return read(tx, current, cafe, history, settleSuccessful);
    });
  }
  async function inspectWorkspace({auth, expected, read}) {
    if (typeof read !== 'function') fail('invalid-argument');

    return transaction(async tx => {
      const {current, cafe} = await authority(tx, auth, expected);
      return read(tx, current, cafe);
    });
  }

  // Status is observation only. Bind both records to the original actor and
  // membership episode before the caller can read any workspace result.
  async function inspectResult({auth, expected, ticketId, payloadDigest, read, purpose, resumeIssued = false}) {
    if (!nonce(ticketId) || typeof read !== 'function') fail('invalid-argument');
    return transaction(async tx => {
      const {current, cafe, records: [ticket, receipt]} = await authority(tx, auth, expected,
        () => [ticketPath(ticketId), receiptPath(ticketId)]);
      validTicket(ticket, ticketId);
      sameAuthority(ticket, current);
      checkDigest(ticket, payloadDigest, purpose);
      if (ticket.state === 'issued') {
        if (receipt) fail('failed-precondition');
        return {status: clock() >= ticket.expiresAt ? 'unavailable' :
          resumeIssued ? 'issued' : 'pending'};
      }
      validReceipt(receipt, ticket, ticketId);
      if (ticket.state === 'admitted' || ticket.state === 'dispatched') {
        return {status: clock() < receipt.leaseUntil ? 'pending' : 'unavailable'};
      }
      const partial = ticket.state === 'quarantined' && receipt.outcome === 'partial-unknown';
      if ((!partial && (ticket.state !== 'completed' || receipt.outcome !== 'success')) ||
          clock() >= ticket.retainUntil) return {status: 'unavailable'};
      return read(tx, current, receipt, cafe);
    });
  }


  function validSmartMenuResult(result) {
    if (result.schemaVersion !== 1 ||
        typeof result.menuName !== 'string' ||
        !result.menuName.trim() ||
        result.menuName.length > 120 ||
        !Array.isArray(result.ingredients) ||
        !Array.isArray(result.missingIngredients) ||
        result.ingredients.length + result.missingIngredients.length < 1 ||
        result.ingredients.length + result.missingIngredients.length > 10) {
      return false;
    }

    const validAmount = row => row && smartMenuQuantityBase(row.quantity, row.unit) !== null;

    return result.ingredients.every(row =>
      validAmount(row) && id(row.itemId) &&
      Object.keys(row).every(key =>
        ['itemId', 'quantity', 'unit'].includes(key))) &&
      new Set(result.ingredients.map(row => row.itemId)).size ===
        result.ingredients.length &&
      result.missingIngredients.every(row =>
        validAmount(row) &&
        typeof row.name === 'string' &&
        row.name.trim().length > 0 &&
        row.name.length <= 120 &&
        Object.keys(row).every(key =>
          ['name', 'quantity', 'unit'].includes(key))) &&
      Object.keys(result).every(key =>
        ['schemaVersion', 'provider', 'cafeId', 'menuName',
          'ingredients', 'missingIngredients'].includes(key));
  }

  async function stagePromotion({ticketId, fence, admittedCafeId, result}) {
    if (!nonce(ticketId) || !nonce(fence) || !id(admittedCafeId) ||
        Buffer.byteLength(JSON.stringify(result), 'utf8') > 8192) fail('invalid-argument');
    return transaction(async tx => {
      const [ticket, receipt, workspace] = await documents(tx,
        [ticketPath(ticketId), receiptPath(ticketId), workspacePath(admittedCafeId)]);
      validTicket(ticket, ticketId);
      validReceipt(receipt, ticket, ticketId);
      if (ticket.purpose !== 'promotion' || ticket.cafeId !== admittedCafeId ||
          ticket.state !== 'dispatched' || receipt.fence !== fence ||
          workspace?.lock?.ticketId !== ticketId || workspace.lock.fence !== fence ||
          workspace.lock.until !== receipt.leaseUntil || clock() >= receipt.leaseUntil ||
          receipt.pendingPromotionResult) fail('failed-precondition');
      tx.update(receiptPath(ticketId), {pendingPromotionResult: result});
    });
  }

  async function completePromotion(input) {
    return completePurposeResult({
      ...input,
      purpose: 'promotion',
      receiptField: 'promotionResult',
    });
  }

  async function completeSmartMenu(input) {
    return completePurposeResult({
      ...input,
      resultVersion: 1,
      purpose: 'smart-menu',
      receiptField: 'smartMenuResult',
    });
  }

  async function inspectSmartMenu({
    auth, expected, ticketId, payloadDigest, resumeIssued
  }) {
    return inspectResult({
      auth, expected, ticketId, payloadDigest,
      purpose: 'smart-menu', resumeIssued,
      read: async (tx, current, receipt) => {
        const result = receipt.smartMenuResult;
        if (!result || result.cafeId !== current.cafeId ||
            result.provider !== 'groq' ||
            !validSmartMenuResult(result)) {
          return {status: 'unavailable'};
        }
        return {status: 'completed', result};
      },
    });
  }

  async function completePurposeResult({
    auth, expected, ticketId, payloadDigest, fence, result,
    resultVersion = 1, purpose, receiptField, validatePending
  }) {
    if (!workspaceAttemptQuota || !nonce(ticketId) ||
        !nonce(payloadDigest) || (!validatePending && !nonce(fence)) ||
        (!validatePending && (!result || Object.getPrototypeOf(result) !== Object.prototype ||
        ![1, 2].includes(resultVersion) ||
        result.schemaVersion !== resultVersion ||
        result.provider !== 'groq' ||
        !(purpose === 'promotion'
          ? Array.isArray(result.recommendations) &&
            result.recommendations.length >= 1 &&
            result.recommendations.length <= 3
          : purpose === 'smart-menu' &&
            validSmartMenuResult(result))))) {
      fail('invalid-argument');
    }

    let detached;
    try {
      const encoded = validatePending ? null : JSON.stringify(result);
      if (encoded !== null && Buffer.byteLength(encoded, 'utf8') > 8192) {
        fail('invalid-argument');
      }
      detached = JSON.parse(encoded);
    } catch (_) {
      fail('invalid-argument');
    }

    return transaction(async tx => {
      const {current, records: [ticket, receipt, old]} =
        await authority(tx, auth, expected, (uid, cafeId) => [
          ticketPath(ticketId),
          receiptPath(ticketId),
          workspacePath(cafeId),
        ]);

      validTicket(ticket, ticketId);
      sameAuthority(ticket, current);
      checkDigest(ticket, payloadDigest, purpose);
      if (validatePending && ticket.state === 'issued' && !receipt) return null;
      validReceipt(receipt, ticket, ticketId);

      if (validatePending) {
        if (purpose !== 'promotion' || current.uid !== current.ownerUid) fail('permission-denied');
        fence = receipt.fence;
        detached = receipt.pendingPromotionResult;
      } else if (detached.cafeId !== current.cafeId || receipt.fence !== fence) {
        fail('permission-denied');
      }

      const time = clock();

      if (ticket.state === 'completed' &&
          receipt.outcome === 'success' &&
          receipt[receiptField] !== undefined &&
          time < ticket.retainUntil) {
        if (receipt[receiptField].schemaVersion !== resultVersion) {
          fail('failed-precondition');
        }
        return receipt[receiptField];
      }

      if (validatePending && (ticket.state !== 'dispatched' || time >= receipt.leaseUntil)) return false;
      const workspace = usage(old, Math.floor(time / DAY), current.cafeId);

      if (!old || ticket.state !== 'dispatched' ||
          workspace.lock?.ticketId !== ticketId ||
          workspace.lock?.fence !== fence ||
          workspace.lock?.until !== receipt.leaseUntil ||
          time < receipt.admittedAt ||
          time >= receipt.leaseUntil ||
          receipt[receiptField] !== undefined) {
        fail('failed-precondition');
      }

      if (validatePending) {
        if (!detached) return null;
        const valid = await validatePending(tx, current, detached);
        if (clock() >= receipt.leaseUntil) fail('failed-precondition');
        if (!valid) {
          tx.update(ticketPath(ticketId), {state: 'completed'});
          tx.update(receiptPath(ticketId), {
            state: 'completed', outcome: 'invalid-output', updatedAt: clock(),
            pendingPromotionResult: null,
          });
          tx.update(workspacePath(current.cafeId), {...workspace, lock: null});
          return false;
        }
      }

      const attempts = workspaceAttempts(old, time);
      const window = workspaceSuccessWindow(old, time, attempts);

      if (window.transitionUntil !== null ||
          window.count >= WORKSPACE_SUCCESS_LIMIT) {
        fail('resource-exhausted', 'quota-exhausted');
      }

      tx.update(ticketPath(ticketId), {state: 'completed'});
      tx.update(receiptPath(ticketId), {
        state: 'completed',
        updatedAt: time,
        outcome: 'success',
        [receiptField]: detached,
        ...(validatePending ? {pendingPromotionResult: null} : {}),
      });
      tx.update(workspacePath(current.cafeId), {
        ...workspace,
        lock: null,
        successWindowStartedAt: window.startedAt ?? time,
        successWindowCount: window.count + 1,
      });

      return detached;
    });
  }

  async function inspectPromotion({
    auth, expected, ticketId, payloadDigest
  }) {
    return inspectResult({
      auth, expected, ticketId, payloadDigest,
      purpose: 'promotion',
      read: async (tx, current, receipt) => {
        const result = receipt.promotionResult;
        if (!result || result.cafeId !== current.cafeId ||
            result.provider !== 'groq' ||
            ![1, 2].includes(result.schemaVersion)) {
          return {status: 'unavailable'};
        }
        return {status: 'completed', result};
      },
    });
  }

  async function inspectDailyQuota({auth, expected}) {
    return transaction(async tx => {
      const {current, records: [oldUser, oldWorkspace]} =
        await authority(tx, auth, expected,
          (uid, cafeId) => [
            userPath(uid),
            workspacePath(cafeId),
          ]);

      const time = clock();
      const day = Math.floor(time / DAY);
      const user = usage(oldUser, day, current.uid);
      const workspace = usage(oldWorkspace, day, current.cafeId);

      if (workspaceAttemptQuota) {
        const attempts = workspaceAttempts(oldWorkspace, time);
        const window = workspaceSuccessWindow(oldWorkspace, time, attempts);
        const remaining = WORKSPACE_SUCCESS_LIMIT - window.count;
        return {
          schemaVersion: 1,
          dailyLimit: WORKSPACE_SUCCESS_LIMIT,
          remaining,
          resetAt: window.resetAt,
          issuanceAvailable: window.transitionUntil === null && remaining > 0 && attempts.malaysiaAttempts < WORKSPACE_ATTEMPT_LIMIT &&
            user.issued < 40 && workspace.issued < 60,
          workspaceBusy: workspace.lock !== null,
        };
      }

      const userRemaining = Math.max(0, 20 - user.successful);
      const workspaceRemaining = Math.max(0, 30 - workspace.successful);

      return {
        schemaVersion: 1,
        dailyLimit: 20,
        remaining: Math.min(userRemaining, workspaceRemaining),
        resetAt: (day + 1) * DAY,
        issuanceAvailable: user.issued < 40 && workspace.issued < 60 &&
          user.admitted < 20 && workspace.admitted < 30 &&
          user.successful < 20 && workspace.successful < 30,
        workspaceBusy: workspace.lock !== null,
      };
    });
  }

  return {issue, admit, stagePromotion, completePromotion, inspectPromotion, completeSmartMenu, inspectSmartMenu, cleanupExpired, inspectTicket, inspectDispatched, inspectWorkspace, inspectResult, inspectDailyQuota,
    dispatch: input => transition({...input, action: 'dispatch'}),
    complete: input => transition({...input, action: 'complete'}),
    recoverExpired: ({ticketId, fence}) => transition({ticketId, fence, action: 'recover'})};
}
function smartMenuQuantityBase(quantity, unit) {
  if (!['g', 'kg', 'ml', 'L', 'pcs'].includes(unit) ||
      typeof quantity !== 'number' || !Number.isFinite(quantity)) return null;

  const factor = smartMenuUnitScale(unit);
  const base = Math.round(quantity * factor);
  return base > 0 && base / factor === quantity &&
    Number.isSafeInteger(base) && Number.isSafeInteger(base * 20) ? base : null;
}

function smartMenuUnitScale(unit) {
  return ['kg', 'L'].includes(unit) ? 1000 : 1;
}

module.exports = {createAiQuota, adminQuotaStore, AiQuotaError, smartMenuQuantityBase, smartMenuUnitScale};
