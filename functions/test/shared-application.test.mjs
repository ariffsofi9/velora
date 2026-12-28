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
const tbs = der(0x30, der(0xa0, der(2, [2])), der(2, [1]), algorithm, name,
  der(0x30, utc(initial - 86400000), utc(initial + 172800000)), name,
  pair.publicKey.export({format: 'der', type: 'spki'}));
const certificate = der(0x30, tbs, algorithm, der(3, [0], sign('sha256', tbs, pair.privateKey)));
const pem = `-----BEGIN CERTIFICATE-----\n${certificate.toString('base64').match(/.{1,64}/g).join('\n')}\n-----END CERTIFICATE-----\n`;
assert.equal(new X509Certificate(pem).verify(pair.publicKey), true);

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
function fixture({generation = 0, real = false, operation, ...overrides} = {}) {
  const projectId = real ? REAL_PROJECT_ID : 'velora-spark-test';
  let time = initial;
  const seed = records(generation, operation === 'lifecycle' ? 0 : 5);
  const fake = createRestFake(seed, projectId), wireCalls = [], accounts = Object.fromEntries(
    ['owner', 'staff', 'joiner', 'outsider'].map(uid => [uid, {localId: uid, email: `${uid}@example.test`,
      emailVerified: true, disabled: false, validSince: String(initial / 1000 - 1)}]));
  const hooks = {};
  const transport = async (url, options) => {
    wireCalls.push({url, body: options.body});
    if (hooks.transport) { const result = await hooks.transport(url, options); if (result !== undefined) return result; }
    if (url === CERTIFICATE_URL) return Response.json({synthetic: pem}, {headers: {'cache-control': 'max-age=3600'}});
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
      iat: initial / 1000, auth_time: initial / 1000, exp: initial / 1000 + 3600,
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
  assert.equal(recovered.result.grossProfitSen, 1542);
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
  const {body: sale} = await f.call('/sales/record', input);
  const event = f.fake.snapshot()['cafes/cafe/sales_events/' + sale.eventId];
  for (let index = 0; index < 119; index++) {
    const eventId = index.toString(16).padStart(64, '0');
    f.fake.replace('cafes/cafe/sales_events/' + eventId, {...event, eventId});
  }
  const callsBefore = f.wireCalls.length;
  const month = {...f.context, month: '2026-11'};
  const exact = await f.call(insightsPath, month, {uid: 'staff'});
  assert.equal(exact.status, 200);
  assert.equal(exact.body.salesHistory.length, 120);
  assert.equal(exact.body.sales.totals.revenueSen, 120 * 2265);
  assert.ok(f.wireCalls.length - callsBefore <= 20);
  const eventId = 'f'.repeat(64);
  f.fake.replace('cafes/cafe/sales_events/' + eventId, {...event, eventId});
  const truncated = await f.call(insightsPath, month);
  assert.equal(truncated.status, 200);
  assert.equal(truncated.body.coverage.salesComplete, false);
  assert.equal(truncated.body.sales, null);
  assert.equal(truncated.body.salesHistory, null);
  assert.equal(commits(f).length, 1);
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
    assert.equal(valid.body.status, 'insufficient-data');
    assert.deepEqual(f.fake.snapshot(), before);
  });

  test('REAL promotion: insufficient sales', async () => {
    const f = createPromotionFixture();
    const before = f.fake.snapshot();
    const result = await f.call('/ai/promotion', payload);

    assert.equal(result.status, 200);
    assert.equal(result.body.status, 'insufficient-data');
    assert.deepEqual(f.fake.snapshot(), before);
  });
}

function datasetFixture() {
  const f = fixture({real: true, generation: 7});
  const manifest = {
    ingredients: [{name: 'Milk', category: 'Dairy', quantity: 1250, unit: 'ml',
      expiryDate: '2030-01-02T00:00:00.000Z'}],
    menus: ['Latte', 'Milk Tea'].map(menuName => ({menuName, categoryId: 'beverage',
      servingYield: 4, sellingPriceSen: 650, sellingPriceBasis: 'per_serving',
      ingredientRequirements: [{ingredientName: 'Milk', quantity: '250', unit: 'ml'}]})),
  };
  const request = (row, patch) => ({...f.context, manifest, row, ...patch});
  const status = (row, patch, options) => f.call('/dataset-import/status', request(row, patch), options);
  const submit = (row, identity, patch) => f.call('/dataset-import/row', request(row, {
    datasetId: identity.datasetId, operationKey: identity.operationKey, ...patch,
  }));
  return {...f, manifest, status, submit};
}

function mixedDatasetFixture() {
  const f = datasetFixture();
  const catalog = structuredClone(f.manifest);
  catalog.menus = [catalog.menus[0]];
  catalog.sourceIdentity = {namespace: 'mixed-source', rows: [
    {row: 'ingredient:Milk', externalId: 'milk'}, {row: 'menu:Latte', externalId: 'latte'},
  ]};
  const manifest = {catalog, period: {source: 'mixed-pos', start: '2025-12-20', end: '2026-01-09'},
    historicalSales: [{sourceId: 'first', businessDate: '2025-12-31', menuSourceId: 'latte',
      quantity: 3, unitPriceSen: 650}]};
  const preflight = (input = manifest, options, episode = f.context) =>
    f.call('/dataset-import/preflight', {...episode, manifest: input}, options);
  const child = (route, plan, row, input = manifest) => f.call('/dataset-import/' + route, {
    ...f.context, manifest: input, row, datasetId: plan.datasetId,
    operationKey: plan.rows.find(entry => entry.row === row).operationKey,
  });
  return {...f, manifest, preflight, child};
}

function compactTestManifest(manifest) {
  const catalog = manifest.catalog;
  const ids = new Map(catalog.sourceIdentity.rows.map(row => [row.row, row.externalId]));
  return {v: 1, n: catalog.sourceIdentity.namespace,
    i: catalog.ingredients.map(r => [r.name, r.category, r.quantity, r.unit, r.expiryDate,
      ids.get('ingredient:' + r.name), r.purchaseCost ?? null, r.imageUrl ?? null]),
    m: catalog.menus.map(r => [r.menuName, r.servingYield, r.sellingPriceSen, r.sellingPriceBasis,
      r.categoryId, r.ingredientRequirements.map(l => l.itemId
        ? [1, l.itemId, l.itemName, l.itemUnit, l.quantity, l.unit]
        : [0, l.ingredientName, l.quantity, l.unit]), ids.get('menu:' + r.menuName), r.photoId ?? null]),
    p: [manifest.period.source, manifest.period.start, manifest.period.end],
    s: manifest.historicalSales.map(r => [r.sourceId, r.businessDate, r.menuSourceId ?? null, r.menuId ?? null,
      r.quantity, r.unitPriceSen])};
}

test('compact mixed dataset matches legacy identities and preserves original receipt recovery', async () => {
  const f = mixedDatasetFixture();
  const verbose = (await f.preflight()).body;
  const compact = compactTestManifest(f.manifest);
  const response = await f.preflight(compact);
  assert.equal(response.status, 200);
  assert.equal(response.body.datasetId, verbose.datasetId);
  assert.deepEqual(response.body.rows, verbose.rows.map(r => [r.row, 'a', r.operationKey]));
  assert.equal((await f.preflight(compact, {uid: 'staff'})).status, 403);
  const before = f.fake.snapshot();
  const tampered = structuredClone(compact);
  tampered.s[0][4]++;
  assert.equal((await f.child('row', verbose, 'ingredient:Milk', tampered)).status, 409);
  assert.deepEqual(f.fake.snapshot(), before);
  for (const row of verbose.rows) {
    const result = await f.child('row', verbose, row.row, compact);
    assert.equal(result.body.status, 'committed');
    assert.deepEqual((await f.child('status', verbose, row.row)).body, result.body);
  }
  const repeated = await f.preflight(compact);
  assert.deepEqual(repeated.body.rows, verbose.rows.map(r => [r.row, 's', r.operationKey]));
  const changed = structuredClone(compact);
  changed.i[0][2]++;
  const review = await f.preflight(changed);
  assert.equal(review.body.rows[0][1], 'r');
  assert.equal(f.fake.snapshot()['cafes/cafe/inventory/item'].quantity, before['cafes/cafe/inventory/item'].quantity);
});

test('portable mixed dataset registers independently in two Owner workspaces', async () => {
  const f = mixedDatasetFixture();
  const original = f.fake.snapshot();
  const branch = {expectedCafeId: 'branch', expectedMembershipGeneration: 7};
  const link = {...original['user_cafe_memberships/owner'], cafeId: 'branch', uid: 'joiner'};
  f.fake.replace('cafes/branch', {...original['cafes/cafe'], ownerUid: 'joiner'});
  f.fake.replace('user_cafe_memberships/joiner', link);
  f.fake.replace('cafes/branch/members/joiner', {...link, role: 'owner'});

  const input = compactTestManifest(f.manifest);
  const first = await f.preflight();
  assert.equal(first.status, 200);
  for (const row of first.body.rows) {
    assert.equal((await f.child('row', first.body, row.row, input)).body.status, 'committed');
  }
  const beforeBranch = f.fake.snapshot();
  const wireStart = f.wireCalls.length;
  const call = (route, data) => f.call('/dataset-import/' + route,
    {...branch, manifest: input, ...data}, {uid: 'joiner'});
  const second = await call('preflight', {});
  assert.equal(second.status, 200);
  assert.deepEqual(second.body.rows.map(row => row[1]), ['a', 'a', 'a']);
  const replies = [];
  for (const [row, , operationKey] of second.body.rows) {
    const ticket = {row, operationKey, datasetId: second.body.datasetId};
    const committed = await call('row', ticket);
    assert.equal(committed.body.status, 'committed');
    assert.deepEqual((await call('status', ticket)).body, committed.body);
    replies.push(committed.body);
  }
  assert.deepEqual((await call('preflight', {})).body.rows.map(row => row[1]), ['s', 's', 's']);
  const afterBranch = f.fake.snapshot();
  const inCafe = data => Object.entries(data).filter(([key]) => key.startsWith('cafes/cafe/'));
  assert.deepEqual(inCafe(afterBranch), inCafe(beforeBranch));
  assert.ok(f.wireCalls.slice(wireStart).every(({url, body}) =>
    !decodeURIComponent(url).includes('/cafes/cafe') && !String(body).includes('/cafes/cafe')));
  const ingredientId = replies[0].createdId;
  const menuId = replies[1].createdId;
  assert.ok(afterBranch['cafes/branch/inventory/' + ingredientId]);
  assert.ok(Object.entries(afterBranch).some(([key, row]) =>
    key.startsWith('cafes/branch/') && row.menuId === menuId && row.historicalSourceId === 'first'));
  const foreign = structuredClone(f.manifest);
  foreign.catalog.menus[0].ingredientRequirements = [
    {itemId: 'item', itemName: 'Rice', itemUnit: 'kg', quantity: '1', unit: 'kg'},
  ];
  assert.equal((await f.preflight(foreign, {uid: 'joiner'}, branch)).status, 409);
  assert.deepEqual(f.fake.snapshot(), afterBranch);
});

test('dataset export pages an Owner snapshot, preserves imported values and linked ledger events', async () => {
  const f = mixedDatasetFixture();
  const plan = (await f.preflight()).body;
  for (const row of plan.rows) assert.equal((await f.child('row', plan, row.row)).body.status, 'committed');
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

test('compact workbook preflights and executes catalog-only and sales-only shapes', async () => {
  const f = mixedDatasetFixture();
  const wire = compactTestManifest(f.manifest);
  wire.p = null;
  wire.s = [];
  assert.equal((await f.preflight(wire, {uid: 'staff'})).status, 403);
  const run = async (manifest, expected) => {
    const data = {...f.context, manifest};
    const before = f.fake.snapshot();
    const admitted = await f.preflight(manifest);
    assert.equal(admitted.status, 200);
    assert.deepEqual(f.fake.snapshot(), before);
    assert.deepEqual(admitted.body.rows.map(([row, decision]) => [row, decision]), expected);
    const receipts = [];
    for (const [row,,operationKey] of admitted.body.rows) {
      const request = {...data, datasetId: admitted.body.datasetId, row, operationKey};
      const result = await f.call('/dataset-import/row', request);
      assert.equal(result.body.status, 'committed');
      assert.deepEqual((await f.call('/dataset-import/status', request)).body, result.body);
      receipts.push(result.body);
    }
    return receipts;
  };
  const [, menu] = await run(wire, [['ingredient:Milk','a'],['menu:Latte','a']]);
  const stock = Object.fromEntries(Object.entries(f.fake.snapshot()).filter(([path]) =>
    path.includes('/inventory/')));
  const history = {v: 1, n: '', i: [], m: [], p: [
    f.manifest.period.source, f.manifest.period.start, f.manifest.period.end,
  ], s: [['sale-only','2025-12-31',null,menu.createdId,2,650]]};
  await run(history, [['sale:sale-only','a']]);
  const last = await f.preflight(history);
  assert.equal(last.body.rows[0][1], 's');
  for (const [path, item] of Object.entries(stock)) assert.deepEqual(f.fake.snapshot()[path], item);
  assert.equal((await f.preflight({...history, s: []})).status, 400);
  assert.equal((await f.preflight({...history, p: null})).status, 400);
  assert.equal((await f.preflight({...history, s: [['bad','2025-12-31',null,'foreign',2,650]]})).status, 409);
});

test('revised mixed dataset adds new sources, skips identical sources, reviews changes and keeps omissions', async () => {
  const f = mixedDatasetFixture();
  const original = structuredClone(f.manifest);
  original.catalog.menus.push({...original.catalog.menus[0], menuName: 'Milk Tea'});
  original.catalog.sourceIdentity.rows.push({row: 'menu:Milk Tea', externalId: 'tea'});
  original.historicalSales.push({...original.historicalSales[0], sourceId: 'second', menuSourceId: 'tea'});

  const describe = async input => {
    const wire = compactTestManifest(input);
    const result = await f.preflight(wire);
    assert.equal(result.status, 200);
    return {wire, plan: {...result.body, rows: result.body.rows.map(([row, decision, operationKey]) =>
      ({row, decision, operationKey}))}};
  };
  const apply = async ({wire, plan}, key) => {
    const result = await f.child('row', plan, key, wire);
    assert.equal(result.status, 200);
    assert.equal(result.body.status, 'committed');
    return result.body.createdId;
  };
  const first = await describe(original);
  const milk = await apply(first, 'ingredient:Milk');
  const latte = await apply(first, 'menu:Latte');
  f.fake.commitModes.push('applied-lost');
  assert.equal((await f.child('row', first.plan, 'menu:Milk Tea', first.wire)).status, 503);
  const menuReceipt = await f.child('status', first.plan, 'menu:Milk Tea', first.wire);
  assert.equal(menuReceipt.body.status, 'committed');
  const firstSale = await apply(first, 'sale:first');
  f.fake.commitModes.push('applied-lost');
  assert.equal((await f.child('row', first.plan, 'sale:second', first.wire)).status, 503);
  const saleReceipt = await f.child('status', first.plan, 'sale:second', first.wire);
  assert.equal(saleReceipt.body.status, 'committed');
  const milkPath = 'cafes/cafe/inventory/' + milk;
  f.fake.replace(milkPath, {...f.fake.snapshot()[milkPath], quantity: 123});

  const revised = structuredClone(f.manifest);
  revised.catalog.ingredients.push({name: 'Cocoa', category: 'Other', quantity: 300, unit: 'g',
    expiryDate: original.catalog.ingredients[0].expiryDate});
  revised.catalog.menus.push({...revised.catalog.menus[0], menuName: 'Hot Cocoa',
    ingredientRequirements: [{ingredientName: 'Milk', unit: 'ml', quantity: '150'},
      {ingredientName: 'Cocoa', unit: 'g', quantity: '15'}]});
  revised.catalog.sourceIdentity.rows.push({row: 'ingredient:Cocoa', externalId: 'cocoa'},
    {row: 'menu:Hot Cocoa', externalId: 'hot-cocoa'});
  revised.historicalSales.push({...revised.historicalSales[0], sourceId: 'third', menuSourceId: 'hot-cocoa'});
  const next = await describe(revised);
  assert.deepEqual(next.plan.rows.map(r => [r.row,r.decision]), [
    ['ingredient:Cocoa','a'],['ingredient:Milk','s'],['menu:Hot Cocoa','a'],
    ['menu:Latte','s'],['sale:first','s'],['sale:third','a'],
  ]);
  const before = f.fake.snapshot();
  const reviewed = structuredClone(revised);
  reviewed.catalog.ingredients[0].quantity++;
  const review = await describe(reviewed);
  assert.equal(review.plan.rows.find(r => r.row === 'ingredient:Milk').decision, 'r');
  assert.equal((await f.child('row', review.plan, 'ingredient:Cocoa', review.wire)).status, 409);
  assert.deepEqual(f.fake.snapshot(), before);

  const cocoa = await apply(next, 'ingredient:Cocoa');
  assert.equal(await apply(next, 'ingredient:Milk'), milk);
  const hotCocoa = await apply(next, 'menu:Hot Cocoa');
  assert.equal(await apply(next, 'menu:Latte'), latte);
  assert.equal(await apply(next, 'sale:first'), firstSale);
  const thirdSale = await apply(next, 'sale:third');
  const snapshot = f.fake.snapshot();
  const omitted = ['cafes/cafe/sales_events/menu_' + menuReceipt.body.createdId,
    'cafes/cafe/sales_events/' + saleReceipt.body.createdId];
  for (const path of omitted) assert.deepEqual(snapshot[path], before[path]);
  assert.deepEqual(snapshot[milkPath], before[milkPath]);
  assert.equal(snapshot['cafes/cafe/inventory/' + cocoa].quantity, 300);
  assert.equal(snapshot['cafes/cafe/sales_events/' + thirdSale].menuId, hotCocoa);
  assert.equal(Object.values(snapshot).filter(x => x.type === 'sale').length, 3);
  assert.equal(Object.values(snapshot).filter(x => x.type === 'menu_identity').length, 3);
  assert.ok((await describe(revised)).plan.rows.every(r => r.decision === 's'));
});

test('compact mixed dataset admits 565 rows, 228 links and 120 canonical references in one bounded snapshot', async () => {
  const f = mixedDatasetFixture();
  const input = compactTestManifest(f.manifest);
  input.i = Array.from({length: 70}, (_, i) => [`Powder ${i}`, 'Other', 12, 'g',
    '2027-01-01T00:00:00.000Z', `i-${i}`, null, null]);
  let linkIndex = 0;
  input.m = Array.from({length: 50}, (_, i) => [`Menu ${i}`, 1, 1000, 'per_serving', 'food',
    Array.from({length: i < 28 ? 5 : 4}, () => {
      const id = 'item-' + linkIndex++ % 120;
      f.fake.replace('cafes/cafe/inventory/' + id, {name: id, unit: 'g', quantity: 10, cafeId: 'cafe'});
      return [1, id, id, 'g', '2', 'g'];
    }), `menu-${i}`, null]);
  input.s = Array.from({length: 445}, (_, i) => [`sale-${i}`, '2025-12-31', `menu-${i % 50}`, null, 2, 1000]);
  const before = f.fake.snapshot();
  const result = await f.preflight(input);
  assert.equal(result.status, 200);
  assert.equal(result.body.rows.length, 565);
  assert.deepEqual(f.fake.snapshot(), before);
  const readBatches = f.fake.calls.filter(c => c.method === 'batchGet').map(c => c.body.documents.length);
  assert.ok(readBatches.every(n => n <= 100));
  assert.ok(readBatches.includes(100));
  for (const change of [
    m => m.i.push(['Extra', 'Other', 1, 'g', '2027-01-01T00:00:00.000Z', 'extra', null, null]),
    m => m.s.push(['extra-sale', '2025-12-31', 'menu-0', null, 1, 1000]),
    m => m.m[0][5].push([0, 'Powder 0', '1', 'g']),
    m => { m.m[49][5][0] = [1, 'other-item', 'other-item', 'g', '1', 'g']; },
    m => { m.s[0][2] = 'missing-menu'; },
    m => { m.s[0][3] = 'conflicting-id'; },
    m => { m.s[0].push('unexpected'); },
  ]) {
    const invalid = structuredClone(input);
    change(invalid);
    assert.equal((await f.preflight(invalid)).status, 400);
  }
  const longResponse = structuredClone(input);
  longResponse.s.forEach(row => { row[0] = row[0].padEnd(66, 'x'); });
  assert.ok(Buffer.byteLength(JSON.stringify({...f.context, manifest: longResponse})) < 65536);
  assert.equal((await f.preflight(longResponse)).status, 400);
  assert.equal((await f.preflight({...input, v: 2})).status, 400);
  assert.equal((await f.preflight({...input, extra: 'x'.repeat(65536)})).status, 413);
  assert.deepEqual(f.fake.snapshot(), before);
});

test('mixed dataset preflight is read-only and validates complete graph and Owner scope', async () => {
  const f = mixedDatasetFixture();
  const before = f.fake.snapshot();
  const first = await f.preflight();
  assert.equal(first.status, 200);
  assert.deepEqual(first.body.rows.map(r => [r.row, r.decision]),
    [['ingredient:Milk', 'add'], ['menu:Latte', 'add'], ['sale:first', 'add']]);
  assert.equal((await f.preflight(f.manifest, {bearer: null})).status, 401);
  assert.equal((await f.preflight(f.manifest, {uid: 'staff'})).status, 403);
  assert.equal((await f.preflight(f.manifest, undefined, {...f.context, expectedMembershipGeneration: 8})).status, 409);
  for (const change of [
    m => { m.historicalSales[0].menuSourceId = 'unknown'; },
    m => { m.catalog.menus[0].ingredientRequirements[0].ingredientName = 'unknown'; },
    m => { m.catalog.menus[0].ingredientRequirements[0].quantity = '0'; },
    m => { m.historicalSales.push({...m.historicalSales[0]}); },
    m => { m.catalog.sourceIdentity.rows.push({...m.catalog.sourceIdentity.rows[0]}); },
    m => { m.historicalSales = Array.from({length: 100}, (_, i) => ({...m.historicalSales[0], sourceId: 's' + i})); },
  ]) {
    const input = structuredClone(f.manifest);
    change(input);
    assert.equal((await f.preflight(input)).status, 400);
  }
  assert.equal((await f.preflight({...f.manifest, extra: 'x'.repeat(64 * 1024)})).status, 413);
  for (const path of ['user_cafe_memberships/owner', 'cafes/cafe/members/owner']) {
    f.fake.replace(path, {...f.fake.snapshot()[path], status: 'revoked'});
  }
  const revoked = f.fake.snapshot();
  assert.equal((await f.preflight()).status, 403);
  for (const [path, value] of Object.entries(before)) {
    if (!path.endsWith('/owner')) assert.deepEqual(revoked[path], value);
  }
});

test('mixed dataset child transactions preserve order, source identity, receipts and stock', async () => {
  const f = mixedDatasetFixture();
  const {body: plan} = await f.preflight();
  const before = f.fake.snapshot();
  assert.equal((await f.child('row', plan, 'sale:first')).body.status, 'blocked-dependency');
  assert.equal((await f.child('row', plan, 'menu:Latte')).body.status, 'blocked-dependency');
  assert.deepEqual(f.fake.snapshot(), before);
  f.fake.commitModes.push('lost');
  assert.equal((await f.child('row', plan, 'ingredient:Milk')).status, 503);
  assert.deepEqual(f.fake.snapshot(), before);
  f.fake.commitModes.push('applied-lost');
  assert.equal((await f.child('row', plan, 'ingredient:Milk')).status, 503);
  const ingredient = await f.child('status', plan, 'ingredient:Milk');
  assert.equal(ingredient.body.status, 'committed');
  assert.equal(ingredient.body.operationKey, plan.rows[0].operationKey);
  assert.equal((await f.child('row', plan, 'menu:Latte')).body.status, 'committed');
  const stock = f.fake.snapshot()['cafes/cafe/inventory/' + ingredient.body.createdId];
  const sale = await f.child('row', plan, 'sale:first');
  assert.equal(sale.body.status, 'committed');
  assert.deepEqual((await f.child('status', plan, 'sale:first')).body, sale.body);
  assert.deepEqual(f.fake.snapshot()['cafes/cafe/inventory/' + ingredient.body.createdId], stock);
  assert.deepEqual((await f.preflight()).body.rows.map(row => row.decision), ['skip', 'skip', 'skip']);
  assert.deepEqual((await f.child('row', plan, 'sale:first')).body, sale.body);
  const changed = structuredClone(f.manifest);
  changed.catalog.ingredients[0].quantity++;
  const original = f.fake.snapshot();
  const review = await f.preflight(changed);
  assert.equal(review.body.rows[0].decision, 'review');
  assert.equal((await f.child('row', review.body, 'sale:first', changed)).status, 409);
  assert.equal((await f.child('row', plan, 'sale:first', changed)).status, 409);
  assert.deepEqual(f.fake.snapshot(), original);
});

test('mixed dataset validates explicit canonical links and rechecks mutable dependencies before writes', async () => {
  const f = mixedDatasetFixture();
  const existing = await f.call('/workspace-menu/create', workspaceMenuRequest(f));
  assert.equal(existing.status, 200);
  const itemPath = 'cafes/cafe/inventory/item';
  const item = f.fake.snapshot()[itemPath];
  const link = {itemId: 'item', itemName: item.name, itemUnit: item.unit,
    quantity: '1', unit: item.unit};
  f.manifest.catalog.menus[0].ingredientRequirements.push(link);
  f.manifest.historicalSales.push({...f.manifest.historicalSales[0],
    sourceId: 'second', menuId: existing.body.menuId});
  delete f.manifest.historicalSales[1].menuSourceId;
  const approval = await f.preflight();
  assert.equal(approval.status, 200);
  assert.equal(approval.body.rows.length, 4);
  f.fake.replace(itemPath, {...item, cafeId: 'foreign'});
  const before = f.fake.snapshot();
  assert.equal((await f.preflight()).status, 409);
  assert.equal((await f.child('row', approval.body, 'ingredient:Milk')).status, 409);
  assert.deepEqual(f.fake.snapshot(), before);
});

test('dataset import binds durable identities across revised manifests without stock reset', async () => {
  const f = datasetFixture(), milk = 'ingredient:Milk', latte = 'menu:Latte';
  const manifest = structuredClone(f.manifest);
  manifest.menus = [manifest.menus[0]];
  manifest.sourceIdentity = {namespace: 'fixture-source', rows: [
    {row: milk, externalId: 'i1'}, {row: latte, externalId: 'm1'},
  ]};
  const submit = async (row, input) => {
    const patch = {manifest: input};
    const observed = await f.status(row, patch);
    assert.equal(observed.status, 200);
    return f.submit(row, observed.body, patch);
  };
  const beforeFailure = f.fake.snapshot();
  f.fake.commitModes.push('lost');
  assert.equal((await submit(milk, manifest)).status, 503);
  assert.deepEqual(f.fake.snapshot(), beforeFailure);
  f.fake.commitModes.push('applied-lost');
  assert.equal((await submit(milk, manifest)).status, 503);
  const recovered = await f.status(milk, {manifest});
  assert.equal(recovered.body.status, 'committed');
  const first = await submit(milk, manifest);
  assert.equal(first.body.status, 'committed');
  const menu = await submit(latte, manifest);
  assert.equal(menu.body.status, 'committed');
  const path = 'cafes/cafe/inventory/' + first.body.createdId;
  f.fake.replace(path, {...f.fake.snapshot()[path], quantity: 123, imageUrl: ''});
  const revised = structuredClone(manifest);
  revised.ingredients.push({...revised.ingredients[0], name: 'Flour'});
  revised.sourceIdentity.rows.push({row: 'ingredient:Flour', externalId: 'i2'});
  const skipped = await submit(milk, revised);
  assert.notEqual(skipped.body.datasetId, first.body.datasetId);
  assert.equal(skipped.body.createdId, first.body.createdId);
  assert.equal((await submit(latte, revised)).body.createdId, menu.body.createdId);
  assert.equal(f.fake.snapshot()[path].quantity, 123);
  assert.equal(f.fake.snapshot()[path].imageUrl, '');
  const concurrent = await Promise.all([
    submit('ingredient:Flour', revised), submit('ingredient:Flour', revised),
  ]);
  assert.equal(concurrent[0].body.status, 'committed');
  assert.equal(concurrent[0].body.createdId, concurrent[1].body.createdId);
  const omitted = structuredClone(revised);
  omitted.menus = [];
  omitted.sourceIdentity.rows = omitted.sourceIdentity.rows.filter(entry => entry.row !== latte);
  const menuPath = 'cafes/cafe/sales_events/menu_' + menu.body.createdId;
  const savedMenu = f.fake.snapshot()[menuPath];
  assert.ok(savedMenu);
  assert.equal((await submit(milk, omitted)).body.createdId, first.body.createdId);
  assert.deepEqual(f.fake.snapshot()[menuPath], savedMenu);
  assert.equal((await f.status(milk, {manifest: revised, expectedCafeId: 'other'})).status, 403);
  const beforeReview = f.fake.snapshot();
  const changed = structuredClone(revised);
  changed.ingredients[0].quantity++;
  const review = await submit(milk, changed);
  assert.equal(review.status, 409);
  assert.equal(review.body.error, 'dataset-review-required');
  assert.deepEqual(f.fake.snapshot(), beforeReview);
  assert.equal((await f.status(milk, {manifest: revised})).body.createdId, first.body.createdId);
  assert.equal((await f.status(milk, {manifest: revised}, {uid: 'staff'})).status, 403);
  const invalid = structuredClone(revised);
  invalid.sourceIdentity.rows.at(-1).externalId = 'i1';
  assert.equal((await f.status(milk, {manifest: invalid})).body.error, 'dataset-identity-conflict');
});

test('dataset import derives stable content identity and requires current canonical Owner', async () => {
  const f = datasetFixture(), row = 'ingredient:Milk';
  assert.equal((await f.status(row, {}, {uid: 'staff'})).status, 403);
  assert.equal((await f.status(row, {}, {bearer: null})).status, 401);
  assert.equal((await f.status(row, {expectedCafeId: 'other'})).status, 403);
  assert.equal((await f.status(row, {expectedMembershipGeneration: 6})).status, 409);
  assert.equal((await f.status(row, {ownerUid: 'owner'})).status, 400);
  const first = await f.status(row);
  assert.equal(first.status, 200);
  assert.equal(first.body.status, 'unknown');
  const reordered = {...f.manifest, menus: [...f.manifest.menus].reverse()};
  assert.deepEqual(await f.status(row, {manifest: reordered}), first);
  const changed = structuredClone(f.manifest);
  changed.ingredients[0].quantity++;
  assert.equal((await f.submit(row, first.body, {manifest: changed})).status, 409);
  assert.equal((await f.status(row, {manifest: {...f.manifest,
    ingredients: Array(501).fill(f.manifest.ingredients[0])}})).status, 400);
  assert.equal(commits(f).length, 0);
});

test('dataset import makes receipt and ingredient writes atomic under concurrent admission', async () => {
  const f = datasetFixture(), row = 'ingredient:Milk';
  const identity = (await f.status(row)).body;
  let entered;
  const bothEntered = new Promise(resolve => { entered = resolve; });
  let release;
  const gate = new Promise(resolve => { release = resolve; });
  let inCommit = 0;
  f.fake.hooks.commit = async () => {
    if (++inCommit === 2) entered();
    await gate;
  };
  const first = f.submit(row, identity);
  const second = f.submit(row, identity);
  try {
    await Promise.race([bothEntered, first.then(() => { throw Error('First commit did not overlap'); }),
      second.then(() => { throw Error('Second commit did not overlap'); })]);
    assert.equal((await f.status(row)).body.status, 'unknown');
  } finally {
    release();
  }
  const results = await Promise.all([first, second]);
  assert.equal(results.filter(result => result.status === 200).length, 1);
  const observed = await f.status(row);
  assert.equal(observed.body.status, 'committed');
  const receipt = observed.body;
  const snapshot = f.fake.snapshot();
  assert.equal(Object.values(snapshot).filter(doc => doc.name === 'Milk').length, 1);
  assert.equal(snapshot['cafes/cafe/inventory/' + receipt.createdId].quantity, 1250);
  assert.equal(Object.keys(snapshot).filter(key => key.includes('/dataset_imports/')).length, 2);
  const before = commits(f).length;
  assert.deepEqual(await f.submit(row, identity), observed);
  assert.equal(commits(f).slice(before).flatMap(call => call.body.writes).length, 0);
});

test('dataset import observes lost acknowledgement and preserves partial commits', async () => {
  const f = datasetFixture(), ingredient = 'ingredient:Milk', menu = 'menu:Latte';
  const ingredientKey = (await f.status(ingredient)).body;
  const menuKey = (await f.status(menu)).body;
  assert.equal((await f.submit(menu, menuKey)).body.status, 'blocked-dependency');
  assert.equal(Object.keys(f.fake.snapshot()).filter(path => path.includes('/dataset_imports/')).length, 0);
  f.fake.commitModes.push('lost');
  assert.equal((await f.submit(ingredient, ingredientKey)).status, 503);
  assert.equal((await f.status(ingredient)).body.status, 'unknown');
  f.fake.commitModes.push('applied-lost');
  assert.equal((await f.submit(ingredient, ingredientKey)).status, 503);
  const before = commits(f).length;
  const item = (await f.status(ingredient)).body.createdId;
  assert.match(item, /^item_[0-9a-f]{64}$/);
  assert.equal(commits(f).length, before);
  for (const row of [menu, 'menu:Milk Tea']) {
    const receipt = await f.submit(row, (await f.status(row)).body);
    assert.equal(receipt.status, 200);
    assert.equal(receipt.body.status, 'committed');
  }
  const latest = structuredClone(f.manifest);
  latest.menus[0].menuName = 'Other Menu';
  latest.menus[0].ingredientRequirements = [{itemId: 'item', itemUnit: 'kg',
    itemName: 'Rice', quantity: '1', unit: 'kg'}];
  const other = 'menu:Other Menu';
  const otherStatus = (await f.status(other, {manifest: latest})).body;
  const original = f.fake.snapshot()['cafes/cafe/inventory/item'];
  f.fake.replace('cafes/cafe/inventory/item', {...original, lifecycleState: 'archived'});
  assert.equal((await f.submit(other, otherStatus, {manifest: latest})).status, 409);
  assert.equal((await f.status(ingredient)).body.createdId, item);
  for (const path of ['user_cafe_memberships/owner', 'cafes/cafe/members/owner']) {
    f.fake.replace(path, {...f.fake.snapshot()[path], membershipGeneration: 8});
  }
  assert.equal((await f.status(ingredient)).status, 409);
  assert.equal((await f.status(ingredient, {expectedMembershipGeneration: 8})).status, 409);
});

test('dataset import validates and recovers bundled ingredient photos', async () => {
  const f = datasetFixture(), row = 'ingredient:Milk';
  const photo = 'https://velora.invalid/inventory-catalog/v1/chicken';
  const invalid = structuredClone(f.manifest);
  invalid.ingredients[0].imageUrl = 'https://example.test/image.png';
  assert.equal((await f.status(row, {manifest: invalid})).status, 400);
  f.manifest.ingredients[0].imageUrl = photo;
  assert.equal((await f.status(row, undefined, {uid: 'staff'})).status, 403);
  const receipt = await f.submit(row, (await f.status(row)).body);
  assert.equal(receipt.status, 200);
  const path = `cafes/cafe/inventory/${receipt.body.createdId}`;
  assert.equal(f.fake.snapshot()[path].imageUrl, photo);
  f.fake.replace(path, {...f.fake.snapshot()[path], imageUrl: ''});
  assert.equal((await f.status(row)).body.createdId, receipt.body.createdId);
  assert.equal(f.fake.snapshot()[path].imageUrl, '');
});

test('dataset import validates and persists catalog photo identity', async () => {
  const f = datasetFixture();
  const menu = 'menu:Latte';
  f.manifest.menus[0].photoId = 'iced_latte';
  const invalid = structuredClone(f.manifest);
  invalid.menus[0].photoId = 'https://example.test/invalid';
  assert.equal((await f.status(menu, {manifest: invalid})).status, 400);
  const ingredient = 'ingredient:Milk';
  assert.equal((await f.submit(ingredient, (await f.status(ingredient)).body)).status, 200);
  const receipt = await f.submit(menu, (await f.status(menu)).body);
  assert.equal(receipt.status, 200);
  assert.equal(receipt.body.status, 'committed');
  const saved = f.fake.snapshot()[`cafes/cafe/sales_events/menu_${receipt.body.createdId}`];
  assert.equal(saved.photoId, 'iced_latte');
  assert.equal((await f.status(menu)).body.createdId, receipt.body.createdId);
});

test('dataset import keeps purchase rates private and preserves ordinary menu routing', async () => {
  const f = datasetFixture(), row = 'ingredient:Milk';
  f.manifest.ingredients[0].purchaseCost = {amountSen: 700, quantity: '1', unit: 'L'};
  const original = f.fake.snapshot()['cafes/cafe/inventory/item'];
  const identity = (await f.status(row)).body;
  const submitted = await f.submit(row, identity);
  assert.equal(submitted.status, 200);
  const {createdId} = submitted.body, snapshot = f.fake.snapshot();
  assert.deepEqual(snapshot['cafes/cafe/inventory/item'], original);
  assert.equal(snapshot['cafes/cafe/inventory/' + createdId].purchaseCost, undefined);
  assert.equal(snapshot['cafes/cafe/ingredient_cost_rates/' + createdId].rate.amountSen, 700);
  assert.equal(submitted.body.purchaseCost, undefined);
  assert.equal((await f.status(row, {}, {uid: 'staff'})).status, 403);
  assert.equal((await f.call('/workspace-menu/create', workspaceMenuRequest(f))).status, 200);
});

test('dataset import cannot commit from a stale membership transaction', async () => {
  const f = datasetFixture(), row = 'ingredient:Milk';
  const identity = (await f.status(row)).body;
  f.fake.hooks.commit = () => {
    for (const path of ['user_cafe_memberships/owner', 'cafes/cafe/members/owner']) {
      f.fake.replace(path, {...f.fake.snapshot()[path], membershipGeneration: 8});
    }
  };
  const rejected = await f.submit(row, identity);
  assert.ok([409, 503].includes(rejected.status));
  assert.equal(Object.keys(f.fake.snapshot()).filter(path => path.includes('/dataset_imports/')).length, 0);
  assert.equal((await f.status(row)).status, 409);
});

async function historicalFixture() {
  const f = fixture({real: true, generation: 7});
  const menu = await f.call('/workspace-menu/create', workspaceMenuRequest(f));
  assert.equal(menu.status, 200);
  const sale = {sourceId: 'original-1', businessDate: '2025-12-31',
    menuId: menu.body.menuId, quantity: 3, unitPriceSen: 420};
  const period = {source: 'old-pos', start: '2025-12-20', end: '2026-01-09'};
  const request = (row = sale, options = period) => ({...f.context,
    manifest: {period: options, historicalSales: [row]}, row: 'sale:' + row.sourceId});
  const status = (data = request(), options) => f.call('/dataset-import/status', data, options);
  const submit = async (data = request()) => {
    const found = await status(data);
    assert.equal(found.status, 200);
    const {datasetId, operationKey} = found.body;
    return f.call('/dataset-import/row', {...data, datasetId, operationKey});
  };
  return {...f, sale, period, request, status, submit};
}

test('historical sales import validates Owner scope, date, identity and money', async () => {
  const f = await historicalFixture();
  assert.equal((await f.status(f.request(), {uid: 'staff'})).status, 403);
  assert.equal((await f.status({...f.request(), expectedCafeId: 'different'})).status, 403);
  assert.equal((await f.status({...f.request(), expectedMembershipGeneration: 6})).status, 409);
  for (const patch of [{unitPriceSen: 1.5}, {quantity: 0}, {businessDate: '2025-12-32'},
    {businessDate: '2035-01-01'}, {sourceId: ''}]) {
    assert.equal((await f.status(f.request({...f.sale, ...patch}))).status, 400);
  }
  assert.equal((await f.submit(f.request({...f.sale, menuId: 'missing'}))).status, 400);
  assert.equal(f.fake.snapshot()['cafes/cafe/dataset_imports/historical-periods-v1'], undefined);
});

test('historical sales status validates full and maximum manifests without changing receipt identity', async () => {
  const f = await historicalFixture();
  const data = f.request();
  const rows = Array.from({length: 166}, (_, i) => ({
    ...f.sale, sourceId: 'sale-' + i,
    businessDate: i % 2 ? '2025-12-30' : '2025-12-31',
  }));
  data.manifest.historicalSales = rows;
  data.row = 'sale:' + rows[165].sourceId;
  const initial = await f.status(data);
  assert.equal(initial.status, 200);
  assert.equal(initial.body.status, 'unknown');
  assert.equal((await f.status(data, {uid: 'staff'})).status, 403);
  assert.equal((await f.status({...data, expectedCafeId: 'different'})).status, 403);
  const reversed = {...data, manifest: {...data.manifest, historicalSales: [...rows].reverse()}};
  assert.deepEqual((await f.status(reversed)).body, initial.body);
  const before = f.fake.snapshot()['cafes/cafe/inventory/item'];
  const committed = await f.submit(data);
  assert.equal(committed.status, 200);
  assert.equal((await f.status(reversed)).body.createdId, committed.body.createdId);
  assert.deepEqual(f.fake.snapshot()['cafes/cafe/inventory/item'], before);
  const tampered = {...data, manifest: {...data.manifest, historicalSales: rows.map((row, i) =>
    i === 165 ? {...row, unitPriceSen: row.unitPriceSen + 1} : row)}};
  assert.equal((await f.status(tampered)).status, 409);
  for (const bad of [{...rows[0], quantity: 0}, {...rows[0], businessDate: '2025-12-32'}, rows[1]]) {
    const invalid = {...data, manifest: {...data.manifest, historicalSales: [bad, ...rows.slice(1)]}};
    assert.equal((await f.status(invalid)).status, 400);
  }
  const maxRows = Array.from({length: 501}, (_, i) => ({...f.sale, menuId: 'm', sourceId: 'r' + i}));
  const max = {...data, row: 'sale:r0', manifest: {...data.manifest, historicalSales: maxRows.slice(0, 500)}};
  assert.equal((await f.status(max)).status, 200);
  assert.equal((await f.status({...max, manifest: {...max.manifest, historicalSales: maxRows}})).status, 400);
});

test('historical sales receipts deduplicate transactions and preserve ledger-only correction', async () => {
  const f = await historicalFixture();
  const stock = f.fake.snapshot()['cafes/cafe/inventory/item'];
  f.fake.commitModes.push('applied-lost');
  assert.equal((await f.submit()).status, 503);
  const recovered = await f.status();
  assert.equal(recovered.body.status, 'committed');
  assert.equal((await f.submit()).body.createdId, recovered.body.createdId);
  assert.equal((await f.status(f.request({...f.sale, unitPriceSen: 421}))).status, 409);
  const other = await f.submit(f.request({...f.sale, sourceId: 'original-2'}));
  assert.equal(other.status, 200);
  assert.notEqual(other.body.createdId, recovered.body.createdId);
  assert.equal((await f.status(f.request(f.sale, {...f.period, source: 'another-pos'}))).status, 409);
  const first = f.fake.snapshot()['cafes/cafe/sales_events/' + recovered.body.createdId];
  assert.equal(first.businessDate, f.sale.businessDate);
  assert.equal(first.revenueSen, 1260);
  assert.equal(first.unitCostSen, null);
  assert.equal((await f.call('/sales/record', {...f.context, ...saleInput,
    businessDate: f.sale.businessDate})).status, 409);
  assert.equal((await f.call('/sales/record', {...f.context, ...saleInput,
    businessDate: '2025-12-19'})).status, 200);

  enableMonthlyFixture(f);
  const monthlyFixture = f.fake.hooks.runQuery;
  f.fake.hooks.runQuery = call =>
    call.body.structuredQuery.from[0].collectionId === 'sales_events' ? undefined : monthlyFixture(call);
  const aggregate = async () => {
    const response = await f.call(insightsPath, {...f.context, month: '2025-12'});
    assert.equal(response.status, 200);
    assert.equal(response.body.coverage.salesComplete, true);
    return response;
  };
  assert.equal((await aggregate()).body.salesHistory.length, 3);
  assert.equal((await f.call('/sales/correct', {...f.context,
    idempotencyKey: 'historical-reversal-0001', originalEventId: recovered.body.createdId,
    reason: 'Incorrect source entry'})).status, 200);
  assert.equal((await aggregate()).body.salesHistory.length, 4);
  assert.deepEqual(f.fake.snapshot()['cafes/cafe/inventory/item'], stock);
  assert.equal((await f.status()).body.createdId, recovered.body.createdId);
});

test('historical sales cannot reserve a period containing a previously backdated sale', async () => {
  const f = await historicalFixture();
  const prior = await f.call('/sales/record', {...f.context, ...saleInput,
    businessDate: f.sale.businessDate});
  assert.equal(prior.status, 200);
  const result = await f.status();
  assert.equal(result.status, 409);
  assert.equal(result.body.error, 'historical-period-conflict');
  assert.deepEqual(f.fake.snapshot()['cafes/cafe/dataset_imports/historical-periods-v1'].periods, []);
});

test('historical sales duplicate requests converge and keep partial reservations', async () => {
  const f = await historicalFixture();
  const data = f.request();
  const {datasetId, operationKey} = (await f.status(data)).body;
  let entered, release, arrived = 0;
  const simultaneous = new Promise(resolve => { entered = resolve; });
  const gate = new Promise(resolve => { release = resolve; });
  f.fake.hooks.commit = async () => {
    if (++arrived === 2) entered();
    await gate;
  };
  const dispatch = () => f.call('/dataset-import/row', {...data, datasetId, operationKey});
  const a = dispatch(), b = dispatch();
  try {
    await Promise.race([simultaneous,
      a.then(() => { throw Error('First import finished before contention'); }),
      b.then(() => { throw Error('Second import finished before contention'); })]);
  } finally {
    release();
  }
  assert.equal((await Promise.all([a, b])).filter(result => result.status === 200).length, 1);
  delete f.fake.hooks.commit;
  const committed = (await f.status()).body.createdId;
  assert.match(committed, /^[a-f0-9]{64}$/);
  assert.equal((await f.submit(f.request({...f.sale, sourceId: 'bad-row', menuId: 'missing'}))).status, 400);
  assert.equal((await f.status()).body.createdId, committed);
  assert.equal((await f.call('/sales/record', {...f.context, ...saleInput,
    businessDate: '2026-01-02'})).status, 409);
});

test('historical sales batches retain one reservation and recover original rows', async () => {
  const f = await historicalFixture();
  const original = f.request();
  const next = f.request({...f.sale, sourceId: 'original-2'});
  const before = f.fake.snapshot();
  const missingMenu = f.request({...f.sale, sourceId: 'missing-menu', menuId: 'not-created'});
  const pending = await f.status(missingMenu);
  assert.equal(pending.status, 200);
  assert.equal(pending.body.status, 'unknown');
  assert.deepEqual(f.fake.snapshot(), before);
  const first = await f.submit(original);
  assert.equal(first.body.status, 'committed');
  f.fake.commitModes.push('applied-lost');
  assert.equal((await f.submit(next)).status, 503);
  const recovered = (await f.status(next)).body;
  assert.equal(recovered.status, 'committed');
  assert.notEqual(recovered.datasetId, first.body.datasetId);
  assert.notEqual(recovered.createdId, first.body.createdId);
  const changedManifest = {...next, manifest: {...next.manifest,
    historicalSales: [f.sale, next.manifest.historicalSales[0]]}};
  const beforeObservation = f.fake.snapshot();
  assert.equal((await f.status(changedManifest)).body.createdId, recovered.createdId);
  assert.deepEqual(f.fake.snapshot(), beforeObservation);
  const after = f.fake.snapshot();
  assert.deepEqual(after['cafes/cafe/dataset_imports/historical-periods-v1'].periods, [f.period]);
  for (const [path, record] of Object.entries(before)) {
    if (path.includes('/inventory/')) assert.deepEqual(after[path], record);
  }
  assert.equal((await f.status(f.request({...f.sale, sourceId: 'extension'},
    {...f.period, end: '2026-01-10'}))).status, 409);
});

test('historical sales and ordinary sale contend on the same transactional guard', async () => {
  const f = await historicalFixture();
  const data = f.request();
  const {datasetId, operationKey} = (await f.status(data)).body;
  let entered, release, arrived = 0;
  const simultaneous = new Promise(resolve => { entered = resolve; });
  const gate = new Promise(resolve => { release = resolve; });
  f.fake.hooks.commit = async call => {
    assert.ok(call.body.writes.some(write =>
      write.update.name.endsWith('/dataset_imports/historical-periods-v1')));
    if (++arrived === 2) entered();
    await gate;
  };
  const imported = f.call('/dataset-import/row', {...data, datasetId, operationKey});
  const normal = f.call('/sales/record', {...f.context, ...saleInput,
    businessDate: f.sale.businessDate});
  try {
    await Promise.race([simultaneous,
      imported.then(() => { throw Error('Import finished before contention'); }),
      normal.then(() => { throw Error('Normal sale finished before contention'); })]);
  } finally {
    release();
  }
  const results = await Promise.all([imported, normal]);
  assert.equal(results.filter(result => result.status === 200).length, 1);
  const snapshot = f.fake.snapshot();
  assert.equal(Object.values(snapshot).filter(record =>
    record.type === 'sale' && record.businessDate === f.sale.businessDate).length, 1);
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

  function nativeFixture() {
    const providerCalls = [];

    const f = fixture({
      real: true,
      ai: {
        getSecret: () => 'synthetic-native-business-ai-secret',
        transport: async (url, options) => {
          assert.equal(url, 'https://api.groq.com/openai/v1/chat/completions');
          assert.equal(options.method, 'POST');
          const {messages, ...parameters} = JSON.parse(options.body);
          assert.deepEqual(parameters, {
            model: 'openai/gpt-oss-20b', temperature: 0.2, reasoning_effort: 'low',
            include_reasoning: false, max_completion_tokens: 1024,
          });
          assert.deepEqual(messages.map(message => message.role), ['system', 'user']);
          assert.match(messages[0].content, /Return exactly/);

          const context = JSON.parse(
            messages[1].content
          );

          assert.ok(Array.isArray(context.candidates));
          assert.ok(context.candidates.length > 0);

          providerCalls.push(context);

          const selected = [];
          const categories = new Set();
          const menus = new Set();

          for (const row of context.candidates) {
            if (categories.has(row.category)) continue;
            if (row.menuId && menus.has(row.menuId)) continue;

            categories.add(row.category);
            if (row.menuId) menus.add(row.menuId);

            selected.push({reference: row.reference});

            if (selected.length === 3) break;
          }

          return Response.json({
            choices: [{
              finish_reason: 'stop',
              message: {
                content: JSON.stringify({
                  recommendations: selected,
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

  async function seedBusiness(f) {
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

    for (const [index, businessDate] of previousDays.entries()) {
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
      const denied = await f.call(route, {
        ...f.payload, action,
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

    assert.equal(generated.body.status, 'completed');
    assert.equal(generated.body.result.schemaVersion, 2);
    assert.equal(generated.body.result.provider, 'groq');
    assert.equal(f.providerCalls.length, 1);

    const recommendations = generated.body.result.recommendations;

    assert.equal(recommendations.length, 3);

    const byCategory = Object.fromEntries(
      recommendations.map(row => [row.category, row])
    );

    assert.equal(byCategory.prepare.menuId, ids.prepare);
    assert.equal(byCategory.promote.menuId, ids.promote);
    assert.equal(byCategory.restock.menuId, ids.restock);

    assert.equal(byCategory.prepare.recordedQuantity, 24);
    assert.equal(byCategory.promote.recordedQuantity, 9);

    assert.equal(byCategory.prepare.recordedRevenueSen, 21600);
    assert.equal(byCategory.promote.recordedRevenueSen, 8100);

    assert.equal(generated.body.result.recordedDays, 3);

    assert.ok(byCategory.restock.shortages.length > 0);

    for (const shortage of byCategory.restock.shortages) {
      assert.equal(
        shortage.missingBase,
        shortage.requiredBase - shortage.availableBase
      );

      assert.ok(shortage.missingBase > 0);
    }

    const settled = f.fake.snapshot();

    const status = await f.call(route, {
      ...request,
      action: 'status',
    });

    assert.equal(status.status, 200, JSON.stringify(status.body));
    assert.equal(status.body.status, 'completed');
    assert.deepEqual(status.body.result, generated.body.result);

    const replay = await f.call(route, {
      ...request,
      action: 'generate',
    });

    assert.equal(replay.status, 200, JSON.stringify(replay.body));
    assert.deepEqual(replay.body.result, generated.body.result);

    assert.equal(f.providerCalls.length, 1);
    assert.deepEqual(f.fake.snapshot(), settled);
    assert.deepEqual(protectedBusinessRecords(f), before);
    const events = logs.mock.calls.map(call => call.arguments[0])
      .filter(event => event?.feature === 'business-ai');
    assert.deepEqual(events.map(event => event.event), [
      'groq-dispatch-initiated', 'groq-transport-terminal', 'groq-success-committed', 'groq-status-only',
    ]);
    assert.equal(events[0].attemptRef, events[1].attemptRef);
    assert.equal(events[1].outcome, 'http-success');
    assert.ok(events.every(event => event.workspaceRef === events[0].workspaceRef &&
      event.lifecycleRef === events[0].lifecycleRef));
    assert.doesNotMatch(JSON.stringify(events), new RegExp(issued.body.ticketId));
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
