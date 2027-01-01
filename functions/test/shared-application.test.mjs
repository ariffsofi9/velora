import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash, generateKeyPairSync, sign, X509Certificate} from 'node:crypto';
import {createApplication} from '../backend/application.mjs';
import {createPreAuthSettlement} from '../backend/pre-auth-settlement.mjs';
import {CERTIFICATE_URL, OAUTH_URL} from '../backend/google-http.mjs';
import {createWorkloadAccessToken} from '../backend/workload-access-token.mjs';
import {createRealWorkerAccess, REAL_PROJECT_ID} from '../backend/backend-errors.mjs';
import {createRestFake} from './helpers/shared-firestore-rest-fake.cjs';
import {registerHooks} from 'node:module';

globalThis.fetch = () => { throw Error('Unexpected network'); };
const projectId = 'velora-spark-test', initial = Date.UTC(2026, 10, 11);
const publicOrigin = 'https://backend.invalid', origin = 'https://frontend.invalid';
const pair = generateKeyPairSync('rsa', {modulusLength: 2048});
// Generated in memory, independently signed X509 fixture. No secret files or
// external crypto command; this is a synthetic key, never a live credential.
function der(tag, ...values) {
  const data = Buffer.concat(values.map(value => Buffer.from(value)));
  let hex = data.length.toString(16); if (hex.length % 2) hex = `0${hex}`;
  const bytes = Buffer.from(hex, 'hex');
  return Buffer.concat([Buffer.from([tag]), data.length < 128 ? Buffer.from([data.length]) :
    Buffer.concat([Buffer.from([128 + bytes.length]), bytes]), data]);
}
const algorithm = der(0x30, der(6, Buffer.from('2a864886f70d01010b', 'hex')), der(5, []));
const name = der(0x30, der(0x31, der(0x30, der(6, [0x55, 4, 3]), der(0x0c, Buffer.from('SYNTHETIC S534')))));
const utc = time => der(0x17, Buffer.from(new Date(time).toISOString().replace(/[-:T]/g, '').slice(2, 14) + 'Z'));
function syntheticCertificate(clock) {
  const tbs = der(0x30, der(0xa0, der(2, [2])), der(2, [1]), algorithm, name,
    der(0x30, utc(clock - 86400000), utc(clock + 172800000)), name,
    pair.publicKey.export({format: 'der', type: 'spki'}));
  const certificate = der(0x30, tbs, algorithm, der(3, [0], sign('sha256', tbs, pair.privateKey)));
  const pem = `-----BEGIN CERTIFICATE-----\n${certificate.toString('base64').match(/.{1,64}/g).join('\n')}\n-----END CERTIFICATE-----\n`;
  assert.equal(new X509Certificate(pem).verify(pair.publicKey), true);
  return pem;
}
const pem = syntheticCertificate(initial);

function records(generation, inventoryQuantity = 5) {
  const seed = {'cafes/cafe': {ownerUid: 'owner', status: 'active', schemaVersion: 1,
    name: 'Example Bakery', businessType: 'Bakery'},
    'cafes/cafe/inventory/item': {cafeId: 'cafe', name: 'Rice', category: 'Dry', quantity: inventoryQuantity, unit: 'kg',
      version: 1, schemaVersion: 1, expiryDate: new Date('2030-01-02T00:00:00Z')}};
  for (const uid of ['owner', 'staff']) {
    const link = {uid, cafeId: 'cafe', status: 'active', schemaVersion: 1, membershipGeneration: generation,
      createdAt: new Date(initial), updatedAt: new Date(initial)};
    seed[`user_cafe_memberships/${uid}`] = link;
    seed[`cafes/cafe/members/${uid}`] = {...link, role: uid};
  }
  for (const uid of ['owner', 'staff', 'joiner']) seed[`users/${uid}`] = {
    username: uid, role: 'owner', email: `${uid}@example.test`, photoUrl: '',
    createdAt: new Date(initial), updatedAt: new Date(initial),
  };
  return seed;
}
function fixture({generation = 0, real = false, operation, clockStart = initial, ...overrides} = {}) {
  const projectId = real ? REAL_PROJECT_ID : 'velora-spark-test';
  let time = clockStart;
  const fixturePem = clockStart === initial ? pem : syntheticCertificate(clockStart);
  const seed = records(generation, operation === 'lifecycle' ? 0 : 5);
  const fake = createRestFake(seed, projectId), wireCalls = [], accounts = Object.fromEntries(
    ['owner', 'staff', 'joiner', 'outsider'].map(uid => [uid, {localId: uid, email: `${uid}@example.test`,
      emailVerified: true, disabled: false, validSince: String(clockStart / 1000 - 1)}]));
  const hooks = {};
  const transport = async (url, options) => {
    wireCalls.push({url, body: options.body});
    if (hooks.transport) { const result = await hooks.transport(url, options); if (result !== undefined) return result; }
    if (url === CERTIFICATE_URL) return Response.json({synthetic: fixturePem}, {headers: {'cache-control': 'max-age=3600'}});
    if (url === OAUTH_URL) {
      const assertion = new URLSearchParams(options.body).get('assertion');
      assert.equal(JSON.parse(Buffer.from(assertion.split('.')[1], 'base64url')).iss, `synthetic@${projectId}.iam.gserviceaccount.com`);
      return Response.json({token_type: 'Bearer', access_token: 'synthetic-access', expires_in: 3600});
    }
    if (url === `https://identitytoolkit.googleapis.com/v1/projects/${projectId}/accounts:lookup`) {
      assert.equal(options.headers.authorization, 'Bearer synthetic-access');
      const input = JSON.parse(options.body);
      if (input.email) return Response.json({users: Object.values(accounts).filter(user => user.email === input.email[0])});
      return Response.json({users: input.localId.map(uid => accounts[uid]).filter(Boolean)});
    }
    return fake.transport(url, options);
  };
  const config = {projectId, publicOrigin, allowedOrigins: [origin], transport, now: () => time,
    credential: {projectId, email: `synthetic@${projectId}.iam.gserviceaccount.com`,
      sign: async bytes => sign('RSA-SHA256', bytes, pair.privateKey)}, ...overrides};
  if (real) {
    delete config.credential;
    const acquire = Object.assign(async () => {
      hooks.onTokenSourceCall?.();
      return {access_token: 'synthetic-access', token_type: 'Bearer', expires_in: 300};
    }, {projectId});
    config.admission = {projectId, acquire: async () => ({
      ...(overrides.enableSavedRecipes ? {preAuth: createPreAuthSettlement()} : {}),
      attribute: async () => true, finish: async () => {},
    })};
    config.realWorker = createRealWorkerAccess({projectId, acquire, admission: config.admission});
    config.createRealAccessToken = createWorkloadAccessToken;
  }
  const app = createApplication(config);
  const token = (uid = 'owner', changes = {}) => {
    const head = Buffer.from(JSON.stringify({alg: 'RS256', kid: 'synthetic', typ: 'JWT'})).toString('base64url');
    const body = Buffer.from(JSON.stringify({sub: uid, aud: projectId, iss: `https://securetoken.google.com/${projectId}`,
      iat: clockStart / 1000, auth_time: clockStart / 1000, exp: clockStart / 1000 + 3600,
      email: `${uid}@example.test`, email_verified: true, ...changes})).toString('base64url');
    return `${head}.${body}.${sign('RSA-SHA256', Buffer.from(`${head}.${body}`), pair.privateKey).toString('base64url')}`;
  };
  const call = async (path, data, {uid = 'owner', bearer = token(uid), from = origin, method = 'POST', raw, headers = {}, inspectHeaders} = {}) => {
    const response = await app.fetch(new Request(publicOrigin + path, {method,
      headers: {'content-type': 'application/json', ...(bearer === null ? {} : {authorization: `Bearer ${bearer}`}),
        ...(from === null ? {} : {origin: from}), ...headers},
      ...(['POST', 'PUT', 'PATCH'].includes(method) ? {body: raw ?? JSON.stringify(data ?? {})} : {})}));
    assert.equal(response.headers.get('cache-control'), 'no-store');
    assert.equal(response.headers.get('access-control-allow-origin'), from === origin ? origin : null);
    inspectHeaders?.(response.headers);
    return {status: response.status, body: response.status === 204 ? null : await response.json()};
  };
  return {fake, wireCalls, accounts, hooks, config, app, token, call,
    context: {expectedCafeId: 'cafe', expectedMembershipGeneration: generation}, advance: ms => { time += ms; }};
}
const createData = {idempotencyKey: 'create-request-0001', name: 'Rice', category: 'Dry', quantity: 2,
  unit: 'kg', expiryDate: '2030-01-02T00:00:00.000Z'};
const updateData = {idempotencyKey: 'update-request-0001', itemId: 'item', expectedVersion: 1, name: 'New rice'};
const stockData = {idempotencyKey: 'stock-request-0001', itemId: 'item', expectedVersion: 1, direction: 'in', quantity: 2, reason: 'Delivery'};
const lifecycleData = {idempotencyKey: 'archive-request-0001', itemId: 'item', expectedVersion: 1, action: 'archive'};
const invitationData = {email: 'joiner@example.test', requestId: 'request_123456789'};
const operations = [['create', createData], ['update', updateData], ['adjust-stock', stockData], ['lifecycle', lifecycleData]];
const commits = f => f.fake.calls.filter(call => call.method === 'commit');
const invite = f => f.call('/staff/create', {...f.context, ...invitationData});

test('isolated Cook Now uses one native-format commit and read-only reconciliation', async () => {
  const f = fixture({enableRecipeStockOut: true});
  const route = '/inventory/recipe-stock-out';
  const original = f.fake.snapshot()['cafes/cafe/inventory/item'];
  const ingredients = Array.from({length: 10}, (_, index) => {
    const itemId = `recipe-item-${index}`;
    f.fake.replace(`cafes/cafe/inventory/${itemId}`, original);
    return {expectedVersion: 1, itemId, quantity: 250, unit: 'g'};
  });
  const data = {...f.context, idempotencyKey: 'recipe-operation-0001', portions: 2,
    ingredients: JSON.stringify(ingredients),
    requirements: JSON.stringify(ingredients.map(() => ({quantity: '0.125', unit: 'kg'})))};
  const response = await f.call(route, data, {uid: 'staff'});
  assert.equal(response.status, 200);
  assert.deepEqual(response.body.results, ingredients.map(({itemId, quantity, unit}) =>
    ({itemId, quantity, unit, version: 2, resultingQuantity: 4750})));
  assert.equal(commits(f).length, 1);
  assert.equal(commits(f)[0].body.writes.length, 31);
  const observed = await f.call('/inventory/reconcile',
    {operation: 'recipe-stock-out', request: data}, {uid: 'staff'});
  assert.deepEqual(observed.body, {state: 'committed', result: response.body});
  assert.equal(commits(f).filter(call => call.body.writes.length > 0).length, 1);
  assert.equal((await fixture().call(route, data)).status, 404);
  assert.throws(() => fixture({real: true, enableRecipeStockOut: true}));
});

test('REAL Cook Now requires an explicit Worker mode and an exact synthetic episode', async () => {
  const route = '/inventory/recipe-stock-out', reconcile = '/inventory/reconcile';
  const cafeId = 'cook-now-20j-a', owner = 'cook-now-20j-owner-a', staff = 'cook-now-20j-staff-a';
  const itemId = 'cook-now-20j-item-01';
  const data = {expectedCafeId: cafeId, expectedMembershipGeneration: 1,
    idempotencyKey: 'recipe-operation-20j', portions: 2,
    ingredients: JSON.stringify([{itemId, expectedVersion: 1, quantity: 500, unit: 'g'}]),
    requirements: JSON.stringify([{quantity: '0.25', unit: 'kg'}])};
  assert.equal((await fixture({real: true}).call(route, data)).status, 404);
  assert.throws(() => fixture({real: true, recipeQualification: 'true'}));
  assert.throws(() => fixture({recipeQualification: 'deduct'}));
  function qualify(mode) {
    const f = fixture({real: true, recipeQualification: mode, enableLocalFrontend: true});
    f.fake.replace(`cafes/${cafeId}`, {...f.fake.snapshot()['cafes/cafe'], ownerUid: owner});
    f.fake.replace(`cafes/${cafeId}/inventory/${itemId}`,
      {...f.fake.snapshot()['cafes/cafe/inventory/item'], cafeId});
    for (const [uid, role] of [[owner, 'owner'], [staff, 'staff']]) {
      f.accounts[uid] = {...f.accounts[role], localId: uid, email: `${uid}@example.test`};
      const link = {...f.fake.snapshot()[`user_cafe_memberships/${role}`], uid, cafeId, membershipGeneration: 1};
      f.fake.replace(`user_cafe_memberships/${uid}`, link);
      f.fake.replace(`cafes/${cafeId}/members/${uid}`, {...link, role});
    }
    return f;
  }
  const f = qualify('deduct');
  const preflight = (app, path, origin) => app.fetch(new Request(publicOrigin + path, {
    method: 'OPTIONS', headers: {origin, 'access-control-request-method': 'POST',
      'access-control-request-headers': 'authorization, content-type'},
  }));
  assert.equal((await preflight(f.app, route, 'http://localhost:58561')).status, 204);
  assert.equal((await preflight(f.app, route, 'http://localhost:58562')).status, 403);
  assert.equal((await f.call(route, data)).status, 403);
  assert.equal((await f.call(route, {...data, expectedCafeId: 'cook-now-20j-b'}, {uid: staff})).status, 403);
  assert.equal((await f.call(route, {...data, ingredients: data.ingredients.replace(itemId, 'item')}, {uid: staff})).status, 403);
  assert.equal(f.fake.calls.length, 0);
  const cooked = await f.call(route, data, {uid: staff});
  assert.equal(cooked.status, 200);
  assert.deepEqual(cooked.body.results, [{itemId, quantity: 500, unit: 'g', version: 2, resultingQuantity: 4500}]);
  assert.equal(commits(f).filter(call => call.body.writes.length).length, 1);
  assert.equal((await f.call(route, data, {uid: staff})).body.adjusted, false);
  assert.equal(commits(f).filter(call => call.body.writes.length).length, 1);
  const observation = qualify('observe');
  assert.equal((await preflight(observation.app, route, 'http://localhost:58561')).status, 404);
  assert.equal((await preflight(observation.app, reconcile, 'http://localhost:58561')).status, 204);
  for (const [path, doc] of Object.entries(f.fake.snapshot())) observation.fake.replace(path, doc);
  assert.equal((await observation.call(route, data, {uid: staff})).status, 404);
  const request = {operation: 'recipe-stock-out', request: data};
  assert.equal((await observation.call(reconcile, request, {uid: owner})).body.state, 'unknown');
  assert.deepEqual((await observation.call(reconcile, request, {uid: staff})).body,
    {state: 'committed', result: cooked.body});
  assert.equal(commits(observation).filter(call => call.body.writes.length).length, 0);
});

const savedInput = (context, key = 'saved-composed-request-0001') => ({...context, idempotencyKey: key,
  recipe: {title: 'Rice meal', ingredients: [{itemId: 'item', quantity: 0.125, unit: 'kg'}],
    steps: ['Cook safely.'], whyRecommended: 'Uses rice.'},
  attribution: {kind: 'unspecified', provider: null, ticketId: null}});

test('REAL Cook Now matches the reported four-item stock plan, atomically and with receipt-only recovery', async () => {
  const f = fixture({real: true, recipeQualification: 'production'});
  const prefix = 'cafes/cafe/inventory/';
  const original = f.fake.snapshot()[prefix + 'item'];
  const items = [['espresso', 100, 'ml', 50, '0.05', 'L'],
    ['milk', 2500, 'ml', 200, '0.2', 'L'],
    ['banana', 10, 'pcs', 1, '1', 'pcs'],
    ['strawberries', 1700, 'g', 100, '0.1', 'kg']];
  for (const [id, quantity, unit] of items) {
    f.fake.replace(prefix + id, {...original, quantity, unit, version: 2});
  }
  const ingredients = items.map(([itemId,,unit,quantity]) => ({itemId, unit, quantity, expectedVersion: 2}));
  const data = {...f.context, idempotencyKey: 'recipe-cook-four-items', portions: 1,
    ingredients: JSON.stringify(ingredients),
    requirements: JSON.stringify(items.map((row) => ({quantity: row[4], unit: row[5]})))};
  const route = '/inventory/recipe-stock-out';
  const writes = () => commits(f).filter(call => call.body.writes.length);
  const observe = () => f.call('/inventory/reconcile', {operation: 'recipe-stock-out', request: data});

  const berry = f.fake.snapshot()[prefix + 'strawberries'];
  f.fake.replace(prefix + 'strawberries', {...berry, quantity: 99});
  const before = f.fake.snapshot();
  assert.equal((await f.call(route, data)).status, 409);
  assert.deepEqual(f.fake.snapshot(), before);
  assert.equal(writes().length, 0);
  assert.deepEqual((await observe()).body, {state: 'unknown'});

  f.fake.replace(prefix + 'strawberries', berry);
  const result = await f.call(route, data);
  assert.equal(result.status, 200);
  assert.deepEqual(result.body.results.map(x => x.resultingQuantity), [50, 2300, 9, 1600]);
  assert.equal(writes().length, 1);
  assert.equal(writes()[0].body.writes.length, 13);
  assert.deepEqual((await observe()).body, {state: 'committed', result: result.body});
  assert.equal((await f.call(route, data)).body.adjusted, false);
  assert.equal(writes().length, 1);
});

test('REAL Worker Cook Now production mode commits and rolls back to receipt observation', async t => {
  const hook = registerHooks({resolve(specifier, context, next) {
    return specifier === 'cloudflare:workers' ? {shortCircuit: true,
      url: 'data:text/javascript,export class DurableObject {} export class WorkerEntrypoint {}'} : next(specifier, context);
  }});
  let worker;
  try { worker = (await import('../runtime/worker-entry.mjs')).default; } finally { hook.deregister(); }
  const f = fixture({real: true, generation: 1});
  t.mock.method(Date, 'now', () => initial);
  t.mock.method(globalThis, 'fetch', (url, options) => {
    assert.equal(options.redirect, 'manual');
    return f.config.transport(url, {...options, redirect: 'error'});
  });
  const stub = {reserve: () => crypto.randomUUID(), claim: () => true,
    attribute: () => true, finish: () => true};
  const origin = 'https://rest-api.velora-smart-inventory.workers.dev';
  const env = {VELORA_ENVIRONMENT: 'real', VELORA_FIREBASE_PROJECT: REAL_PROJECT_ID,
    VELORA_PUBLIC_ORIGIN: origin, VELORA_ENABLE_LOCAL_FRONTEND: 'true',
    ADMISSION: {idFromName: name => name, get: () => stub},
    VELORA_GOOGLE_TOKEN_SOURCE: {acquire: () => ({projectId: REAL_PROJECT_ID,
      access_token: 'synthetic-access', token_type: 'Bearer', expires_in: 300})}};
  const route = '/inventory/recipe-stock-out', reconcile = '/inventory/reconcile';
  async function send(path, data, {uid = 'owner', mode, from, verified = true} = {}) {
    const work = [];
    const response = await worker.fetch(new Request(origin + path, {method: 'POST',
      headers: {authorization: 'Bearer ' + f.token(uid, {email_verified: verified}),
        'content-type': 'application/json', ...(from ? {origin: from} : {})},
      body: JSON.stringify(data)}), {...env, VELORA_COOK_NOW_QUALIFICATION: mode},
    {waitUntil: promise => work.push(promise)});
    await Promise.all(work);
    return {status: response.status, body: await response.json()};
  }
  const item = 'cafes/cafe/inventory/item';
  const original = f.fake.snapshot()[item];
  const ingredients = Array.from({length: 10}, (_, i) => {
    const itemId = i === 0 ? 'item' : `cook-fixture-${i}`;
    f.fake.replace(`cafes/cafe/inventory/${itemId}`, original);
    return {itemId, expectedVersion: 1, quantity: 1, unit: 'kg'};
  });
  const data = {...f.context, portions: 2, idempotencyKey: 'production-cook-fixture',
    ingredients: JSON.stringify(ingredients),
    requirements: JSON.stringify(ingredients.map(() => ({quantity: '0.5', unit: 'kg'})))};
  const mode = 'production';
  const writeCommits = () => commits(f).filter(call => call.body.writes.length);
  assert.equal((await send(route, data)).status, 404);
  assert.equal((await send(route, data, {mode: 'deduct'})).status, 403);
  assert.equal((await send(route, data, {mode, from: 'http://localhost:58561'})).status, 403);
  assert.equal((await send(route, data, {mode, uid: 'outsider'})).status, 403);
  assert.equal((await send(route, {...data, expectedCafeId: 'other'}, {mode})).status, 409);
  f.accounts.staff.emailVerified = false;
  assert.equal((await send(route, data, {
    mode, uid: 'staff', verified: false,
  })).status, 401);
  assert.equal(writeCommits().length, 0);
  f.accounts.staff.emailVerified = true;
  assert.equal((await send(route, {
    ...data, expectedCafeId: 'other',
  }, {mode, verified: false})).status, 401);
  assert.equal(writeCommits().length, 0);
  const duplicate = [...ingredients.slice(0, -1), ingredients[0]];
  assert.equal((await send(route, {...data, ingredients: JSON.stringify(duplicate)}, {mode})).status, 400);
  const lastItem = 'cafes/cafe/inventory/cook-fixture-9';
  f.fake.replace(lastItem, {...original, expiryDate: new Date('2020-01-01T00:00:00Z')});
  assert.equal((await send(route, data, {mode})).status, 409);
  assert.equal(writeCommits().length, 0);
  assert.deepEqual(f.fake.snapshot()[item], original);
  f.fake.replace(lastItem, original);
  const owner = await send(route, data, {mode, from: origin});
  assert.equal(owner.status, 200, JSON.stringify(owner.body));
  assert.equal(writeCommits()[0].body.writes.length, 31);
  assert.deepEqual((await send(reconcile, {
    operation: 'recipe-stock-out', request: data,
  }, {mode: 'production-observe'})).body,
  {state: 'committed', result: owner.body});
  assert.equal(writeCommits().length, 1);
  assert.equal((await send(route, data, {mode})).body.adjusted, false);
  assert.equal((await send(route, data, {mode, uid: 'staff'})).status, 409);
  assert.equal(writeCommits().length, 1);
  const staffData = {...data, ingredients: JSON.stringify(ingredients.map(row => ({
    ...row, expectedVersion: 2,
  })))};
  const staff = await send(route, staffData, {mode, uid: 'staff'});
  assert.equal(staff.status, 200, JSON.stringify(staff.body));
  assert.equal(writeCommits()[1].body.writes.length, 31);
  const records = f.fake.snapshot();
  assert.equal(records[item].quantity, 3);
  assert.equal(records[item].version, 3);
  assert.equal(Object.keys(records).filter(path => path.startsWith('cafes/cafe/inventory_movements/')).length, 20);
  assert.equal(Object.keys(records).filter(path => path.startsWith('cafes/cafe/activities/')).length, 20);
  assert.equal((await send(route, staffData, {mode: 'production-observe', uid: 'staff'})).status, 404);
  assert.deepEqual((await send(reconcile, {operation: 'recipe-stock-out', request: staffData},
    {mode: 'production-observe', uid: 'staff'})).body, {state: 'committed', result: staff.body});
  assert.equal(writeCommits().length, 2);
});
const recipePaths = ['save', 'list', 'get', 'lifecycle', 'reconcile'].map(op => `/recipes/${op}`);

test('REAL shared recipes authorize both roles and keep pagination and recovery within Free budget', async t => {
  const f = fixture({real: true, enableSavedRecipes: true});
  let tokenSourceCalls = 0;
  f.hooks.onTokenSourceCall = () => { tokenSourceCalls++; };
  const call = async (operation, data, uid, status = 200) => {
    const start = f.wireCalls.length;
    const previousCalls = tokenSourceCalls;
    const response = await f.call('/recipes/' + operation, data, {uid});
    assert.equal(response.status, status);
    const count = f.wireCalls.length - start;
    const acquisitions = tokenSourceCalls - previousCalls;
    assert.equal(acquisitions, 1);
    // A cold private Token Source can dispatch one additional external OAuth exchange.
    t.diagnostic(`${uid} ${operation} ${status}: ${count} REST external requests + ${acquisitions} private acquisition`);
    assert.ok(count + acquisitions <= 35);
    return response.body;
  };
  const original = savedInput(f.context);
  const first = await call('save', original, 'staff');
  const other = savedInput(f.context,'saved-composed-second-0001');
  other.recipe.title = 'Second dish';
  await call('save', other, 'owner');
  f.fake.commitModes.push('abort');
  await call('save', other, 'owner');
  const list = {...f.context, mode:'active', limit:1, cursor:null};
  const page = await call('list',list,'owner');
  assert.ok(page.nextCursor);
  const next = await call('list',{...list,cursor:page.nextCursor},'owner');
  assert.notEqual(next.items[0].recipeId,page.items[0].recipeId);
  assert.equal((await call('get',{...f.context,recipeId:first.recipeId},'owner')).item.createdBy,'staff');
  await call('get',{...f.context,expectedCafeId:'other',recipeId:first.recipeId},'owner',409);
  const action = {...f.context,idempotencyKey:'saved-lifecycle-budget-001',recipeId:first.recipeId,expectedVersion:1,action:'archive'};
  const archived = await call('lifecycle',action,'staff');
  assert.equal(archived.version,2);
  assert.equal(archived.isArchived,true);
  const archivedDetail = await call('get',{...f.context,recipeId:first.recipeId},'owner');
  assert.equal(archivedDetail.item.isArchived,true);
  const restored = await call('lifecycle',{...action,expectedVersion:2,action:'restore',idempotencyKey:'saved-lifecycle-budget-002'},'owner');
  assert.equal(restored.version,3);
  assert.equal(restored.isArchived,false);
  const observed = await call('reconcile',{operation:'save',request:original},'staff');
  assert.deepEqual(observed.result,{...first,replayed:true});
  assert.ok(commits(f).flatMap(c => c.body.writes).every(w => /\/saved_recipe(s|_requests)\//.test(w.update.name)));
});

test('Saved Recipes stays default-off including preflight; trusted opt-in is boolean and inert', async () => {
  const f = fixture();
  for (const path of recipePaths) {
    assert.equal((await f.call(path)).status, 404);
    assert.equal((await f.call(path, {}, {method: 'OPTIONS', headers: {'access-control-request-method': 'POST'}})).status, 404);
  }
  assert.equal(f.wireCalls.length, 0);
  const enabled = fixture({enableSavedRecipes: true}); assert.equal(enabled.wireCalls.length, 0);
  for (const enableSavedRecipes of [null, 'true', 1, {}]) {
    assert.throws(() => createApplication({...f.config, enableSavedRecipes}));
  }
  assert.throws(() => createApplication({...enabled.config, projectId: 'velora-73222'}));
});

for (const generation of [0, 7]) test(`composed Saved Recipes uses signed identity, scoped storage and E2 envelopes generation=${generation}`, async () => {
  const f = fixture({generation, enableSavedRecipes: true}), request = savedInput(f.context);
  const initial = f.fake.snapshot();
  const saved = await f.call('/recipes/save', request, {uid: 'staff'}); assert.equal(saved.status, 200);
  const ack = saved.body;
  assert.equal(ack.outcome, 'created'); assert.equal(ack.changed, true);
  const detail = await f.call('/recipes/get', {...f.context, recipeId: ack.recipeId});
  assert.equal(detail.body.item.createdBy, 'staff'); assert.deepEqual(detail.body.item.recipe, request.recipe);
  const listed = await f.call('/recipes/list', {...f.context, mode: 'active', limit: 20, cursor: null}, {uid: 'staff'});
  assert.equal(listed.body.items[0].recipeId, ack.recipeId); assert.equal(listed.body.nextCursor, null);
  const archive = {...f.context, idempotencyKey: 'saved-composed-archive-0001', recipeId: ack.recipeId, expectedVersion: 1, action: 'archive'};
  const archived = await f.call('/recipes/lifecycle', archive, {uid: 'staff'});
  assert.equal(archived.status, 200);
  assert.equal(archived.body.version, 2);
  assert.equal(archived.body.isArchived, true);
  const reconciled = await f.call('/recipes/reconcile', {operation: 'lifecycle', request: archive}, {uid: 'staff'});
  assert.equal(reconciled.status, 200);
  assert.deepEqual(reconciled.body,
    {schemaVersion: 1, status: 'committed', result: {...archived.body, replayed: true}});
  const restored = await f.call('/recipes/lifecycle', {...archive, idempotencyKey: 'saved-composed-restore-0001', expectedVersion: 2, action: 'restore'}, {uid: 'staff'});
  assert.equal(restored.status, 200);
  assert.equal(restored.body.version, 3);
  assert.equal(restored.body.isArchived, false);
  const ownerView = await f.call('/recipes/get', {...f.context, recipeId: ack.recipeId});
  assert.equal(ownerView.status, 200);
  assert.equal(ownerView.body.item.isArchived, false);
  assert.equal(ownerView.body.item.version, 3);
  assert.deepEqual((await f.call('/recipes/reconcile', {operation: 'save', request}, {uid: 'staff'})).body,
    {schemaVersion: 1, status: 'committed', result: {...ack, replayed: true}});
  assert.deepEqual(f.fake.snapshot()['cafes/cafe/inventory/item'], initial['cafes/cafe/inventory/item']);
  assert.ok(commits(f).flatMap(c => c.body.writes).every(w => /\/saved_recipe(s|_requests)\//.test(w.update.name)));
  assert.ok(f.wireCalls.filter(c => c.url.includes('accounts:lookup')).length >= 3);
  assert.ok(f.wireCalls.every(c => !c.url.includes('groq')));
});

for (const mode of ['signature', 'project', 'unverified', 'disabled', 'revoked', 'cafe', 'generation', 'actor', 'origin']) {
  test(`composed Saved Recipes rejects ${mode} without mutation`, async () => {
    const f = fixture({enableSavedRecipes: true}), request = savedInput(f.context), options = {};
    let expected = 401;
    if (mode === 'signature') options.bearer = f.token().slice(0, -8) + 'AAAAAAAA';
    if (mode === 'project') options.bearer = f.token('owner', {aud: 'velora-73222'});
    if (mode === 'unverified') options.bearer = f.token('owner', {email_verified: false});
    if (mode === 'disabled') f.accounts.owner.disabled = true;
    if (mode === 'revoked') f.accounts.owner.validSince = String(initial / 1000 + 1);
    if (mode === 'cafe') { request.expectedCafeId = 'other'; expected = 409; }
    if (mode === 'generation') { request.expectedMembershipGeneration = 1; expected = 409; }
    if (mode === 'actor') { request.actorUid = 'staff'; expected = 400; }
    if (mode === 'origin') { options.from = 'https://foreign.invalid'; expected = 403; }
    assert.equal((await f.call('/recipes/save', request, options)).status, expected);
    assert.equal(commits(f).length, 0);
  });
}

test('composed Saved Recipes lost commit remains unknown and observation does not resend', async () => {
  const f = fixture({enableSavedRecipes: true}), request = savedInput(f.context);
  f.fake.commitModes.push('applied-lost');
  assert.deepEqual(await f.call('/recipes/save', request), {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  assert.equal(commits(f).length, 1);
  assert.equal((await f.call('/recipes/reconcile', {operation: 'save', request})).body.status, 'committed');
  assert.deepEqual((await f.call('/recipes/reconcile', {operation: 'save', request: savedInput(f.context, 'saved-composed-missing-0001')})).body,
    {schemaVersion: 1, status: 'unknown'});
  assert.ok(commits(f).slice(1).every(c => c.body.writes.length === 0));
});

test('composed Saved Recipes concurrent requests isolate authenticated receipt actors', async () => {
  const f = fixture({enableSavedRecipes: true});
  const results = await Promise.all(['owner', 'staff'].map(uid => f.call('/recipes/save',
    savedInput(f.context, `saved-composed-${uid}-0001`), {uid})));
  assert.ok(results.every(r => r.status === 200));
  const receipts = Object.entries(f.fake.snapshot()).filter(([p]) => p.includes('/saved_recipe_requests/')).map(([,v]) => v.actorUid);
  assert.deepEqual(receipts.sort(), ['owner', 'staff']);
});

test('composed Saved Recipes revocation after initial verification prevents store dispatch', async () => {
  const f = fixture({enableSavedRecipes: true}); let lookups = 0;
  f.hooks.transport = url => {
    if (url.includes('accounts:lookup') && ++lookups === 2) f.accounts.owner.disabled = true;
  };
  assert.equal((await f.call('/recipes/save', savedInput(f.context))).status, 401);
  assert.equal(f.fake.calls.length, 0);
});

const aiSecret = 'SYNTHETIC_AI_SECRET';
test('REAL manual result lookup recovers only the original authorized fresh generation', async () => {
  const f = aiFixture({real: true});
  const itemPath = 'cafes/cafe/inventory/item';
  f.fake.replace(itemPath, {...f.fake.snapshot()[itemPath], updatedAt: new Date(initial - 1000)});
  const {ticketId} = (await f.issueAi()).body;
  const status = (uid = 'owner', extra = {}) =>
    f.call('/ai/status', {...f.context, ticketId, ...extra}, {uid});
  assert.deepEqual((await status()).body, {status: 'pending'});
  const original = await f.generateAi(ticketId);
  assert.equal(original.status, 200);
  const before = f.fake.snapshot();
  assert.deepEqual(await status().then(r => r.body), original.body);
  assert.equal((await status('staff')).status, 403);
  assert.equal((await f.call('/ai/status', {...f.context, ticketId}, {
    bearer: f.token('owner', {exp: initial / 1000 - 1}),
  })).status, 401);
  assert.equal((await status('owner', {maxRecipes: 2})).status, 409);
  assert.deepEqual(f.fake.snapshot(), before);
  f.fake.hooks.runQuery = () => { f.accounts.owner.disabled = true; };
  assert.equal((await status()).status, 401);
  delete f.fake.hooks.runQuery;
  f.accounts.owner.disabled = false;
  f.advance(1000);
  f.fake.replace(itemPath, {...before[itemPath], updatedAt: new Date(initial + 1000), quantity: 0});
  assert.deepEqual((await status()).body, {status: 'unavailable'});
  assert.equal(f.providerCalls.length, 1);
  assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].malaysiaAttempts, 1);
});

test('REAL explicit provider rejection with confirmed completion permits fresh manual generation', async () => {
  const f = aiFixture({real: true});
  const {ticketId} = (await f.issueAi()).body;
  f.provider(async () => new Response(null, {status: 400}));
  assert.deepEqual(await f.generateAi(ticketId), {status: 424, body: {error: 'provider-rejected'}});
  assert.equal(f.fake.snapshot()[`ai_generation_requests/${ticketId}`].outcome, 'provider-rejected');
  assert.equal((await f.issueAi()).status, 200);
  assert.equal(f.providerCalls.length, 1);
});

const aiCompletion = () => Response.json({choices: [{finish_reason: 'stop', message: {content: JSON.stringify({recipes: [
  {title: 'Rice dish', ingredients: [{itemId: 'i1', quantity: 1, unit: 'kg'}],
    steps: ['Cook rice safely.'], whyRecommended: 'Uses rice.'},
]})}}]});
for (const mode of ['quota', 'owner', 'validation', 'maintenance']) test(
  mode === 'owner'
    ? 'REAL Worker Groq-only generation supports a verified Owner'
    : mode === 'validation'
      ? 'REAL Worker Groq-only preserves valid candidates within Generate 1, 2 and 3 allocations'
      : mode === 'maintenance'
        ? 'REAL Worker Discover flag pauses AI routes without blocking Staff'
        : 'REAL Worker quota accepts Chrome preflight and authenticated reads without changing generation state',
  async t => {
  const ownerMode = mode === 'owner';
  const hook = registerHooks({resolve(specifier, context, next) {
    return specifier === 'cloudflare:workers' ? {shortCircuit: true,
      url: 'data:text/javascript,export class DurableObject {} export class WorkerEntrypoint {}'} : next(specifier, context);
  }});
  let worker;
  try { worker = (await import('../runtime/worker-entry.mjs')).default; } finally { hook.deregister(); }
  const f = fixture({real: true});
  const uid = ownerMode ? 'owner' : 'staff';
  const bearer = f.token(uid);
  t.mock.method(Date, 'now', () => initial);
  let bindings = 0, providers = 0;
  let loseRelease = false;
  const stub = {reserve: () => {bindings++; return crypto.randomUUID();}, claim: () => {bindings++; return true;},
    attribute: () => {bindings++; return true;}, finish: () => {
      bindings++;
      if (loseRelease) {loseRelease = false; throw Error('Synthetic lost release acknowledgement');}
      return true;
    },
    registerOAuth: () => {bindings++; return crypto.randomUUID();}};
  const acquire = () => {bindings++; return {projectId: REAL_PROJECT_ID, access_token: 'synthetic-access',
    token_type: 'Bearer', expires_in: 300};};
  const url = 'https://recipes.example.com';
  const env = {VELORA_ENVIRONMENT: 'real', VELORA_FIREBASE_PROJECT: REAL_PROJECT_ID, VELORA_PUBLIC_ORIGIN: url,
    VELORA_DURABLE_OAUTH: 'true', VELORA_GOOGLE_TOKEN_SOURCE: {acquire, acquireTracked: acquire,
      trackedOAuthVersion: () => {bindings++; return 1;}},
    ADMISSION: {idFromName: name => name, get: () => stub}, VELORA_DISCOVER_AI: 'v1',
    VELORA_ENABLE_LOCAL_FRONTEND: 'true',
    VELORA_GROQ_API_KEY: 'synthetic-groq-placeholder', VELORA_GEMINI_API_KEY: 'synthetic-gemini-placeholder'};
  const localOrigin = 'http://localhost:58561';
  const allocations = [];
  const candidates = (request, title) => {
    allocations.push(request.maxRecipes);
    const recipe = {title, ingredients: [{itemId: 'i1', quantity: 1, unit: 'kg'}],
      steps: ['Steam rice.'], whyRecommended: 'Uses rice.'};
    return [{...recipe, ingredients: [{itemId: 'not-in-stock', quantity: 1, unit: 'kg'}]},
      ...Array.from({length: request.maxRecipes}, (_, index) => ({...recipe, title: title + ' ' + index}))];
  };
  t.mock.method(globalThis, 'fetch', async (destination, options) => {
    if (String(destination).startsWith('https://generativelanguage.googleapis.com/') ||
        String(destination).startsWith('https://api.deepseek.com/')) {
      assert.fail('Cancelled provider must not dispatch');
    }
    if (destination === 'https://api.groq.com/openai/v1/chat/completions') {
      providers++;
      if (mode !== 'validation') return aiCompletion();
      const recipes = candidates(JSON.parse(JSON.parse(options.body).messages[1].content), 'Rice dish ' + providers);
      return Response.json({choices: [{finish_reason: 'stop', message: {content: JSON.stringify({recipes})}}]});
    }
    // workerd uses manual redirects. The existing Node REST fake requires its
    // equivalent error-on-redirect policy and only serves fixed Google URLs.
    assert.equal(options.redirect, 'manual');
    return f.config.transport(destination, {...options, redirect: 'error'});
  });
  const measure = async (operation, data) => {
    const start = f.wireCalls.length + providers + bindings, work = [];
    const r = await worker.fetch(new Request(url + '/ai/' + operation, {method: 'POST',
      headers: {authorization: 'Bearer ' + bearer, 'content-type': 'application/json',
        origin: operation === 'quota' ? localOrigin : url},
      body: JSON.stringify({...f.context, ...(operation === 'quota' ? {} : {maxRecipes: 3}), ...data})}),
      env, {waitUntil: promise => work.push(promise)});
    await Promise.all(work);
    if (operation === 'quota') assert.equal(r.headers.get('access-control-allow-origin'), localOrigin);
    const body = await r.json();
    const total = f.wireCalls.length + providers + bindings - start;
    t.diagnostic('REAL ' + uid + ' ' + operation + ': ' + total + ' external requests including binding RPCs');
    assert.equal(r.status, 200, JSON.stringify({body, wire: f.wireCalls.map(c => c.url.split('/').pop()), providers, bindings}));
    assert.ok(total <= (ownerMode ? 46 : 40), 'internal request budget exceeded: ' + total);
    return body;
  };
  if (mode === 'maintenance') {
    assert.equal(f.fake.snapshot()['ai_admission_control/current'], undefined);
    const {ticketId} = await measure('issue', {maxRecipes: 1});
    const before = f.fake.snapshot(), start = f.wireCalls.length;
    const paused = {...env, VELORA_DISCOVER_AI: 'off'};
    for (const path of ['/ai/issue', '/ai/generate', '/ai/status', '/ai/quota', '/recipes/history']) {
      const response = await worker.fetch(new Request(url + path, {method: 'POST',
        headers: {authorization: 'Bearer ' + bearer, 'content-type': 'application/json'},
        body: JSON.stringify({...f.context, ticketId, maxRecipes: 1})}),
        paused, {waitUntil() {}});
      assert.equal(response.status, 404, path);
    }
    assert.equal(providers, 0);
    assert.equal(f.wireCalls.length, start);
    assert.deepEqual(f.fake.snapshot(), before);
    const work = [];
    const roster = await worker.fetch(new Request(url + '/staff/list', {method: 'POST',
      headers: {authorization: 'Bearer ' + bearer, 'content-type': 'application/json'},
      body: JSON.stringify(f.context)}), paused, {waitUntil: promise => work.push(promise)});
    await Promise.all(work);
    assert.equal(roster.status, 200);
    assert.deepEqual(f.fake.snapshot(), before);
    const result = await measure('generate', {ticketId, maxRecipes: 1});
    assert.equal(result.status, 'ok');
    assert.equal(providers, 1);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].malaysiaAttempts, 1);
    assert.deepEqual(await measure('status', {ticketId, maxRecipes: 1}), result);
    assert.equal(providers, 1);
    return;
  }
  if (mode === 'validation') {
    for (const maxRecipes of [1, 2, 3]) {
      const start = allocations.length;
      const {ticketId} = await measure('issue', {maxRecipes});
      const result = await measure('generate', {ticketId, maxRecipes});
      assert.equal(result.recipes.length, maxRecipes);
      assert.equal(result.provider, 'groq');
      assert.ok(result.recipes.every(recipe => recipe.ingredients[0].itemId === 'item'));
      assert.deepEqual(allocations.slice(start), [maxRecipes]);
    }
    return;
  }
  const assertQuota = async remaining => {
    const before = f.fake.snapshot(), start = f.fake.calls.length, calls = providers;
    assert.deepEqual(await measure('quota', {}), {schemaVersion: 1, dailyLimit: 20, remaining,
      resetAt: remaining === 20 ? null : initial + 86400000,
      issuanceAvailable: true, workspaceBusy: false});
    const transactions = f.fake.calls.slice(start);
    assert.deepEqual(transactions.find(call => call.method === 'beginTransaction')?.body,
      {options: {readOnly: {}}});
    assert.ok(!transactions.some(call => call.method === 'commit'));
    assert.deepEqual(f.fake.snapshot(), before);
    assert.equal(providers, calls);
  };
  if (mode === 'quota') {
    const preflight = await worker.fetch(new Request(url + '/ai/quota', {method: 'OPTIONS', headers: {
      origin: localOrigin, 'access-control-request-method': 'POST',
      'access-control-request-headers': 'authorization, content-type',
    }}), env, {waitUntil: () => assert.fail('Preflight must not acquire admission')});
    assert.equal(preflight.status, 204);
    assert.equal(preflight.headers.get('access-control-allow-origin'), localOrigin);
    assert.equal(bindings, 0);
    await assertQuota(20);
  }
  const {ticketId} = await measure('issue', {});
  if (mode === 'quota') await assertQuota(20);
  const result = await measure('generate', {ticketId});
  assert.equal(result.provider, 'groq');
  assert.equal(result.recipeProviders, undefined);
  assert.deepEqual(result.recipes.map(recipe => recipe.title), ['Rice dish']);
  if (mode === 'quota') await assertQuota(19);
  assert.deepEqual(await measure('status', {ticketId}), result);
  assert.equal(providers, 1);
  assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].malaysiaAttempts, 1);
  const next = await measure('issue', {});
  loseRelease = true;
  await measure('generate', {ticketId: next.ticketId});
  assert.equal(loseRelease, false);
  assert.equal(providers, 2);
});
test('REAL Groq 429 settles one admission without an extra provider request', async t => {
  const f = aiFixture({real: true}), actor = {uid: 'staff'};
  f.provider(async () => new Response(null, {status: 429}));
  const {ticketId} = (await f.issueAi({}, actor)).body;
  const start = f.wireCalls.length;
  assert.deepEqual(await f.generateAi(ticketId, {}, actor),
    {status: 424, body: {error: 'provider-rejected'}});
  assert.equal(f.providerCalls.length, 1);
  assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].malaysiaAttempts, 1);
  assert.equal(f.fake.snapshot()[`ai_generation_requests/${ticketId}`].outcome, 'provider-rejected');
  const count = f.wireCalls.length - start + f.providerCalls.length;
  t.diagnostic(`Groq rejection: ${count} external requests`);
  assert.ok(count <= 40);
});

test('REAL classified Groq rate limit and validation failures stay distinct', async () => {
  for (const [provider, status, error, reason, outcome] of [
    [() => new Response(null, {status: 429}), 424, 'provider-rejected', 'provider-rate-limited', 'provider-rejected'],
    [() => Response.json({choices: [{finish_reason: 'stop', message: {content: JSON.stringify({recipes: [{}]})}}]}),
      422, 'data-loss', 'recipe-validation-rejected', 'invalid-output'],
  ]) {
    const f = aiFixture({real: true});
    f.provider(async () => provider());
    const auth = {uid: 'staff', headers: {accept: 'application/vnd.velora.recipe-v2+json'}};
    const {ticketId} = (await f.issueAi({maxRecipes: 1}, auth)).body;
    assert.deepEqual(await f.generateAi(ticketId, {maxRecipes: 1}, {
      ...auth,
      inspectHeaders: headers => {
        assert.equal(headers.get('x-velora-ai-failure'), reason);
        assert.equal(headers.get('access-control-expose-headers'), 'x-velora-ai-failure');
      },
    }), {status, body: {error}});
    assert.equal(f.providerCalls.length, 1);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].malaysiaAttempts, 1);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].successWindowCount, 0);
    assert.equal(f.fake.snapshot()[`ai_generation_requests/${ticketId}`].outcome, outcome);
  }
});

function aiFixture(options = {}) {
  const providerCalls = []; let provider = async () => aiCompletion();
  const f = fixture({...options, ai: {transport: async (url, request) => {
    providerCalls.push({url, ...request}); return provider(url, request);
  }, getSecret: () => aiSecret, isProviderLimited: options.isProviderLimited, timeoutMs: 50}});
  return {...f, providerCalls, provider: fn => { provider = fn; },
    issueAi: (data = {}, auth) => f.call('/ai/issue', {...f.context, ...data}, auth),
    generateAi: (ticketId, data = {}, auth) => f.call('/ai/generate', {...f.context, ticketId, ...data}, auth)};
}

test('REAL known Groq cooldown blocks dispatch without consuming workspace quota', async () => {
  let limited = false;
  const f = aiFixture({real: true, isProviderLimited: () => limited});
  const actor = {uid: 'staff', headers: {accept: 'application/vnd.velora.recipe-v2+json'}};
  const {ticketId} = (await f.issueAi({maxRecipes: 1}, actor)).body;
  const before = f.fake.snapshot();
  limited = true;
  assert.deepEqual(await f.generateAi(ticketId, {maxRecipes: 1}, {...actor,
    inspectHeaders: headers => assert.equal(headers.get('x-velora-ai-failure'), 'provider-rate-limited'),
  }), {status: 424, body: {error: 'provider-rejected'}});
  assert.deepEqual(f.fake.snapshot(), before);
  assert.equal(f.providerCalls.length, 0);
  limited = false;
  assert.equal((await f.generateAi(ticketId, {maxRecipes: 1}, {uid: actor.uid})).status, 200);
  assert.equal(f.providerCalls.length, 1);
  assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].successWindowCount, 1);
});

for (const mode of ['timeout', 'invalid-output', 'last-admission', 'daily-limit', 'attempt-limit']) test(`REAL Discover ${mode} budget`, async t => {
  const f = aiFixture({real: true}), actor = {uid: 'staff'};
  const id = (await f.issueAi({}, actor)).body.ticketId;
  if (['last-admission', 'daily-limit', 'attempt-limit'].includes(mode)) {
    const path = 'ai_usage_workspaces/cafe';
    f.fake.replace(path, {...f.fake.snapshot()[path],
      malaysiaDay: Math.floor(initial / 86400000),
      malaysiaAttempts: mode === 'last-admission' ? 19 : 20,
      successWindowStartedAt: initial - 1000,
      successWindowCount: mode === 'last-admission' ? 19 : mode === 'attempt-limit' ? 5 : 20});
  } else {
    f.provider(mode === 'timeout' ? () => new Promise(() => {}) : async () => Response.json({}));
  }
  const start = f.wireCalls.length;
  const inspectHeaders = mode === 'attempt-limit' ? headers => {
    assert.equal(headers.get('x-velora-ai-failure'), 'provider-attempts-exhausted');
  } : undefined;
  const result = await f.generateAi(id, {}, {...actor, inspectHeaders});
  const count = f.wireCalls.length - start + f.providerCalls.length;
  t.diagnostic(`${mode}: ${count} external requests`);
  assert.ok(count <= 40);
  if (mode === 'last-admission') {
    assert.equal(result.status, 200);
    assert.equal(f.providerCalls.length, 1);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].malaysiaAttempts, 20);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].successWindowCount, 20);
  } else if (mode === 'attempt-limit') {
    assert.deepEqual(result, {status: 429, body: {error: 'resource-exhausted', reason: 'workspace-busy'}});
    assert.deepEqual(await f.issueAi({}, {...actor, inspectHeaders}), result);
    assert.equal(f.providerCalls.length, 0);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].successWindowCount, 5);
  } else if (mode === 'daily-limit') {
    assert.deepEqual(result, {status: 429, body: {error: 'resource-exhausted', reason: 'quota-exhausted'}});
    assert.equal(f.providerCalls.length, 0);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].malaysiaAttempts, 20);
  } else {
    const timeout = mode === 'timeout';
    assert.deepEqual(result, timeout
      ? {status: 504, body: {error: 'provider-timeout'}}
      : {status: 422, body: {error: 'data-loss'}});
    assert.equal(f.fake.snapshot()[`ai_generation_tickets/${id}`].state, timeout ? 'quarantined' : 'completed');
    assert.equal(f.providerCalls.length, 1);
  }
});

test('REAL issue recovers only expired undispatched quota and never charges or dispatches twice', async t => {
  const f = aiFixture({real: true}), actor = {uid: 'staff'};
  const id = (await f.issueAi({}, actor)).body.ticketId;
  f.fake.commitModes.push('applied-lost');
  assert.equal((await f.generateAi(id, {}, actor)).status, 503);
  assert.equal(f.fake.snapshot()[`ai_generation_tickets/${id}`].state, 'admitted');
  assert.equal((await f.issueAi({}, actor)).status, 429);
  f.advance(120001);
  const start = f.wireCalls.length;
  assert.equal((await f.issueAi({}, actor)).status, 200);
  t.diagnostic(`abandoned admission recovery and issue: ${f.wireCalls.length - start} external requests`);
  assert.ok(f.wireCalls.length - start <= 40);
  assert.equal(f.fake.snapshot()[`ai_generation_tickets/${id}`].state, 'abandoned');
  assert.equal((await f.generateAi(id, {}, actor)).status, 409);
  assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].malaysiaAttempts, 1);
  assert.equal(f.providerCalls.length, 0);
});

for (const uid of ['owner', 'staff']) test(`REAL Discover external request budget for ${uid}`, async t => {
  const f = aiFixture({real: true});
  const measure = async (label, request, status) => {
    const start = f.wireCalls.length + f.providerCalls.length;
    const response = await request();
    assert.equal(response.status, status);
    const count = f.wireCalls.length + f.providerCalls.length - start;
    t.diagnostic(`${label}: ${count} external requests`);
    assert.ok(count <= 40, 'reserve at least ten external subrequests');
    return response.body;
  };
  const issue = () => f.issueAi({}, {uid});
  const ticket = await measure('issue', issue, 200);
  const generate = () => f.generateAi(ticket.ticketId, {}, {uid});
  await measure('generate', generate, 200);
  await measure('replay', generate, 409);
  assert.equal(f.providerCalls.length, 1);
  await measure('wrong workspace', () => f.issueAi({expectedCafeId: 'other'}, {uid}), 409);
  const interrupted = await issue();
  f.provider(async () => { throw Error('offline provider unavailable'); });
  await measure('lost provider reply', () => f.generateAi(interrupted.body.ticketId, {}, {uid}), 503);
  const beforeRecovery = f.fake.snapshot();

  await measure('active quarantine blocks issue', issue, 429);
  assert.equal(f.providerCalls.length, 2);

  f.advance(120001);

  const recovered = await measure('expired quarantine recovery', issue, 200);

  assert.match(recovered.ticketId, /^[a-f0-9]{64}$/);
  assert.notEqual(recovered.ticketId, interrupted.body.ticketId);
  assert.notEqual(recovered.ticketId, ticket.ticketId);

  const afterRecovery = f.fake.snapshot();

  assert.equal(
    afterRecovery[`ai_generation_tickets/${interrupted.body.ticketId}`].state,
    'quarantined',
  );

  assert.equal(
    afterRecovery[`ai_usage_users/${uid}`].admitted,
    beforeRecovery[`ai_usage_users/${uid}`].admitted,
  );

  assert.equal(
    afterRecovery['ai_usage_workspaces/cafe'].admitted,
    beforeRecovery['ai_usage_workspaces/cafe'].admitted,
  );

  assert.equal(f.providerCalls.length, 2);

  await measure(
    'quarantined ticket cannot replay',
    () => f.generateAi(interrupted.body.ticketId, {}, {uid}),
    409,
  );

  assert.equal(f.providerCalls.length, 2);
});

test('AI stays unavailable without explicit dependencies; configured composition is inert and rejects invalid wiring', async () => {
  const f = fixture();
  for (const path of ['/ai/issue', '/ai/generate']) {
    assert.equal((await f.call(path)).status, 404);
    assert.equal((await f.call(path, {}, {method: 'OPTIONS', headers: {'access-control-request-method': 'POST'}})).status, 404);
  }
  assert.equal(f.wireCalls.length, 0);
  const enabled = aiFixture(); assert.equal(enabled.wireCalls.length, 0); assert.equal(enabled.providerCalls.length, 0);
  for (const ai of [null, {}, {transport() {}, getSecret() {}, model: 'other'},
    {transport() {}, getSecret() {}, timeoutMs: 0}]) assert.throws(() => createApplication({...f.config, ai}));
});

for (const generation of [0, 7]) for (const uid of ['owner', 'staff']) {
  test(`composed AI ${uid} generation=${generation} uses signed identity, fresh accounts and real REST quota`, async () => {
    const f = aiFixture({generation}), before = f.fake.snapshot();
    const issued = await f.issueAi({}, {uid}); assert.equal(issued.status, 200);
    const id = issued.body.ticketId;
    const result = await f.generateAi(id, {}, {uid}); assert.equal(result.status, 200);
    assert.equal(result.body.recipes[0].ingredients[0].itemId, 'item'); assert.equal(result.body.schemaVersion, 2);
    assert.equal((await f.generateAi(id, {}, {uid})).status, 409); assert.equal(f.providerCalls.length, 1);
    const state = f.fake.snapshot(); assert.equal(state[`ai_generation_tickets/${id}`].state, 'completed');
    assert.equal(state['ai_usage_workspaces/cafe'].lock, null); assert.equal(state['ai_usage_workspaces/cafe'].admitted, 1);
    assert.deepEqual(state['cafes/cafe/inventory/item'], before['cafes/cafe/inventory/item']);
    assert.ok(f.wireCalls.every(c => !c.url.includes('groq.com')));
    assert.equal(f.providerCalls[0].url, 'https://api.groq.com/openai/v1/chat/completions');
    assert.ok(f.wireCalls.some(c => c.url === CERTIFICATE_URL));
    assert.ok(f.wireCalls.some(c => c.url === OAUTH_URL));
    assert.ok(f.wireCalls.filter(c => c.url.includes('accounts:lookup')).length >= 5);
    assert.equal(JSON.stringify(state).includes(aiSecret), false);
    assert.equal(JSON.stringify(state).includes('Rice dish'), false);
  });
}
for (const op of ['issue', 'generate']) test(`configured AI ${op} enforces CORS, authenticated identity and exact routes`, async () => {
  const f = aiFixture(), path = `/ai/${op}`;
  assert.equal((await f.call(path, {}, {method: 'OPTIONS', headers: {'access-control-request-method': 'POST',
    'access-control-request-headers': 'authorization,content-type'}})).status, 204);
  assert.equal((await f.call(path, {}, {from: 'https://evil.invalid'})).status, 403);
  assert.equal((await f.call(path, {}, {bearer: null})).status, 401);
  assert.equal((await f.call(path, {}, {bearer: f.token('owner', {aud: 'velora-73222'})})).status, 401);
  for (const extra of ['/ai/cleanup', '/ai/recover', '/ai/reset-quota', '/ai/generate/extra']) {
    assert.equal((await f.call(extra)).status, 404);
  }
  assert.equal(f.fake.calls.length, 0); assert.equal(f.providerCalls.length, 0);
});

for (const mode of ['operation', 'model', 'cafe', 'generation', 'outsider', 'account']) test(`composed AI rejects ${mode} before quota/provider`, async () => {
  const f = aiFixture({generation: 7});
  if (mode === 'account') f.accounts.owner.disabled = true;
  const data = mode === 'operation' ? {operation: 'generate'} : mode === 'model' ? {model: 'other'} :
    mode === 'cafe' ? {expectedCafeId: 'other'} : mode === 'generation' ? {expectedMembershipGeneration: 0} : {};
  const result = await f.issueAi(data, {uid: mode === 'outsider' ? 'outsider' : 'owner'});
  assert.equal(result.status, ['operation', 'model'].includes(mode) ? 400 : ['cafe', 'generation'].includes(mode) ?
    409 : mode === 'account' ? 401 : 403);
  assert.equal(commits(f).length, 0); assert.equal(f.providerCalls.length, 0);
});

test('composed provider lost result quarantines durable evidence and cannot redispatch', async () => {
  const f = aiFixture(), id = (await f.issueAi()).body.ticketId;
  f.provider(async () => { throw Error(aiSecret); });
  assert.deepEqual(await f.generateAi(id), {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  assert.equal(f.fake.snapshot()[`ai_generation_tickets/${id}`].state, 'quarantined');
  assert.ok(f.fake.snapshot()['ai_usage_workspaces/cafe'].lock);
  assert.equal((await f.generateAi(id)).status, 409); assert.equal(f.providerCalls.length, 1);
});

test('composed session revocation during provider work suppresses result and retains durable claim', async () => {
  const f = aiFixture(), id = (await f.issueAi()).body.ticketId;
  f.provider(async () => { f.accounts.owner.validSince = String(initial / 1000 + 1); return aiCompletion(); });
  assert.deepEqual(await f.generateAi(id), {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  assert.equal(f.providerCalls.length, 1);
  assert.equal(f.fake.snapshot()[`ai_generation_tickets/${id}`].state, 'dispatched');
  assert.ok(f.fake.snapshot()['ai_usage_workspaces/cafe'].lock);
  assert.equal((await f.generateAi(id)).status, 401); assert.equal(f.providerCalls.length, 1);
});

test('factory is inert, TEST-bound and requires explicit credential/endpoint configuration', () => {
  const f = fixture(); assert.equal(f.wireCalls.length, 0); assert.equal(f.fake.calls.length, 0);
  for (const patch of [{projectId: 'velora-73222'}, {credential: {...f.config.credential, projectId: 'other'}},
    {credential: {...f.config.credential, email: 'x@other.iam.gserviceaccount.com'}}, {transport: undefined},
    {publicOrigin: 'http://backend.invalid'}, {allowedOrigins: ['*']}, {verificationTimeoutMs: 0}]) {
    assert.throws(() => createApplication({...f.config, ...patch}));
  }
});

test('credential source selection rejects missing, dual or malformed inputs before I/O', () => {
  const f = fixture();
  let acquisitions = 0;
  const accessToken = Object.assign(async () => { acquisitions++; return 'synthetic-access'; }, {projectId});
  for (const patch of [
    {credential: undefined},
    {credential: null},
    {accessToken},
    {accessToken: null},
    {credential: null, accessToken},
    {credential: undefined, accessToken: null},
    {credential: undefined, accessToken: {projectId}},
    {credential: undefined, accessToken: async () => 'synthetic-access'},
    {credential: undefined, accessToken: Object.assign(async () => 'synthetic-access', {projectId: 'other'})},
    {credential: undefined, accessToken, projectId: 'velora-73222'},
  ]) {
    assert.throws(() => createApplication({...f.config, ...patch}), {name: 'BackendError', kind: 'configuration',
      code: 'invalid-configuration'});
  }
  assert.equal(acquisitions, 0);
  assert.deepEqual(f.wireCalls, []);
  assert.deepEqual(f.fake.calls, []);
});

test('explicit workload provider is inert until needed and serves account and Firestore consumers', async () => {
  let acquisitions = 0;
  const accessToken = createWorkloadAccessToken({projectId, now: () => initial, acquire: async () => {
    acquisitions++;
    return {token_type: 'Bearer', access_token: 'synthetic-access', expires_in: 3600};
  }});
  const f = fixture({credential: undefined, accessToken});
  assert.equal(acquisitions, 0);
  assert.deepEqual(f.wireCalls, []);
  assert.equal((await f.call('/staff/create', {...f.context, ...invitationData}, {uid: 'staff'})).status, 403);
  assert.equal(commits(f).length, 0);
  const result = await f.call('/inventory/adjust-stock', {...f.context, ...stockData}, {uid: 'staff'});
  assert.equal(result.status, 200);
  assert.equal(result.body.cafeId, 'cafe');
  assert.equal(commits(f).length, 1);
  assert.equal(acquisitions, 1);
  assert.ok(f.wireCalls.some(call => call.url.endsWith('accounts:lookup')));
  assert.ok(f.wireCalls.every(call => call.url !== OAUTH_URL));
});

test('workload acquisition failure stays redacted and cannot dispatch account lookup or mutation', async t => {
  const secret = 'synthetic-access private acquisition detail';
  const logs = [];
  for (const method of ['log', 'warn', 'error']) t.mock.method(console, method, (...args) => logs.push(args));
  let acquisitions = 0;
  const accessToken = createWorkloadAccessToken({projectId, now: () => initial, acquire: async () => {
    acquisitions++;
    throw new Error(secret);
  }});
  const f = fixture({credential: undefined, accessToken});
  assert.deepEqual(await invite(f), {status: 401, body: {error: 'unauthenticated'}});
  assert.equal(acquisitions, 1);
  assert.deepEqual(f.wireCalls.map(call => call.url), [CERTIFICATE_URL]);
  assert.deepEqual(f.fake.calls, []);
  assert.deepEqual(logs, []);
});

test('selected token failure after identity checks stops before transaction dispatch', async () => {
  let calls = 0;
  const accessToken = Object.assign(async () => {
    if (++calls > 2) throw new Error('synthetic-access private acquisition detail');
    return 'synthetic-access';
  }, {projectId});
  const f = fixture({credential: undefined, accessToken});
  const before = f.fake.snapshot();
  assert.deepEqual(await invite(f), {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  assert.equal(calls, 3);
  assert.equal(f.wireCalls.filter(call => call.url.endsWith('accounts:lookup')).length, 2);
  assert.ok(f.wireCalls.every(call => call.url !== OAUTH_URL));
  assert.deepEqual(f.fake.calls, []);
  assert.deepEqual(f.fake.snapshot(), before);
});

test('workload credentials preserve unknown commit outcomes and read-only reconciliation', async () => {
  const accessToken = Object.assign(async () => 'synthetic-access', {projectId});
  const f = fixture({credential: undefined, accessToken});
  const request = {...f.context, ...stockData};
  f.fake.commitModes.push('applied-lost');
  assert.deepEqual(await f.call('/inventory/adjust-stock', request),
    {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  assert.equal(commits(f).length, 1);
  const before = f.fake.snapshot();
  const observation = await f.call('/inventory/reconcile', {operation: 'adjust-stock', request});
  assert.equal(observation.status, 200);
  assert.equal(observation.body.state, 'committed');
  assert.deepEqual(f.fake.snapshot(), before);
  assert.deepEqual(commits(f).at(-1).body.writes, []);
  assert.ok(f.wireCalls.every(call => call.url !== OAUTH_URL));
});

test('workload credentials preserve definite contention retry with the same invitation writes', async () => {
  const accessToken = Object.assign(async () => 'synthetic-access', {projectId});
  const f = fixture({credential: undefined, accessToken});
  f.fake.commitModes.push('abort');
  assert.equal((await invite(f)).status, 200);
  assert.equal(commits(f).length, 2);
  assert.deepEqual(commits(f)[0].body.writes, commits(f)[1].body.writes);
  assert.ok(f.wireCalls.every(call => call.url !== OAUTH_URL));
});

for (const generation of [0, 7]) for (const uid of ['owner', 'staff']) for (const [operation, payload] of operations) {
  test(`${uid} generation=${generation} ${operation}: signed identity to REST to canonical domain`, async () => {
    const f = fixture({generation, operation});
    const response = await f.call('/inventory/' + operation, {...f.context, ...payload}, {uid});
    assert.equal(response.status, 200); assert.equal(response.body.cafeId, 'cafe');
    assert.equal(commits(f).length, 1);
    const audits = Object.entries(f.fake.snapshot()).filter(([path]) => path.includes('/activities/'));
    assert.equal(audits.length, 1); assert.equal(audits[0][1].actorUid, uid);
    assert.ok(f.wireCalls.some(call => call.url === CERTIFICATE_URL));
    assert.ok(f.wireCalls.some(call => call.url === OAUTH_URL));
    assert.ok(f.wireCalls.some(call => call.url.includes('accounts:lookup')));
    assert.ok(commits(f)[0].body.writes.some(write => write.updateTransforms?.some(value => value.setToServerValue === 'REQUEST_TIME')));
  });
}

for (const [operation, payload] of operations) {
  test(`${operation} rejects outsider, wrong cafe and stale generation with no mutation`, async () => {
    for (const variant of ['outsider', 'cafe', 'generation']) {
      const f = fixture({generation: 7}), before = f.fake.snapshot();
      const data = {...f.context, ...payload,
        ...(variant === 'cafe' ? {expectedCafeId: 'other'} : {}),
        ...(variant === 'generation' ? {expectedMembershipGeneration: 0} : {})};
      const response = await f.call('/inventory/' + operation, data, {uid: variant === 'outsider' ? 'outsider' : 'owner'});
      assert.equal(response.status, variant === 'outsider' ? 403 : 409);
      assert.equal(commits(f).length, 0); assert.deepEqual(f.fake.snapshot(), before);
    }
  });
  test(`${operation} unchanged retry preserves canonical result without duplicate audits`, async () => {
    const f = fixture({operation}), data = {...f.context, ...payload};
    assert.equal((await f.call('/inventory/' + operation, data)).status, 200);
    const replay = await f.call('/inventory/' + operation, data);
    assert.equal(replay.status, 200);
    // Metadata replays retain the original updated flag; other domains mark
    // the replay explicitly. Preserve each existing acknowledgement contract.
    assert.equal(replay.body[{create: 'created', update: 'updated', 'adjust-stock': 'adjusted', lifecycle: 'changed'}[operation]], operation === 'update');
    assert.equal(Object.keys(f.fake.snapshot()).filter(path => path.includes('/activities/')).length, 1);
  });
}

test('concurrent identity contexts do not mix actor IDs, roles or operation receipts', async () => {
  const f = fixture();
  const result = await Promise.all(['owner', 'staff'].map(uid => f.call('/inventory/create',
    {...f.context, ...createData}, {uid})));
  assert.ok(result.every(response => response.status === 200));
  const actors = Object.entries(f.fake.snapshot()).filter(([path]) => path.includes('/activities/')).map(([, row]) => row.actorUid).sort();
  assert.deepEqual(actors, ['owner', 'staff']);
  assert.notEqual(result[0].body.itemId, result[1].body.itemId);
});

test('archive/restore wire deletion removes both fields and preserves stock/expiry', async () => {
  const f = fixture({operation: 'lifecycle'}), before = f.fake.snapshot()['cafes/cafe/inventory/item'];
  assert.equal((await f.call('/inventory/lifecycle', {...f.context, ...lifecycleData})).status, 200);
  assert.equal((await f.call('/inventory/lifecycle', {...f.context, ...lifecycleData,
    action: 'restore', expectedVersion: 2, idempotencyKey: 'restore-request-0001'})).status, 200);
  const after = f.fake.snapshot()['cafes/cafe/inventory/item'];
  assert.equal(Object.hasOwn(after, 'archivedAt'), false); assert.equal(Object.hasOwn(after, 'archivedBy'), false);
  assert.equal(after.quantity, before.quantity); assert.deepEqual(after.expiryDate, before.expiryDate);
  const write = commits(f)[1].body.writes.find(write => write.update.name.endsWith('/inventory/item'));
  assert.ok(write.updateMask.fieldPaths.includes('`archivedAt`')); assert.ok(write.updateMask.fieldPaths.includes('`archivedBy`'));
  assert.equal(Object.hasOwn(write.update.fields, 'archivedAt'), false);
});

test('stock insufficient reason and overflow retain exact definite public errors', async () => {
  const f = fixture();
  assert.deepEqual(await f.call('/inventory/adjust-stock', {...f.context, ...stockData, direction: 'out', quantity: 6}),
    {status: 409, body: {error: 'failed-precondition', reason: 'insufficient-stock'}});
  const current = f.fake.snapshot()['cafes/cafe/inventory/item'];
  f.fake.replace('cafes/cafe/inventory/item', {...current, quantity: Number.MAX_SAFE_INTEGER});
  assert.deepEqual(await f.call('/inventory/adjust-stock', {...f.context, ...stockData}),
    {status: 409, body: {error: 'out-of-range'}});
  assert.equal(commits(f).length, 0);
});

test('metadata no-op and historical stock replay retain original versions/results', async () => {
  const f = fixture();
  assert.deepEqual(await f.call('/inventory/update', {...f.context, ...updateData, name: 'Rice'}),
    {status: 200, body: {cafeId: 'cafe', itemId: 'item', updated: false, version: 1}});
  const original = await f.call('/inventory/adjust-stock', {...f.context, ...stockData});
  assert.equal(original.status, 200);
  await f.call('/inventory/adjust-stock', {...f.context, ...stockData, expectedVersion: 2,
    direction: 'out', quantity: 7, idempotencyKey: 'stock-request-0002'});
  assert.deepEqual(await f.call('/inventory/adjust-stock', {...f.context, ...stockData}),
    {status: 200, body: {...original.body, adjusted: false}});
  assert.equal(f.fake.snapshot()['cafes/cafe/inventory/item'].quantity, 0);
});

test('native contention rereads membership and exposes canonical stale response without second commit', async () => {
  const f = fixture(); let first = true;
  f.fake.hooks.commit = () => {
    if (!first) return;
    first = false;
    for (const path of ['user_cafe_memberships/owner', 'cafes/cafe/members/owner']) {
      f.fake.replace(path, {...f.fake.snapshot()[path], membershipGeneration: 1});
    }
    return f.fake.nativeError(409, 'ABORTED');
  };
  assert.deepEqual(await f.call('/inventory/adjust-stock', {...f.context, ...stockData}),
    {status: 409, body: {error: 'aborted'}});
  assert.equal(commits(f).length, 1);
  assert.equal(f.fake.snapshot()['cafes/cafe/inventory/item'].quantity, 5);
});

for (const generation of [0, 7]) test(`all invitation routes retain response shapes at generation ${generation}`, async () => {
  const f = fixture({generation});
  const created = await invite(f);
  assert.equal(created.status, 200);
  assert.deepEqual(
    Object.keys(created.body).sort(),
    ['code', 'expiresAt', 'invitationId', 'shortCode'],
  );

  assert.match(created.body.shortCode, /^\d{6}$/);
  assert.notEqual(created.body.shortCode, created.body.code);

  assert.equal(
    JSON.stringify(f.fake.snapshot()).includes(
      JSON.stringify(created.body.shortCode),
    ),
    false,
  );
  assert.match(created.body.code, /^[a-f0-9]{32}\.[a-f0-9]{64}$/);
  assert.equal(created.body.expiresAt, '2026-11-12T00:00:00.000Z');
  assert.equal(JSON.stringify(f.fake.snapshot()).includes(created.body.code), false);
  assert.deepEqual(await f.call('/staff/reconcile', {...f.context, requestId: invitationData.requestId}),
    {status: 200, body: {state: 'committed', invitationState: 'pending'}});
  assert.deepEqual(commits(f).at(-1).body.writes, []);
  // Recipient has no membership: no universal pre-route membership gate.
  assert.equal(f.fake.snapshot()['user_cafe_memberships/joiner'], undefined);
  assert.deepEqual(await f.call('/staff/redeem', {code: created.body.code}, {uid: 'joiner'}),
    {status: 200, body: {joined: true, cafeId: 'cafe'}});
  assert.deepEqual(await f.call('/staff/reconcile', {...f.context, requestId: invitationData.requestId}),
    {status: 200, body: {state: 'committed', invitationState: 'redeemed'}});
  const second = await f.call('/staff/create', {...f.context, ...invitationData, requestId: 'request_123456780'});
  assert.deepEqual(await f.call('/staff/revoke', {...f.context, invitationId: second.body.invitationId}),
    {status: 200, body: {revoked: true}});
  assert.deepEqual(await f.call('/staff/reconcile', {...f.context, requestId: 'request_123456780'}),
    {status: 200, body: {state: 'committed', invitationState: 'revoked'}});
});

test('Staff cannot issue/revoke/observe invitations or elevate through client flags', async () => {
  const f = fixture(), created = await invite(f);
  for (const [path, data] of [['create', {...f.context, ...invitationData}],
    ['revoke', {...f.context, invitationId: created.body.invitationId}],
    ['reconcile', {...f.context, requestId: invitationData.requestId}]]) {
    assert.deepEqual(await f.call('/staff/' + path, data, {uid: 'staff'}), {status: 403, body: {error: 'permission-denied'}});
  }
  for (const flag of ['allowRejoin', 'role', 'actorUid', 'targetGeneration']) {
    assert.deepEqual(await f.call('/staff/create', {...f.context, ...invitationData, [flag]: true}),
      {status: 400, body: {error: 'invalid-argument'}});
  }
});

test('REAL composition isolates consecutive invitations and rejects an active recipient duplicate', async () => {
  const sent = [];
  const f = fixture({real: true, enableInvitationLinks: true,
    emailDispatch: async message => { sent.push(message); return 'accepted'; }});
  const first = await invite(f);
  assert.ok(sent[0].text.includes(publicOrigin + '/staff/accept#invite=' + first.body.code));
  assert.ok(sent[0].text.includes(first.body.shortCode));
  const second = await f.call('/staff/create', {...f.context, email: 'other@example.test',
    requestId: 'request_123456790'});
  const duplicate = await f.app.fetch(new Request(publicOrigin + '/staff/create', {
    method: 'POST', headers: {authorization: `Bearer ${f.token()}`,'content-type': 'application/json', origin},
    body: JSON.stringify({...f.context, email: ' JOINER@example.test ', requestId: 'request_123456791'}),
  }));
  assert.equal(first.status, 200);
  assert.equal(second.status, 200);
  assert.equal(first.body.delivery, 'accepted');
  assert.equal(second.body.delivery, 'accepted');
  assert.notEqual(first.body.code, second.body.code);
  assert.equal(duplicate.status, 409);
  assert.equal(duplicate.headers.get('x-velora-invitation-reason'), 'invitation-pending');
  assert.equal(duplicate.headers.get('access-control-expose-headers'), 'x-velora-invitation-reason');
  assert.deepEqual(await duplicate.json(), {error: 'failed-precondition'});
  assert.deepEqual(sent.map(message => message.to), ['joiner@example.test', 'other@example.test']);
  assert.match(sent[0].text, /Example Bakery/);
  assert.match(sent[0].text, /Workspace category: Bakery/);
  assert.match(first.body.shortCode, /^\d{6}$/);
  assert.match(second.body.shortCode, /^\d{6}$/);

  assert.ok(sent[0].text.includes(first.body.shortCode));
  assert.ok(sent[1].text.includes(second.body.shortCode));

  assert.equal(
    JSON.stringify(f.fake.snapshot()).includes(
      JSON.stringify(first.body.shortCode),
    ),
    false,
  );

  assert.equal(
    JSON.stringify(f.fake.snapshot()).includes(
      JSON.stringify(second.body.shortCode),
    ),
    false,
  );
  assert.ok(!JSON.stringify(f.fake.snapshot()).includes(first.body.code));
  const revoke = await f.call('/staff/revoke', {...f.context, invitationId: second.body.invitationId});
  assert.deepEqual(revoke, {status: 200, body: {revoked: true}});
  const list = await f.call('/staff/list', {...f.context, view: 'invitations'});
  assert.deepEqual(Object.fromEntries(list.body.invitations.map(row => [row.email, row.status])),
    {'joiner@example.test': 'pending', 'other@example.test': 'revoked'});
  const joined = await f.call('/staff/redeem', {code: first.body.code}, {uid: 'joiner'});
  assert.deepEqual(joined, {status: 200, body: {joined: true, cafeId: 'cafe'}});
  assert.equal((await f.call('/staff/create', {...f.context, email: 'other@example.test',
    requestId: 'request_123456792'})).status, 200);
});

test('REAL composition preserves issuance when Brevo config is missing or sending fails', async () => {
  for (const delivery of ['unavailable', 'rejected', 'unknown']) {
    const emailDispatch = delivery === 'unavailable' ? undefined : async () => delivery;
    const f = fixture({real: true, emailDispatch});
    const response = await invite(f);
    assert.equal(response.status, 200);
    assert.equal(response.body.delivery, delivery);
    assert.equal(f.fake.snapshot()[`workspace_invitations/${response.body.invitationId}`].status, 'pending');
  }
});

test('invitation duplicate ID, issuer generation and absent receipt retain safe semantics', async () => {
  const f = fixture(); await invite(f);
  assert.deepEqual(await invite(f), {status: 409, body: {error: 'already-exists'}});
  assert.deepEqual(await f.call('/staff/reconcile', {...f.context, requestId: 'request_999999999'}),
    {status: 200, body: {state: 'unknown'}});
  for (const path of ['user_cafe_memberships/owner', 'cafes/cafe/members/owner']) {
    f.fake.replace(path, {...f.fake.snapshot()[path], membershipGeneration: 1});
  }
  assert.deepEqual(await f.call('/staff/reconcile', {...f.context, requestId: invitationData.requestId}),
    {status: 409, body: {error: 'failed-precondition'}});
});

test('invitation expired observation is read-only; replayed revocation has identical shape', async () => {
  const f = fixture(), created = await invite(f);
  const path = `workspace_invitations/${created.body.invitationId}`;
  f.fake.replace(path, {...f.fake.snapshot()[path], expiresAt: new Date(initial + 1)});
  f.advance(2);
  assert.deepEqual(await f.call('/staff/reconcile', {...f.context, requestId: invitationData.requestId}),
    {status: 200, body: {state: 'committed', invitationState: 'expired'}});
  assert.deepEqual(commits(f).at(-1).body.writes, []);
  const data = {...f.context, invitationId: created.body.invitationId};
  for (let i = 0; i < 2; i++) assert.deepEqual(await f.call('/staff/revoke', data), {status: 200, body: {revoked: true}});
  assert.deepEqual(commits(f).at(-1).body.writes, []);
});

test('concurrent invitation redemption admits one membership and preserves atomic links', async () => {
  const f = fixture(), created = await invite(f);
  const results = await Promise.all([f.call('/staff/redeem', {code: created.body.code}, {uid: 'joiner'}),
    f.call('/staff/redeem', {code: created.body.code}, {uid: 'joiner'})]);
  assert.equal(results.filter(result => result.status === 200).length, 1);
  assert.equal(results.filter(result => result.status === 409).length, 1);
  const state = f.fake.snapshot();
  assert.equal(state['user_cafe_memberships/joiner'].cafeId, 'cafe');
  assert.equal(state['cafes/cafe/members/joiner'].role, 'staff');
  assert.equal(state[`workspace_invitations/${created.body.invitationId}`].redeemedBy, 'joiner');
});

for (const state of ['wrong-email', 'expired', 'revoked', 'existing-membership']) test(`invitation redeem rejects ${state}`, async () => {
  const f = fixture(), created = await invite(f), path = `workspace_invitations/${created.body.invitationId}`;
  let uid = 'joiner';
  if (state === 'wrong-email') uid = 'outsider';
  if (state === 'existing-membership') {
    const link = {uid: 'joiner', cafeId: 'other', status: 'inactive', schemaVersion: 1, membershipGeneration: 1};
    f.fake.replace('user_cafe_memberships/joiner', link);
  }
  if (state === 'expired') f.fake.replace(path, {...f.fake.snapshot()[path], expiresAt: new Date(initial - 1)});
  if (state === 'revoked') await f.call('/staff/revoke', {...f.context, invitationId: created.body.invitationId});
  const response = await f.call('/staff/redeem', {code: created.body.code}, {uid});
  assert.equal(response.status, {'wrong-email': 403, expired: 409, revoked: 409, 'existing-membership': 409}[state]);
  assert.notEqual(f.fake.snapshot()[path].status, 'redeemed');
});

test('native contention retry preserves invitation ID/code and leaves one issuance', async () => {
  const f = fixture(); f.fake.commitModes.push('abort');
  const response = await invite(f); assert.equal(response.status, 200);
  assert.equal(commits(f).length, 2);
  assert.deepEqual(commits(f)[0].body.writes, commits(f)[1].body.writes);
  assert.equal(Object.keys(f.fake.snapshot()).filter(path => path.startsWith('workspace_invitations/')).length, 1);
});

for (const route of ['inventory', 'invitation']) for (const mode of ['lost', 'applied-lost', 'malformed']) {
  test(`${route} ${mode} commit remains uncertain, no automatic retry or secret delivery`, async () => {
    const f = fixture(); f.fake.commitModes.push(mode);
    const response = route === 'inventory' ? await f.call('/inventory/adjust-stock', {...f.context, ...stockData}) : await invite(f);
    assert.deepEqual(response, {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
    assert.equal(commits(f).length, 1);
    if (route === 'invitation') {
      assert.deepEqual(await f.call('/staff/reconcile', {...f.context, requestId: invitationData.requestId}),
        {status: 200, body: mode === 'lost' ? {state: 'unknown'} : {state: 'committed', invitationState: 'pending'}});
      assert.deepEqual(commits(f).at(-1).body.writes, []);
    }
  });
}

for (const kind of ['missing', 'signature', 'project', 'issuer', 'expired', 'unverified', 'disabled', 'revoked']) {
  test(`identity ${kind} fails before Firestore dispatch`, async () => {
    const f = fixture(); let bearer = f.token();
    if (kind === 'missing') bearer = null;
    if (kind === 'signature') { const parts = bearer.split('.'); const sig = Buffer.from(parts[2], 'base64url'); sig[0] ^= 1; parts[2] = sig.toString('base64url'); bearer = parts.join('.'); }
    if (kind === 'project') bearer = f.token('owner', {aud: 'velora-73222'});
    if (kind === 'issuer') bearer = f.token('owner', {iss: 'https://evil.invalid'});
    if (kind === 'expired') bearer = f.token('owner', {exp: initial / 1000});
    if (kind === 'unverified') f.accounts.owner.emailVerified = false;
    if (kind === 'disabled') f.accounts.owner.disabled = true;
    if (kind === 'revoked') f.accounts.owner.validSince = String(initial / 1000 + 1);
    assert.deepEqual(await f.call('/inventory/create', {...f.context, ...createData}, {bearer}),
      {status: 401, body: {error: 'unauthenticated'}});
    assert.equal(f.fake.calls.length, 0);
  });
}

test('CORS preflight and denied origins do no identity lookup or transaction; native POST still requires auth', async () => {
  const f = fixture();
  assert.deepEqual(await f.call('/inventory/create', undefined, {method: 'OPTIONS', bearer: null,
    headers: {'access-control-request-method': 'POST', 'access-control-request-headers': 'authorization,content-type'}}),
    {status: 204, body: null});
  assert.equal((await f.call('/inventory/create', {}, {from: 'null'})).status, 403);
  assert.equal((await f.call('/inventory/create', {}, {from: 'https://evil.invalid'})).status, 403);
  assert.equal(f.wireCalls.length, 0);
  assert.deepEqual(await f.call('/inventory/create', {...f.context, ...createData}, {from: null, bearer: null}),
    {status: 401, body: {error: 'unauthenticated'}});
  assert.equal((await f.call('/inventory/create', {...f.context, ...createData}, {from: null})).status, 200);
});

test('body schema/size and fixed route isolation retain existing contracts', async () => {
  const f = fixture();
  assert.deepEqual(await f.call('/inventory/create', {}, {raw: '{'}), {status: 400, body: {error: 'invalid-argument'}});
  assert.deepEqual(await f.call('/staff/create', {}, {raw: ' '.repeat(2049)}), {status: 413, body: {error: 'too-large'}});
  assert.deepEqual(await f.call('/inventory/create', {}, {raw: ' '.repeat(4097)}), {status: 413, body: {error: 'too-large'}});
  for (const path of ['/workspace/delete', '/staff/promote', '/menu/delete', '/menu/create', '/menu/get', '/menu/list', '/menu/update', '/menu/lifecycle', '/ai/generate', '/inventory/reconcile/extra']) {
    assert.deepEqual(await f.call(path, {}), {status: 404, body: {error: 'not-found'}});
  }
  assert.equal(f.fake.calls.length, 0);
});

test('identity is rechecked after body consumption before transaction dispatch', async () => {
  const f = fixture(); let read = false;
  const body = JSON.stringify({...f.context, ...createData});
  const response = await f.app.fetch({url: publicOrigin + '/inventory/create', method: 'POST',
    headers: new Headers({origin, authorization: `Bearer ${f.token()}`, 'content-type': 'application/json'}),
    body: {getReader: () => ({read: async () => {
      if (!read) { read = true; return {value: new TextEncoder().encode(body), done: false}; }
      f.advance(3600000); return {done: true};
    }, cancel: async () => {}})}});
  assert.equal(response.status, 503);
  assert.deepEqual(await response.json(), {error: 'unavailable', outcomeUnknown: true});
  assert.equal(f.fake.calls.length, 0);
});

test('fresh account disablement at dispatch cannot reuse initial authentication', async () => {
  const f = fixture(); let lookups = 0;
  f.hooks.transport = url => {
    if (url.endsWith('accounts:lookup') && ++lookups === 2) f.accounts.owner.disabled = true;
  };
  assert.deepEqual(await f.call('/inventory/create', {...f.context, ...createData}),
    {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  assert.equal(lookups, 2); assert.equal(f.fake.calls.length, 0);
});

test('application admission holds pending commit and refuses overflow before identity work', async () => {
  const f = fixture({maxConcurrent: 1}); let release, entered;
  const gate = new Promise(resolve => { release = resolve; }), started = new Promise(resolve => { entered = resolve; });
  f.fake.hooks.commit = async () => { entered(); await gate; };
  const first = f.call('/inventory/create', {...f.context, ...createData}); await started;
  const requests = f.wireCalls.length;
  assert.deepEqual(await f.call('/inventory/create', {...f.context, ...createData}),
    {status: 429, body: {error: 'resource-exhausted'}});
  assert.equal(f.wireCalls.length, requests);
  assert.equal((await f.call('/staff/redeem', {}, {method: 'OPTIONS', bearer: null,
    headers: {'access-control-request-method': 'POST'}})).status, 204);
  release(); assert.equal((await first).status, 200);
  assert.equal((await f.call('/inventory/create', {...f.context, ...createData})).status, 200);
});

test('verification deadline cannot resume dispatch after late account completion', async () => {
  const f = fixture({verificationTimeoutMs: 15, identityTimeoutMs: 100, httpTimeoutMs: 100});
  let release;
  const gate = new Promise(resolve => { release = resolve; });
  f.hooks.transport = async url => { if (url.endsWith('accounts:lookup')) await gate; };
  assert.deepEqual(await f.call('/inventory/create', {...f.context, ...createData}),
    {status: 408, body: {error: 'deadline-exceeded'}});
  release(); await new Promise(resolve => setTimeout(resolve, 10));
  assert.equal(f.fake.calls.length, 0);
});

for (const uid of ['owner', 'staff']) for (const generation of [0, 7]) for (const [operation, payload] of operations) {
  test(`shared-store observation ${uid} generation=${generation} ${operation} is historically bound and write-free`, async () => {
    const f = fixture({generation, operation}), request = {...f.context, ...payload};
    const original = await f.call('/inventory/' + operation, request);
    assert.equal(original.status, 200);
    const before = f.fake.snapshot(), count = commits(f).length;
    assert.deepEqual(await f.call('/inventory/reconcile', {operation, request}),
      {status: 200, body: {state: 'committed', result: original.body}});
    assert.deepEqual(f.fake.snapshot(), before);
    assert.deepEqual(commits(f)[count].body.writes, []);
  });
}

test('reconcile preflight is explicit, unknown receipts remain unknown and no extra routes activate', async () => {
  const f = fixture();
  assert.deepEqual(await f.call('/inventory/reconcile', undefined, {method: 'OPTIONS', bearer: null,
    headers: {'access-control-request-method': 'POST', 'access-control-request-headers': 'authorization,content-type'}}),
    {status: 204, body: null});
  assert.equal(f.wireCalls.length, 0);
  const envelope = {operation: 'adjust-stock', request: {...f.context, ...stockData}};
  assert.deepEqual(await f.call('/inventory/reconcile', envelope), {status: 200, body: {state: 'unknown'}});
  assert.deepEqual(commits(f).at(-1).body.writes, []);
  assert.equal((await f.call('/inventory/reconcile', envelope, {bearer: null})).status, 401);
  assert.equal((await f.call('/inventory/reconcile', envelope, {from: 'null'})).status, 403);
  assert.equal((await f.call('/inventory/reconcile', {...envelope, receiptPath: 'arbitrary'})).status, 400);
  assert.equal((await f.call('/inventory/reconcile', envelope, {uid: 'outsider'})).status, 403);
});

test('lost mutation acknowledgement is observed without reissuing mutation or exposing current stock', async () => {
  const f = fixture(), request = {...f.context, ...stockData}; f.fake.commitModes.push('applied-lost');
  assert.deepEqual(await f.call('/inventory/adjust-stock', request),
    {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  assert.equal(commits(f).length, 1);
  await f.call('/inventory/adjust-stock', {...request, expectedVersion: 2, quantity: 7,
    direction: 'out', idempotencyKey: 'stock-request-0002'});
  const before = f.fake.snapshot();
  assert.deepEqual(await f.call('/inventory/reconcile', {operation: 'adjust-stock', request}),
    {status: 200, body: {state: 'committed', result: {cafeId: 'cafe', itemId: 'item', direction: 'in',
      quantity: 2, resultingQuantity: 7, version: 2, adjusted: true}}});
  assert.equal(f.fake.snapshot()['cafes/cafe/inventory/item'].quantity, 0);
  assert.deepEqual(f.fake.snapshot(), before); assert.deepEqual(commits(f).at(-1).body.writes, []);
});

test('observer denies wrong original workspace/generation and invalid signature before disclosure', async () => {
  const f = fixture({generation: 7}), request = {...f.context, ...stockData};
  await f.call('/inventory/adjust-stock', request);
  for (const changed of [{expectedCafeId: 'other'}, {expectedMembershipGeneration: 0}]) {
    assert.deepEqual(await f.call('/inventory/reconcile', {operation: 'adjust-stock', request: {...request, ...changed}}),
      {status: 409, body: {error: 'aborted'}});
  }
  assert.deepEqual(await f.call('/inventory/reconcile', {operation: 'adjust-stock', request}, {uid: 'staff'}),
    {status: 200, body: {state: 'unknown'}});
  assert.deepEqual(await f.call('/inventory/reconcile', {operation: 'adjust-stock', request}, {bearer: 'forged'}),
    {status: 401, body: {error: 'unauthenticated'}});
});

const setupData = {businessName: 'New bakery', businessType: 'bakery', address: 'Test street', inventoryUnit: 'kg',
  lowStockAlerts: true, expiryReminders: true, reminderDays: 3};
const removeData = {targetUid: 'staff', expectedCafeId: 'cafe', expectedActorGeneration: 0,
  expectedGeneration: 0, idempotencyKey: 'remove-request-0001'};

test('new workspace route uses fresh signed identity without requiring membership', async () => {
  let ids = 0;
  const f = fixture({workspaceIdFactory: () => { ids++; return 'new-bakery'; }});
  f.fake.commitModes.push('abort');
  assert.deepEqual(await f.call('/workspace/create', setupData, {uid: 'outsider'}),
    {status: 200, body: {cafeId: 'new-bakery', created: true}});
  assert.equal(ids, 1);
  assert.equal(f.fake.snapshot()['cafes/new-bakery'].ownerUid, 'outsider');
  assert.deepEqual(commits(f)[0].body.writes, commits(f)[1].body.writes);
  assert.deepEqual(await f.call('/workspace/create', setupData, {uid: 'outsider'}),
    {status: 200, body: {cafeId: 'new-bakery', created: false}});
  assert.equal((await f.call('/workspace/create', setupData, {uid: 'staff'})).status, 409);
  assert.equal((await f.call('/workspace/create', {...setupData, ownerUid: 'owner'}, {uid: 'joiner'})).status, 400);
});

for (const path of ['/workspace/create', '/staff/list', '/staff/remove', '/staff/remove/reconcile']) {
  test(`new route ${path} has exact-origin preflight and requires verified identity`, async () => {
    const f = fixture();
    assert.equal((await f.call(path, {}, {method: 'OPTIONS', bearer: null,
      headers: {'access-control-request-method': 'POST', 'access-control-request-headers': 'authorization,content-type'}})).status, 204);
    assert.equal(f.wireCalls.length, 0);
    assert.equal((await f.call(path, {}, {bearer: null})).status, 401);
    assert.equal((await f.call(path, {}, {from: 'null'})).status, 403);
    assert.equal((await f.call(path, {}, {bearer: f.token('owner', {aud: 'velora-73222'})})).status, 401);
    assert.equal(f.fake.calls.length, 0);
  });
}

test('REAL composition blocks unverified provisioning and bootstraps a verified Owner once', async () => {
  const f = fixture({real: true, workspaceIdFactory: () => 'new-bakery'});
  const caller = uid => ({uid, bearer: f.token(uid, {email_verified: false})});
  f.accounts.outsider.emailVerified = false;
  const stale = caller('outsider');
  assert.equal((await f.call('/workspace/create', setupData, stale)).status, 401);
  f.accounts.outsider.emailVerified = true;
  assert.equal((await f.call('/workspace/create', setupData, stale)).status, 401);
  assert.equal((await f.call('/workspace/create', setupData, {uid: 'staff'})).status, 409);
  assert.deepEqual(await f.call('/workspace/create', setupData, {uid: 'outsider'}),
    {status: 200, body: {cafeId: 'new-bakery', created: true}});
  assert.deepEqual(await f.call('/workspace/create', setupData, {uid: 'outsider'}),
    {status: 200, body: {cafeId: 'new-bakery', created: false}});
  assert.equal(f.fake.snapshot()['cafes/new-bakery'].ownerUid, 'outsider');
  assert.equal(f.fake.snapshot()['cafes/cafe'].ownerUid, 'owner');
});

test('invitation management and redemption require verified email', async () => {
  const f = fixture({real: true});
  const caller = uid => ({uid, bearer: f.token(uid, {email_verified: false})});
  for (const uid of ['owner', 'joiner']) f.accounts[uid].emailVerified = false;
  const request = {...f.context, ...invitationData};
  assert.equal((await f.call('/staff/create', request, {uid: 'staff'})).status, 403);
  assert.equal((await f.call('/staff/create', request, {uid: 'outsider'})).status, 403);
  assert.equal((await f.call('/staff/create', request, caller('owner'))).status, 401);
  f.accounts.owner.emailVerified = true;
  const issued = await f.call('/staff/create', request, {uid: 'owner'});
  assert.equal(issued.status, 200);
  assert.equal(issued.body.delivery, 'unavailable');
  assert.match(issued.body.shortCode, /^[0-9]{6}$/);
  assert.equal((await f.call('/staff/list', {...f.context, view: 'invitations'}, {uid: 'owner'})).status, 200);
  assert.equal((await f.call('/staff/list', f.context, {uid: 'owner'})).body.members[0].uid, 'owner');
  const redeem = {code: issued.body.shortCode};
  assert.equal((await f.call('/staff/redeem', redeem, caller('joiner'))).status, 401);
  assert.equal((await f.call('/staff/redeem', redeem, {uid: 'outsider'})).status, 403);
  f.accounts.joiner.emailVerified = true;
  assert.deepEqual(await f.call('/staff/redeem', redeem, {uid: 'joiner'}),
    {status: 200, body: {joined: true, cafeId: 'cafe'}});
  assert.equal((await f.call('/staff/redeem', redeem, {uid: 'joiner'})).status, 409);
  assert.equal(f.fake.snapshot()['cafes/cafe/members/joiner'].role, 'staff');
});

test('Owner roster versus Staff visibility uses fresh bounded account directory and revalidation', async () => {
  const f = fixture(), created = await invite(f);
  await f.call('/staff/redeem', {code: created.body.code}, {uid: 'joiner'});
  const before = f.fake.snapshot();
  const owner = await f.call('/staff/list', {}), staff = await f.call('/staff/list', {}, {uid: 'staff'});
  assert.equal(owner.status, 200); assert.equal(owner.body.members.length, 3);
  assert.deepEqual(staff.body.members.map(member => member.uid), ['owner', 'staff']);
  assert.equal(JSON.stringify(owner.body).includes('validSince'), false);
  assert.deepEqual(f.fake.snapshot(), before);
  assert.equal((await f.call('/staff/list', {}, {uid: 'outsider'})).status, 403);
  assert.equal((await f.call('/staff/list', {targetUid: 'outsider'})).status, 400);
});

test('fresh account disablement blocks removal before any Firestore mutation', async () => {
  const f = fixture(); let lookups = 0;
  f.hooks.transport = url => { if (url.endsWith('accounts:lookup') && ++lookups === 2) f.accounts.owner.disabled = true; };
  assert.deepEqual(await f.call('/staff/remove', removeData),
    {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  assert.equal(commits(f).length, 0);
  assert.equal(f.fake.snapshot()['user_cafe_memberships/staff'].status, 'active');
});

test('default composition performs no email lookup and does not enable rejoin', async () => {
  const f = fixture();
  await f.call('/staff/remove', removeData);
  const created = await f.call('/staff/create', {...f.context, email: 'staff@example.test', requestId: 'rejoin_request_0001'});
  assert.equal(created.status, 200);
  const stored = f.fake.snapshot()[`workspace_invitations/${created.body.invitationId}`];
  assert.equal(stored.bindingVersion, undefined);
  assert.equal(f.wireCalls.some(call => call.url.endsWith('accounts:lookup') && JSON.parse(call.body).email), false);
  assert.deepEqual(await f.call('/staff/redeem', {code: created.body.code}, {uid: 'staff'}),
    {status: 409, body: {error: 'already-exists'}});
  assert.equal(f.fake.snapshot()['user_cafe_memberships/staff'].status, 'inactive');
});

test('offline trusted rejoin uses independent issuer/target bindings and replaces only proven tombstones', async () => {
  const f = fixture({generation: 7, allowInvitationRejoin: true});
  for (const path of ['user_cafe_memberships/staff', 'cafes/cafe/members/staff']) {
    f.fake.replace(path, {...f.fake.snapshot()[path], membershipGeneration: 3});
  }
  const request = {...removeData, expectedActorGeneration: 7, expectedGeneration: 3};
  const removed = await f.call('/staff/remove', request); assert.equal(removed.status, 200);
  assert.equal(removed.body.resultGeneration, 4);
  const removalEvent = f.fake.snapshot()[`cafes/cafe/membership_events/${removed.body.eventId}`];
  const created = await f.call('/staff/create', {...f.context, email: 'staff@example.test', requestId: 'rejoin_request_0001'});
  assert.equal(created.status, 200);
  const invitation = f.fake.snapshot()[`workspace_invitations/${created.body.invitationId}`];
  assert.equal(invitation.issuerMembershipGeneration, 7); assert.equal(invitation.targetGeneration, 4);
  assert.equal(invitation.targetUid, 'staff'); assert.equal(invitation.bindingVersion, 1);
  assert.deepEqual(
    Object.keys(created.body).sort(),
    ['code', 'expiresAt', 'invitationId', 'shortCode'],
  );

  assert.match(created.body.shortCode, /^\d{6}$/);
  assert.notEqual(created.body.shortCode, created.body.code);

  assert.equal(
    JSON.stringify(f.fake.snapshot()).includes(
      JSON.stringify(created.body.shortCode),
    ),
    false,
  );
  assert.deepEqual(await f.call('/staff/redeem', {code: created.body.code}, {uid: 'staff'}),
    {status: 200, body: {joined: true, cafeId: 'cafe', generation: 5}});
  const before = f.fake.snapshot();
  assert.equal(before['user_cafe_memberships/staff'].status, 'active');
  assert.equal(Object.hasOwn(before['user_cafe_memberships/staff'], 'removedAt'), false);
  assert.deepEqual(before[`cafes/cafe/membership_events/${removed.body.eventId}`], removalEvent);
  assert.deepEqual(await f.call('/staff/remove', request), {status: 200, body: {...removed.body, changed: false}});
  assert.deepEqual(f.fake.snapshot(), before);
  const rejoinWrite = commits(f).find(call => call.body.writes.some(write => write.update?.name.includes('/membership_events/rejoin_')));
  for (const path of ['/user_cafe_memberships/staff', '/cafes/cafe/members/staff']) {
    const write = rejoinWrite.body.writes.find(write => write.update?.name.endsWith(path));
    assert.ok(write); assert.equal(write.updateMask, undefined);
  }
  assert.equal((await f.call('/staff/remove', {...request, expectedActorGeneration: 5,
    expectedGeneration: 7, idempotencyKey: 'remove-request-0002'})).status, 409);
});

test('old removal replay racing with rejoin cannot deactivate the later episode', async () => {
  const f = fixture({allowInvitationRejoin: true});
  const removed = await f.call('/staff/remove', removeData);
  const created = await f.call('/staff/create', {...f.context, email: 'staff@example.test', requestId: 'rejoin_request_0001'});
  const results = await Promise.all([f.call('/staff/remove', removeData),
    f.call('/staff/redeem', {code: created.body.code}, {uid: 'staff'})]);
  assert.deepEqual(results[0], {status: 200, body: {...removed.body, changed: false}});
  assert.deepEqual(results[1], {status: 200, body: {joined: true, cafeId: 'cafe', generation: 2}});
  assert.equal(f.fake.snapshot()['user_cafe_memberships/staff'].membershipGeneration, 2);
  assert.equal(f.fake.snapshot()['user_cafe_memberships/staff'].status, 'active');
});

test('issuer change invalidates a bound invitation while current Owner can still revoke it', async () => {
  const f = fixture({allowInvitationRejoin: true}); await f.call('/staff/remove', removeData);
  const created = await f.call('/staff/create', {...f.context, email: 'staff@example.test', requestId: 'rejoin_request_0001'});
  for (const path of ['user_cafe_memberships/owner', 'cafes/cafe/members/owner']) {
    f.fake.replace(path, {...f.fake.snapshot()[path], membershipGeneration: 7});
  }
  assert.deepEqual(await f.call('/staff/redeem', {code: created.body.code}, {uid: 'staff'}),
    {status: 403, body: {error: 'permission-denied'}});
  assert.deepEqual(await f.call('/staff/revoke', {...f.context, expectedMembershipGeneration: 7, invitationId: created.body.invitationId}),
    {status: 200, body: {revoked: true}});
  assert.equal(f.fake.snapshot()['user_cafe_memberships/staff'].status, 'inactive');
});

test('target changed after invitation binding cannot be replaced by stale rejoin evidence', async () => {
  const f = fixture({allowInvitationRejoin: true}); await f.call('/staff/remove', removeData);
  const created = await f.call('/staff/create', {...f.context, email: 'staff@example.test', requestId: 'rejoin_request_0001'});
  for (const path of ['user_cafe_memberships/staff', 'cafes/cafe/members/staff']) {
    f.fake.replace(path, {...f.fake.snapshot()[path], status: 'active', membershipGeneration: 2});
  }
  assert.equal((await f.call('/staff/redeem', {code: created.body.code}, {uid: 'staff'})).status, 409);
  assert.equal(f.fake.snapshot()['user_cafe_memberships/staff'].membershipGeneration, 2);
});

test('private account lookup failures disclose no raw response or credentials', async () => {
  const f = fixture({allowInvitationRejoin: true});
  f.hooks.transport = (url, options) => {
    if (url.endsWith('accounts:lookup') && JSON.parse(options.body).email) return Response.json({users: [{localId: 'SECRET'}, {localId: 'other'}]});
  };
  assert.deepEqual(await f.call('/staff/create', {...f.context, email: 'staff@example.test', requestId: 'rejoin_request_0001'}),
    {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  assert.equal(commits(f).length, 0);
  assert.equal((await f.call('/staff/accounts', {})).status, 404);
  assert.equal((await f.call('/staff/create', {...f.context, ...invitationData, allowRejoin: true})).status, 400);
});

async function generateHistoryRecipe(f, uid = 'owner') {
  const issued = await f.issueAi({}, {uid});
  assert.equal(issued.status, 200);

  const generated = await f.generateAi(
    issued.body.ticketId, {}, {uid},
  );

  assert.equal(generated.status, 200);
  assert.ok(generated.body.recipes.length > 0);

  return generated.body;
}

function requestHistory(f, uid = 'owner', data = {}) {
  return f.call('/recipes/history', {
    ...f.context,
    ...data,
  }, {uid});
}

test('REAL Discover requires verified email for both Owner and Staff', async () => {
  const f = aiFixture({real: true});
  f.accounts.owner.emailVerified = false;
  f.accounts.staff.emailVerified = false;
  const owner = {uid: 'owner', bearer: f.token('owner', {email_verified: false})};
  const staff = {uid: 'staff', bearer: f.token('staff', {email_verified: false})};
  assert.notEqual((await f.issueAi({}, staff)).status, 200);
  assert.equal(f.providerCalls.length, 0);
  assert.equal((await f.issueAi({}, owner)).status, 401);
  f.accounts.owner.emailVerified = true;
  const issued = await f.issueAi({}, {uid: 'owner'});
  assert.equal(issued.status, 200);
  const start = f.wireCalls.length;
  const generated = await f.generateAi(issued.body.ticketId, {}, {uid: 'owner'});
  assert.equal(generated.status, 200);
  assert.ok(generated.body.recipes.length);
  assert.equal(f.providerCalls.length, 1);
  assert.ok(f.wireCalls.length - start + f.providerCalls.length <= 50);
});

test('REAL History REST shares generated recipes', async t => {
  const f = aiFixture({real: true});
  const generated = await generateHistoryRecipe(f);
  const before = f.fake.snapshot();

  const start = f.wireCalls.length;
  const owner = await requestHistory(f, 'owner');

  assert.equal(owner.status, 200);
  assert.equal(owner.body.schemaVersion, 1);
  assert.equal(owner.body.cafeId, 'cafe');
  assert.ok(owner.body.entries.length > 0);

  const count = f.wireCalls.length - start;
  t.diagnostic(`History read: ${count} external requests`);
  assert.ok(count <= 40);

  const staff = await requestHistory(f, 'staff');

  assert.equal(staff.status, 200);

  assert.deepEqual(
    staff.body.entries.map(e => e.recipe),
    owner.body.entries.map(e => e.recipe),
  );

  assert.deepEqual(
    owner.body.entries[0].recipe,
    generated.recipes[0],
  );

  assert.equal(f.providerCalls.length, 1);
  assert.deepEqual(f.fake.snapshot(), before);
});

test('REAL History REST returns empty history without AI', async () => {
  const f = aiFixture({real: true});
  const before = f.fake.snapshot();

  const result = await requestHistory(f, 'staff');

  assert.equal(result.status, 200);
  assert.deepEqual(result.body.entries, []);
  assert.equal(f.providerCalls.length, 0);
  assert.deepEqual(f.fake.snapshot(), before);
});

test('REAL History REST denies mismatched workspace', async () => {
  const f = aiFixture({real: true});

  await generateHistoryRecipe(f);

  const before = f.fake.snapshot();

  const result = await requestHistory(f, 'staff', {
    expectedCafeId: 'other',
  });

  assert.equal(result.status, 409);
  assert.equal(result.body.entries, undefined);
  assert.equal(f.providerCalls.length, 1);
  assert.deepEqual(f.fake.snapshot(), before);
});

test('REAL History REST requires authenticated identity', async () => {
  const f = aiFixture({real: true});

  const result = await f.call(
    '/recipes/history',
    f.context,
    {bearer: null},
  );

  assert.equal(result.status, 401);
  assert.equal(f.providerCalls.length, 0);
  assert.equal(commits(f).length, 0);
});

test('REAL History REST rejects disabled account', async () => {
  const f = aiFixture({real: true});

  await generateHistoryRecipe(f);

  f.accounts.staff.disabled = true;

  const before = f.fake.snapshot();
  const result = await requestHistory(f, 'staff');

  assert.equal(result.status, 401);
  assert.equal(result.body.entries, undefined);
  assert.equal(f.providerCalls.length, 1);
  assert.deepEqual(f.fake.snapshot(), before);
});

test('REAL History REST checks current ingredient availability', async () => {
  const f = aiFixture({real: true});

  await generateHistoryRecipe(f);

  const initialHistory = await requestHistory(f);

  assert.equal(initialHistory.status, 200);
  assert.equal(
    initialHistory.body.entries[0].availability.canPrepare,
    true,
  );

  const path = 'cafes/cafe/inventory/item';

  f.fake.replace(path, {
    ...f.fake.snapshot()[path],
    quantity: 0,
  });

  const before = f.fake.snapshot();
  const result = await requestHistory(f, 'staff');

  assert.equal(result.status, 200);

  assert.equal(
    result.body.entries[0].availability.canPrepare,
    false,
  );

  assert.ok(
    result.body.entries[0].availability.missingIngredients.includes('item'),
  );

  assert.equal(f.providerCalls.length, 1);
  assert.deepEqual(f.fake.snapshot(), before);
});

test('REAL History REST excludes expired recipes', async () => {
  const f = aiFixture({real: true});

  await generateHistoryRecipe(f);

  const path = 'cafes/cafe/recipe_history/current';
  const history = f.fake.snapshot()[path];
  const retention = 30 * 24 * 60 * 60 * 1000;

  assert.ok(history);
  assert.ok(history.entries.length > 0);

  const fresh = await requestHistory(f);

  assert.equal(fresh.status, 200);
  assert.ok(fresh.body.entries.length > 0);

  // Age only the stored recipes.
  // Keep authentication and the application clock unchanged.
  f.fake.replace(path, {
    ...history,
    entries: history.entries.map(entry => ({
      ...entry,
      generatedAt: initial - retention,
    })),
  });

  const before = f.fake.snapshot();
  const result = await requestHistory(f);

  assert.equal(result.status, 200);
  assert.deepEqual(result.body.entries, []);
  assert.equal(f.providerCalls.length, 1);
  assert.deepEqual(f.fake.snapshot(), before);
});

test('REAL classified Discover negotiates through Accept and keeps legacy wire shape by default', async () => {
  const f = aiFixture({real: true});
  const classification = {version: 1, seasonings: [], optionalIngredients: [
    {name: 'Spring Onion', quantity: 1, unit: 'pcs'},
  ]};
  f.provider(async (_, request) => {
    const instructions = JSON.parse(request.body).messages[0].content;
    assert.match(instructions, /In both English and Malay modes, prefer familiar Malaysian dish names/);
    assert.match(instructions, /when the ingredients and cooking method genuinely match/);
    assert.match(instructions, /Preserve established English and international menu names/);
    const response = await aiCompletion().json();
    const message = response.choices[0].message;
    const payload = JSON.parse(message.content);
    payload.recipes[0].classification = classification;
    message.content = JSON.stringify(payload);
    return Response.json(response);
  });
  const {ticketId} = (await f.issueAi({maxRecipes: 1}, {uid: 'staff'})).body;
  const auth = {uid: 'staff', headers: {accept: 'application/vnd.velora.recipe-v2+json'}};
  const data = {...f.context, ticketId, maxRecipes: 1};
  const generated = await f.call('/ai/generate', data, auth);
  assert.equal(generated.status, 200);
  assert.deepEqual(generated.body.recipes[0].classification, classification);
  const old = await f.call('/ai/status', data, {uid: 'staff'});
  assert.equal(old.status, 200);
  assert.equal(old.body.recipes[0].classification, undefined);
  assert.deepEqual(await f.call('/ai/status', data, auth), generated);
  assert.equal(f.providerCalls.length, 1);
  assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].malaysiaAttempts, 1);
});

const saleInput = {idempotencyKey: 'sales-integration-0001', menuName: 'Nasi Lemak',
  photoId: 'nasi_lemak', businessDate: '2026-11-11', quantity: 3, unitPriceSen: 755, unitCostSen: 241};
const insightsPath = '/business-insights/read';

function enableMonthlyFixture(f) {
  const fields = {sales_events: 'businessDate', inventory_movements: 'createdAt',
    recipe_stock_receipts: 'createdAt'};
  f.fake.hooks.runQuery = ({url, body}) => {
    const q = body.structuredQuery;
    const collection = q.from[0].collectionId;
    const field = fields[collection];
    if (!field) return;
    assert.match(url, /\/documents\/cafes\/cafe:runQuery$/);
    assert.equal(typeof body.transaction, 'string');
    assert.deepEqual(q.orderBy.map(o => [o.field.fieldPath, o.direction]),
      [[field, 'ASCENDING'], ['__name__', 'ASCENDING']]);
    const filters = q.where.compositeFilter.filters.map(x => x.fieldFilter);
    const wireType = field === 'createdAt' ? 'timestampValue' : 'stringValue';
    assert.deepEqual(filters.map(x => [x.field.fieldPath, x.op]),
      [[field, 'GREATER_THAN_OR_EQUAL'], [field, wireType === 'timestampValue' ? 'LESS_THAN' : 'LESS_THAN_OR_EQUAL']]);
    const first = filters[0].value[wireType], last = filters[1].value[wireType];
    const timestampKey = value => typeof value === 'string' && value.endsWith('Z')
      ? value.replace(/\.(\d+)Z$/, (_, digits) => '.' + digits.padEnd(9, '0') + 'Z') : value;
    const prefix = 'cafes/cafe/' + collection + '/';
    const cursor = q.startAt?.values;
    const rows = Object.entries(f.fake.snapshot()).filter(([path, data]) =>
      path.startsWith(prefix) && Object.hasOwn(data, field)).map(([path, data]) => {
      const document = f.fake.doc(path, data);
      return {document, sort: timestampKey(document.fields[field][wireType])};
    }).filter(({document, sort}) => sort >= timestampKey(first) &&
      (wireType === 'timestampValue' ? sort < timestampKey(last) : sort <= last) &&
      (!cursor || sort > timestampKey(cursor[0][wireType]) ||
        (sort === timestampKey(cursor[0][wireType]) && document.name > cursor[1].referenceValue)))
      .sort((a, b) => a.sort.localeCompare(b.sort) || a.document.name.localeCompare(b.document.name))
      .slice(0, q.limit).map(({document}) => ({document, readTime: f.fake.instant}));
    return f.fake.json(rows);
  };
}

test('sales activity uses bounded timestamp and identity cursors with role protection', async () => {
  const f = fixture({real: true, generation: 1});
  const route = '/sales/activity';
  const expected = [];
  for (const [index, date] of ['2026-11-11', '2026-10-31'].entries()) {
    const sale = await f.call('/sales/record', {...f.context, ...saleInput,
      businessDate: date, idempotencyKey: 'activity-fixture-000' + index});
    assert.equal(sale.status, 200);
    expected.push(sale.body.eventId);
  }
  expected.sort().reverse();
  f.fake.hooks.runQuery = ({body}) => {
    const q = body.structuredQuery;
    assert.deepEqual(q.orderBy.map(row => [row.field.fieldPath, row.direction]),
      [['createdAt', 'DESCENDING'], ['__name__', 'DESCENDING']]);
    assert.equal(q.limit, 2);
    assert.equal(q.where.fieldFilter.op, 'IN');
    const ids = q.startAt ? expected.slice(1) : expected;
    if (q.startAt) {
      assert.equal(q.startAt.before, false);
      assert.match(q.startAt.values[0].timestampValue, /\.\d{9}Z$/);
      assert.ok(q.startAt.values[1].referenceValue.endsWith('/' + expected[0]));
    }
    return f.fake.json(ids.map(id => {
      const path = 'cafes/cafe/sales_events/' + id;
      return {document: f.fake.doc(path, f.fake.snapshot()[path]), readTime: f.fake.instant};
    }));
  };
  const first = await f.call(route, {...f.context, limit: 1}, {uid: 'staff'});
  assert.equal(first.status, 200);
  assert.equal(first.body.activities[0].eventId, expected[0]);
  assert.equal(first.body.activities[0].unitCostSen, null);
  assert.equal(first.body.activities[0].canReverse, undefined);
  assert.equal(first.body.activities[0].grossProfitSen, null);
  assert.equal(first.body.activities[0].revenueSen, 2265);
  const next = await f.call(route, {...f.context, limit: 1, cursor: first.body.nextCursor});
  assert.equal(next.status, 200);
  assert.equal(next.body.activities[0].eventId, expected[1]);
  assert.equal(next.body.activities[0].grossProfitSen, 1542);
  assert.equal(next.body.activities[0].canReverse, true);
  assert.equal(next.body.nextCursor, null);
  assert.equal((await f.call(route, {...f.context, limit: 21})).status, 400);
  assert.equal((await f.call(route, {...f.context, limit: 1, cursor: {}})).status, 400);
  assert.equal((await f.call(route, {...f.context, limit: 1, expectedCafeId: 'other'})).status, 403);
});

test('canonical REAL Sales records with exact MYR, recovers a lost acknowledgment and reverses once', async () => {
  const f = fixture({real: true, generation: 1});
  enableMonthlyFixture(f);
  const original = {...f.context, ...saleInput};
  const stock = f.fake.snapshot()['cafes/cafe/inventory/item'];
  const observe = {operation: 'record', original};
  assert.equal((await f.call('/sales/status', observe, {uid: 'staff'})).body.status, 'unknown');
  f.fake.commitModes.push('applied-lost');
  assert.deepEqual(await f.call('/sales/record', original, {uid: 'staff'}),
    {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  const recovered = (await f.call('/sales/status', observe, {uid: 'staff'})).body;
  assert.equal(recovered.status, 'committed');
  assert.equal(recovered.result.revenueSen, 2265);
  assert.equal(recovered.result.grossProfitSen, null);
  assert.equal(recovered.result.unitCostSen, null);
  assert.equal(recovered.result.photoId, 'nasi_lemak');
  assert.deepEqual((await f.call('/sales/record', original, {uid: 'staff'})).body, recovered.result);
  assert.equal((await f.call('/sales/record', {...original, quantity: 4}, {uid: 'staff'})).status, 409);
  const correction = {...f.context, idempotencyKey: 'sales-correction-0001',
    originalEventId: recovered.result.eventId, reason: 'Incorrect quantity'};
  assert.equal((await f.call('/sales/correct', correction, {uid: 'staff'})).status, 403);
  const reversed = (await f.call('/sales/correct', correction)).body;
  assert.equal(reversed.originalEventId, recovered.result.eventId);
  assert.equal(reversed.quantity, -3);
  assert.equal((await f.call('/sales/status', {operation: 'correct', original: correction})).body.status, 'committed');
  assert.equal((await f.call('/sales/correct', correction)).body.replayed, true);
  const commitsBeforeRead = commits(f).length;
  const read = await f.call(insightsPath, {...f.context, month: '2026-11'}, {uid: 'staff'});
  assert.equal(read.status, 200);
  assert.equal(read.body.salesHistory.length, 2);
  assert.ok(read.body.salesHistory.every(row => row.unitCostSen === null && row.grossProfitSen === null));
  assert.equal(Object.hasOwn(read.body.sales.totals, 'knownGrossProfitSen'), false);
  assert.equal(Object.hasOwn(read.body.sales.totals, 'grossProfitSen'), false);
  const owner = await f.call(insightsPath, {...f.context, month: '2026-11'});
  assert.equal(owner.status, 200);
  assert.equal(owner.body.salesHistory.find(row => row.type === 'sale').grossProfitSen, 1542);
  assert.equal(read.body.sales.totals.revenueSen, 0);
  assert.equal(read.body.sales.hasRecordedSales, false);
  assert.equal(read.body.inventory.coverage, 'query-complete');
  assert.equal(commits(f).length, commitsBeforeRead);
  assert.deepEqual(f.fake.snapshot()['cafes/cafe/inventory/item'], stock);
  const writes = commits(f).flatMap(row => row.body.writes);
  const guardPath = '/dataset_imports/historical-periods-v1';
  assert.equal(writes.filter(write => write.update.name.endsWith(guardPath)).length, 1);
  assert.ok(writes.every(write => write.update.name.includes('/sales_events/') ||
    write.update.name.endsWith(guardPath)));
});

test('canonical Sales and Insights deny stale or unauthorized context and reject invalid contracts', async () => {
  const f = fixture(), input = {...f.context, ...saleInput}, month = {...f.context, month: '2026-11'};
  assert.equal((await f.call(insightsPath, month, {bearer: null})).status, 401);
  assert.equal((await f.call(insightsPath, {...month, month: '2026-13'})).status, 400);
  assert.equal((await f.call(insightsPath, {...month, expectedCafeId: 'other'})).status, 403);
  assert.equal((await f.call(insightsPath, {...month, expectedMembershipGeneration: 2})).status, 409);
  assert.equal((await f.call('/sales/record', {...input, unitPriceSen: 7.55})).status, 400);
  assert.equal((await f.call('/sales/record', {...input, quantity: 0})).status, 400);
  assert.equal((await f.call('/sales/status', {operation: 'record', original: input, actorUid: 'staff'})).status, 400);
  f.fake.replace('cafes/cafe/members/staff', undefined);
  assert.equal((await f.call('/sales/record', input, {uid: 'staff'})).status, 403);
  f.accounts.owner.disabled = true;
  assert.equal((await f.call(insightsPath, month)).status, 401);
  assert.equal((await f.call('/sales/record', input)).status, 401);
  assert.equal(commits(f).length, 0);
});

test('canonical monthly Insights joins verified Cook Now receipts without inventory writes', async () => {
  const f = fixture({enableRecipeStockOut: true});
  enableMonthlyFixture(f);
  assert.equal((await f.call('/inventory/recipe-stock-out', {...f.context,
    idempotencyKey: 'insights-cook-now-0001', portions: 2,
    ingredients: JSON.stringify([{expectedVersion: 1, itemId: 'item', quantity: 250, unit: 'g'}]),
    requirements: JSON.stringify([{quantity: '0.125', unit: 'kg'}])})).status, 200);
  const response = await f.call(insightsPath, {...f.context, month: '2026-11'});
  assert.equal(response.status, 200);
  assert.equal(response.body.inventory.items[0].totals.cookNowStockOut, 250);
  assert.equal(response.body.inventory.items[0].totals.otherStockOut, 0);
  assert.equal(response.body.sales.daily[0].status, 'unobserved');
  assert.equal(commits(f).length, 1);
  const receipt = Object.keys(f.fake.snapshot()).find(path => path.includes('/recipe_stock_receipts/'));
  f.fake.replace(receipt, undefined);
  const incomplete = await f.call(insightsPath, {...f.context, month: '2026-11'});
  assert.equal(incomplete.body.inventory.coverage, 'partial');
  assert.equal(incomplete.body.coverage.unmatchedRecipeMovements, 1);
});

test('canonical Insights bounds monthly sales pagination and withholds truncated analytics', async () => {
  const f = fixture({real: true, generation: 1});
  enableMonthlyFixture(f);

  const input = {...f.context, ...saleInput};
  const recorded = await f.call('/sales/record', input);

  assert.equal(recorded.status, 200);

  const sale = recorded.body;
  const event = f.fake.snapshot()[
    'cafes/cafe/sales_events/' + sale.eventId
  ];

  assert.ok(event);

  const month = {...f.context, month: '2026-11'};
  let count = 1;
  let sequence = 0;

  for (const target of [120, 121, 573, 612, 1000]) {
    while (count < target) {
      const eventId = (sequence++).toString(16).padStart(64, '0');

      if (eventId === sale.eventId) continue;

      f.fake.replace(
        'cafes/cafe/sales_events/' + eventId,
        {...event, eventId}
      );

      count++;
    }

    const callsBefore = f.wireCalls.length;

    const result = await f.call(
      insightsPath, month, {uid: 'staff'}
    );

    assert.equal(result.status, 200);
    assert.equal(result.body.coverage.salesComplete, true);
    assert.equal(result.body.salesHistory.length, target);
    assert.equal(
      result.body.sales.totals.revenueSen,
      target * 2265
    );

    const identities = result.body.salesHistory.map(
      row => row.eventId
    );

    assert.equal(new Set(identities).size, target);

    const requests = f.wireCalls.length - callsBefore;

    assert.ok(requests <= 50);
    assert.equal(commits(f).length, 1);

    console.log(
      `PASS: ${target} complete sales; ${requests} external requests`
    );
  }

  const eventId = 'f'.repeat(64);

  assert.notEqual(eventId, sale.eventId);

  f.fake.replace(
    'cafes/cafe/sales_events/' + eventId,
    {...event, eventId}
  );

  const callsBefore = f.wireCalls.length;
  const truncated = await f.call(insightsPath, month);

  assert.equal(truncated.status, 200);
  assert.equal(truncated.body.coverage.salesComplete, false);
  assert.equal(truncated.body.sales, null);
  assert.equal(truncated.body.salesHistory, null);
  assert.ok(f.wireCalls.length - callsBefore <= 50);
  assert.equal(commits(f).length, 1);

  console.log('PASS: 1001 sales fail closed without partial analytics');
});


/* VELORA REAL promotion qualification */
{
  const createPromotionFixture = () => fixture({
    real: true,
    ai: {
      getSecret: () => 'synthetic-promotion-test-secret',
      transport: async () => {
        assert.fail('Unexpected promotion provider dispatch');
      },
    },
  });
  const promotionEpisode = {expectedCafeId:'cafe',expectedMembershipGeneration:0};

  const payload = {
    ...promotionEpisode,
    action: 'issue',
    month: '2026-11',
  };

  test('REAL promotion: route rejects operation override', async () => {
    const f = createPromotionFixture();
    const result = await f.call('/ai/promotion', {
      ...payload,
      operation: 'generate',
    });
    assert.equal(result.status, 400);
  });

  test('REAL promotion: unsupported action rejected', async () => {
    const f = createPromotionFixture();
    const result = await f.call('/ai/promotion', {
      ...payload,
      action: 'delete',
    });
    assert.equal(result.status, 400);
  });

  test('REAL promotion: client analytics rejected', async () => {
    const f = createPromotionFixture();
    for (const field of [
      'sales', 'forecast', 'inventory',
      'recommendations', 'provider',
    ]) {
      const result = await f.call('/ai/promotion', {
        ...payload,
        [field]: [],
      });
      assert.equal(result.status, 400);
    }
  });

  test('REAL promotion: invalid month rejected', async () => {
    const f = createPromotionFixture();
    for (const month of [
      '2026-00', '2026-13', '0000-01',
      '9999-12', '2026-1', 'invalid',
    ]) {
      const result = await f.call('/ai/promotion', {
        ...payload, month,
      });
      assert.equal(result.status, 400);
    }
  });

  test('REAL promotion: invalid ticket rejected', async () => {
    const f = createPromotionFixture();
    for (const action of ['generate', 'status']) {
      const result = await f.call('/ai/promotion', {
        ...payload, action, ticketId: 'invalid',
      });
      assert.equal(result.status, 400);
    }
  });

  test('REAL promotion: unauthenticated request denied', async () => {
    const f = createPromotionFixture();
    const result = await f.call('/ai/promotion', payload, {
      bearer: null,
    });
    assert.equal(result.status, 401);
  });

  test('REAL promotion: outsider denied', async () => {
    const f = createPromotionFixture();
    const result = await f.call('/ai/promotion', payload, {
      uid: 'outsider',
    });
    assert.equal(result.status, 403);
  });

  test('REAL promotion: unsupported result versions rejected', async () => {
    const f = createPromotionFixture();

    for (const resultVersion of [0, 1, 3, null, '2']) {
      const response = await f.call('/ai/promotion', {
        ...payload,
        resultVersion,
      });
      assert.equal(response.status, 400);
    }
  });

  test('REAL promotion V2: client context remains forbidden', async () => {
    const f = createPromotionFixture();

    for (const field of ['candidates', 'sales', 'inventory', 'forecast']) {
      const response = await f.call('/ai/promotion', {
        ...payload,
        resultVersion: 2,
        [field]: [],
      });
      assert.equal(response.status, 400);
    }
  });

  test('REAL promotion V2: unauthenticated request denied', async () => {
    const f = createPromotionFixture();
    const response = await f.call('/ai/promotion', {
      ...payload,
      resultVersion: 2,
    }, {bearer: null});
    assert.equal(response.status, 401);
  });

  test('REAL promotion V2: outsider denied', async () => {
    const f = createPromotionFixture();
    const response = await f.call('/ai/promotion', {
      ...payload,
      resultVersion: 2,
    }, {uid: 'outsider'});
    assert.equal(response.status, 403);
  });

  test('REAL promotion validates the lifecycle payload separately from the workspace episode', async () => {
    const f = createPromotionFixture();
    const before = f.fake.snapshot();
    const invalid = await f.call('/ai/promotion', {...payload, unexpected: true});
    assert.equal(invalid.status, 400);
    assert.deepEqual(f.fake.snapshot(), before);
    const valid = await f.call('/ai/promotion', payload);
    assert.equal(valid.status, 200);
    assert.equal(valid.body.status, 'client-upgrade-required');
    assert.deepEqual(f.fake.snapshot(), before);
  });

  test('REAL promotion: insufficient sales', async () => {
    const f = createPromotionFixture();
    const before = f.fake.snapshot();
    const result = await f.call('/ai/promotion', payload);

    assert.equal(result.status, 200);
    assert.equal(result.body.status, 'client-upgrade-required');
    assert.deepEqual(f.fake.snapshot(), before);
  });
}

test('dataset export pages an Owner snapshot, preserves imported values and linked ledger events', async () => {
  const f = fixture({real: true, generation: 7});
  const existingRecords =
{
  "cafes/cafe": {
    "ownerUid": "owner",
    "status": "active",
    "schemaVersion": 1,
    "name": "Example Bakery",
    "businessType": "Bakery"
  },
  "cafes/cafe/inventory/item": {
    "cafeId": "cafe",
    "name": "Rice",
    "category": "Dry",
    "quantity": 5,
    "unit": "kg",
    "version": 1,
    "schemaVersion": 1,
    "expiryDate": "2030-01-02T00:00:00.000Z"
  },
  "user_cafe_memberships/owner": {
    "uid": "owner",
    "cafeId": "cafe",
    "status": "active",
    "schemaVersion": 1,
    "membershipGeneration": 7,
    "createdAt": "2026-11-11T00:00:00.000Z",
    "updatedAt": "2026-11-11T00:00:00.000Z"
  },
  "cafes/cafe/members/owner": {
    "uid": "owner",
    "cafeId": "cafe",
    "status": "active",
    "schemaVersion": 1,
    "membershipGeneration": 7,
    "createdAt": "2026-11-11T00:00:00.000Z",
    "updatedAt": "2026-11-11T00:00:00.000Z",
    "role": "owner"
  },
  "user_cafe_memberships/staff": {
    "uid": "staff",
    "cafeId": "cafe",
    "status": "active",
    "schemaVersion": 1,
    "membershipGeneration": 7,
    "createdAt": "2026-11-11T00:00:00.000Z",
    "updatedAt": "2026-11-11T00:00:00.000Z"
  },
  "cafes/cafe/members/staff": {
    "uid": "staff",
    "cafeId": "cafe",
    "status": "active",
    "schemaVersion": 1,
    "membershipGeneration": 7,
    "createdAt": "2026-11-11T00:00:00.000Z",
    "updatedAt": "2026-11-11T00:00:00.000Z",
    "role": "staff"
  },
  "users/owner": {
    "username": "owner",
    "role": "owner",
    "email": "owner@example.test",
    "photoUrl": "",
    "createdAt": "2026-11-11T00:00:00.000Z",
    "updatedAt": "2026-11-11T00:00:00.000Z"
  },
  "users/staff": {
    "username": "staff",
    "role": "owner",
    "email": "staff@example.test",
    "photoUrl": "",
    "createdAt": "2026-11-11T00:00:00.000Z",
    "updatedAt": "2026-11-11T00:00:00.000Z"
  },
  "users/joiner": {
    "username": "joiner",
    "role": "owner",
    "email": "joiner@example.test",
    "photoUrl": "",
    "createdAt": "2026-11-11T00:00:00.000Z",
    "updatedAt": "2026-11-11T00:00:00.000Z"
  },
  "cafes/cafe/inventory/item_616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341": {
    "cafeId": "cafe",
    "name": "Milk",
    "category": "Dairy",
    "quantity": 1250,
    "unit": "ml",
    "expiryDate": "2030-01-02T00:00:00.000Z",
    "imageUrl": "",
    "createdBy": "owner",
    "createRequestHash": "616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341",
    "createPayloadHash": "f429ad062d4fe437a8db2d94ecd031bce36f5ac7e2af45b20050539887b3d386",
    "lifecycleState": "active",
    "schemaVersion": 1,
    "createdAt": "2026-11-11T00:00:00.123Z",
    "updatedAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/inventory_movements/create_616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341": {
    "cafeId": "cafe",
    "itemId": "item_616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341",
    "type": "initial_stock",
    "quantity": 1250,
    "unit": "ml",
    "actorUid": "owner",
    "requestHash": "616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341",
    "schemaVersion": 1,
    "createdAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/activities/inventory_create_616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341": {
    "cafeId": "cafe",
    "itemId": "item_616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341",
    "type": "inventory_created",
    "itemName": "Milk",
    "quantity": 1250,
    "unit": "ml",
    "actorUid": "owner",
    "requestHash": "616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341",
    "schemaVersion": 1,
    "createdAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/dataset_imports/source-index-v1/rows/06786f9a111f85c70e9526c963d924334d4bf7994dba50d705799f98aca4d60a": {
    "schemaVersion": 1,
    "cafeId": "cafe",
    "kind": "ingredient",
    "namespace": "mixed-source",
    "externalId": "milk"
  },
  "cafes/cafe/dataset_source_records/a3ee6edaef727b0beae2e99d585124bcc451fd156ffe7ecf662b3d93cd1de6f5": {
    "schemaVersion": 1,
    "cafeId": "cafe",
    "kind": "ingredient",
    "namespace": "mixed-source",
    "externalId": "milk",
    "fingerprint": "9489a7d876f9d0314d85bcf19591801305f3532e6ef79c974068d9f1573e7c77",
    "createdId": "item_616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341",
    "originalPayload": "{\"name\":\"Milk\",\"category\":\"Dairy\",\"quantity\":1250,\"unit\":\"ml\",\"imageUrl\":\"\",\"expiryDate\":\"2030-01-02T00:00:00.000Z\"}",
    "createdAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/dataset_imports/93be1f62826918dfbc26b45fcda46693ac2f36110041ccf38b16dde6656bcd56": {
    "schemaVersion": 1,
    "cafeId": "cafe",
    "ownerUid": "owner",
    "generation": 7,
    "datasetId": "93be1f62826918dfbc26b45fcda46693ac2f36110041ccf38b16dde6656bcd56",
    "rowCount": 2,
    "createdAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/dataset_imports/93be1f62826918dfbc26b45fcda46693ac2f36110041ccf38b16dde6656bcd56/rows/faf37034967af511810d9c83ee4fb9ea54d31169c6b263dd35395d357a593408": {
    "row": "ingredient:Milk",
    "kind": "ingredient",
    "operationKey": "db11335e2cf768d77e017fb23de08a80ef3c714747a1e3c992a85a64484073e1",
    "payloadHash": "9489a7d876f9d0314d85bcf19591801305f3532e6ef79c974068d9f1573e7c77",
    "originalPayload": "{\"name\":\"Milk\",\"category\":\"Dairy\",\"quantity\":1250,\"unit\":\"ml\",\"imageUrl\":\"\",\"expiryDate\":\"2030-01-02T00:00:00.000Z\"}",
    "resolvedPayload": "{\"name\":\"Milk\",\"category\":\"Dairy\",\"quantity\":1250,\"unit\":\"ml\",\"imageUrl\":\"\",\"expiryDate\":\"2030-01-02T00:00:00.000Z\"}",
    "createdId": "item_616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341",
    "committedAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/sales_events/menu_ff3c4ca7-8ea8-434e-b81c-1d61231524c1": {
    "type": "menu_identity",
    "schemaVersion": 2,
    "cafeId": "cafe",
    "menuId": "ff3c4ca7-8ea8-434e-b81c-1d61231524c1",
    "menuName": "Latte",
    "savedRecipeId": null,
    "photoId": null,
    "ingredientRequirements": [
      {
        "itemId": "item_616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341",
        "unit": "ml",
        "quantity": "250"
      }
    ],
    "servingYield": 4,
    "sellingPriceSen": 650,
    "categoryId": "beverage",
    "classificationId": "coffee_series",
    "sellingPriceBasis": "per_serving",
    "menuState": "active",
    "version": 1,
    "updatedBy": "owner",
    "createdBy": "owner",
    "updatedAt": "2026-11-11T00:00:00.123Z",
    "createdAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/sales_events/menu_operation_503d2dd6ea934f143c852022eb5bd63cea9034525aa46cd16eed53b64ba945a5": {
    "type": "menu_operation",
    "schemaVersion": 1,
    "cafeId": "cafe",
    "actorUid": "owner",
    "generation": 7,
    "requestHash": "503d2dd6ea934f143c852022eb5bd63cea9034525aa46cd16eed53b64ba945a5",
    "payloadHash": "fd01be3942ab56a1d0169339fae9c1689d0b43b736cd804e13c27708195800c3",
    "operation": "create",
    "menuId": "ff3c4ca7-8ea8-434e-b81c-1d61231524c1",
    "version": 1,
    "state": "active",
    "createdAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/dataset_imports/source-index-v1/rows/8807d491fed67814124c25c2f6b8f9c75c2cf9874e33e123afa0dd711a657c0d": {
    "schemaVersion": 1,
    "cafeId": "cafe",
    "kind": "menu",
    "namespace": "mixed-source",
    "externalId": "latte"
  },
  "cafes/cafe/dataset_source_records/4f3c575c38cf314110d2f788c21152b482ecdbfdff9896724819609703f53ed9": {
    "schemaVersion": 1,
    "cafeId": "cafe",
    "kind": "menu",
    "namespace": "mixed-source",
    "externalId": "latte",
    "fingerprint": "ba902ae923f5394ccb233e544bae9a18944d90028f062ffbfe9cd3ef64776571",
    "createdId": "ff3c4ca7-8ea8-434e-b81c-1d61231524c1",
    "originalPayload": "{\"menuName\":\"Latte\",\"savedRecipeId\":null,\"photoId\":null,\"ingredientRequirements\":[{\"key\":\"ingredient:Milk\",\"unit\":\"ml\",\"quantity\":\"250\"}],\"servingYield\":4,\"sellingPriceSen\":650,\"categoryId\":\"beverage\",\"sellingPriceBasis\":\"per_serving\"}",
    "createdAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/dataset_imports/93be1f62826918dfbc26b45fcda46693ac2f36110041ccf38b16dde6656bcd56/rows/68a05b1030e61ad4a12fd17095ab37183929e19e702ffbd8fa031334c1e32402": {
    "row": "menu:Latte",
    "kind": "menu",
    "operationKey": "5dd19b3b371c0344ff399d339e51cacae2da34ef8dd42dba4cdee3184f868636",
    "payloadHash": "23826a285a79aa34a95ac318084a68ddacf8daef79a4752ab66c6e4b8c53d6a4",
    "originalPayload": "{\"menuName\":\"Latte\",\"savedRecipeId\":null,\"photoId\":null,\"ingredientRequirements\":[{\"key\":\"ingredient:Milk\",\"unit\":\"ml\",\"quantity\":\"250\"}],\"servingYield\":4,\"sellingPriceSen\":650,\"categoryId\":\"beverage\",\"sellingPriceBasis\":\"per_serving\"}",
    "resolvedPayload": "{\"menuName\":\"Latte\",\"savedRecipeId\":null,\"photoId\":null,\"ingredientRequirements\":[{\"itemId\":\"item_616a41aa94ffb7ea79ddf413e0762c8b71758b8215f02ef19f9591208d3a0341\",\"unit\":\"ml\",\"quantity\":\"250\"}],\"servingYield\":4,\"sellingPriceSen\":650,\"categoryId\":\"beverage\",\"sellingPriceBasis\":\"per_serving\"}",
    "createdId": "ff3c4ca7-8ea8-434e-b81c-1d61231524c1",
    "committedAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/dataset_imports/historical-periods-v1": {
    "schemaVersion": 1,
    "cafeId": "cafe",
    "periods": [
      {
        "source": "mixed-pos",
        "start": "2025-12-20",
        "end": "2026-01-09"
      }
    ],
    "updatedAt": "2026-11-11T00:00:00.123Z"
  },
  "cafes/cafe/sales_events/699b6e0777de07ab9f8bf6e08d8a3f116030bb92f3f04297520c9283df94a0ea": {
    "schemaVersion": 1,
    "type": "sale",
    "eventId": "699b6e0777de07ab9f8bf6e08d8a3f116030bb92f3f04297520c9283df94a0ea",
    "payloadHash": "8c7eb168be6fc57d59a5a95e0e52781e6a8f7c59c969d9fb5e18a4e502985dfc",
    "cafeId": "cafe",
    "actorUid": "owner",
    "membershipGeneration": 7,
    "menuId": "ff3c4ca7-8ea8-434e-b81c-1d61231524c1",
    "menuName": "Latte",
    "savedRecipeId": null,
    "photoId": null,
    "quantity": 3,
    "unitPriceSen": 650,
    "unitCostSen": null,
    "revenueSen": 1950,
    "grossProfitSen": null,
    "businessDate": "2025-12-31",
    "historicalSource": "mixed-pos",
    "historicalSourceId": "first",
    "createdAt": "2026-11-11T00:00:00.123Z"
  }
};
  const restoreDates = (value, key = '') => {
    if (typeof value === 'string' &&
        /(?:At|Date|Time)$/.test(key) &&
        /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/.test(value)) {
      const date = new Date(value);
      assert.equal(date.toISOString(), value);
      return date;
    }
    if (Array.isArray(value)) {
      return value.map(entry => restoreDates(entry));
    }
    if (value !== null && typeof value === 'object') {
      return Object.fromEntries(Object.entries(value)
        .map(([name, entry]) => [name, restoreDates(entry, name)]));
    }
    return value;
  };

  for (const [path, record] of Object.entries(existingRecords)) {
    const restored = restoreDates(record);
    if (path.startsWith('cafes/cafe/inventory/')) {
      assert.ok(restored.expiryDate instanceof Date);
    }
    f.fake.replace(path, restored);
  }
  const ingredients = Object.entries(f.fake.snapshot()).filter(([path]) => path.includes('/inventory/'));
  const [importedPath, imported] = ingredients.find(([, value]) => value.name === 'Milk');
  f.fake.replace(importedPath, {...imported, quantity: imported.quantity + 100, lifecycleState: 'archived'});
  for (let index = 0; index < 13; index++) {
    f.fake.replace(`cafes/cafe/inventory/manual-${index}`, {...imported, name: `Manual ${index}`});
  }
  const entries = Object.entries(f.fake.snapshot());
  const [salePath, sale] = entries.find(([, row]) => row.type === 'sale' && row.historicalSourceId);
  const reversalId = 'a'.repeat(64);
  f.fake.replace(`cafes/cafe/sales_events/${reversalId}`, {...sale, eventId: reversalId,
    type: 'reversal', historicalSource: null, historicalSourceId: null, originalEventId: sale.eventId,
    quantity: -sale.quantity, revenueSen: -sale.revenueSen, reason: 'Correction', businessDate: '2026-01-01'});
  f.fake.replace(`cafes/cafe/sales_events/reversed_${sale.eventId}`, {type: 'reversal_marker',
    cafeId: 'cafe', originalEventId: sale.eventId, reversalEventId: reversalId});
  const before = f.fake.snapshot(), count = commits(f).length;
  const call = (data, options) => f.call('/dataset-export/read', {...f.context,
    section: 'ingredients', start: '2025-12-01', end: '2025-12-31', ...data}, options);
  assert.equal((await call({}, {uid: 'staff'})).status, 403);
  assert.equal((await call({expectedCafeId: 'other'})).status, 403);
  const first = await call({});
  assert.equal(first.status, 200);
  assert.equal(first.body.rows.length, 12);
  const next = {snapshot: first.body.snapshot, cursor: first.body.nextCursor};
  assert.equal((await call({...next, end: '2025-12-30'})).status, 400);
  assert.equal((await call({...next, cursor: {...next.cursor, id: 'missing'}})).status, 400);
  const temporary = 'cafes/cafe/inventory/manual-new';
  f.fake.replace(temporary, {...imported, name: 'Created during export'});
  const second = await call(next);
  f.fake.replace(temporary, undefined);
  assert.equal(second.body.nextCursor, null);
  assert.equal(new Set([...first.body.rows, ...second.body.rows].map(row => row.id)).size, 15);
  const current = [...first.body.rows, ...second.body.rows].find(row => row.name === 'Milk');
  assert.equal(current.status, 'archived');
  const bindings = await call({section: 'bindings', snapshot: first.body.snapshot});
  const menus = await call({section: 'menus', snapshot: first.body.snapshot});
  assert.equal(menus.status, 200);
  const latte = menus.body.rows.find(row => row.name === 'Latte');
  assert.equal(latte.category, 'beverage');
  assert.equal(Object.hasOwn(latte, 'classificationId'), false);
  assert.equal(bindings.body.rows.find(row => row.kind === 'ingredient').original.quantity, imported.quantity);
  const imports = await call({section: 'imports', snapshot: first.body.snapshot});
  assert.equal(imports.status, 200, JSON.stringify({body: imports.body,
    sessions: Object.entries(f.fake.snapshot()).filter(([path]) => /dataset_imports\/[^/]+$/.test(path))}));
  assert.equal(imports.body.rows.length, 1);
  const receipts = await call({section: 'receipts', snapshot: first.body.snapshot,
    importId: imports.body.rows[0].id});
  assert.equal(receipts.status, 200, JSON.stringify(receipts.body));
  assert.equal(receipts.body.rows.find(row => row.kind === 'ingredient').original.quantity, imported.quantity);
  assert.equal(current.quantity, imported.quantity + 100);
  const ledger = await call({section: 'sales', snapshot: first.body.snapshot});
  const original = ledger.body.rows.find(row => row.id === sale.eventId);
  assert.equal(original.sourceId, sale.historicalSourceId);
  assert.equal(original.linked.id, reversalId);
  assert.equal(original.linked.reason, 'Correction');
  f.fake.replace(salePath, {...sale, historicalSourceId: null});
  f.advance(1000);
  assert.equal((await call({section: 'sales'})).body.rows.find(row => row.id === sale.eventId).sourceId, null);
  f.fake.replace(salePath, sale);
  assert.deepEqual(f.fake.snapshot(), before);
  assert.equal(commits(f).length, count);
  assert.ok(f.fake.calls.some(call => call.method === 'beginTransaction' &&
    call.body.options.readOnly?.readTime === first.body.snapshot));
  f.advance(16 * 60 * 1000);
  assert.equal((await call(next)).status, 400);
});

test('retired dataset mutation routes cannot change workspace records', async () => {
  const f = fixture({real: true, generation: 7});
  const before = f.fake.snapshot();
  const count = commits(f).length;

  for (const route of [
    '/dataset-import/preflight',
    '/dataset-import/row',
    '/dataset-import/status',
  ]) {
    const response = await f.call(route, {...f.context});
    assert.equal(response.status, 404, route);
  }

  assert.deepEqual(f.fake.snapshot(), before);
  assert.equal(commits(f).length, count);
});

test('existing historical sales periods remain protected without import endpoints', async () => {
  const f = fixture({real: true, generation: 7});
  const periodPath = 'cafes/cafe/dataset_imports/historical-periods-v1';

  const period = {
    schemaVersion: 1,
    cafeId: 'cafe',
    periods: [{
      source: 'old-pos',
      start: '2025-12-20',
      end: '2026-01-09',
    }],
    updatedAt: new Date('2026-11-11T00:00:00.123Z'),
  };

  f.fake.replace(periodPath, period);

  const before = f.fake.snapshot();
  const count = commits(f).length;

  const conflict = await f.call('/sales/record', {
    ...f.context,
    ...saleInput,
    businessDate: '2025-12-31',
  });

  assert.equal(conflict.status, 409);
  assert.equal(conflict.body.error, 'historical-period-conflict');
  assert.deepEqual(f.fake.snapshot(), before);
  assert.equal(commits(f).length, count);

  const allowed = await f.call('/sales/record', {
    ...f.context,
    ...saleInput,
    businessDate: '2025-12-19',
  });

  assert.equal(allowed.status, 200);
  assert.deepEqual(
    f.fake.snapshot()[periodPath].periods,
    period.periods,
  );
});

test('existing historical sales support ledger-only correction and monthly Insights', async () => {
  const f = fixture({real: true, generation: 7});

  const eventId = '699b6e0777de07ab9f8bf6e08d8a3f116030bb92f3f04297520c9283df94a0ea';
  const eventPath = 'cafes/cafe/sales_events/' + eventId;

  const historicalSale = {
    schemaVersion: 1,
    type: 'sale',
    eventId,
    payloadHash: '8c7eb168be6fc57d59a5a95e0e52781e6a8f7c59c969d9fb5e18a4e502985dfc',
    cafeId: 'cafe',
    actorUid: 'owner',
    membershipGeneration: 7,
    menuId: 'ff3c4ca7-8ea8-434e-b81c-1d61231524c1',
    menuName: 'Latte',
    savedRecipeId: null,
    photoId: null,
    quantity: 3,
    unitPriceSen: 650,
    unitCostSen: null,
    revenueSen: 1950,
    grossProfitSen: null,
    businessDate: '2025-12-31',
    historicalSource: 'mixed-pos',
    historicalSourceId: 'first',
    createdAt: new Date('2026-11-11T00:00:00.123Z'),
  };

  f.fake.replace(eventPath, historicalSale);

  const inventory = () => Object.fromEntries(
    Object.entries(f.fake.snapshot()).filter(([path]) =>
      path.includes('/inventory/') ||
      path.includes('/inventory_movements/'))
  );

  const stock = inventory();

  enableMonthlyFixture(f);
  const monthlyFixture = f.fake.hooks.runQuery;
  f.fake.hooks.runQuery = call =>
    call.body.structuredQuery.from[0].collectionId === 'sales_events'
      ? undefined : monthlyFixture(call);

  const aggregate = async () => {
    const response = await f.call(insightsPath, {
      ...f.context,
      month: '2025-12',
    });
    assert.equal(response.status, 200);
    assert.equal(response.body.coverage.salesComplete, true);
    return response.body.salesHistory;
  };

  const before = await aggregate();
  assert.equal(before.length, 1);

  const correction = {
    ...f.context,
    idempotencyKey: 'historical-reversal-0001',
    originalEventId: eventId,
    reason: 'Incorrect source entry',
  };

  const result = await f.call('/sales/correct', correction);
  assert.equal(result.status, 200);

  const after = await aggregate();
  assert.equal(after.length, 2);

  const snapshot = f.fake.snapshot();
  const count = commits(f).length;

  assert.equal((await f.call('/sales/correct', correction)).status, 200);
  assert.deepEqual(f.fake.snapshot(), snapshot);
  const replayCommits = commits(f).slice(count);

  for (const call of replayCommits) {
    assert.ok(Array.isArray(call.body?.writes));
    assert.equal(call.body.writes.length, 0,
      'Replay must not perform any Firestore mutation');
  }

  const reversals = Object.values(f.fake.snapshot()).filter(
    record => record.type === 'reversal' &&
      record.originalEventId === eventId
  );

  assert.equal(reversals.length, 1);
  assert.equal(reversals[0].quantity, -historicalSale.quantity);
  assert.equal(reversals[0].revenueSen, -historicalSale.revenueSen);

  assert.deepEqual(await aggregate(), after);

  console.log('PASS: Exactly one ledger reversal.');
  console.log('PASS: Replay performs zero Firestore writes.');
  console.log('PASS: Monthly Sales History unchanged.');
  assert.deepEqual(inventory(), stock);
  assert.deepEqual(f.fake.snapshot()[eventPath], historicalSale);
});

function workspaceMenuRequest(f, patch = {}) {
  return {...f.context, idempotencyKey: 'menu-create-000001', menuName: 'Rice Plate',
    ingredientRequirements: [{itemId: 'item', quantity: '6.001', unit: 'kg'}],
    servingYield: 4, sellingPriceSen: 900, ...patch};
}

// A baseline 256-square JPEG with one DC and one AC symbol per block.
// A long Huffman code makes the valid fixture exceed the normal Menu limit.
function menuThumbnail(quantization = 1, dimension = 256) {
  const segment = (marker, data) => Buffer.from([255, marker, (data.length + 2) >> 8,
    (data.length + 2) & 255, ...data]);
  const huffman = (selector) => [selector, ...Array(15).fill(0), 1, 0];
  return Buffer.concat([
    Buffer.from([255, 216]),
    segment(219, [0, ...Array(64).fill(quantization)]),
    segment(192, [8, dimension >> 8, dimension & 255, 1, 0, 3, 1, 17, 0, 2, 17, 0, 3, 17, 0]),
    segment(196, [...huffman(0), ...huffman(16)]),
    segment(218, [3, 1, 0, 2, 0, 3, 0, 0, 63, 0]),
    Buffer.alloc(1024 * 3 * 4),
    Buffer.from([255, 217]),
  ]);
}

function menuPhotoDigest(jpeg) {
  const sha256 = value => createHash('sha256').update(value).digest('hex');
  return sha256('menu-photo-jpeg-v1:' + jpeg.match(/.{1,16000}/g).map(sha256).join(''));
}

test('REAL private Menu thumbnail lifecycle preserves Menu configuration and blocks unauthorized access', async () => {
  const f = fixture({real: true, generation: 7});
  const {body: {menuId}} = await f.call('/workspace-menu/create', workspaceMenuRequest(f, {photoId: 'cappuccino'}));
  assert.ok(menuId);
  const base = {...f.context, menuId};
  const read = (photoVersion, options) => f.call('/workspace-menu/photo-read', {...base, photoVersion}, options);
  const jpeg = menuThumbnail().toString('base64');
  const request = (photoVersion, jpeg, patch = {}) => ({...base, expectedVersion: 1, photoVersion,
    idempotencyKey: `menu-photo-key-0000${photoVersion}`,
    contentHash: jpeg === null ? null : menuPhotoDigest(jpeg), jpeg, ...patch});
  const write = (body, options) => f.call('/workspace-menu/photo-write', body, options);
  const menuPath = `cafes/cafe/sales_events/menu_${menuId}`;
  const before = f.fake.snapshot()[menuPath];
  assert.equal((await read(0, {uid: 'staff'})).body.jpeg, null);
  assert.equal((await read(0, {bearer: null})).status, 401);
  assert.equal((await read(0, {bearer: f.token('staff', {email_verified: false})})).status, 401);
  assert.equal((await write(request(0, jpeg), {uid: 'staff'})).status, 403);
  assert.equal((await write(request(0, jpeg, {expectedCafeId: 'other'}))).status, 403);
  assert.equal((await write(request(0, jpeg, {expectedMembershipGeneration: 6}))).status, 409);
  assert.equal((await write(request(0, jpeg, {menuId: 'missing'}))).status, 404);
  assert.equal((await write(request(0, jpeg, {expectedVersion: 2}))).status, 409);
  const malformed = menuThumbnail();
  malformed[malformed.length - 4] = 128;
  for (const invalid of ['not-jpeg', malformed.toString('base64'),
    menuThumbnail(1, 64).toString('base64'), Buffer.alloc(32769).toString('base64')]) {
    assert.equal((await write(request(0, invalid))).status, 400);
  }
  assert.equal((await write(request(0, 'A'.repeat(49 * 1024)))).status, 413);
  assert.equal((await write(request(0, jpeg))).body.status, 'committed');
  assert.equal((await read(1, {uid: 'staff'})).body.jpeg, jpeg);
  const listed = (await f.call('/workspace-menu/list', f.context, {uid: 'staff'})).body.menus[0];
  assert.equal(listed.photoVersion, 1);
  assert.equal(listed.hasCustomPhoto, true);
  assert.equal(listed.photoId, 'cappuccino');
  assert.equal(Object.hasOwn(listed, 'jpeg'), false);
  assert.deepEqual(f.fake.snapshot()[menuPath], {...before, customPhotoVersion: 1, hasCustomPhoto: true});
  assert.equal((await read(0)).status, 409);

  const replacement = menuThumbnail(2).toString('base64');
  assert.equal((await write(request(1, replacement, {expectedVersion: 2}))).status, 409);
  assert.equal((await read(1)).body.jpeg, jpeg);
  const candidates = [replacement, menuThumbnail(3).toString('base64')];
  const outcomes = await Promise.all(candidates.map((candidate, index) =>
    write(request(1, candidate, {idempotencyKey: `concurrent-photo-key-${index}`}))));
  const winner = outcomes.findIndex(outcome => outcome.status === 200);
  assert.equal(outcomes.filter(outcome => outcome.status === 200).length, 1);
  assert.equal(outcomes[winner].body.photoVersion, 2);
  assert.ok([409, 503].includes(outcomes[1 - winner].status));
  assert.equal((await write(request(1, jpeg, {idempotencyKey: 'other-photo-owner-01'}))).status, 409);
  assert.equal((await read(2)).body.jpeg, candidates[winner]);
  const lifecycle = {...base, expectedVersion: 1, idempotencyKey: 'menu-photo-archive-01'};
  assert.equal((await f.call('/workspace-menu/archive', lifecycle)).body.version, 2);
  assert.equal((await read(2, {uid: 'staff'})).status, 403);
  assert.equal((await read(2)).body.jpeg, candidates[winner]);
  assert.equal((await f.call('/workspace-menu/restore', {...lifecycle, expectedVersion: 2,
    idempotencyKey: 'menu-photo-restore-01'})).body.version, 3);
  assert.equal((await write(request(2, null, {expectedVersion: 3}))).body.hasCustomPhoto, false);
  assert.equal((await read(3)).body.jpeg, null);
  assert.equal(f.fake.snapshot()[`cafes/cafe/menu_photos/${menuId}`].jpeg, null);
  const memberPath = 'cafes/cafe/members/staff';
  f.fake.replace(memberPath, {...f.fake.snapshot()[memberPath], status: 'inactive'});
  assert.equal((await read(3, {uid: 'staff'})).status, 403);
});

test('REAL Menu thumbnail reconciliation distinguishes a lost commit from a fenced late write', async () => {
  const f = fixture({real: true});
  const {body: {menuId}} = await f.call('/workspace-menu/create', workspaceMenuRequest(f));
  const jpeg = menuThumbnail().toString('base64');
  const descriptor = {...f.context, menuId, photoVersion: 0, expectedVersion: 1,
    idempotencyKey: 'menu-photo-lost-001', contentHash: menuPhotoDigest(jpeg)};
  const reconcile = body => f.call('/workspace-menu/photo-reconcile', body);
  const upload = body => f.call('/workspace-menu/photo-write', {...body, jpeg});
  f.fake.commitModes.push('applied-lost');
  assert.deepEqual(await upload(descriptor), {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  const observed = await reconcile(descriptor);
  assert.equal(observed.body.status, 'committed');
  assert.equal(observed.body.photoVersion, 1);
  const delayed = {...descriptor, idempotencyKey: 'menu-photo-late-001', photoVersion: 1};
  assert.equal((await reconcile(delayed)).body.status, 'cancelled');
  assert.equal((await upload(delayed)).body.status, 'cancelled');
  assert.equal((await reconcile(delayed)).body.status, 'cancelled');
  const read = await f.call('/workspace-menu/photo-read', {...f.context, menuId, photoVersion: 1});
  assert.equal(read.body.jpeg, jpeg);
  assert.equal(Object.values(f.fake.snapshot()).filter(row => row.status === 'committed' &&
    Object.hasOwn(row, 'payloadHash')).some(row => Object.hasOwn(row, 'jpeg')), false);
});

test('REAL Workspace Menu enforces authorization and validates workspace references before writes', async () => {
  const f = fixture({real: true, generation: 7, enableSavedRecipes: true});
  const route = '/workspace-menu/create';
  const data = workspaceMenuRequest(f);
  assert.equal((await fixture().call(route, data)).status, 404);
  assert.equal((await f.call(route, data, {bearer: null})).status, 401);
  assert.equal((await f.call(route, data, {uid: 'staff'})).status, 403);
  assert.equal((await f.call(route, {...data, expectedMembershipGeneration: 6})).status, 409);
  assert.equal((await f.call(route, {...data, expectedCafeId: 'other'})).status, 403);
  for (const row of [
    {itemId: 'missing', quantity: '1', unit: 'kg'},
    {itemId: 'item', quantity: '0.0001', unit: 'kg'},
    {itemId: 'item', quantity: '1', unit: 'L'},
    {itemId: 'other/item', quantity: '1', unit: 'kg'},
    {itemId: 'item', quantity: '1', unit: 'bag'},
    {itemId: 'item', quantity: '0', unit: 'kg'},
  ]) {
    assert.equal((await f.call(route, {...data, ingredientRequirements: [row]})).status, 400);
  }
  assert.equal((await f.call(route, {...data, ingredientRequirements: data.ingredientRequirements.flatMap(row => [row, row])})).status, 400);
  for (const invalid of [{servingYield: 0}, {sellingPriceSen: 1.5}, {savedRecipeId: 'recipe_' + 'a'.repeat(64)},
    {photoId: 'unknown-photo'}, {actorUid: 'owner'}]) {
    assert.equal((await f.call(route, {...data, ...invalid})).status, 400);
  }
  const stockPath = 'cafes/cafe/inventory/item';
  const stock = f.fake.snapshot()[stockPath];
  f.fake.replace('cafes/other/inventory/item', {...stock, cafeId: 'other'});
  f.fake.replace(stockPath, undefined);
  assert.equal((await f.call(route, data)).status, 400);
  f.fake.replace(stockPath, {...stock, cafeId: 'other'});
  assert.equal((await f.call(route, data)).status, 400);
  assert.equal(commits(f).length, 0);
  f.fake.replace(stockPath, stock);

  const saved = await f.call('/recipes/save', savedInput(f.context));
  assert.equal(saved.status, 200);
  const {recipeId} = saved.body;
  assert.ok(recipeId);
  const recipePath = `cafes/cafe/saved_recipes/${recipeId}`;
  const recipe = f.fake.snapshot()[recipePath];
  const response = await f.call(route, {...data, savedRecipeId: recipeId});
  assert.equal(response.status, 200);
  assert.ok(response.body.menuId);
  assert.deepEqual(f.fake.snapshot()[recipePath], recipe);
  assert.deepEqual(f.fake.snapshot()[stockPath], stock);
  assert.equal(Object.values(f.fake.snapshot()).some(row => row.type === 'sale'), false);

  const get = {...f.context, menuId: response.body.menuId};
  assert.equal((await f.call('/workspace-menu/get', get, {uid: 'staff'})).body.menu.savedRecipeId, recipeId);
  assert.equal((await f.call('/workspace-menu/get', {...get, menuId: 'outside'}, {uid: 'staff'})).status, 404);
  f.fake.replace('cafes/other/sales_events/menu_outside', {type: 'menu_identity', cafeId: 'other', menuId: 'outside'});
  assert.equal((await f.call('/workspace-menu/get', {...get, menuId: 'outside'}, {uid: 'staff'})).status, 404);
  const memberPath = 'cafes/cafe/members/staff';
  f.fake.replace(memberPath, {...f.fake.snapshot()[memberPath], status: 'inactive'});
  assert.equal((await f.call('/workspace-menu/list', f.context, {uid: 'staff'})).status, 403);
});

test('REAL Workspace Menu lists a bounded workspace page, preserves legacy rows and rejects malformed records', async () => {
  const f = fixture({real: true});
  const create = key => f.call('/workspace-menu/create', workspaceMenuRequest(f, {idempotencyKey: key}));
  const a = (await create('menu-create-000001')).body;
  const b = (await create('menu-create-000002')).body;
  const list = (patch = {}, uid = 'staff') => f.call('/workspace-menu/list', {...f.context, ...patch}, {uid});
  const active = await list({mode: 'active', limit: 1});
  assert.equal(active.status, 200);
  assert.equal(active.body.menus.length, 1);
  const cursor = active.body.nextCursor;
  const next = await list({mode: 'active', limit: 1, cursor});
  assert.deepEqual(new Set([...active.body.menus, ...next.body.menus].map(row => row.menuId)), new Set([a.menuId, b.menuId]));
  assert.equal(next.body.nextCursor, null);
  for (const patch of [{limit: 21}, {mode: 'archived', cursor}, {mode: 'active', cursor: {...cursor, cafeId: 'other'}},
    {mode: 'active', cursor: {...cursor, menuId: 'missing'}}]) {
    assert.equal((await list(patch)).status, 400);
  }
  const legacySale = await f.call('/sales/record', {...f.context, menuName: 'Legacy Plate',
    idempotencyKey: 'legacy-menu-sale-001', quantity: 2, unitPriceSen: 700, businessDate: '2026-11-10'}, {uid: 'staff'});
  assert.equal(legacySale.status, 200);
  const legacyPath = `cafes/cafe/sales_events/menu_${legacySale.body.menuId}`;
  const all = await list();
  assert.equal(all.body.menus.length, 3);
  const legacy = all.body.menus.find(row => row.menuId === legacySale.body.menuId);
  assert.equal(legacy.configuration, 'legacy-incomplete');
  assert.equal(Object.hasOwn(legacy, 'sellingPriceSen'), false);
  assert.equal(Object.hasOwn(legacy, 'ingredientRequirements'), false);

  const versioned = {...f.context, menuId: a.menuId, expectedVersion: 1, idempotencyKey: 'menu-archive-00001'};
  assert.equal((await f.call('/workspace-menu/archive', versioned, {uid: 'staff'})).status, 403);
  assert.equal((await f.call('/workspace-menu/archive', versioned)).status, 200);
  assert.deepEqual((await list({mode: 'archived'})).body.menus.map(row => row.menuId), [a.menuId]);
  assert.deepEqual((await list({mode: 'active'})).body.menus.map(row => row.menuId), [b.menuId]);
  const restore = {...versioned, expectedVersion: 2, idempotencyKey: 'menu-restore-00001'};
  assert.equal((await f.call('/workspace-menu/restore', restore)).body.state, 'active');
  assert.deepEqual((await list({mode: 'archived'})).body.menus, []);
  f.fake.replace(legacyPath, {...f.fake.snapshot()[legacyPath], createdAt: 'bad date'});
  assert.equal((await list()).status, 503);
});

test('REAL Workspace Menu detailed classification preserves legacy updates and receipts', async () => {
  const f = fixture({real: true});
  const categories = ['coffee_series', 'tea_series', 'matcha_series', 'chocolate_series',
    'other_beverages', 'breakfast', 'appetizers_snacks', 'soups', 'salads',
    'sandwiches_burgers', 'main_courses', 'pasta_noodles', 'pizza', 'side_dishes',
    'bakery_pastries', 'desserts', 'kids_meals', 'combos'];
  const create = patch => f.call('/workspace-menu/create', workspaceMenuRequest(f, patch));
  const get = async menuId => {
    const result = await f.call('/workspace-menu/get', {...f.context, menuId});
    assert.equal(result.status, 200);
    return result.body.menu;
  };
  const ids = [];
  for (const [index, classificationId] of categories.entries()) {
    const categoryId = index < 5 ? 'beverage' : 'food';
    const result = await create({classificationId, categoryId, idempotencyKey: 'classified-menu-' + index});
    assert.equal(result.status, 200);
    assert.equal((await get(result.body.menuId)).classificationId, classificationId);
    ids.push(result.body.menuId);
  }
  assert.equal((await create({categoryId: 'food', classificationId: 'coffee_series'})).status, 400);
  assert.equal((await create({categoryId: 'food', classificationId: 'unknown'})).status, 400);
  assert.equal((await create({})).status, 200);
  const revisionPath = 'cafes/cafe/sync/revisions';
  const beforeEdit = f.fake.snapshot()[revisionPath];
  assert.deepEqual(Object.keys(beforeEdit).sort(), ['menu', 'sales']);
  assert.match(beforeEdit.menu, /^[0-9a-f-]{36}$/);
  assert.equal(beforeEdit.sales, '');
  const menuId = ids[0];
  const legacy = workspaceMenuRequest(f, {menuId, expectedVersion: 1,
    categoryId: 'beverage', idempotencyKey: 'classified-legacy-edit'});
  assert.equal((await f.call('/workspace-menu/update', legacy)).status, 200);
  assert.equal((await get(menuId)).classificationId, 'coffee_series');
  const afterEdit = f.fake.snapshot()[revisionPath];
  assert.notEqual(afterEdit.menu, beforeEdit.menu);
  assert.equal(afterEdit.sales, beforeEdit.sales);
  const status = await f.call('/workspace-menu/status', {operation: 'update', original: legacy});
  assert.deepEqual(f.fake.snapshot()[revisionPath], afterEdit);
  assert.equal(status.body.status, 'committed');
  for (const [index, action] of ['archive', 'restore'].entries()) {
    const result = await f.call('/workspace-menu/' + action, {...f.context, menuId,
      expectedVersion: index + 2, idempotencyKey: 'classified-menu-' + action});
    assert.equal(result.status, 200);
    assert.equal((await get(menuId)).classificationId, 'coffee_series');
  }
  const moved = {...legacy, expectedVersion: 4, categoryId: 'food', idempotencyKey: 'classified-legacy-move'};
  assert.equal((await f.call('/workspace-menu/update', moved)).status, 200);
  assert.equal((await get(menuId)).classificationId, null);
  const set = {...moved, expectedVersion: 5, classificationId: 'main_courses', idempotencyKey: 'classified-set-detail'};
  assert.equal((await f.call('/workspace-menu/update', set)).status, 200);
  assert.equal((await get(menuId)).classificationId, 'main_courses');
  const clear = {...set, expectedVersion: 6, classificationId: null, idempotencyKey: 'classified-clear-detail'};
  assert.equal((await f.call('/workspace-menu/update', clear)).status, 200);
  assert.equal((await get(menuId)).classificationId, null);
});

test('REAL Workspace Menu recovers lost commits read-only and keeps historical price through edits and reversal', async () => {
  const f = fixture({real: true});
  const original = workspaceMenuRequest(f);
  const status = (operation, request = original) => f.call('/workspace-menu/status', {operation, original: request});
  assert.equal((await status('create')).body.status, 'unknown');
  f.fake.commitModes.push('applied-lost');
  assert.deepEqual(await f.call('/workspace-menu/create', original),
    {status: 503, body: {error: 'unavailable', outcomeUnknown: true}});
  const recovered = await status('create');
  assert.equal(recovered.body.status, 'committed');
  const {menuId} = recovered.body.result;
  const menuPath = `cafes/cafe/sales_events/menu_${menuId}`;
  const first = {...f.context, menuId, menuName: 'Client Input', unitPriceSen: 850,
    quantity: 2, unitCostSen: 400, businessDate: '2026-11-10', idempotencyKey: 'registered-sale-001'};
  const sale = await f.call('/sales/record', first, {uid: 'staff'});
  assert.equal(sale.status, 200);
  assert.equal(sale.body.menuName, 'Rice Plate');
  const salePath = `cafes/cafe/sales_events/${sale.body.eventId}`;
  const historical = f.fake.snapshot()[salePath];

  const update = workspaceMenuRequest(f, {menuId, expectedVersion: 1, menuName: 'Rice Bowl',
    sellingPriceSen: 1200, idempotencyKey: 'menu-update-000001'});
  assert.equal((await f.call('/workspace-menu/update', update)).body.version, 2);
  assert.equal((await f.call('/workspace-menu/update', {...update, idempotencyKey: 'menu-update-000002'})).status, 409);
  const configured = f.fake.snapshot()[menuPath];
  const next = await f.call('/sales/record', {...first, unitPriceSen: 1200, idempotencyKey: 'registered-sale-002'});
  assert.equal(next.body.menuName, 'Rice Bowl');
  assert.equal(next.body.unitPriceSen, 1200);
  assert.deepEqual(f.fake.snapshot()[menuPath], configured);
  assert.deepEqual(f.fake.snapshot()[salePath], historical);
  assert.equal((await f.call('/sales/record', first, {uid: 'staff'})).body.replayed, true);
  const reversal = await f.call('/sales/correct', {...f.context, originalEventId: sale.body.eventId,
    reason: 'Wrong entry', idempotencyKey: 'registered-reverse-1'});
  assert.equal(reversal.body.unitPriceSen, 850);
  assert.equal(reversal.body.revenueSen, -1700);
  assert.equal((await status('update', update)).body.result.version, 2);
  enableMonthlyFixture(f);
  const monthlyFixture = f.fake.hooks.runQuery;
  f.fake.hooks.runQuery = call =>
    call.body.structuredQuery.from[0].collectionId === 'sales_events' ? undefined : monthlyFixture(call);
  const monthly = await f.call(insightsPath, {...f.context, month: '2026-11'});
  assert.equal(monthly.status, 200);
  assert.equal(monthly.body.salesHistory.length, 3);
  assert.equal(monthly.body.sales.totals.revenueSen, 2400);
});

test('dual registered sale commits stock and ledger atomically and protects Staff financials', async () => {
  const f = fixture({real: true, recipeQualification: 'production'});
  const menuPath = 'cafes/cafe/sales_events/menu_rice';
  const stockPath = 'cafes/cafe/inventory/item';
  const revisionPath = 'cafes/cafe/sync/revisions';
  const date = new Date('2029-01-01T00:00:00Z');
  const stock = {...f.fake.snapshot()[stockPath], unit: 'pcs', quantity: 5};
  f.fake.replace(menuPath, {
    type: 'menu_identity', schemaVersion: 2, cafeId: 'cafe', menuId: 'rice',
    menuName: 'Rice', menuState: 'active', version: 1, servingYield: 3,
    sellingPriceSen: 500, sellingPriceBasis: 'per_serving',
    createdAt: date, updatedAt: date, updatedBy: 'owner', createdBy: 'owner',
    ingredientRequirements: [{itemId: 'item', quantity: '1', unit: 'pcs'}],
  });
  f.fake.replace('cafes/cafe/ingredient_cost_rates/item', {
    schemaVersion: 1, cafeId: 'cafe', itemId: 'item',
    rate: {amountSen: 1, quantity: '2', unit: 'pcs'},
  });
  const base = {...f.context, menuId: 'rice', menuName: 'Rice',
    businessDate: '2026-11-11', quantity: 3, unitPriceSen: 500};
  const prepared = {...base, idempotencyKey: 'sale-prepared-fixture', registeredSale: {version: 1}};
  const integrated = {...base, idempotencyKey: 'sale-integrated-fixture', registeredSale: {
    version: 1, ingredients: JSON.stringify([{itemId: 'item', expectedVersion: 1, quantity: 3, unit: 'pcs'}]),
  }};
  const sale = (body, uid = 'staff') => f.call('/sales/record', body, {uid});
  f.fake.replace(stockPath, {...stock, quantity: 0});
  assert.equal((await sale(prepared)).status, 200);
  assert.equal(f.fake.snapshot()[stockPath].quantity, 0);
  const before = f.fake.snapshot();
  assert.deepEqual(Object.keys(before[revisionPath]).sort(), ['menu', 'sales']);
  assert.match(before[revisionPath].sales, /^[0-9a-f-]{36}$/);
  assert.equal(before[revisionPath].menu, '');
  assert.notEqual((await sale(integrated)).status, 200);
  assert.deepEqual(f.fake.snapshot(), before);
  f.fake.replace(stockPath, stock);
  assert.equal((await sale({...integrated, unitPriceSen: 501})).status, 409);
  const beforeCommit = f.fake.snapshot();
  f.fake.commitModes.push('lost');
  assert.equal((await sale(integrated)).body.outcomeUnknown, true);
  assert.deepEqual(f.fake.snapshot(), beforeCommit);
  assert.equal((await f.call('/sales/status', {operation: 'record', original: integrated},
    {uid: 'staff'})).body.status, 'unknown');
  f.fake.commitModes.push('applied-lost');
  const lost = await sale(integrated);
  assert.equal(lost.status, 503);
  assert.equal(lost.body.outcomeUnknown, true);
  assert.equal(f.fake.snapshot()[stockPath].quantity, 2);
  const receipt = await f.call('/sales/status', {operation: 'record', original: integrated}, {uid: 'staff'});
  assert.equal(receipt.body.status, 'committed');
  assert.equal(receipt.body.result.revenueSen, 1500);
  assert.equal(receipt.body.result.unitCostSen, null);
  assert.equal(receipt.body.result.grossProfitSen, null);
  const integratedRevision = f.fake.snapshot()[revisionPath];
  assert.notEqual(integratedRevision.sales, before[revisionPath].sales);
  assert.equal(integratedRevision.menu, before[revisionPath].menu);
  assert.equal((await sale(integrated)).body.replayed, true);
  assert.deepEqual(f.fake.snapshot()[revisionPath], integratedRevision);
  assert.equal(f.fake.snapshot()[stockPath].quantity, 2);
  const stored = f.fake.snapshot()[`cafes/cafe/sales_events/${receipt.body.result.eventId}`];
  assert.equal(stored.unitCostSen, 1);
  assert.equal(stored.grossProfitSen, 1497);
  const writes = commits(f).find(call => call.body.writes.some(write =>
    write.update.name.endsWith('/' + receipt.body.result.eventId))).body.writes;
  assert.ok(writes.some(write => write.update.name.endsWith('/inventory/item')));
  assert.ok(writes.some(write => write.update.name.includes('/recipe_stock_receipts/')));
  const reversed = await f.call('/sales/correct', {...f.context,
    idempotencyKey: 'integrated-reversal-fixture', originalEventId: stored.eventId, reason: 'fixture'});
  assert.equal(reversed.body.grossProfitSen, -1497);
  const reversedRevision = f.fake.snapshot()[revisionPath];
  assert.notEqual(reversedRevision.sales, integratedRevision.sales);
  assert.equal(reversedRevision.menu, integratedRevision.menu);
  const revisionWrites = commits(f).filter(call =>
    call.body.writes.some(write => write.update?.name.endsWith('/sync/revisions')));
  assert.equal(revisionWrites.length, 4); // Three committed and one lost before commit.
  assert.ok(revisionWrites.every(call =>
    call.body.writes.filter(write => write.update?.name.endsWith('/sync/revisions')).length === 1));
  const revisionReads = f.wireCalls.filter(call =>
    call.url.endsWith(':batchGet') && JSON.parse(call.body).documents.some(
      name => name.endsWith('/sync/revisions')));
  assert.equal(revisionReads.length, 5); // Includes rejected integrated sale with insufficient stock.
  enableMonthlyFixture(f);
  const staffMonth = await f.call(insightsPath, {...f.context, month: '2026-11'}, {uid: 'staff'});
  assert.equal(staffMonth.status, 200);
  assert.ok(staffMonth.body.salesHistory.every(row => row.grossProfitSen === null && row.unitCostSen === null));
  for (const rows of [staffMonth.body.sales.daily, staffMonth.body.sales.menus,
    staffMonth.body.sales.bestSelling, staffMonth.body.sales.slowMoving]) {
    assert.ok(rows.every(row => !Object.hasOwn(row, 'grossProfitSen') &&
      !Object.hasOwn(row, 'knownGrossProfitSen') && !Object.hasOwn(row, 'unknownCostQuantity')));
  }
  assert.equal(f.fake.snapshot()[stockPath].quantity, 2);
});

test('registered menu Cook Now commits once and recovers after archive', async () => {
  const f = fixture({real: true, recipeQualification: 'production'});
  const path = 'cafes/cafe/sales_events/menu_rice';
  const date = new Date('2029-01-01T00:00:00Z');
  const menu = {type: 'menu_identity', schemaVersion: 2, cafeId: 'cafe', menuId: 'rice',
    menuName: 'Rice', menuState: 'active', version: 1, servingYield: 5,
    sellingPriceSen: 500, createdAt: date, updatedAt: date, updatedBy: 'owner', createdBy: 'owner',
    ingredientRequirements: [{itemId: 'item', quantity: '0.125', unit: 'kg'}]};
  f.fake.replace(path, menu);
  const route = '/inventory/recipe-stock-out';
  const data = {...f.context, idempotencyKey: 'menu-operation-0001', menuId: 'rice', expectedMenuVersion: 1,
    portions: 3, ingredients: JSON.stringify([{itemId: 'item', expectedVersion: 1, quantity: 375, unit: 'g'}])};
  const cook = (body = data) => f.call(route, body, {uid: 'staff'});
  assert.equal((await cook({...data, expectedMenuVersion: 2})).status, 409);
  const inventoryPath = 'cafes/cafe/inventory/item';
  const stock = f.fake.snapshot()[inventoryPath];
  for (const bad of [
    {...data, menuId: 'unknown'},
    {...data, menuId: '../rice'},
    {...data, expectedMembershipGeneration: f.context.expectedMembershipGeneration + 1},
    {...data, ingredients: data.ingredients.replace('375', '374')},
    {...data, requirements: '[]'},
    {...data, portions: 21},
  ]) assert.notEqual((await cook(bad)).status, 200);
  for (const invalidMenu of [
    {...menu, cafeId: 'foreign'},
    {...menu, schemaVersion: 1},
    {...menu, ingredientRequirements: [{itemId: 'item', quantity: '0.0001', unit: 'kg'}]},
  ]) {
    f.fake.replace(path, invalidMenu);
    assert.notEqual((await cook()).status, 200);
  }
  f.fake.replace(path, menu);
  for (const invalidStock of [
    {...stock, cafeId: 'foreign'},
    {...stock, quantity: 0},
    {...stock, expiryDate: new Date('2000-01-01T00:00:00Z')},
    {...stock, version: 2},
  ]) {
    f.fake.replace(inventoryPath, invalidStock);
    assert.notEqual((await cook()).status, 200);
  }
  f.fake.replace(inventoryPath, stock);
  assert.equal(commits(f).filter(call => call.body.writes.length).length, 0);
  const cooked = await cook();
  assert.equal(cooked.status, 200);
  assert.deepEqual(cooked.body.results,
    [{itemId: 'item', quantity: 375, unit: 'g', version: 2, resultingQuantity: 4625}]);
  f.fake.replace(path, {...menu, version: 2, ingredientRequirements: [
    {itemId: 'item', quantity: '0.2', unit: 'kg'},
  ]});
  const observe = () => f.call('/inventory/reconcile',
    {operation: 'recipe-stock-out', request: data}, {uid: 'staff'});
  assert.deepEqual((await observe()).body, {state: 'committed', result: cooked.body});
  f.fake.replace(path, {...menu, version: 3, menuState: 'archived'});
  assert.equal((await cook()).body.adjusted, false);
  assert.deepEqual((await f.call('/inventory/reconcile',
    {operation: 'recipe-stock-out', request: data}, {uid: 'staff'})).body,
    {state: 'committed', result: cooked.body});
  assert.equal((await cook({...data, idempotencyKey: 'menu-operation-0002', expectedMenuVersion: 3})).status, 409);
  assert.deepEqual(Object.keys(f.fake.snapshot()).filter(key => key.includes('/sales_events/')), [path]);
  assert.deepEqual(commits(f).filter(call => call.body.writes.length).map(call => call.body.writes.length), [4]);
});

test('Owner full-batch menu deduction preserves exact ordered units and rolls back on any ineligible row', async () => {
  const f = fixture({real: true, recipeQualification: 'production'});
  const base = f.fake.snapshot()['cafes/cafe/inventory/item'];
  const date = new Date('2029-01-01T00:00:00Z');
  const units = [
    ['g', '100', 'g', 500], ['kg', '0.125', 'g', 625],
    ['ml', '10', 'ml', 50], ['L', '0.005', 'ml', 25], ['pcs', '2', 'pcs', 10],
  ];
  const ingredientRequirements = units.map(([unit, quantity], index) => ({itemId: `item-${index}`, unit, quantity}));
  const ingredients = units.map(([, , unit, quantity], index) => ({itemId: `item-${index}`, expectedVersion: 1, unit, quantity}));
  const paths = ingredients.map(row => `cafes/cafe/inventory/${row.itemId}`);
  for (const [index, path] of paths.entries()) f.fake.replace(path, {...base, unit: ingredients[index].unit, quantity: 5000});
  const menu = {type: 'menu_identity', schemaVersion: 2, cafeId: 'cafe', menuId: 'batch',
    menuName: 'Batch', menuState: 'active', version: 1, servingYield: 5, sellingPriceSen: 500,
    createdAt: date, updatedAt: date, updatedBy: 'owner', createdBy: 'owner', ingredientRequirements};
  f.fake.replace('cafes/cafe/sales_events/menu_batch', menu);
  const cook = list => f.call('/inventory/recipe-stock-out', {...f.context,
    idempotencyKey: 'menu-full-batch-0001', menuId: 'batch', expectedMenuVersion: 1,
    portions: menu.servingYield, ingredients: JSON.stringify(list)});
  assert.equal((await cook([...ingredients].reverse())).status, 400);
  f.fake.replace(paths[4], {...base, unit: 'pcs', quantity: 9});
  assert.notEqual((await cook(ingredients)).status, 200);
  assert.equal(f.fake.snapshot()[paths[0]].quantity, 5000);
  assert.equal(commits(f).filter(call => call.body.writes.length).length, 0);
  f.fake.replace(paths[4], {...base, unit: 'pcs', quantity: 5000});
  const result = await cook(ingredients);
  assert.equal(result.status, 200);
  assert.deepEqual(result.body.results, ingredients.map(({expectedVersion, ...row}) =>
    ({...row, version: expectedVersion + 1, resultingQuantity: 5000 - row.quantity})));
  const snapshot = f.fake.snapshot();
  assert.equal(Object.keys(snapshot).filter(key => key.includes('/inventory_movements/')).length, 5);
  assert.equal(Object.keys(snapshot).filter(key => key.includes('/activities/')).length, 5);
  assert.equal(Object.keys(snapshot).filter(key => key.includes('/sales_events/')).length, 1);

  const selected = {...ingredients[1], expectedVersion: 2};
  const subset = {
    ...f.context, idempotencyKey: 'menu-subset-batch-0001',
    menuId: 'batch', expectedMenuVersion: 1, portions: menu.servingYield,
    subset: true, ingredients: JSON.stringify([selected]),
  };
  const submit = data => f.call('/inventory/recipe-stock-out', data);
  assert.equal((await submit({...subset, portions: 1})).status, 409);
  assert.equal((await submit({...subset, ingredients: '[]'})).status, 400);
  assert.equal((await submit({...subset, ingredients: JSON.stringify([selected, selected])})).status, 400);
  assert.equal((await submit({...subset, ingredients: JSON.stringify([{...selected, itemId: 'foreign'}])})).status, 400);
  assert.equal((await f.call('/inventory/recipe-stock-out', subset, {uid: 'staff'})).status, 403);
  assert.equal((await submit({...subset, expectedCafeId: 'other'})).status, 409);
  assert.equal((await submit({...subset, expectedMenuVersion: 2})).status, 409);
  assert.equal((await submit(subset)).status, 200);
  assert.equal((await submit(subset)).body.adjusted, false);

  const recovered = await f.call('/inventory/reconcile', {operation: 'recipe-stock-out', request: subset});
  assert.equal(recovered.status, 200);
  assert.equal(recovered.body.state, 'committed');
  assert.deepEqual(recovered.body.result.results.map(row => row.itemId), [selected.itemId]);
  const other = {...ingredients[0], expectedVersion: 2};
  assert.equal((await submit({...subset, ingredients: JSON.stringify([other])})).status, 409);
  const afterSubset = f.fake.snapshot();
  assert.equal(afterSubset[paths[0]].quantity, snapshot[paths[0]].quantity);
  assert.equal(afterSubset[paths[1]].quantity, snapshot[paths[1]].quantity - selected.quantity);
  assert.deepEqual(afterSubset['cafes/cafe/sales_events/menu_batch'], snapshot['cafes/cafe/sales_events/menu_batch']);

  f.fake.replace(paths[1], {...afterSubset[paths[1]], quantity: selected.quantity - 1});
  const beforeFailure = f.fake.snapshot();
  const rejected = await submit({...subset, idempotencyKey: 'menu-subset-batch-0002',
    ingredients: JSON.stringify([{...selected, expectedVersion: 3}])});
  assert.notEqual(rejected.status, 200);
  assert.deepEqual(f.fake.snapshot(), beforeFailure);
});


/* VELORA native Business AI V2 qualification */
{
  const route = '/ai/promotion';
  const month = new Date(initial + 28800000)
    .toISOString().slice(0, 7);

  const previousDays = Array.from({length: 3}, (_, index) =>
    new Date(initial + 28800000 - index * 86400000)
      .toISOString().slice(0, 10));

  function nativeFixture(rollover = false, period = 'weekly') {
    const clockStart = rollover ? Date.UTC(2026, 11, 31, 15, 59) : initial;
    const providerCalls = [];

    const f = fixture({
      real: true, clockStart,
      ai: {
        getSecret: () => 'synthetic-native-business-ai-secret',
        transport: async (url, options) => {
          assert.equal(url, 'https://api.groq.com/openai/v1/chat/completions');
          assert.equal(options.method, 'POST');
          const {messages, ...parameters} = JSON.parse(options.body);
          assert.deepEqual(parameters, {
            model: 'openai/gpt-oss-120b', temperature: 0.2, reasoning_effort: 'low',
            include_reasoning: false, max_completion_tokens: 2048,
            response_format: {
              type: 'json_schema',
              json_schema: {
                name: 'business_advice',
                strict: true,
                schema: {
                  type: 'object',
                  properties: Object.fromEntries(
                    ['situation', 'outlook', 'strategy', 'reason', 'actions', 'references']
                      .map(field => [field, {type: 'array', items: {type: 'string'}}]),
                  ),
                  required: ['situation', 'outlook', 'strategy', 'reason', 'actions', 'references'],
                  additionalProperties: false,
                },
              },
            },
          });
          assert.deepEqual(messages.map(message => message.role), ['system', 'user']);
          const prompt = messages[0].content;
          assert.match(prompt, /natural English/);
          assert.match(prompt, /recorded sales, registered menus and usable stock/);
          assert.match(prompt, period === null
            ? /Use planningMonth for Next Month Outlook/
            : /Use targetStart and targetEnd as the inclusive outlook dates/);
          assert.match(prompt, /cumulative sales.*recipe batch yield.*usable stock/);
          assert.match(prompt, /Ground observations in recorded facts and label proposals and possibilities/);
          assert.match(prompt, /Resolve recorded shortages before selling unready menus and never suggest expired stock/);
          assert.match(prompt, /Return one JSON object with all six keys: situation, outlook, strategy, reason, actions, references/);
          assert.match(prompt, /VELORA supplies canonical menu facts/);

          const context = JSON.parse(messages[1].content);
          assert.equal(context.month, rollover ? '2026-12' : month);
          assert.equal(context.through, rollover ? '2026-12-31' : previousDays[0]);
          assert.equal(context.currentBusinessDate, rollover ? '2027-01-01' : previousDays[0]);
          if (period === null) {
            assert.equal(context.period, undefined);
            assert.match(context.planningMonth, /^\d{4}-(0[1-9]|1[0-2])$/);
          } else {
            assert.equal(context.planningMonth, undefined);
            assert.equal(Date.parse(context.targetStart) - Date.parse(context.currentBusinessDate), 86400000);
            assert.equal(context.period, period);
            assert.equal(Date.parse(context.targetEnd) - Date.parse(context.targetStart),
              (period === 'weekly' ? 6 : 29) * 86400000);
          }

          assert.ok(context.menus.length > 0);
          providerCalls.push(context);

          return Response.json({
            choices: [{
              finish_reason: 'stop',
              message: {
                content: JSON.stringify({
                  situation: ['Recorded sales support planning.'],
                  outlook: ['Review stock before next month.'],
                  strategy: ['Plan preparation around recorded demand.'],
                  actions: ['Check stock before promoting registered menus.'],
                  reason: ['Readiness affects what can be served.'],
                  references: context.menus.map(menu => menu.reference).slice(0, 3),
                }),
              },
            }],
          });
        },
      },
    });

    return {
      ...f,
      providerCalls,
      payload: {
        ...f.context,
        month,
        resultVersion: 2,
        adviceLocale: 'en',
        continuation: true,
        ...(period === null ? {} : {period}),
      },
    };
  }

  async function createMenu(f, key, name, amount) {
    const result = await f.call(
      '/workspace-menu/create',
      workspaceMenuRequest(f, {
        idempotencyKey: key,
        menuName: name,
        ingredientRequirements: [{
          itemId: 'item',
          quantity: amount,
          unit: 'kg',
        }],
        servingYield: 4,
      })
    );

    assert.equal(
      result.status,
      200,
      `Menu create ${name}: ${JSON.stringify(result.body)}`
    );

    assert.ok(result.body.menuId);
    return result.body.menuId;
  }

  async function seedBusiness(f, dates = previousDays) {
    assert.ok(
      previousDays.every(date => date.startsWith(month)),
      'Synthetic clock must provide three dates in the same month.'
    );

    const prepare = await createMenu(
      f,
      'native-ai-menu-prepare',
      'Rice Plate',
      '0.125'
    );

    const promote = await createMenu(
      f,
      'native-ai-menu-promote',
      'Rice Bowl',
      '0.25'
    );

    const restock = await createMenu(
      f,
      'native-ai-menu-restock',
      'Family Rice Set',
      '6.001'
    );

    for (const [index, businessDate] of dates.entries()) {
      for (const [menuId, menuName, quantity, label] of [
        [prepare, 'Rice Plate', 8, 'prepare'],
        [promote, 'Rice Bowl', 3, 'promote'],
      ]) {
        // Match the existing successful registered-menu sales
        // fixture. The server remains the canonical menu authority.
        const payload = {
          ...f.context,
          menuId,
          menuName,
          idempotencyKey: `native-ai-sale-${label}-${index}`,
          quantity,
          unitPriceSen: 900,
          unitCostSen: 400,
          businessDate,
        };

        const sale = await f.call(
          '/sales/record',
          payload,
          {uid: 'staff'}
        );

        assert.equal(
          sale.status,
          200,
          `Sale ${label} ${businessDate}: ${JSON.stringify(sale.body)}`
        );

        assert.equal(sale.body.menuId, menuId);
        assert.equal(sale.body.menuName, menuName);
        assert.equal(sale.body.quantity, quantity);
        assert.equal(sale.body.revenueSen, quantity * 900);
      }
    }

    return {prepare, promote, restock};
  }

  function protectedBusinessRecords(f) {
    return Object.fromEntries(
      Object.entries(f.fake.snapshot()).filter(([path]) =>
        path.startsWith('cafes/cafe/inventory/') ||
        path.startsWith('cafes/cafe/sales_events/')
      )
    );
  }

  test('Owner and Staff recover their own legacy Smart Menu results', async () => {
    const providerCalls = [];
    const f = fixture({real: true, ai: {
      getSecret: () => 'synthetic-smart-menu-secret',
      transport: async (url, options) => {
        assert.equal(url, 'https://api.groq.com/openai/v1/chat/completions');
        const request = JSON.parse(options.body);
        assert.equal(request.model, 'openai/gpt-oss-20b');
        providerCalls.push(request);
        return Response.json({choices: [{finish_reason: 'stop', message: {
          content: JSON.stringify({ingredients: [{name: 'Rice', quantity: 100, unit: 'g'}]}),
        }}]});
      },
    }});
    const route = '/ai/smart-menu';
    const payload = {...f.context, menuName: 'Rice'};
    const before = protectedBusinessRecords(f);
    for (const uid of ['owner', 'staff']) {
      const actor = {uid};
      const issued = await f.call(route, {...payload, action: 'issue'}, actor);
      assert.equal(issued.body.status, 'issued', JSON.stringify(issued.body));
      const request = {...payload, ticketId: issued.body.ticketId};
      const denied = await f.call(route, {...request, action: 'status'},
        {uid: uid === 'owner' ? 'staff' : 'owner'});
      assert.equal(denied.status, 403);
      const result = await f.call(route, {...request, action: 'generate'}, actor);
      assert.equal(result.body.status, 'completed', JSON.stringify(result.body));
      assert.deepEqual(result.body.result.ingredients, [
        {itemId: 'item', quantity: 0.1, unit: 'kg'},
      ]);
      const recovered = await f.call(route, {...request, action: 'status'}, actor);
      assert.deepEqual(recovered.body.result, result.body.result);
      const replay = await f.call(route, {...request, action: 'generate'}, actor);
      assert.deepEqual(replay.body.result, result.body.result);
    }
    assert.equal(providerCalls.length, 2);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].successWindowCount, 2);
    assert.deepEqual(protectedBusinessRecords(f), before);
  });

  test('Owner and Staff receive actor-bound legacy Monthly advice', async () => {
    const f = nativeFixture(true, null);
    await seedBusiness(f, ['2026-12-31', '2026-12-30', '2026-12-29']);
    f.advance(120000);
    const payload = {...f.payload, month: '2027-01'};
    const before = protectedBusinessRecords(f);
    for (const uid of ['owner', 'staff']) {
      const actor = {uid};
      const issued = await f.call(route, {...payload, action: 'issue'}, actor);
      assert.equal(issued.body.status, 'issued', JSON.stringify(issued.body));
      const request = {...payload, ticketId: issued.body.ticketId};
      const denied = await f.call(route, {...request, action: 'status'},
        {uid: uid === 'owner' ? 'staff' : 'owner'});
      assert.equal(denied.status, 403);
      const generated = await f.call(route, {...request, action: 'generate'}, actor);
      assert.equal(generated.body.status, 'pending', JSON.stringify(generated.body));
      const settled = await f.call(route, {...request, action: 'settle'}, actor);
      assert.equal(settled.body.status, 'completed', JSON.stringify(settled.body));
      assert.equal(settled.body.result.period, undefined);
      assert.equal(settled.body.result.evidenceMonth, '2026-12');
      assert.ok(settled.body.result.advice.actions.length);
      const recovered = await f.call(route, {...request, action: 'status'}, actor);
      assert.deepEqual(recovered.body.result, settled.body.result);
      const replay = await f.call(route, {...request, action: 'settle'}, actor);
      assert.deepEqual(replay.body.result, settled.body.result);
      if (uid === 'staff') {
        assert.doesNotMatch(JSON.stringify(settled.body.result),
          /"(?:revenueSen|grossProfitSen|sellingPriceSen|unitCostSen)"/);
      }
    }
    assert.equal(f.providerCalls.length, 2);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].successWindowCount, 2);
    assert.deepEqual(protectedBusinessRecords(f), before);
  });

  test('Native Business AI V2: January historical fallback settles and recovers once', async () => {
    const f = nativeFixture(true, 'monthly');
    const ids = await seedBusiness(f, ['2026-12-31', '2026-12-30', '2026-12-29']);
    f.advance(120000);
    const payload = {...f.payload, month: '2027-01'};
    const issued = await f.call(route, {...payload, action: 'issue'});
    assert.equal(issued.body.status, 'issued', JSON.stringify(issued.body));
    const request = {...payload, ticketId: issued.body.ticketId};
    const generated = await f.call(route, {...request, action: 'generate'});
    assert.equal(generated.body.status, 'pending', JSON.stringify(generated.body));
    const settled = await f.call(route, {...request, action: 'settle'});
    assert.equal(settled.body.status, 'completed', JSON.stringify(settled.body));
    assert.equal(settled.body.result.month, '2027-01');
    assert.equal(settled.body.result.evidenceMonth, '2026-12');
    assert.equal(settled.body.result.evidenceThrough, '2026-12-31');
    assert.equal(settled.body.result.businessDay, '2027-01-01');
    assert.equal(settled.body.result.recommendations.find(row => row.menuId === ids.prepare).recordedQuantity, 24);
    const recovered = await f.call(route, {...request, action: 'status'});
    assert.deepEqual(recovered.body.result, settled.body.result);
    assert.equal(f.providerCalls.length, 1);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].successWindowCount, 1);
  });

  test('Native Business AI V2: empty context is read-only', async () => {
    const f = nativeFixture();
    const before = f.fake.snapshot();

    const result = await f.call(route, {
      ...f.payload,
      action: 'issue',
    });

    assert.equal(result.status, 200, JSON.stringify(result.body));
    assert.equal(result.body.status, 'insufficient-data');
    assert.equal(f.providerCalls.length, 0);
    assert.deepEqual(f.fake.snapshot(), before);
  });

  test('Native Business AI V2: trusted menu and sales reach Groq and recover once', async context => {
    const logs = context.mock.method(console, 'info', () => {});
    const f = nativeFixture();
    const ids = await seedBusiness(f);

    const before = protectedBusinessRecords(f);

    const issued = await f.call(route, {
      ...f.payload,
      action: 'issue',
    });

    assert.equal(
      issued.status,
      200,
      `Issue: ${JSON.stringify(issued.body)}`
    );

    assert.equal(issued.body.status, 'issued');
    assert.match(issued.body.ticketId, /^[a-f0-9]{64}$/);
    assert.equal(f.providerCalls.length, 0);

    const request = {
      ...f.payload,
      ticketId: issued.body.ticketId,
    };

    const beforeStaffRequests = f.fake.snapshot();
    for (const action of ['issue', 'generate', 'status']) {
      const staffPayload = {...f.payload};
      if (action === 'issue') delete staffPayload.adviceLocale;
      const denied = await f.call(route, {
        ...staffPayload, action,
        ...(action === 'issue' ? {} : {ticketId: issued.body.ticketId}),
      }, {uid: 'staff'});
      assert.equal(denied.status, 403, `Staff ${action}: ${JSON.stringify(denied.body)}`);
      assert.deepEqual(denied.body, {error: 'permission-denied'});
      assert.deepEqual(f.fake.snapshot(), beforeStaffRequests);
    }
    assert.equal(f.providerCalls.length, 0);

    const generated = await f.call(route, {
      ...request,
      action: 'generate',
    });

    assert.equal(
      generated.status,
      200,
      `Generate: ${JSON.stringify(generated.body)}`
    );

    assert.equal(generated.body.status, 'pending');
    assert.equal(generated.body.result, undefined);
    assert.equal(f.providerCalls.length, 1);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].successWindowCount, 0);
    const staged = await f.call(route, {...request, action: 'status'});
    assert.equal(staged.body.status, 'pending');
    assert.equal(staged.body.result, undefined);
    const finalized = await f.call(route, {...request, action: 'settle'});
    assert.equal(finalized.body.status, 'completed');
    assert.equal(finalized.body.result.schemaVersion, 2);
    assert.equal(finalized.body.result.provider, 'groq');
    assert.equal(finalized.body.result.recordedDays, 3);
    const byMenu = new Map(finalized.body.result.recommendations.map(row => [row.menuId, row]));
    assert.equal(byMenu.get(ids.prepare).recordedQuantity, 24);
    assert.equal(byMenu.get(ids.promote).recordedQuantity, 9);
    assert.equal(byMenu.get(ids.restock).ready, false);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].successWindowCount, 1);

    const settled = f.fake.snapshot();

    const status = await f.call(route, {
      ...request,
      action: 'status',
    });

    assert.equal(status.status, 200, JSON.stringify(status.body));
    assert.equal(status.body.status, 'completed');
    assert.deepEqual(status.body.result, finalized.body.result);

    const replay = await f.call(route, {
      ...request,
      action: 'settle',
    });

    assert.equal(replay.status, 200, JSON.stringify(replay.body));
    assert.deepEqual(replay.body.result, finalized.body.result);

    assert.equal(f.providerCalls.length, 1);
    assert.deepEqual(f.fake.snapshot(), settled);
    assert.deepEqual(protectedBusinessRecords(f), before);
    const events = logs.mock.calls.map(call => call.arguments[0])
      .filter(event => event?.feature === 'business-ai');
    assert.deepEqual(events.map(event => event.event), [
      'groq-dispatch-initiated', 'groq-transport-terminal', 'groq-status-only', 'groq-status-only',
    ]);
    assert.equal(events[0].attemptRef, events[1].attemptRef);
    assert.equal(events[1].outcome, 'http-success');
    assert.ok(events.every(event => event.workspaceRef === events[0].workspaceRef &&
      event.lifecycleRef === events[0].lifecycleRef));
    assert.doesNotMatch(JSON.stringify(events), new RegExp(issued.body.ticketId));
  });

  test('Native Business AI preserves a retained legacy receipt and rejects fresh legacy generation', async () => {
    const f = nativeFixture();
    await seedBusiness(f);
    const {body: issued} = await f.call(route, {...f.payload, action: 'issue'});
    const ticketId = issued.ticketId;
    const context = {month, resultVersion: 2, ...f.context};
    const [ticketPath, receiptPath] = ['ai_generation_tickets/', 'ai_generation_requests/']
      .map(prefix => prefix + ticketId);
    const ticket = f.fake.snapshot()[ticketPath];
    const payloadDigest = createHash('sha256').update(JSON.stringify({
      purpose: 'promotion', version: 2, month, ...f.context,
    })).digest('hex');
    f.fake.replace(ticketPath, {...ticket, payloadDigest});
    const fresh = await f.call(route, {...context, action: 'generate', ticketId});
    assert.equal(fresh.body.status, 'client-upgrade-required');
    const promotionResult = {
      schemaVersion: 2, cafeId: 'cafe', month, provider: 'groq',
      recommendations: [{category: 'prepare'}],
    };
    f.fake.replace(ticketPath, {...ticket, payloadDigest, state: 'completed'});
    f.fake.replace(receiptPath, {
      schemaVersion: 1, ticketId, uid: 'owner', cafeId: 'cafe',
      state: 'completed', fence: 'b'.repeat(64), admittedAt: initial,
      leaseUntil: initial + 120000, retainUntil: initial + 7 * 86400000,
      outcome: 'success', promotionResult,
    });
    const recovered = await f.call(route, {...context, action: 'status', ticketId});
    assert.deepEqual(recovered.body.result, promotionResult);
    assert.equal(f.providerCalls.length, 0);
  });

  test('Native Business AI continuation recovers lost handoff and settlement replies once', async () => {
    const f = nativeFixture();
    await seedBusiness(f);
    const {body: issued} = await f.call(route, {...f.payload, action: 'issue'});
    const original = {...f.payload, ticketId: issued.ticketId};
    f.hooks.transport = (url, options) => {
      if (!url.endsWith(':commit')) return;
      const writes = JSON.parse(options.body).writes;
      if (writes.some(write => write.update?.fields?.pendingPromotionResult?.mapValue ||
          write.update?.fields?.promotionResult?.mapValue)) {
        f.fake.commitModes.push('applied-lost');
      }
    };
    const concurrent = await Promise.all([
      f.call(route, {...original, action: 'generate'}),
      f.call(route, {...original, action: 'generate'}),
    ]);
    assert.ok(concurrent.some(reply => reply.status === 503));
    assert.ok(concurrent.every(reply => reply.status === 503 || reply.body.status === 'pending'));
    assert.equal((await f.call(route, {...original, action: 'status'})).body.status, 'pending');
    assert.equal((await f.call(route, {...original, action: 'generate'})).body.status, 'pending');
    assert.equal(f.providerCalls.length, 1);
    assert.equal((await f.call(route, {...original, action: 'settle'})).status, 503);
    const recovered = await f.call(route, {...original, action: 'status'});
    assert.equal(recovered.body.status, 'completed');
    const duplicate = await f.call(route, {...original, action: 'settle'});
    assert.deepEqual(duplicate.body.result, recovered.body.result);
    assert.equal(f.fake.snapshot()['ai_usage_workspaces/cafe'].successWindowCount, 1);
    assert.equal(f.providerCalls.length, 1);
  });

  test('Native Business AI continuation rejects a staged result after stock changes', async () => {
    const f = nativeFixture();
    await seedBusiness(f);
    const {body: issued} = await f.call(route, {...f.payload, action: 'issue'});
    const original = {...f.payload, ticketId: issued.ticketId};
    assert.equal((await f.call(route, {...original, action: 'generate'})).body.status, 'pending');
    const path = 'cafes/cafe/inventory/item';
    f.fake.replace(path, {...f.fake.snapshot()[path], quantity: 0});
    assert.equal((await f.call(route, {...original, action: 'settle'})).body.status, 'unavailable');
    const records = f.fake.snapshot();
    assert.equal(records['ai_usage_workspaces/cafe'].successWindowCount, 0);
    assert.equal(records['ai_usage_workspaces/cafe'].lock, null);
    assert.equal(records['ai_generation_requests/' + issued.ticketId].pendingPromotionResult, null);
    assert.equal(f.providerCalls.length, 1);
  });

  test('Native Business AI V2: outsider cannot access populated context', async () => {
    const f = nativeFixture();

    await createMenu(
      f,
      'native-ai-denied-menu',
      'Rice Plate',
      '6.001'
    );

    const before = f.fake.snapshot();

    const result = await f.call(route, {
      ...f.payload,
      action: 'issue',
    }, {uid: 'outsider'});

    assert.equal(result.status, 403);
    assert.equal(f.providerCalls.length, 0);
    assert.deepEqual(f.fake.snapshot(), before);
  });
}
