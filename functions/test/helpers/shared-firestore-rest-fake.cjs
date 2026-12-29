'use strict';
const assert = require('node:assert/strict');
const instant = '2026-11-11T00:00:00.123456789Z';
const json = (data, status = 200) => Response.json(data, {status});
const nativeError = (status, code) => json({error: {code: status, status: code, message: 'SYNTHETIC PRIVATE DETAIL'}}, status);

// Independent wire implementation: never imports the adapter or its codec.
function encode(value) {
  if (value === null) return {nullValue: null};
  if (value instanceof Date) return {timestampValue: value.toISOString()};
  if (Array.isArray(value)) return {arrayValue: {values: value.map(encode)}};
  if (typeof value === 'object') return {mapValue: {fields: Object.fromEntries(Object.entries(value).map(([k, v]) => [k, encode(v)]))}};
  if (typeof value === 'number') return Number.isInteger(value) ? {integerValue: String(value)} : {doubleValue: value};
  return {[typeof value === 'boolean' ? 'booleanValue' : 'stringValue']: value};
}
function decode(value) {
  assert.equal(Object.keys(value).length, 1);
  if ('integerValue' in value) return Number(value.integerValue);
  if ('timestampValue' in value) return new Date(value.timestampValue);
  if ('mapValue' in value) return Object.fromEntries(Object.entries(value.mapValue.fields ?? {}).map(([k, v]) => [k, decode(v)]));
  if ('arrayValue' in value) return (value.arrayValue.values ?? []).map(decode);
  return Object.values(value)[0];
}
function literal(path) {
  assert.match(path, /^`(?:[^`\\]|\\[`\\])+`$/);
  return path.slice(1, -1).replace(/\\([`\\])/g, '$1');
}
function createRestFake(seed = {}, projectId = 'velora-spark-test') {
  const root = `projects/${projectId}/databases/(default)/documents`;
  let records = structuredClone(seed), revision = 0, serial = 0;
  const transactions = new Map(), calls = [], hooks = {}, commitModes = [];
  const readSnapshots = new Map();
  const snapshot = () => structuredClone(records);
  const replace = (path, value) => { if (value === undefined) delete records[path]; else records[path] = structuredClone(value); revision++; };
  const resource = path => `${root}/${path}`;
  const doc = (path, data) => ({name: resource(path), fields: encode(data).mapValue.fields,
    createTime: instant, updateTime: instant});
  const relative = name => { assert.ok(name.startsWith(root + '/')); return name.slice(root.length + 1); };
  async function transport(url, options) {
    const parsed = new URL(url);
    assert.equal(parsed.origin, 'https://firestore.googleapis.com');
    assert.equal(options.method, 'POST');
    assert.equal(options.redirect, 'error');
    assert.equal(options.headers.authorization, 'Bearer synthetic-access');
    assert.equal(options.headers['content-type'], 'application/json');
    const method = parsed.pathname.slice(parsed.pathname.lastIndexOf(':') + 1);
    const body = JSON.parse(options.body);
    const call = {method, url, body}; calls.push(call);
    if (hooks[method]) {
      const response = await hooks[method](call);
      if (response !== undefined) return response;
    }
    if (method === 'beginTransaction') {
      assert.equal(parsed.pathname, `/v1/${root}:beginTransaction`);
      const readOnly = Object.hasOwn(body.options ?? {}, 'readOnly');
      const readTime = body.options?.readOnly?.readTime;
      if (readTime !== undefined) {
        assert.equal(new Date(readTime).toISOString(), readTime);
      }
      assert.deepEqual(body, {options: readOnly
        ? {readOnly: readTime === undefined ? {} : {readTime}} : {readWrite: {}}});
      const transaction = Buffer.from(`synthetic-tx-${++serial}`).toString('base64');
      if (readTime !== undefined && !readSnapshots.has(readTime)) readSnapshots.set(readTime, snapshot());
      transactions.set(transaction, {records: readSnapshots.get(readTime) ?? snapshot(), revision, readOnly,
        readTime});
      return json({transaction});
    }
    assert.equal(typeof body.transaction, 'string');
    const tx = transactions.get(body.transaction);
    assert.ok(tx, 'all RPCs must use the exact live transaction');
    if (method === 'rollback') {
      assert.equal(parsed.pathname, `/v1/${root}:rollback`);
      transactions.delete(body.transaction); return json({});
    }
    if (method === 'batchGet') {
      assert.equal(parsed.pathname, `/v1/${root}:batchGet`);
      assert.deepEqual(Object.keys(body).sort(), ['documents', 'transaction']);
      assert.ok(body.documents.length >= 1 && body.documents.length <= 100);
      assert.equal(new Set(body.documents).size, body.documents.length);
      return json(body.documents.toReversed().map(full => {
        const path = relative(full);
        return {...(Object.hasOwn(tx.records, path) ? {found: doc(path, tx.records[path])} : {missing: resource(path)}),
          readTime: instant};
      }));
    }
    if (method === 'runQuery') {
      assert.deepEqual(Object.keys(body).sort(), ['structuredQuery', 'transaction']);
      const match = parsed.pathname.match(/\/documents\/cafes\/([^/]+):runQuery$/);
      const importMatch = parsed.pathname.match(/\/documents\/cafes\/([^/]+)\/dataset_imports\/([a-f0-9]{64}):runQuery$/);
      const q = body.structuredQuery;

      if (q.from?.[0]?.collectionId === 'sales_events' && q.where?.fieldFilter) {
        assert.ok(match, 'Menu queries must use the workspace parent');
        assert.deepEqual(q.from, [{collectionId: 'sales_events'}]);
        assert.deepEqual(q.orderBy, [{field: {fieldPath: '__name__'}, direction: 'ASCENDING'}]);
        assert.ok(Number.isInteger(q.limit) && q.limit >= 1 && q.limit <= 21);
        const {field, op, value} = q.where.fieldFilter;
        const fieldPath = field.fieldPath;
        assert.equal(op, 'EQUAL');
        assert.ok(fieldPath === 'type' && value.stringValue === 'menu_identity' ||
          fieldPath === 'menuState' && ['active', 'archived'].includes(value.stringValue));

        const prefix = `cafes/${decodeURIComponent(match[1])}/sales_events/`;
        const compare = (a, b) => Buffer.compare(Buffer.from(a), Buffer.from(b));
        let after = '';
        if (q.startAt) {
          const reference = q.startAt.values[0].referenceValue;
          assert.deepEqual(q.startAt, {values: [{referenceValue: reference}], before: false});
          after = relative(reference);
          assert.ok(after.startsWith(prefix + 'menu_') && !after.slice(prefix.length).includes('/'));
        }
        const rows = Object.entries(tx.records).filter(([path, data]) =>
          path.startsWith(prefix) && !path.slice(prefix.length).includes('/') &&
          data[fieldPath] === value.stringValue && compare(path, after) > 0);
        rows.sort(([a], [b]) => compare(a, b));
        return json(rows.slice(0, q.limit).map(([path, data]) => ({document: doc(path, data), readTime: instant})));
      }

      // Native monthly sales query qualification.
      // Keep all existing non-sales query assertions unchanged.
      if (q.from?.[0]?.collectionId === 'sales_events') {
        assert.ok(match, 'Sales must use the workspace parent');
        assert.deepEqual(q.from, [{collectionId: 'sales_events'}]);

        assert.deepEqual(q.orderBy, [
          {field: {fieldPath: 'businessDate'}, direction: 'ASCENDING'},
          {field: {fieldPath: '__name__'}, direction: 'ASCENDING'},
        ]);

        assert.ok(Number.isInteger(q.limit));
        assert.ok(q.limit >= 1 && q.limit <= 101);

        const cafeId = decodeURIComponent(match[1]);
        const prefix = `cafes/${cafeId}/sales_events/`;

        const composite = q.where?.compositeFilter;
        assert.equal(composite?.op, 'AND');
        assert.equal(composite?.filters?.length, 2);

        const filters = composite.filters.map(
          filter => filter.fieldFilter);

        for (const filter of filters) {
          assert.equal(filter.field.fieldPath, 'businessDate');
          assert.match(filter.value.stringValue, /^\d{4}-\d{2}-\d{2}$/);
        }

        const lower = filters.find(
          filter => filter.op === 'GREATER_THAN_OR_EQUAL');

        const upper = filters.find(
          filter => filter.op === 'LESS_THAN_OR_EQUAL');

        assert.ok(lower && upper);

        const start = lower.value.stringValue;
        const end = upper.value.stringValue;

        assert.ok(start <= end);
        // The write-transaction overlap probe deliberately spans months.
        if (q.limit !== 1 && tx.readTime === undefined) {
          assert.equal(start.slice(0, 7), end.slice(0, 7));
        }

        const compare = (a, b) =>
          Buffer.compare(Buffer.from(a), Buffer.from(b));

        let rows = Object.entries(tx.records).filter(
          ([path, data]) =>
            path.startsWith(prefix) &&
            !path.slice(prefix.length).includes('/') &&
            typeof data.businessDate === 'string' &&
            data.businessDate >= start &&
            data.businessDate <= end
        );

        rows.sort(([a, x], [b, y]) =>
          compare(x.businessDate, y.businessDate) ||
          compare(a, b)
        );

        if (q.startAt) {
          assert.equal(q.startAt.before, false);
          assert.equal(q.startAt.values.length, 2);

          const date = q.startAt.values[0].stringValue;
          const cursor = q.startAt.values[1].referenceValue;

          assert.ok(date >= start && date <= end);
          assert.ok(cursor.startsWith(resource(prefix)));

          assert.match(
            cursor.slice(resource(prefix).length),
            /^[a-f0-9]{64}$/
          );

          rows = rows.filter(([path, data]) =>
            data.businessDate > date ||
            (data.businessDate === date &&
             compare(resource(path), cursor) > 0)
          );
        }

        rows = rows.slice(0, q.limit);

        return json(rows.length
          ? rows.map(([path, data]) => ({
              document: doc(path, data),
              readTime: instant,
            }))
          : [{readTime: instant}]);
      }

      assert.deepEqual(q.orderBy, [{field: {fieldPath: '__name__'}, direction: 'ASCENDING'}]);
      assert.equal(q.from.length, 1);
      assert.deepEqual(Object.keys(q.from[0]), ['collectionId']);
      const collection = q.from[0].collectionId;
      const invitations = collection === 'workspace_invitations';
      assert.ok(invitations ? parsed.pathname === `/v1/${root}:runQuery` :
        collection === 'rows' ? importMatch : match);
      const cafeId = (match ?? importMatch) && decodeURIComponent((match ?? importMatch)[1]);
      assert.ok(['members', 'inventory', 'saved_recipes', 'workspace_invitations',
        'dataset_source_records', 'dataset_imports', 'rows'].includes(collection));
      assert.ok(Number.isInteger(q.limit) && q.limit > 0 && q.limit <= 101);
      if (collection === 'saved_recipes') assert.ok(q.limit <= 21);
      const prefix = invitations ? `${collection}/` : importMatch
        ? `cafes/${cafeId}/dataset_imports/${importMatch[2]}/rows/`
        : `cafes/${cafeId}/${collection}/`;
      let rows = Object.entries(tx.records).filter(([path]) => path.startsWith(prefix) && !path.slice(prefix.length).includes('/'));
      if (q.where) {
        if (invitations) {
          const filters = q.where.compositeFilter?.filters ?? [q.where];
          if (q.where.compositeFilter) {
            assert.equal(q.where.compositeFilter.op, 'AND');
            assert.deepEqual(filters.map(filter => filter.fieldFilter.field.fieldPath), ['cafeId', 'email', 'status']);
          } else {
            assert.equal(filters[0].fieldFilter.field.fieldPath, 'cafeId');
          }
          for (const {fieldFilter: {field, op, value}} of filters) {
            assert.equal(op, 'EQUAL');
            rows = rows.filter(([, data]) => data[field.fieldPath] === value.stringValue);
          }
        } else if (collection === 'dataset_source_records') {
          const {field, op, value} = q.where.fieldFilter;
          assert.equal(field.fieldPath, 'externalId');
          assert.equal(op, 'IN');
          const ids = value.arrayValue.values.map(entry => entry.stringValue);
          assert.ok(ids.length > 0 && ids.length <= 25);
          rows = rows.filter(([, data]) => ids.includes(data.externalId));
        } else if (collection === 'members') {
          assert.deepEqual(q.where, {fieldFilter: {field: {fieldPath: 'role'}, op: 'EQUAL', value: {stringValue: 'staff'}}});
          rows = rows.filter(([, data]) => data.role === 'staff');
        } else {
          assert.ok(collection === 'saved_recipes');
          const archived = q.where.fieldFilter?.value?.booleanValue;
          assert.equal(typeof archived, 'boolean');
          assert.deepEqual(q.where, {fieldFilter: {field: {fieldPath: 'isArchived'}, op: 'EQUAL', value: {booleanValue: archived}}});
          rows = rows.filter(([, data]) => data.isArchived === archived);
        }
      }
      rows.sort(([a], [b]) => Buffer.compare(Buffer.from(a), Buffer.from(b)));
      if (q.startAt) {
        assert.equal(q.startAt.before, false);
        assert.equal(q.startAt.values.length, 1);
        const cursor = q.startAt.values[0].referenceValue;
        assert.ok(cursor.startsWith(resource(prefix)));
        if (collection === 'saved_recipes') assert.match(cursor.slice(resource(prefix).length), /^recipe_[a-f0-9]{64}$/);
        rows = rows.filter(([path]) => Buffer.compare(Buffer.from(resource(path)), Buffer.from(cursor)) > 0);
      }
      rows = rows.slice(0, q.limit);
      return json(rows.length ? rows.map(([path, data]) => ({document: doc(path, data), readTime: instant})) : [{readTime: instant}]);
    }
    assert.equal(method, 'commit');
    assert.equal(tx.readOnly, false, 'read-only transactions must never commit');
    assert.equal(parsed.pathname, `/v1/${root}:commit`);
    assert.deepEqual(Object.keys(body).sort(), ['transaction', 'writes']);
    const mode = commitModes.shift();
    if (mode === 'abort' || tx.revision !== revision) return nativeError(409, 'ABORTED');
    if (mode === 'lost') throw Error('SYNTHETIC LOST RESPONSE');
    if (mode === 'reject') return nativeError(403, 'PERMISSION_DENIED');
    const draft = structuredClone(records), results = [];
    for (const write of body.writes) {
      if (write.delete) {
        assert.deepEqual(write.currentDocument, {exists: true});
        const path = relative(write.delete);
        if (!Object.hasOwn(draft, path)) return nativeError(400, 'FAILED_PRECONDITION');
        delete draft[path]; results.push({}); continue;
      }
      assert.ok(write.update);
      const path = relative(write.update.name), exists = Object.hasOwn(draft, path);
      if (write.currentDocument?.exists === false && exists) return nativeError(409, 'ALREADY_EXISTS');
      if (write.currentDocument?.exists === true && !exists) return nativeError(400, 'FAILED_PRECONDITION');
      const fields = write.update.fields;
      const target = write.updateMask ? {...draft[path]} : {};
      if (write.updateMask) {
        assert.deepEqual(write.currentDocument, {exists: true});
        for (const mask of write.updateMask.fieldPaths) {
          const key = literal(mask);
          if (Object.hasOwn(fields, key)) Object.defineProperty(target, key, {value: decode(fields[key]), enumerable: true, configurable: true, writable: true});
          else delete target[key];
        }
        for (const key of Object.keys(fields)) assert.ok(write.updateMask.fieldPaths.includes('`' + key.replaceAll('\\', '\\\\').replaceAll('`', '\\`') + '`'));
      } else {
        for (const [key, value] of Object.entries(fields)) Object.defineProperty(target, key, {value: decode(value), enumerable: true, configurable: true, writable: true});
      }
      const transforms = [];
      for (const transform of write.updateTransforms ?? []) {
        assert.equal(transform.setToServerValue, 'REQUEST_TIME');
        assert.equal(Object.keys(transform).length, 2);
        const key = literal(transform.fieldPath);
        assert.equal(Object.hasOwn(fields, key), false);
        assert.equal(write.updateMask?.fieldPaths.includes(transform.fieldPath) ?? false, false);
        Object.defineProperty(target, key, {value: new Date(instant), enumerable: true, configurable: true, writable: true});
        transforms.push({timestampValue: instant});
      }
      draft[path] = target;
      results.push({updateTime: instant, ...(transforms.length ? {transformResults: transforms} : {})});
    }
    records = draft;
    if (body.writes.length) revision++;
    transactions.delete(body.transaction);
    if (mode === 'applied-lost') throw Error('SYNTHETIC LOST RESPONSE');
    if (mode === 'malformed') return json({commitTime: 'not-a-time', writeResults: results});
    if (mode === 'bad-transform') return json({commitTime: instant,
      writeResults: results.map(row => ({...row, transformResults: []}))});
    return json({commitTime: instant, ...(results.length ? {writeResults: results} : {})});
  }
  return {transport, calls, hooks, commitModes, snapshot, replace, doc, resource, json, nativeError, instant};
}
module.exports = {createRestFake};
