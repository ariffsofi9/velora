import {createHash} from 'node:crypto';
import ingredientCatalog from '../../assets/inventory_catalog/items.json' with {type: 'json'};

const ingredientPhotoReferences = new Set(ingredientCatalog.filter(item => item.photo === true)
  .map(item => `https://velora.invalid/inventory-catalog/v1/${item.id}`));
import sales from '../src/sales.js';
import inventoryCreate from '../src/inventory-create.js';
import inventoryStock from '../src/inventory-stock.js';
import insights from '../src/insights.js';
import episodes from '../src/mutation-episode.js';

export const insightsRoute = '/business-insights/read';
const maxMonthlyPages = 4;
const importRow = '/dataset-import/row';
const importStatus = '/dataset-import/status';
// Match the shared authenticated JSON request ceiling.
const maxImportBytes = 64 * 1024;
const maxImportRows = 500;
const validationKey = 'dataset-validation-v1';

function importError(code = 'invalid-argument') {
  throw new sales.SalesError(code, 'Dataset registration unavailable.');
}

function exactFields(value, required, optional = []) {
  if (!value || typeof value !== 'object' || Array.isArray(value) ||
      required.some(key => !Object.hasOwn(value, key)) ||
      Object.keys(value).some(key => !required.includes(key) && !optional.includes(key))) importError();
}

function importText(name, max) {
  if (typeof name !== 'string' || !name || name.length > max ||
      /[\p{Cc}\p{Cs}]/u.test(name)) importError();
  const normalized = name.trim().replace(/\s+/g, ' ');
  if (!normalized) importError();
  return normalized;
}

function importItemId(id) {
  if (typeof id !== 'string' || !id || id.length > 128 || id !== id.trim() ||
      ['.', '..'].includes(id) || /[/\\%\p{Cc}\p{Cs}]|^__.*__$/u.test(id)) importError();
  return id;
}

function digest(value) {
  return createHash('sha256').update(JSON.stringify(value)).digest('hex');
}

function byKey(a, b) {
  return a.key < b.key ? -1 : a.key > b.key ? 1 : 0;
}

function validatedImport(manifest) {
  exactFields(manifest, ['ingredients', 'menus']);
  const {ingredients, menus} = manifest;
  if (!Array.isArray(ingredients) || !Array.isArray(menus) ||
      ingredients.length + menus.length < 1 ||
      ingredients.length + menus.length > maxImportRows) importError();

  const names = new Map();
  const rows = ingredients.map(raw => {
    exactFields(raw, ['name', 'category', 'quantity', 'unit', 'expiryDate'], ['purchaseCost', 'imageUrl']);
    if (Object.hasOwn(raw, 'imageUrl') && !ingredientPhotoReferences.has(raw.imageUrl)) importError();
    const {idempotencyKey, expiryDate, purchaseCost, ...config} = inventoryCreate.validateInput({
      ...raw, idempotencyKey: validationKey,
    });
    const key = 'ingredient:' + importText(config.name, 100);
    if (names.has(key.toLowerCase())) importError();
    const row = {key, config: {...config, expiryDate: expiryDate.toISOString(),
      ...(purchaseCost === undefined ? {} : {purchaseCost})}};
    names.set(key.toLowerCase(), row);
    return row;
  });
  const menuNames = new Set();
  for (const raw of menus) {
    exactFields(raw, ['menuName', 'servingYield', 'sellingPriceSen', 'sellingPriceBasis',
      'categoryId', 'ingredientRequirements'], ['photoId']);
    if (Object.hasOwn(raw, 'photoId') && !photoIds.has(raw.photoId)) importError();
    if (raw.sellingPriceBasis !== 'per_serving' || !Array.isArray(raw.ingredientRequirements) ||
        raw.ingredientRequirements.length < 1 || raw.ingredientRequirements.length > 10) importError();
    const links = raw.ingredientRequirements.map((link, index) => {
      exactFields(link, ['quantity', 'unit'], ['ingredientName', 'itemId', 'itemName', 'itemUnit']);
      if (Object.hasOwn(link, 'ingredientName')) {
        exactFields(link, ['quantity', 'unit', 'ingredientName']);
        const ingredient = names.get(('ingredient:' + importText(link.ingredientName, 100)).toLowerCase());
        if (!ingredient || !inventoryStock.sameRecipeStockUnit(ingredient.config.unit, link.unit)) importError();
        return {key: ingredient.key, placeholder: 'dataset_' + index};
      }
      exactFields(link, ['quantity', 'unit', 'itemId', 'itemName', 'itemUnit']);
      const itemId = importItemId(link.itemId);
      if (!inventoryStock.sameRecipeStockUnit(link.itemUnit, link.unit)) importError();
      return {key: 'existing:' + itemId, itemId, itemName: importText(link.itemName, 100),
        itemUnit: link.itemUnit, placeholder: 'dataset_' + index};
    });
    const config = sales.menuConfiguration({...raw, ingredientRequirements:
      raw.ingredientRequirements.map(({quantity, unit}, index) =>
        ({quantity, unit, itemId: links[index].placeholder}))});
    const normalizedLinks = links.map(({placeholder, ...link}, index) => ({
      ...link, unit: config.ingredientRequirements[index].unit,
      quantity: config.ingredientRequirements[index].quantity,
    })).sort(byKey);
    if (new Set(normalizedLinks.map(link => link.key)).size !== normalizedLinks.length) importError();
    const key = 'menu:' + config.menuName;
    if (menuNames.has(key.toLowerCase())) importError();
    menuNames.add(key.toLowerCase());
    rows.push({key, config: {...config, ingredientRequirements: normalizedLinks}});
  }
  return rows.sort(byKey);
}

async function datasetOperation({auth, data}, {store, timestamp, now, observe}) {
  const {episode, payload} = episodes.mutationEpisode(data, sales.SalesError);
  exactFields(payload, ['manifest', 'row'], observe ? [] : ['datasetId', 'operationKey']);
  if (!observe && (!Object.hasOwn(payload, 'datasetId') || !Object.hasOwn(payload, 'operationKey'))) importError();
  if (typeof payload.row !== 'string' || payload.row.length > 125) importError();
  const historicalManifest = payload.manifest != null &&
    Object.hasOwn(payload.manifest, 'historicalSales');
  let period;
  let rows;
  if (historicalManifest) {
    exactFields(payload.manifest, ['historicalSales', 'period']);
    const requestTime = now();
    period = sales.historicalPeriod(payload.manifest.period, requestTime);
    const values = payload.manifest.historicalSales;
    if (!Array.isArray(values) || !values.length || values.length > maxImportRows) importError();
    // Dates repeat across menu rows. Reuse only checks from this request.
    const checkedDates = new Set();
    rows = values.map(raw => {
      const config = sales.validateHistoricalSale(raw, period, requestTime, checkedDates);
      return {key: 'sale:' + config.sourceId, config};
    }).sort(byKey);
    if (new Set(rows.map(row => row.key)).size !== rows.length) importError();
  } else {
    rows = validatedImport(payload.manifest);
  }
  const selected = rows.find(row => row.key === payload.row);
  if (!selected) importError();
  const datasetId = digest(period ? ['historical-dataset-v1', period, rows] : ['dataset-v1', rows]);
  const rowId = digest(['dataset-row-v1', datasetId, selected.key]);
  const payloadHash = digest(selected.config);
  const operationKey = digest(['dataset-operation-v1', rowId, episode, auth.uid]);
  if (!observe && (payload.datasetId !== datasetId || payload.operationKey !== operationKey)) {
    importError('failed-precondition');
  }

  return store.runTransaction(async tx => {
    const actor = await sales.authorizeSalesTransaction(tx, auth.uid, episode, true);
    const {cafeId, generation} = actor;
    if (period) {
      const createdId = await sales.importHistoricalSale(tx, actor, period, selected.config, {
        timestamp, observe,
      });
      const response = {schemaVersion: 1, datasetId, operationKey, kind: 'sale'};
      return {...response, status: createdId ? 'committed' : 'unknown',
        ...(createdId ? {createdId} : {})};
    }
    const sessionPath = `cafes/${cafeId}/dataset_imports/${datasetId}`;
    const rowPath = `${sessionPath}/rows/${rowId}`;
    const [session, previous] = await tx.getMany([sessionPath, rowPath]);
    const binding = {schemaVersion: 1, cafeId, ownerUid: auth.uid, generation, datasetId};
    if (session && Object.entries(binding).some(([key, value]) => session[key] !== value)) {
      importError('failed-precondition');
    }
    const kind = selected.key.startsWith('ingredient:') ? 'ingredient' : 'menu';
    const response = {schemaVersion: 1, datasetId, operationKey, kind};
    const committed = record => ({...response, status: 'committed', createdId: record.createdId});
    if (previous) {
      if (!session || previous.row !== selected.key || previous.kind !== kind ||
          previous.operationKey !== operationKey || previous.payloadHash !== payloadHash ||
          previous.originalPayload !== JSON.stringify(selected.config) ||
          typeof previous.createdId !== 'string' ||
          (kind === 'ingredient' && !/^item_[a-f0-9]{64}$/.test(previous.createdId))) importError('data-loss');
      return committed(previous);
    }
    if (observe) return {...response, status: 'unknown'};

    // The domain callbacks join the enclosing transaction. No durable claim
    // exists without the corresponding domain writes and committed outcome.
    const atomicStore = {...store, runTransaction: callback => callback(tx)};
    let config = selected.config;
    let createdId;
    if (kind === 'ingredient') {
      const receipt = await inventoryCreate.createInventoryItem({auth,
        data: {...episode, ...config, idempotencyKey: operationKey},
        store: atomicStore, timestamp, toTimestamp: store.toTimestamp});
      if (!receipt.created) importError('data-loss');
      createdId = receipt.itemId;
    } else {
      const links = config.ingredientRequirements;
      const dependencyRows = links.filter(link => !link.itemId);
      const deps = dependencyRows.length ? await tx.getMany(dependencyRows.map(link =>
        `${sessionPath}/rows/${digest(['dataset-row-v1', datasetId, link.key])}`)) : [];
      const existing = links.filter(link => link.itemId);
      const items = existing.length ? await tx.getMany(existing.map(link =>
        `cafes/${cafeId}/inventory/${link.itemId}`)) : [];
      for (const [index, link] of existing.entries()) {
        const item = items[index];
        if (!item || (item.cafeId !== undefined && item.cafeId !== cafeId) || (item.lifecycleState ?? 'active') !== 'active' ||
            typeof item.name !== 'string' || item.name.trim().replace(/\s+/g, ' ') !== link.itemName ||
            !inventoryStock.sameRecipeStockUnit(item.unit, link.itemUnit)) importError('failed-precondition');
      }
      const ids = new Map();
      for (const [index, link] of dependencyRows.entries()) {
        const dep = deps[index];
        const dependency = rows.find(row => row.key === link.key);
        const dependencyId = digest(['dataset-row-v1', datasetId, link.key]);
        if (!dep || dep.row !== link.key || dep.kind !== 'ingredient' ||
            dep.payloadHash !== digest(dependency.config) ||
            dep.operationKey !== digest(['dataset-operation-v1', dependencyId, episode, auth.uid]) ||
            !/^item_[a-f0-9]{64}$/.test(dep.createdId)) {
          return {...response, status: 'blocked-dependency'};
        }
        ids.set(link.key, dep.createdId);
      }
      config = {...config, ingredientRequirements: links.map(link =>
        ({itemId: link.itemId ?? ids.get(link.key), unit: link.unit, quantity: link.quantity}))};
      const domain = sales.createSalesService({
        store: atomicStore, timestamp, now, validatePhoto: id => photoIds.has(id),
      });
      const receipt = await domain.mutateMenu(auth.uid, 'create',
        {...episode, ...config, idempotencyKey: operationKey});
      if (receipt.replayed) importError('data-loss');
      createdId = receipt.menuId;
    }
    if (!session) tx.create(sessionPath, {...binding, rowCount: rows.length, createdAt: timestamp()});
    const outcome = {row: selected.key, kind, operationKey, payloadHash,
      originalPayload: JSON.stringify(selected.config),
      resolvedPayload: JSON.stringify(config), createdId, committedAt: timestamp()};
    tx.create(rowPath, outcome);
    return committed(outcome);
  });
}

// Use a lookahead row so an exact page boundary never implies completeness.
async function monthlyPages(query, limit, nextCursor, guard) {
  const rows = [];
  let cursor;
  for (let page = 0; page < maxMonthlyPages; page++) {
    guard();
    const batch = await query(limit + 1, cursor);
    guard();
    rows.push(...batch.slice(0, limit));
    if (batch.length <= limit) return {rows, complete: true};
    cursor = nextCursor(rows.at(-1));
  }
  return {rows, complete: false};
}

export async function readPromotionMonth(store, auth, expected, requestedMonth) {
  const {episode, payload} = episodes.mutationEpisode(
    {...expected, month: requestedMonth}, sales.SalesError);
  const {month, start, end} = insights.monthRange(payload.month);

  return store.runTransaction(async tx => {
    const {cafeId} = await sales.authorizeSalesTransaction(
      tx, auth.uid, episode);
    const rows = await monthlyPages(
      (limit, cursor) => tx.salesEvents(cafeId, {
        start, end, limit,
        afterDate: cursor?.data.businessDate ?? null,
        afterId: cursor?.id ?? null,
      }),
      30, row => row, () => {});

    return {
      schemaVersion: 1,
      cafeId,
      month,
      coverage: {salesComplete: rows.complete},
      sales: rows.complete ? insights.monthlySales({
        cafeId,
        month,
        events: rows.rows.map(row => row.data),
        complete: true,
      }) : null,
    };
  });
}

// Business-First AI trusted context foundation.
// Internal server function only; no new public endpoint.
// All workspace reads share the existing authorization
// transaction. No client-supplied stock or sales metrics.
export async function readBusinessMonth(
  store, auth, expected, requestedMonth, now = Date.now
) {
  const {episode, payload} = episodes.mutationEpisode(
    {...expected, month: requestedMonth}, sales.SalesError);
  const {month, start, end} = insights.monthRange(payload.month);

  const invalid = () => {
    throw new sales.SalesError(
      'data-loss', 'Business records are unavailable.');
  };

  if (typeof now !== 'function') invalid();

  return store.runTransaction(async tx => {
    const {cafeId} = await sales.authorizeSalesTransaction(
      tx, auth.uid, episode);

    const time = now();

    if (!Number.isSafeInteger(time) ||
        time < 0 ||
        time > Number.MAX_SAFE_INTEGER - 28800000) {
      invalid();
    }

    const businessDay = new Date(
      Math.floor((time + 28800000) / 86400000) *
      86400000
    ).toISOString().slice(0, 10);

    // Business recommendations concern current usable stock.
    // Historical sales reports remain unchanged.
    if (month !== businessDay.slice(0, 7)) {
      throw new sales.SalesError(
        'invalid-argument', 'Invalid business month.');
    }

    const rows = await monthlyPages(
      (limit, cursor) => tx.salesEvents(cafeId, {
        start, end, limit,
        afterDate: cursor?.data.businessDate ?? null,
        afterId: cursor?.id ?? null,
      }),
      30, row => row, () => {});

    const base = {
      schemaVersion: 2,
      cafeId,
      month,
      businessDay,
    };

    const incomplete = (salesComplete, menusComplete) => ({
      ...base,
      coverage: {salesComplete, menusComplete},
      sales: null,
      menus: [],
      inventory: [],
    });

    if (!rows.complete) return incomplete(false, false);

    // Bounded active-menu query with an overflow sentinel.
    // Never silently treat a truncated menu list as complete.
    const menuRows = await tx.menuIdentities(cafeId, {
      mode: 'active',
      limit: 21,
      afterId: null,
    });

    if (!Array.isArray(menuRows) ||
        menuRows.length > 21) invalid();

    if (menuRows.length === 21) {
      return incomplete(true, false);
    }

    const menus = [];
    const menuIds = new Set();
    const itemIds = new Set();

    for (const row of menuRows) {
      if (typeof row?.id !== 'string' ||
          !row.id.startsWith('menu_')) invalid();

      const menuId = row.id.slice(5);

      if (menuIds.has(menuId)) invalid();

      const menu = sales.publicMenu(
        row.data, cafeId, menuId);

      if (menu.configuration !== 'registered' ||
          menu.state !== 'active') invalid();

      menuIds.add(menuId);

      for (const requirement of menu.ingredientRequirements) {
        itemIds.add(requirement.itemId);
      }

      menus.push({
        menuId,
        persistedMenu: row.data,
      });
    }

    if (itemIds.size > 200) invalid();

    const inventory = [];

    // Reuse existing transaction document reads.
    // Read only ingredients referenced by registered menus.
    for (const itemId of [...itemIds].sort()) {
      if (typeof itemId !== 'string' ||
          !itemId ||
          itemId.includes('/')) invalid();

      const item = await tx.get(
        `cafes/${cafeId}/inventory/${itemId}`);

      if (item !== null && item !== undefined) {
        inventory.push({itemId, data: item});
      }
    }

    return {
      ...base,
      coverage: {
        salesComplete: true,
        menusComplete: true,
      },
      sales: insights.monthlySales({
        cafeId,
        month,
        events: rows.rows.map(row => row.data),
        complete: true,
      }),
      menus,
      inventory,
    };
  });
}

async function readMonthly(store, uid, data, guard) {
  const {episode, payload} = episodes.mutationEpisode(data, sales.SalesError);
  if (Object.keys(payload).length !== 1 || !Object.hasOwn(payload, 'month') ||
      payload.month === '9999-12') {
    throw new sales.SalesError('invalid-argument', 'Invalid insights request.');
  }
  const {month, start, end} = insights.monthRange(payload.month);

  return store.runTransaction(async tx => {
    const {cafeId} = await sales.authorizeSalesTransaction(tx, uid, episode);
    const salesRows = await monthlyPages(
      (limit, cursor) => tx.salesEvents(cafeId, {start, end, limit,
        afterDate: cursor?.data.businessDate ?? null, afterId: cursor?.id ?? null}),
      30, row => row, guard);
    const movements = await monthlyPages(
      (limit, cursor) => tx.inventoryMovements(cafeId, {month, limit,
        afterTime: cursor?.cursorTime ?? null, afterId: cursor?.id ?? null}),
      30, row => row, guard);
    const receipts = await monthlyPages(
      (limit, cursor) => tx.recipeStockReceipts(cafeId, {month, limit,
        afterTime: cursor?.cursorTime ?? null, afterId: cursor?.id ?? null}),
      10, row => row, guard);

    try {
      const events = salesRows.rows.map(row => row.data);
      // A truncated sales snapshot cannot qualify reversal completeness.
      const salesSummary = salesRows.complete
        ? insights.monthlySales({cafeId, month, events, complete: true}) : null;
      const inventory = insights.normalizeInventoryLedger({cafeId,
        movements: movements.rows, receipts: receipts.rows,
        movementsComplete: movements.complete, receiptsComplete: receipts.complete});
      return {
        schemaVersion: 1, cafeId, month,
        coverage: {
          salesComplete: salesRows.complete,
          movementsComplete: inventory.movementsComplete,
          receiptsComplete: inventory.receiptsComplete,
          unmatchedRecipeMovements: inventory.unmatchedRecipeMovements,
        },
        sales: salesSummary,
        salesHistory: salesSummary ? events.map(event => sales.publicEvent(event)) : null,
        inventory: insights.monthlyInventory({cafeId, month,
          movements: inventory.movements, complete: inventory.complete}),
      };
    } catch (error) {
      if (!(error instanceof sales.SalesError)) throw error;
      throw new sales.SalesError('data-loss', 'Monthly records are unavailable.');
    }
  });
}

import {requireBackendProject} from '../backend/backend-errors.mjs';
import {
  createAuthenticatedJsonHttp,
  DOMAIN_HTTP_STATUSES,
} from './authenticated-json-http.mjs';

// Derived from the existing bundled Recipe Photo Catalog.
// No external image service or storage dependency.
const photoIds = new Set(["americano","apple_crumble","ayam_goreng","ayam_goreng_berempah","ayam_masak_kicap","ayam_masak_merah","ayam_penyet","bagel_with_cream_cheese","banana_bread","banana_pancakes","beef_burger","beef_noodle_soup","beef_rendang","bihun_goreng","biryani","black_coffee","brownies","bubur_ayam","butter_cookies","cappuccino","char_kway_teow","cheesecake","chicken_burger","chicken_fried_rice","chicken_noodle_soup","chicken_sandwich","chocolate_cake","chocolate_chip_cookies","chocolate_croissant","chocolate_milkshake","croissant","cucumber_tomato_salad","cucur_udang","curry_mee","egg_drop_soup","egg_fried_rice","egg_sandwich","fish_and_chips","flat_white","french_toast","garlic_bread","garlic_butter_potatoes","grilled_cheese_sandwich","grilled_chicken","hainanese_chicken_rice","hot_chocolate","iced_americano","iced_latte","iced_matcha_latte","iced_mocha","ikan_bakar","ikan_bakar_kicap","kangkung_belacan","kari_ayam","lemon_iced_tea","macaroni_and_cheese","mango_smoothie","margherita_pizza","marinated_beef_steak","mashed_potatoes","matcha_latte","mee_goreng","nasi_goreng","nasi_goreng_ayam","nasi_goreng_kampung","nasi_kuning","nasi_lemak","omelette","pad_thai","pancakes","pasta_al_pomodoro","pisang_goreng","poached_egg","raspberry_smoothie","roasted_potatoes","roti_canai","salmon_fillet","sambal_belacan","sate_udang","scrambled_eggs","soft_boiled_egg","spaghetti_aglio_e_olio","spaghetti_bolognese","spaghetti_carbonara","steamed_rice","strawberry_smoothie","sup_daging","sweet_and_sour_chicken","tauhu_goreng","teh_tarik","tom_yum_goong","tomato_soup","udang_balado","waffles"]);

const menuReads = ['get', 'list'];
const menuWrites = ['create', 'update', 'archive', 'restore'];
const menuRoute = operation => `/workspace-menu/${operation}`;
export const menuReadRoutes = Object.freeze([...menuReads.map(menuRoute), menuRoute('status'), importStatus]);
export const menuRoutes = Object.freeze([...menuReadRoutes, ...menuWrites.map(menuRoute), importRow]);

export const salesRoutes = Object.freeze([
  '/sales/record',
  '/sales/correct',
  '/sales/status',
]);

export function createSalesHttp({
  projectId,
  storeProjectId,
  realWorker,
  verifyIdentity,
  store,
  timestamp,
  now = Date.now,
  verificationTimeoutMs = 5000,
  bodyTimeoutMs = 5000,
  cleanupTimeoutMs = 100,
} = {}) {
  requireBackendProject(projectId, realWorker);

  if (storeProjectId !== projectId ||
      store?.projectId !== projectId ||
      verifyIdentity?.projectId !== projectId ||
      typeof verifyIdentity !== 'function' ||
      typeof store?.runTransaction !== 'function' ||
      store.capabilities?.serverTimestamps !== true ||
      typeof timestamp !== 'function' ||
      typeof now !== 'function') {
    throw new TypeError('Explicit sales HTTP dependencies required.');
  }

  const common = {
    projectId,
    storeProjectId,
    verificationTimeoutMs,
    bodyTimeoutMs,
    cleanupTimeoutMs,
    maxRequestBytes: 8192,
    domainErrorTypes: [sales.SalesError],
    domainStatuses: {
      ...DOMAIN_HTTP_STATUSES,
      aborted: 409,
      'data-loss': 503,
      'historical-period-conflict': 409,
      'historical-transaction-conflict': 409,
    },
  };

  return request => {
    const guard = () => {
      if (request.signal?.aborted) throw Error('Request closed');
    };

    const guardedStore = {
      ...store,
      runTransaction: async callback => {
        guard();
        return store.runTransaction(async tx => {
          guard();

          const guardedTx = {
            ...tx,
            create: (...args) => {
              guard();
              return tx.create(...args);
            },
            update: (...args) => {
              guard();
              return tx.update(...args);
            },
          };

          const result = await callback(guardedTx);
          guard();
          return result;
        });
      },
    };

    const service = sales.createSalesService({
      store: guardedStore,
      timestamp,
      now,
      validatePhoto: id => photoIds.has(id),
    });

    const routes = new Map([
      ...(realWorker ? [
        ...menuReads.map(operation => [menuRoute(operation),
          ({auth, data}) => service.readMenu(auth.uid, operation, data)]),
        ...menuWrites.map(operation => [menuRoute(operation),
          ({auth, data}) => service.mutateMenu(auth.uid, operation, data)]),
        [menuRoute('status'), ({auth, data}) => {
          if (Object.keys(data).length !== 2 || !Object.hasOwn(data, 'operation') ||
              !Object.hasOwn(data, 'original')) {
            throw new sales.SalesError('invalid-argument', 'Invalid recovery request.');
          }
          return service.mutateMenu(auth.uid, data.operation, data.original, true);
        }],
      ] : []),
      [insightsRoute, ({auth, data}) => readMonthly(guardedStore, auth.uid, data, guard)],
      ['/sales/record', ({auth, data}) => {
        guard();
        return service.recordSale(auth.uid, data);
      }],
      ['/sales/correct', ({auth, data}) => {
        guard();
        return service.reverseSale(auth.uid, data);
      }],
      ['/sales/status', ({auth, data}) => {
        guard();

        if (Object.keys(data).length !== 2 ||
            !Object.hasOwn(data, 'operation') ||
            !Object.hasOwn(data, 'original') ||
            !['record', 'correct'].includes(data.operation) ||
            !data.original ||
            typeof data.original !== 'object' ||
            Array.isArray(data.original)) {
          throw new sales.SalesError(
            'invalid-argument', 'Invalid recovery request.'
          );
        }

        return service.status(
          auth.uid, data.operation, data.original
        );
      }],
    ]);

    let path;
    try { path = new URL(request.url).pathname; } catch { /* Existing boundary handles invalid URLs. */ }
    if (realWorker && (path === importRow || path === importStatus)) {
      return createAuthenticatedJsonHttp({
        ...common, verifyIdentity, maxRequestBytes: maxImportBytes,
        domainErrorTypes: [...common.domainErrorTypes, inventoryCreate.InventoryCreationError],
        routes: new Map([[path, input => datasetOperation(input, {
          store: guardedStore, timestamp, now, observe: path === importStatus,
        })]]),
      })(request);
    }
    return createAuthenticatedJsonHttp({
      ...common,
      verifyIdentity,
      routes,
    })(request);
  };
}
