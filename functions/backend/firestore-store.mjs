import {BackendError, requireBackendProject, validBudget} from './backend-errors.mjs';
import {firestoreCafeSegment} from './google-http.mjs';
import {decode, encodeWrite, parseTimestamp, record, timestamp, toTimestamp, deleteValue} from './firestore-codec.mjs';

export class FirestoreStoreError extends BackendError {
  constructor(code, phase = 'precommit', unknown = false) {
    super('store', code, unknown);
    this.phase = phase;
  }
}
const invalid = code => { throw new FirestoreStoreError(code); };
const validId = id => typeof id === 'string' && id.isWellFormed() && id.length > 0 && id.length <= 128 &&
  id.trim() === id && !['.', '..'].includes(id) && !/[\\/%\p{Cc}]/u.test(id);
const validToken = token => typeof token === 'string' && token.trim() === token &&
  /^[A-Za-z0-9._~+/-]{1,8192}={0,2}$/.test(token);
const validTransaction = value => typeof value === 'string' && value.length > 0 && value.length <= 8192 &&
  Buffer.from(value, 'base64').toString('base64') === value;
const ownKeys = (value, keys) => record(value) && Object.keys(value).every(key => keys.includes(key));
const recipeId = value => typeof value === 'string' && /^recipe_[a-f0-9]{64}$/.test(value);

// Unlike the generic dependency helper, preserve callback exception identity.
async function wait(action, ms, expired) {
  let timer;
  try {
    return await Promise.race([Promise.resolve().then(action), new Promise((_, reject) => {
      timer = setTimeout(() => reject(expired()), ms);
    })]);
  } finally { clearTimeout(timer); }
}

// Factories only: no SDK initialization, network default, recovery route or auth
// policy. Canonical callbacks own authority; native transactions enforce atomicity.
export function createFirestoreStore({projectId, realWorker, databaseId = '(default)', http, accessToken,
  attempts = 3, timeoutMs = 20000, rpcTimeoutMs = 5000, cleanupTimeoutMs = 100,
  now = Date.now, sleep = ms => new Promise(resolve => setTimeout(resolve, ms)), random = Math.random} = {}) {
  requireBackendProject(projectId, realWorker);
  if (databaseId !== '(default)' || typeof http !== 'function' || http.projectId !== projectId ||
      typeof accessToken !== 'function' || accessToken.projectId !== projectId ||
      !Number.isInteger(attempts) || attempts < 1 || attempts > 3 ||
      !Number.isInteger(timeoutMs) || timeoutMs < 1 || timeoutMs > 20000 ||
      !validBudget(rpcTimeoutMs) || !validBudget(cleanupTimeoutMs) ||
      typeof now !== 'function' || typeof sleep !== 'function' || typeof random !== 'function') {
    throw new BackendError('configuration', 'invalid-configuration');
  }
  const root = `projects/${projectId}/databases/${databaseId}/documents`;
  const endpoint = `https://firestore.googleapis.com/v1/${root}`;
  function name(path) {
    if (typeof path !== 'string' || path.length > 2048) invalid('invalid-path');
    const segments = path.split('/');
    if (segments.length < 2 || segments.length % 2 || !segments.every(validId)) invalid('invalid-path');
    return `${root}/${path}`;
  }
  function document(doc, expected) {
    if (!ownKeys(doc, ['name', 'fields', 'createTime', 'updateTime']) || doc.name !== expected ||
        !record(doc.fields === undefined ? {} : doc.fields) || !Object.hasOwn(doc, 'createTime') || !Object.hasOwn(doc, 'updateTime')) invalid('invalid-response');
    // Keep raw metadata strings intact; never use a rounded Date as a native
    // update-time precondition. Current writes use existence preconditions.
    parseTimestamp(doc.createTime); parseTimestamp(doc.updateTime);
    return decode({mapValue: {fields: doc.fields === undefined ? {} : doc.fields}});
  }
  async function rollback(transaction, metrics) {
    let active = true;
    try {
      await wait(async () => {
        const token = await accessToken();
        if (!active || !validToken(token)) return;
        if (metrics) {
          metrics.rpcCount++;
          metrics.cleanupRpcCount++;
        }
        await http(`${endpoint}:rollback`, {method: 'POST',
          headers: {authorization: `Bearer ${token}`, 'content-type': 'application/json'},
          body: JSON.stringify({transaction})});
      }, cleanupTimeoutMs, () => new FirestoreStoreError('cleanup-failed'));
    } catch { /* Cleanup cannot resolve uncertainty or replace the original error. */ }
    finally { active = false; }
  }
  async function runTransaction(callback, readOnly = false, readTime = null, metrics) {
    if (typeof callback !== 'function') invalid('invalid-operation');
    const ctx = {active: true, committing: false, originalSet: false};
    function clock() {
      try {
        const time = now();
        if (!Number.isSafeInteger(time) || time < 0) throw Error();
        return time;
      } catch { throw new FirestoreStoreError('invalid-clock', ctx.committing ? 'unknown' : 'precommit', ctx.committing); }
    }
    const start = clock(), wall = performance.now();
    const aborts = new WeakSet();
    function expired() {
      ctx.active = false;
      return ctx.originalSet ? ctx.original : new FirestoreStoreError('deadline-exceeded',
        ctx.committing ? 'unknown' : 'precommit', ctx.committing);
    }
    function remaining() {
      const time = clock();
      if (time < start) throw new FirestoreStoreError('invalid-clock',
        ctx.committing ? 'unknown' : 'precommit', ctx.committing);
      return timeoutMs - Math.max(time - start, performance.now() - wall);
    }
    function check() { if (!ctx.active || remaining() <= 0) throw expired(); }
    async function rpc(method, data, queryUrl, bindingQuery = false) {
      let active = true;
      const episode = ctx.episode;
      check();
      try {
        return await wait(async () => {
          const body = JSON.stringify(data);
          if (Buffer.byteLength(body) > 1048576) invalid('request-limit');
          const token = await accessToken();
          check();
          if (!active || episode !== ctx.episode ||
              (['batchGet', 'runQuery'].includes(method) && ctx.readsClosed)) invalid('transaction-closed');
          if (!validToken(token)) invalid('credential-unavailable');
          if (method === 'commit') ctx.committing = true;
          const query = metrics && bindingQuery
            ? {responseBytes: null, matchingDocuments: null, latencyMs: null} : null;
          if (metrics) metrics.rpcCount++;
          if (query) metrics.bindingQueries.push(query);
          const queryStart = query ? performance.now() : 0;
          let r;
          try { r = await http(queryUrl ?? `${endpoint}:${method}`, {method: 'POST',
            headers: {authorization: `Bearer ${token}`, 'content-type': 'application/json'}, body,
            ...(query ? {measureResponse: true} : {}),
            ...(method === 'commit' ? {mutation: true} : {}),
            ...(['batchGet', 'runQuery'].includes(method) ? {firestoreRpc: method} : {})}); }
          catch { throw new FirestoreStoreError('unavailable', ctx.committing ? 'unknown' : 'precommit', ctx.committing); }
          finally {
            if (query) {
              query.latencyMs = performance.now() - queryStart;
              query.responseBytes = r?.responseBytes ?? null;
              if (r?.status === 200) query.matchingDocuments = r.data.filter(row => row.document !== undefined).length;
            }
          }
          check();
          if (!active) throw Error();
          if (r.status === 200) return r.data;
          const error = r.data?.error;
          // Only an exact native HTTP status envelope from this RPC can prove a
          // definite abort. An exception merely named "aborted" never can.
          if (r.status === 409 && record(error) && error.code === 409 && error.status === 'ABORTED') {
            ctx.committing = false;
            const failure = new FirestoreStoreError('contention');
            aborts.add(failure); throw failure;
          }
          const definite = {400: ['INVALID_ARGUMENT', 'FAILED_PRECONDITION', 'OUT_OF_RANGE'], 401: ['UNAUTHENTICATED'],
            403: ['PERMISSION_DENIED'], 404: ['NOT_FOUND'], 409: ['ALREADY_EXISTS'],
            412: ['FAILED_PRECONDITION'], 429: ['RESOURCE_EXHAUSTED']};
          if (record(error) && error.code === r.status && definite[r.status]?.includes(error.status)) {
            ctx.committing = false;
            throw new FirestoreStoreError('native-rejected', method === 'commit' ? 'acknowledged' : 'precommit');
          }
          throw Error();
        }, Math.max(1, Math.min(rpcTimeoutMs, remaining())), () => new FirestoreStoreError('deadline-exceeded',
          ctx.committing ? 'unknown' : 'precommit', ctx.committing));
      } catch (error) {
        if (error instanceof FirestoreStoreError) throw error;
        throw new FirestoreStoreError('unavailable', ctx.committing ? 'unknown' : 'precommit', ctx.committing);
      } finally { active = false; }
    }
    async function perform() {
      for (let attempt = 0; attempt < attempts; attempt++) {
        check();
        if (metrics && attempt > 0) metrics.retryCount++;
        ctx.committing = false;
        ctx.episode = (ctx.episode ?? 0) + 1;
        ctx.readsClosed = false;
        ctx.transaction = undefined;
        ctx.rollbackStarted = false;
        let transaction, open = true, pendingReads = 0, poison;
        const writes = [], written = new Set();
        const ensureOpen = () => { check(); if (!open) invalid('transaction-closed'); };
        const failRead = error => {
          const failure = error instanceof FirestoreStoreError ? error : new FirestoreStoreError('invalid-response');
          poison ??= failure; throw failure;
        };
        const read = action => {
          const task = (async () => {
            try {
              ensureOpen();
              if (writes.length) invalid('read-after-write');
              pendingReads++;
              try { const result = await action(); ensureOpen(); return result; }
              finally { pendingReads--; }
            } catch (error) { failRead(error); }
          })();
          // An unawaited read cannot commit or cause an unobserved rejection.
          task.catch(() => {});
          return task;
        };
        function metadata(row) {
          if (row.transaction !== undefined && row.transaction !== transaction) invalid('invalid-response');
          if (row.readTime !== undefined) parseTimestamp(row.readTime);
          if (row.skippedResults !== undefined && row.skippedResults !== 0) invalid('invalid-response');
        }
        function stage(path, kind, data) {
          try {
            ensureOpen();
            if (readOnly) invalid('invalid-write');
            if (pendingReads) invalid('pending-reads');
            const full = name(path);
            if (written.has(full) || writes.length >= 100) invalid('invalid-write');
            let write;
            if (kind === 'delete') write = {delete: full, currentDocument: {exists: true}};
            else {
              const encoded = encodeWrite(data, kind);
              write = {update: {name: full, fields: encoded.fields},
                ...(kind === 'create' ? {currentDocument: {exists: false}} : {}),
                ...(kind === 'update' ? {currentDocument: {exists: true}, updateMask: {fieldPaths: encoded.mask}} : {}),
                ...(encoded.transforms.length ? {updateTransforms: encoded.transforms} : {})};
            }
            if (Buffer.byteLength(JSON.stringify([...writes, write])) > 1040000) invalid('request-limit');
            writes.push(write); written.add(full);
          } catch (error) {
            const failure = error instanceof FirestoreStoreError ? error : new FirestoreStoreError('invalid-write');
            poison ??= failure; throw failure;
          }
        }
        function monthlyLedgerQuery(cafeId, collectionId, input) {
          const chronologicalSales = collectionId === 'sales_events';
          const fields = ['limit', 'afterTime', 'afterId', ...(chronologicalSales ? [] : ['month'])];

          // Keep native timestamp precision for pagination.
          const canonicalTime = value => {
            if (typeof value !== 'string') return null;
            const match = /^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})(?:\.(\d{1,9}))?Z$/.exec(value);
            if (!match) return null;
            const date = new Date(`${match[1]}.000Z`);
            if (!Number.isFinite(date.getTime()) ||
                date.toISOString().slice(0, 19) !== match[1]) return null;
            return `${match[1]}.${(match[2] ?? '').padEnd(9, '0')}Z`;
          };

          const rejectQuery = () => {
            const failure = new FirestoreStoreError('invalid-query');
            poison ??= failure;
            throw failure;
          };

          if (!['inventory_movements', 'recipe_stock_receipts', 'sales_events'].includes(collectionId) ||
              !ownKeys(input, fields) ||
              !fields.every(key => Object.hasOwn(input, key)) ||
              (!chronologicalSales && (typeof input.month !== 'string' ||
                !/^[2-9]\d{3}-(0[1-9]|1[0-2])$/.test(input.month))) ||
              !Number.isInteger(input.limit) ||
              input.limit < 1 || input.limit > (chronologicalSales ? 21 : 101)) rejectQuery();

          const {month, limit, afterTime, afterId} = input;
          const [year, number] = (month ?? '2000-01').split('-').map(Number);
          if (year === 9999 && number === 12) rejectQuery();

          const start = new Date(
            Date.UTC(year, number - 1, 1) - 28800000
          ).toISOString();

          const end = new Date(
            Date.UTC(year, number, 1) - 28800000
          ).toISOString();

          const first = canonicalTime(start);
          const last = canonicalTime(end);
          const cursorTime = afterTime === null
            ? null : canonicalTime(afterTime);

          if (!(afterTime === null && afterId === null) &&
              (!cursorTime || !validId(afterId) ||
                (!chronologicalSales && (cursorTime < first || cursorTime >= last)))) rejectQuery();

          return read(async () => {
            const segment = firestoreCafeSegment(cafeId);
            const prefix = `${name(`cafes/${cafeId}`)}/${collectionId}/`;

            const timeFilter = (op, value) => ({
              fieldFilter: {
                field: {fieldPath: 'createdAt'},
                op,
                value: {timestampValue: value},
              },
            });

            const structuredQuery = {
              from: [{collectionId}],
              where: chronologicalSales ? {
                fieldFilter: {field: {fieldPath: 'type'}, op: 'IN',
                  value: {arrayValue: {values: ['sale', 'reversal'].map(stringValue => ({stringValue}))}}},
              } : {
                compositeFilter: {
                  op: 'AND',
                  filters: [
                    timeFilter('GREATER_THAN_OR_EQUAL', start),
                    timeFilter('LESS_THAN', end),
                  ],
                },
              },
              orderBy: [
                {field: {fieldPath: 'createdAt'}, direction: chronologicalSales ? 'DESCENDING' : 'ASCENDING'},
                {field: {fieldPath: '__name__'}, direction: chronologicalSales ? 'DESCENDING' : 'ASCENDING'},
              ],
              limit,
            };

            if (cursorTime !== null) {
              structuredQuery.startAt = {
                values: [
                  {timestampValue: cursorTime},
                  {referenceValue: prefix + afterId},
                ],
                before: false,
              };
            }

            const rows = await rpc(
              'runQuery',
              {transaction, structuredQuery},
              `${endpoint}/cafes/${segment}:runQuery`
            );

            if (!Array.isArray(rows) || rows.length > limit + 2) {
              invalid('invalid-response');
            }

            const result = [];
            const seen = new Set();
            let previousTime = cursorTime;
            let previousId = afterId;

            for (const row of rows) {
              if (!ownKeys(row, [
                'document', 'transaction', 'readTime',
                'skippedResults', 'done',
              ])) invalid('invalid-response');

              metadata(row);

              if (row.done !== undefined &&
                  typeof row.done !== 'boolean') invalid('invalid-response');

              if (!row.document) {
                if (row.readTime === undefined &&
                    row.transaction === undefined) invalid('invalid-response');
                continue;
              }

              const full = row.document.name;

              if (typeof full !== 'string' ||
                  !full.startsWith(prefix)) invalid('invalid-response');

              const id = full.slice(prefix.length);

              if (!validId(id) || seen.has(id)) invalid('invalid-response');

              const rawTime = row.document.fields?.createdAt?.timestampValue;
              const time = canonicalTime(rawTime);

              const order = previousTime === null ? 0 :
                time === previousTime ? Buffer.compare(Buffer.from(id), Buffer.from(previousId)) :
                  time > previousTime ? 1 : -1;
              if (!time || (!chronologicalSales && (time < first || time >= last)) ||
                  (previousTime !== null && (chronologicalSales ? order >= 0 : order <= 0))) {
                invalid('invalid-response');
              }

              const data = document(row.document, full);

              if (data.cafeId !== cafeId ||
                  data.schemaVersion !== 1 ||
                  !(data.createdAt instanceof Date) ||
                  !Number.isFinite(data.createdAt.getTime())) {
                invalid('invalid-response');
              }

              if (chronologicalSales && (!['sale', 'reversal'].includes(data.type) || data.eventId !== id)) {
                invalid('invalid-response');
              }
              if ((chronologicalSales || collectionId === 'recipe_stock_receipts') &&
                  !/^[a-f0-9]{64}$/.test(id)) invalid('invalid-response');

              result.push({id, data, cursorTime: time});
              seen.add(id);
              previousTime = time;
              previousId = id;
            }

            if (result.length > limit) invalid('invalid-response');

            return result;
          });
        }

        async function query(cafeId, collectionId, limit, input) {
          return read(async () => {
            const segment = firestoreCafeSegment(cafeId);
            const invitations = collectionId === 'workspace_invitations';
            if (!Number.isInteger(limit) || limit < 1 || limit > 101) invalid('invalid-query');
            const saved = collectionId === 'saved_recipes';
            const menus = input?.menuMode !== undefined;
            const sales = collectionId === 'sales_events' && !menus;
            const archived = saved ? (input.mode === 'all' ? null : input.mode === 'archived')
              : input && !input.includeArchived ? false : null;
            const cursor = saved ? input.afterId : input?.cursor ?? null;
            const parent = input?.datasetImportId == null ? `cafes/${cafeId}`
              : `cafes/${cafeId}/dataset_imports/${input.datasetImportId}`;
            const prefix = invitations ? `${root}/${collectionId}/` :
              `${name(parent)}/${collectionId}/`;
            const structuredQuery = {from: [{collectionId}], orderBy: [{field: {fieldPath: '__name__'}, direction: 'ASCENDING'}], limit};
            if (input?.externalIds) structuredQuery.where = {fieldFilter: {
              field: {fieldPath: 'externalId'}, op: 'IN',
              value: {arrayValue: {values: input.externalIds.map(stringValue => ({stringValue}))}}}};
            if (input?.staffOnly) structuredQuery.where = {fieldFilter: {
              field: {fieldPath: 'role'}, op: 'EQUAL', value: {stringValue: 'staff'}}};
            if (archived !== null) structuredQuery.where = {fieldFilter: {
              field: {fieldPath: 'isArchived'}, op: 'EQUAL', value: {booleanValue: archived}}};
            if (menus) {
              const fieldFilter = input.menuMode === 'all'
                ? {field: {fieldPath: 'type'}, value: {stringValue: 'menu_identity'}}
                : {field: {fieldPath: 'menuState'}, value: {stringValue: input.menuMode}};
              structuredQuery.where = {fieldFilter: {...fieldFilter, op: 'EQUAL'}};
            }
            if (invitations) {
              const equal = (fieldPath, stringValue) => ({fieldFilter: {
                field: {fieldPath}, op: 'EQUAL', value: {stringValue}}});
              const scoped = equal('cafeId', cafeId);
              structuredQuery.where = input.email === undefined ? scoped : {compositeFilter: {op: 'AND',
                filters: [scoped, equal('email', input.email), equal('status', 'pending')]}};
            }
            if (sales) {
              const dateFilter = (op, value) => ({
                fieldFilter: {
                  field: {fieldPath: 'businessDate'},
                  op,
                  value: {stringValue: value},
                },
              });

              structuredQuery.where = {
                compositeFilter: {
                  op: 'AND',
                  filters: [
                    dateFilter('GREATER_THAN_OR_EQUAL', input.start),
                    dateFilter('LESS_THAN_OR_EQUAL', input.end),
                  ],
                },
              };

              structuredQuery.orderBy = [
                {
                  field: {fieldPath: 'businessDate'},
                  direction: 'ASCENDING',
                },
                {
                  field: {fieldPath: '__name__'},
                  direction: 'ASCENDING',
                },
              ];

              if (cursor !== null) {
                structuredQuery.startAt = {
                  values: [
                    {stringValue: input.afterDate},
                    {referenceValue: prefix + cursor},
                  ],
                  before: false,
                };
              }
            } else if (cursor !== null) structuredQuery.startAt = {
              values: [{referenceValue: prefix + cursor}], before: false};
            const rows = await rpc('runQuery', {transaction, structuredQuery},
              invitations ? `${endpoint}:runQuery` :
                `${endpoint}/cafes/${segment}${input?.datasetImportId == null ? '' :
                  `/dataset_imports/${input.datasetImportId}`}:runQuery`, input?.externalIds !== undefined);
            if (!Array.isArray(rows) || rows.length > limit + 2) invalid('invalid-response');
            const result = [], seen = new Set();
            for (const row of rows) {
              if (!ownKeys(row, ['document', 'transaction', 'readTime', 'skippedResults', 'done'])) invalid('invalid-response');
              metadata(row);
              if (row.done !== undefined && typeof row.done !== 'boolean') invalid('invalid-response');
              if (!row.document) {
                if (row.readTime === undefined && row.transaction === undefined) invalid('invalid-response');
                continue;
              }
              const full = row.document.name;
              if (typeof full !== 'string' || !full.startsWith(prefix)) invalid('invalid-response');
              const id = full.slice(prefix.length);
              if (!validId(id) || (saved && !recipeId(id)) || seen.has(id) ||
                  (!sales && result.length && Buffer.compare(Buffer.from(result.at(-1).id), Buffer.from(id)) >= 0)) invalid('invalid-response');
              const data = document(row.document, full);

              if (menus && (data.type !== 'menu_identity' || data.cafeId !== cafeId ||
                  !id.startsWith('menu_') || !validId(data.menuId) || id !== `menu_${data.menuId}` ||
                  ![1, 2].includes(data.schemaVersion) || (input.menuMode !== 'all' &&
                    (data.schemaVersion !== 2 || data.menuState !== input.menuMode)))) invalid('invalid-response');

              if (sales) {
                const date = data.businessDate;
                const previous = result.at(-1);

                if (data.cafeId !== cafeId ||
                    data.schemaVersion !== 1 ||
                    !['sale', 'reversal'].includes(data.type) ||
                    data.eventId !== id ||
                    !/^[a-f0-9]{64}$/.test(id) ||
                    typeof date !== 'string' ||
                    !/^\d{4}-\d{2}-\d{2}$/.test(date) ||
                    date < input.start || date > input.end) {
                  invalid('invalid-response');
                }

                const parsed = new Date(`${date}T00:00:00.000Z`);

                if (!Number.isFinite(parsed.getTime()) ||
                    parsed.toISOString().slice(0, 10) !== date) {
                  invalid('invalid-response');
                }

                const follows = (otherDate, otherId) =>
                  date > otherDate ||
                  (date === otherDate &&
                    Buffer.compare(
                      Buffer.from(id),
                      Buffer.from(otherId)
                    ) > 0);

                if ((previous &&
                      !follows(previous.data.businessDate, previous.id)) ||
                    (cursor !== null &&
                      !follows(input.afterDate, cursor))) {
                  invalid('invalid-response');
                }
              }
              if ((invitations && (data.cafeId !== cafeId || !/^[a-f0-9]{32}$/.test(id))) ||
                  (invitations && input.email !== undefined && (data.email !== input.email || data.status !== 'pending')) ||
                  (input?.staffOnly && data.role !== 'staff') || (archived !== null && data.isArchived !== archived) ||
                  (!sales && cursor !== null && Buffer.compare(Buffer.from(id), Buffer.from(cursor)) <= 0)) invalid('invalid-response');
              result.push({id, data}); seen.add(id);
            }
            if (result.length > limit) invalid('invalid-response');
            return result;
          });
        }
        function getDocuments(paths, single = false) {
          return read(async () => {
            if (!Array.isArray(paths) || !paths.length || paths.length > 100) invalid('invalid-path');
            const documents = Array.from(paths, name), pending = new Set(documents);
            if (pending.size !== documents.length) invalid('invalid-path');
            const rows = await rpc('batchGet', {documents, transaction});
            if (!Array.isArray(rows) || rows.length < documents.length || rows.length > documents.length + 1) invalid('invalid-response');
            const values = new Map();
            for (const row of rows) {
              if (!ownKeys(row, ['found', 'missing', 'transaction', 'readTime'])) invalid('invalid-response');
              metadata(row);
              const hit = Object.hasOwn(row, 'found') || Object.hasOwn(row, 'missing');
              if (!hit) { if (row.transaction === undefined && row.readTime === undefined) invalid('invalid-response'); continue; }
              const missing = Object.hasOwn(row, 'missing');
              if (missing && Object.hasOwn(row, 'found')) invalid('invalid-response');
              const full = missing ? row.missing : row.found?.name;
              if (!pending.delete(full)) invalid('invalid-response');
              values.set(full, missing ? null : document(row.found, full));
            }
            if (pending.size) invalid('invalid-response');
            return single ? values.get(documents[0]) : documents.map(full => values.get(full));
          });
        }
        const tx = Object.freeze({
          get: path => getDocuments([path], true),
          getMany: paths => getDocuments(paths),
          create: (path, data) => stage(path, 'create', data),
          update: (path, data) => stage(path, 'update', data),
          set: (path, data) => stage(path, 'set', data),
          // Existence is required: no silent deletion of an already absent doc.
          delete: path => stage(path, 'delete'),
          members: (cafeId, limit, cursor) => query(cafeId, 'members', limit,
            cursor === undefined ? undefined : {staffOnly: true, cursor, includeArchived: true}),
          ...(realWorker ? {
            invitations: (cafeId, cursor) => query(cafeId, 'workspace_invitations', 21, {includeArchived: true, cursor}),
            pendingInvitations: (cafeId, email, cursor) =>
              query(cafeId, 'workspace_invitations', 21, {includeArchived: true, cursor, email}),
          } : {}),
          inventory: (cafeId, limit) => query(cafeId, 'inventory', limit),
          datasetBindings: (cafeId, externalIds) => {
            if (!Array.isArray(externalIds) || !externalIds.length || externalIds.length > 25 ||
                externalIds.some(id => typeof id !== 'string' || !/^[A-Za-z0-9][A-Za-z0-9._:-]{0,99}$/.test(id))) {
              invalid('invalid-query');
            }
            return query(cafeId, 'dataset_source_records', 51, {includeArchived: true, externalIds});
          },
          datasetExportRecords: (cafeId, section, limit, cursor) => {
            const collection = {ingredients: 'inventory', bindings: 'dataset_source_records',
              imports: 'dataset_imports'}[section];
            if (typeof collection !== 'string' || (cursor !== null && !validId(cursor))) invalid('invalid-query');
            return query(cafeId, collection, limit, {includeArchived: true, cursor});
          },
          datasetExportReceipts: (cafeId, datasetImportId, limit, cursor) => {
            if (!/^[a-f0-9]{64}$/.test(datasetImportId) ||
                (cursor !== null && !/^[a-f0-9]{64}$/.test(cursor))) invalid('invalid-query');
            return query(cafeId, 'rows', limit, {includeArchived: true, cursor, datasetImportId});
          },
          datasetExportSales: (cafeId, {start, end, limit, afterDate, afterId}) =>
            query(cafeId, 'sales_events', limit, {start, end, cursor: afterId,
              afterDate, includeArchived: true}),
          inventoryMovements: (cafeId, input) =>
            monthlyLedgerQuery(cafeId, 'inventory_movements', input),
          recipeStockReceipts: (cafeId, input) =>
            monthlyLedgerQuery(cafeId, 'recipe_stock_receipts', input),
          menuIdentities: (cafeId, input) => {
            const fields = ['mode', 'limit', 'afterId'];
            if (!ownKeys(input, fields) || !fields.every(key => Object.hasOwn(input, key)) ||
                !['all', 'active', 'archived'].includes(input.mode) ||
                !Number.isInteger(input.limit) || input.limit < 1 || input.limit > 21 ||
                (input.afterId !== null && (!validId(input.afterId) ||
                  !input.afterId.startsWith('menu_') || !validId(input.afterId.slice(5))))) {
              const failure = new FirestoreStoreError('invalid-query');
              poison ??= failure;
              throw failure;
            }
            return query(cafeId, 'sales_events', input.limit, {
              includeArchived: true, cursor: input.afterId, menuMode: input.mode,
            });
          },
          historicalSalesOverlap: (cafeId, {start, end}) =>
            query(cafeId, 'sales_events', 1, {
              start, end, cursor: null, afterDate: null, includeArchived: true,
            }),
          salesActivity: (cafeId, input) => monthlyLedgerQuery(cafeId, 'sales_events', input),
          salesEvents: (cafeId, input) => {
            const fields = [
              'start', 'end', 'limit', 'afterDate', 'afterId',
            ];

            const validDate = value => {
              if (typeof value !== 'string' ||
                  !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;

              const parsed = new Date(`${value}T00:00:00.000Z`);

              return Number.isFinite(parsed.getTime()) &&
                parsed.toISOString().slice(0, 10) === value;
            };

            const validRange = value =>
              validDate(value.start) &&
              validDate(value.end) &&
              value.start <= value.end &&
              value.start.slice(0, 7) === value.end.slice(0, 7);

            const validCursor = value =>
              (value.afterDate === null && value.afterId === null) ||
              (validDate(value.afterDate) &&
                value.afterDate >= value.start &&
                value.afterDate <= value.end &&
                typeof value.afterId === 'string' &&
                /^[a-f0-9]{64}$/.test(value.afterId));

            if (!ownKeys(input, fields) ||
                !fields.every(key => Object.hasOwn(input, key)) ||
                !validRange(input) ||
                !validCursor(input) ||
                !Number.isInteger(input.limit) ||
                input.limit < 1 || input.limit > 101) {
              const failure = new FirestoreStoreError('invalid-query');
              poison ??= failure;
              throw failure;
            }

            return query(cafeId, 'sales_events', input.limit, {
              start: input.start,
              end: input.end,
              cursor: input.afterId,
              afterDate: input.afterDate,
              includeArchived: true,
            });
          },
          savedRecipes: (cafeId, input) => {
            if (!ownKeys(input, ['mode', 'limit', 'afterId']) ||
                !['mode', 'limit', 'afterId'].every(key => Object.hasOwn(input, key)) ||
                !['active', 'archived', 'all'].includes(input.mode) ||
                !Number.isInteger(input.limit) || input.limit < 1 || input.limit > 21 ||
                (input.afterId !== null && !recipeId(input.afterId))) {
              const failure = new FirestoreStoreError('invalid-query'); poison ??= failure; throw failure;
            }
            // E2 already includes its one-row look-ahead in limit. Copy the
            // primitive parameters so in-flight caller mutation cannot change
            // response validation or the query's scope/filter/cursor contract.
            return query(cafeId, 'saved_recipes', input.limit,
              {mode: input.mode, afterId: input.afterId});
          },
        });
        try {
          const begin = await rpc('beginTransaction', {options: readOnly
            ? {readOnly: readTime === null ? {} : {readTime}} : {readWrite: {}}});
          if (!ownKeys(begin, ['transaction']) || !validTransaction(begin.transaction)) invalid('invalid-response');
          transaction = begin.transaction;
          ctx.transaction = transaction;
          const result = await callback(tx);
          check();
          if (poison) throw poison;
          if (pendingReads) invalid('pending-reads');
          open = false;
          ctx.readsClosed = true;
          if (readOnly) {
            ctx.rollbackStarted = true;
            await rollback(transaction, metrics);
            check();
            return result;
          }
          const committed = await rpc('commit', {transaction, writes});
          try {
            const results = committed?.writeResults === undefined && !writes.length ? [] : committed?.writeResults;
            if (!ownKeys(committed, ['writeResults', 'commitTime']) || !Array.isArray(results) ||
                results.length !== writes.length) invalid('invalid-response');
            parseTimestamp(committed.commitTime);
            for (let i = 0; i < writes.length; i++) {
              const result = results[i], count = writes[i].updateTransforms?.length ?? 0;
              if (!ownKeys(result, ['updateTime', 'transformResults'])) invalid('invalid-response');
              if (!writes[i].delete || result.updateTime !== undefined) parseTimestamp(result.updateTime);
              if (count) {
                if (!Array.isArray(result.transformResults) || result.transformResults.length !== count) invalid('invalid-response');
                for (const value of result.transformResults) {
                  if (!ownKeys(value, ['timestampValue']) || value.timestampValue === undefined) invalid('invalid-response');
                  parseTimestamp(value.timestampValue);
                }
              } else if (result.transformResults !== undefined && (!Array.isArray(result.transformResults) || result.transformResults.length)) invalid('invalid-response');
            }
          } catch { throw new FirestoreStoreError('invalid-acknowledgement', 'unknown', true); }
          check();
          ctx.committing = false;
          return result;
        } catch (error) {
          open = false;
          ctx.readsClosed = true;
          // Callback errors keep their original type, fields and object identity.
          if (!ctx.committing && !(error instanceof FirestoreStoreError)) {
            ctx.original = error; ctx.originalSet = true;
          }
          if (transaction && ctx.active && !ctx.committing && !error?.outcomeUnknown && !error?.uncertain) {
            ctx.rollbackStarted = true;
            await rollback(transaction, metrics);
          }
          if (aborts.has(error) && ctx.active && attempt + 1 < attempts) {
            check();
            try {
              const jitter = random();
              if (!Number.isFinite(jitter) || jitter < 0 || jitter >= 1) invalid('invalid-backoff');
              await wait(() => sleep(20 + Math.floor(jitter * 80)), Math.max(1, remaining()), expired);
            } catch (failure) {
              if (failure instanceof FirestoreStoreError) throw failure;
              throw new FirestoreStoreError('backoff-failed');
            }
            check(); continue;
          }
          if (aborts.has(error)) throw new FirestoreStoreError('contention-exhausted');
          throw error;
        } finally { open = false; }
      }
    }
    try { return await wait(perform, timeoutMs, expired); }
    catch (error) {
      // A stalled callback may resume long after the aggregate deadline. Start
      // its bounded cleanup here, before returning, never from that late task.
      if (!ctx.active && ctx.transaction && !ctx.committing && !ctx.rollbackStarted &&
          !error?.outcomeUnknown && !error?.uncertain) {
        ctx.rollbackStarted = true;
        await rollback(ctx.transaction, metrics);
      }
      throw error;
    }
    finally {
      ctx.active = false;
      if (metrics) metrics.transactionMs = performance.now() - wall;
    }
  }
  return Object.freeze({projectId, databaseId, runTransaction, timestamp, toTimestamp, deleteValue,
    runReadOnlyTransaction: (callback, readTime = null, metrics) => runTransaction(callback, true, readTime, metrics),
    capabilities: Object.freeze({serverTimestamps: true, deleteFields: true})});
}
