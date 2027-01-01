import {createHash} from 'node:crypto';
import ingredientCatalog from '../../assets/inventory_catalog/items.json' with {type: 'json'};

const ingredientPhotoReferences = new Set(ingredientCatalog.filter(item => item.photo === true)
  .map(item => `https://velora.invalid/inventory-catalog/v1/${item.id}`));
import sales from '../src/sales.js';
import insights from '../src/insights.js';
import episodes from '../src/mutation-episode.js';

export const insightsRoute = '/business-insights/read';
const maxMonthlyPages = 4;
const maxMonthlySalesPages = 10;
const monthlySalesPageSize = 100;
const exportRead = '/dataset-export/read';
// Match the shared authenticated JSON request ceiling.
// One bounded Firestore batch per graph read category.

function importError(code = 'invalid-argument') {
  throw new sales.SalesError(code, 'Dataset registration unavailable.');
}

function exactFields(value, required, optional = []) {
  if (!value || typeof value !== 'object' || Array.isArray(value) ||
      required.some(key => !Object.hasOwn(value, key)) ||
      Object.keys(value).some(key => !required.includes(key) && !optional.includes(key))) importError();
}



function digest(value) {
  return createHash('sha256').update(JSON.stringify(value)).digest('hex');
}


async function monthlyPages(query, limit, nextCursor, guard, maxPages = maxMonthlyPages) {
  const rows = [];
  let cursor;
  for (let page = 0; page < maxPages; page++) {
    guard();
    const batch = await query(limit + 1, cursor);
    guard();
    if (!Array.isArray(batch) || batch.length > limit + 1) {
      throw new sales.SalesError(
        'data-loss', 'Monthly records are unavailable.');
    }

    const seen = new Set(rows.map(row => row.id));
    for (const row of batch.slice(0, limit)) {
      if (typeof row?.id !== 'string' || !row.id ||
          seen.has(row.id)) {
        throw new sales.SalesError(
          'data-loss', 'Monthly records are unavailable.');
      }
      seen.add(row.id);
      rows.push(row);
    }

    if (batch.length <= limit) return {rows, complete: true};

    const next = nextCursor(rows.at(-1));
    if (!next || next.id === cursor?.id) {
      throw new sales.SalesError(
        'data-loss', 'Monthly records are unavailable.');
    }
    cursor = next;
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
      monthlySalesPageSize, row => row, () => {}, maxMonthlySalesPages);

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
  store, auth, expected, requestedMonth, now = Date.now, scoped, historical = false
) {
  const {episode, payload} = episodes.mutationEpisode(
    {...expected, month: requestedMonth}, sales.SalesError);
  const {month, start, end} = insights.monthRange(payload.month);

  const invalid = () => {
    throw new sales.SalesError(
      'data-loss', 'Business records are unavailable.');
  };

  if (typeof now !== 'function') invalid();

  const read = async (tx, cafeId, businessType) => {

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

    const evidence = historical ? insights.monthRange(new Date(Date.UTC(
      Number(month.slice(0, 4)), Number(month.slice(5, 7)) - 2, 1
    )).toISOString().slice(0, 7)) : {month, start, end};
    const rows = await monthlyPages(
      (limit, cursor) => tx.salesEvents(cafeId, {
        start: evidence.start, end: evidence.end, limit,
        afterDate: cursor?.data.businessDate ?? null,
        afterId: cursor?.id ?? null,
      }),
      monthlySalesPageSize, row => row, () => {}, maxMonthlySalesPages);

    const base = {
      schemaVersion: 2,
      cafeId,
      month,
      businessDay,
      businessType,
      ...(historical ? {evidenceMonth: evidence.month, evidenceThrough: evidence.end} : {}),
    };

    const incomplete = (salesComplete, menusComplete) => ({
      ...base,
      coverage: {salesComplete, menusComplete},
      sales: null,
      menus: [],
      inventory: [],
    });

    if (!rows.complete) return incomplete(false, false);

    // Bounded active-menu pagination with complete coverage.
    const menuRows = [];
    const seenMenuRows = new Set();
    const maxBusinessMenus = 50;
    const pageSize = 10;
    let afterId = null;

    for (let page = 0; page < 6; page++) {
      const batch = await tx.menuIdentities(cafeId, {
        mode: 'active',
        limit: pageSize + 1,
        afterId,
      });

      if (!Array.isArray(batch) ||
          batch.length > pageSize + 1) invalid();

      const pageRows = batch.slice(0, pageSize);

      for (const row of pageRows) {
        if (typeof row?.id !== 'string' ||
            !row.id.startsWith('menu_') ||
            seenMenuRows.has(row.id)) invalid();

        seenMenuRows.add(row.id);
        menuRows.push(row);
      }

      if (menuRows.length > maxBusinessMenus) {
        return incomplete(true, false);
      }

      if (batch.length <= pageSize) break;

      if (menuRows.length === maxBusinessMenus) {
        return incomplete(true, false);
      }

      const nextId = pageRows.at(-1)?.id;

      if (!nextId || nextId === afterId) invalid();

      afterId = nextId;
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

    // Read only linked ingredients in bounded transaction batches.
    const linkedIds = [...itemIds].sort();

    for (const itemId of linkedIds) {
      if (typeof itemId !== 'string' ||
          !itemId ||
          itemId.includes('/')) invalid();
    }

    const linkedItems = await sales.readDatasetDocuments(
      tx, linkedIds.map(itemId =>
        `cafes/${cafeId}/inventory/${itemId}`));

    if (!Array.isArray(linkedItems) ||
        linkedItems.length !== linkedIds.length) invalid();

    for (let index = 0; index < linkedIds.length; index++) {
      const item = linkedItems[index];

      if (item !== null && item !== undefined) {
        inventory.push({itemId: linkedIds[index], data: item});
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
        month: evidence.month,
        events: rows.rows.map(row => row.data),
        complete: true,
      }),
      menus,
      inventory,
    };
  };
  if (scoped) return read(scoped.tx, scoped.cafeId, scoped.businessType);
  return store.runTransaction(async tx => {
    const {cafeId} = await sales.authorizeSalesTransaction(tx, auth.uid, episode);
    return read(tx, cafeId);
  });
}

function staffSalesSummary(summary) {
  const operational = ({quantity, revenueSen}) => ({quantity, revenueSen});
  const menu = ({menuId, menuName, photoId, savedRecipeId, ...totals}) =>
    ({menuId, menuName, photoId, savedRecipeId, ...operational(totals)});
  return {
    ...summary,
    totals: operational(summary.totals),
    daily: summary.daily.map(({date, status, ...totals}) =>
      ({date, status, ...operational(totals)})),
    menus: summary.menus.map(menu),
    bestSelling: summary.bestSelling.map(menu),
    slowMoving: summary.slowMoving.map(menu),
  };
}

async function readSalesActivity(store, uid, data) {
  const {episode, payload} = episodes.mutationEpisode(data, sales.SalesError);
  const {limit, cursor = null} = payload;
  if (Object.keys(payload).some(key => !['limit', 'cursor'].includes(key)) ||
      !Number.isInteger(limit) || limit < 1 || limit > 20 ||
      (cursor !== null && (!cursor || Object.keys(cursor).length !== 2 ||
        typeof cursor.timestamp !== 'string' ||
        !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{9}Z$/.test(cursor.timestamp) ||
        !Number.isFinite(Date.parse(cursor.timestamp)) ||
        new Date(cursor.timestamp).toISOString().slice(0, 19) !== cursor.timestamp.slice(0, 19) ||
        typeof cursor.id !== 'string' || !/^[a-f0-9]{64}$/.test(cursor.id)))) {
    throw new sales.SalesError('invalid-argument', 'Invalid activity cursor or page size.');
  }

  return store.runTransaction(async tx => {
    const {cafeId, role} = await sales.authorizeSalesTransaction(tx, uid, episode);
    const rows = await tx.salesActivity(cafeId, {
      limit: limit + 1, afterTime: cursor?.timestamp ?? null, afterId: cursor?.id ?? null,
    });
    const page = rows.slice(0, limit);
    const digest = value => createHash('sha256').update(value).digest('hex');
    const candidates = page.filter(({data}) => data.type === 'sale' &&
      typeof data.actorUid === 'string' && Number.isSafeInteger(data.membershipGeneration));
    const operations = candidates.map(({id, data}) =>
      digest(`recipe-stock-out.v1\0${data.actorUid}\0${cafeId}\0${id}`));
    const receipts = operations.length ? await tx.getMany(operations.map(key =>
      `cafes/${cafeId}/recipe_stock_receipts/${key}`)) : [];
    const saleIds = role === 'owner'
      ? page.filter(({data}) => data.type === 'sale').map(({id}) => id) : [];
    const reversals = saleIds.length ? await tx.getMany(saleIds.map(id =>
      `cafes/${cafeId}/sales_events/reversed_${id}`)) : [];
    const reversible = new Set(saleIds.filter((_, index) => reversals[index] === null));
    const deductions = new Map();
    for (const [index, {id, data}] of candidates.entries()) {
      const receipt = receipts[index];
      if (receipt?.schemaVersion !== 1 || receipt.cafeId !== cafeId ||
          receipt.operationId !== id || receipt.actorUid !== data.actorUid ||
          receipt.generation !== data.membershipGeneration ||
          !/^[a-f0-9]{64}$/.test(receipt.payloadHash ?? '') ||
          !Array.isArray(receipt.results) || receipt.results.length < 1 ||
          receipt.results.length > 10) continue;
      const ids = new Set();
      if (!receipt.results.every(row => {
        if (!row || typeof row.itemId !== 'string' || !row.itemId ||
            row.itemId.includes('/') || ids.has(row.itemId) ||
            !Number.isSafeInteger(row.quantity) || row.quantity <= 0 ||
            !['g', 'kg', 'ml', 'L', 'pcs'].includes(row.unit)) return false;
        ids.add(row.itemId);
        return true;
      })) continue;
      deductions.set(id, receipt.results.map(({itemId, quantity, unit}) => {
        const childKey = digest(`${operations[index]}\0${itemId}`);
        const requestHash = digest(`${data.actorUid}\0${cafeId}\0${childKey}`);
        return {itemId, quantity, unit, activityId: `inventory_stock_${requestHash}`};
      }));
    }
    const last = page.at(-1);
    return {
      schemaVersion: 1, cafeId,
      activities: page.map(({id, data, cursorTime}) => ({
        ...sales.publicEvent(data, false, role === 'owner'),
        createdAt: cursorTime,
        ...(reversible.has(id) ? {canReverse: true} : {}),
        ...(deductions.has(id) ? {linkedDeductions: deductions.get(id)} : {}),
        ...(typeof data.actorUid === 'string' ? {actorUid: data.actorUid} : {}),
        ...(data.type === 'reversal' && typeof data.reason === 'string' ? {reason: data.reason} : {}),
      })),
      nextCursor: rows.length > limit ? {timestamp: last.cursorTime, id: last.id} : null,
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
    const {cafeId, role} = await sales.authorizeSalesTransaction(tx, uid, episode);
    const salesRows = await monthlyPages(
      (limit, cursor) => tx.salesEvents(cafeId, {start, end, limit,
        afterDate: cursor?.data.businessDate ?? null, afterId: cursor?.id ?? null}),
      monthlySalesPageSize, row => row, guard, maxMonthlySalesPages);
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
        sales: role === 'owner' || !salesSummary ? salesSummary : staffSalesSummary(salesSummary),
        salesHistory: salesSummary
          ? events.map(event => ({...sales.publicEvent(event, false, role === 'owner'),
            ...(event.createdAt instanceof Date ? {createdAt: event.createdAt.toISOString()} : {})})) : null,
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
const photoRead = menuRoute('photo-read');
const photoWrite = menuRoute('photo-write');
const photoReconcile = menuRoute('photo-reconcile');
function exportDate(value) {
  return typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value) &&
    Number.isFinite(Date.parse(value)) && new Date(value).toISOString().slice(0, 10) === value;
}

function exportPayload(text) {
  if (text == null) return null;
  if (typeof text !== 'string') importError('data-loss');
  if (text.length > 4096) importError('resource-exhausted');
  const value = JSON.parse(text);
  if (!value || typeof value !== 'object' || Array.isArray(value)) importError('data-loss');
  return value;
}

async function readDatasetExport(store, uid, data, clock) {
  const {episode, payload} = episodes.mutationEpisode(data, sales.SalesError);
  exactFields(payload, ['section', 'start', 'end'], ['cursor', 'snapshot', 'importId']);
  const {section, start, end, cursor = null, importId = null} = payload;
  const current = +clock();
  const today = new Date(current + 28800000).toISOString().slice(0, 10);
  const snapshot = payload.snapshot ?? new Date(current - 2000).toISOString();
  const time = typeof snapshot === 'string' ? Date.parse(snapshot) : NaN;
  if (!['ingredients', 'menus', 'sales', 'bindings', 'imports', 'receipts'].includes(section) ||
      (section === 'receipts' ? !/^[a-f0-9]{64}$/.test(importId ?? '') : importId !== null) ||
      !exportDate(start) || !exportDate(end) || start > end || end > today ||
      !Number.isFinite(time) || new Date(time).toISOString() !== snapshot ||
      time > current || current - time > 15 * 60 * 1000 || (cursor !== null && !payload.snapshot)) importError();

  const scope = digest(['dataset-export-v1', episode, section, start, end, snapshot, importId]);
  if (cursor !== null) {
    exactFields(cursor, ['scope', 'id', 'date']);
    if (cursor.scope !== scope || !/^[^/\u0000-\u001f]{1,128}$/.test(cursor.id ?? '') ||
        (section === 'sales' ? !/^[a-f0-9]{64}$/.test(cursor.id) || !exportDate(cursor.date) ||
          cursor.date < start || cursor.date > end : cursor.date !== null)) importError();
  }
  await store.runTransaction(tx => sales.authorizeSalesTransaction(tx, uid, episode, true));
  const result = await store.runTransaction(async tx => {
    const {cafeId} = await sales.authorizeSalesTransaction(tx, uid, episode, true);
    const after = cursor?.id ?? null;
    const limit = 12;
    if (after !== null) {
      const collection = {ingredients: 'inventory', menus: 'sales_events',
        sales: 'sales_events', bindings: 'dataset_source_records',
        imports: 'dataset_imports', receipts: `dataset_imports/${importId}/rows`}[section];
      const anchor = await tx.get(`cafes/${cafeId}/${collection}/${after}`);
      if (!anchor || (section === 'menus' && anchor.type !== 'menu_identity') ||
          (section === 'sales' && (anchor.eventId !== after || anchor.businessDate !== cursor.date))) importError();
    }
    const page = section === 'menus'
      ? await tx.menuIdentities(cafeId, {mode: 'all', limit: limit + 1, afterId: after})
      : section === 'sales'
        ? await tx.datasetExportSales(cafeId, {start, end, limit: limit + 1, afterId: after,
          afterDate: cursor?.date ?? null})
        : section === 'receipts'
          ? await tx.datasetExportReceipts(cafeId, importId, limit + 1, after)
          : await tx.datasetExportRecords(cafeId, section, limit + 1, after);
    const batch = page.slice(0, limit);
    const base = `cafes/${cafeId}`;
    let related = new Map();
    if (section === 'ingredients' || section === 'sales') {
      const paths = batch.map(({id, data: row}) => section === 'ingredients'
        ? `${base}/ingredient_cost_rates/${id}`
        : `${base}/sales_events/${row.type === 'sale' ? `reversed_${id}` : row.originalEventId}`);
      if (section === 'sales' && batch.some(({data: row}) => row.type === 'reversal' &&
          !/^[a-f0-9]{64}$/.test(row.originalEventId ?? ''))) importError('data-loss');
      const unique = [...new Set(paths)];
      related = new Map(unique.map(path => [path, null]));
      (await sales.readDatasetDocuments(tx, unique)).forEach((value, index) => related.set(unique[index], value));
      if (section === 'sales') {
        const linked = [...new Set([...related.values()].filter(row => row?.type === 'reversal_marker')
          .map(row => {
            if (!/^[a-f0-9]{64}$/.test(row.reversalEventId ?? '')) importError('data-loss');
            return `${base}/sales_events/${row.reversalEventId}`;
          }))];
        (await sales.readDatasetDocuments(tx, linked)).forEach((value, index) => related.set(linked[index], value));
      }
    }
    const event = row => {
      if (!row || row.cafeId !== cafeId || !/^[a-f0-9]{64}$/.test(row.eventId ?? '') ||
          !['sale', 'reversal'].includes(row.type) || !exportDate(row.businessDate) ||
          !Number.isSafeInteger(row.quantity) || !Number.isSafeInteger(row.unitPriceSen) ||
          row.unitPriceSen < 0 || row.revenueSen !== row.quantity * row.unitPriceSen ||
          (row.type === 'sale' ? row.quantity <= 0 : row.quantity >= 0)) importError('data-loss');
      const {eventId, type, menuId, menuName, quantity, unitPriceSen, revenueSen, businessDate} = row;
      const source = row.historicalSource ?? null;
      if (row.historicalSourceId != null && (type !== 'sale' || typeof source !== 'string' ||
          typeof row.historicalSourceId !== 'string' ||
          sales.historicalSaleId(cafeId, source, row.historicalSourceId) !== eventId ||
          digest([source, {sourceId: row.historicalSourceId, menuId, businessDate, quantity, unitPriceSen}]) !==
            row.payloadHash)) importError('data-loss');
      return {id: eventId, type, menuId, menuName, quantity, unitPriceSen, revenueSen, businessDate,
        source, sourceId: row.historicalSourceId ?? null, originalId: row.originalEventId ?? null,
        reason: type === 'reversal' ? row.reason ?? null : null};
    };
    const rows = batch.filter(({id}) => section !== 'imports' || id !== 'historical-periods-v1')
      .map(({id, data: row}) => {
      if (row.cafeId !== cafeId && !(section === 'ingredients' && row.cafeId === undefined) &&
          section !== 'receipts') importError('data-loss');
      switch (section) {
        case 'ingredients': {
          const cost = related.get(`${base}/ingredient_cost_rates/${id}`);
          const status = row.lifecycleState ?? 'active';
          if (!['active', 'archived'].includes(status) || typeof row.name !== 'string' ||
              !row.name.trim() || typeof row.category !== 'string' || !row.category.trim() ||
              !['kg', 'g', 'L', 'ml', 'pcs'].includes(row.unit) || !Number.isSafeInteger(row.quantity) ||
              row.quantity < 0 || !(row.expiryDate instanceof Date) ||
              (cost && (cost.cafeId !== cafeId || cost.itemId !== id))) importError('data-loss');
          const rate = cost?.rate;
          return {id, status, name: row.name, category: row.category, quantity: row.quantity,
            unit: row.unit, expiryDate: row.expiryDate.toISOString().slice(0, 10),
            cost: rate ? {amountSen: rate.amountSen, quantity: rate.quantity, unit: rate.unit} : null,
            photo: ingredientPhotoReferences.has(row.imageUrl) ? row.imageUrl : null};
        }
        case 'menus': {
          const menu = sales.publicMenu(row, cafeId, id.slice(5));
          return {id: menu.menuId, status: menu.state ?? 'legacy', name: menu.menuName,
            category: menu.categoryId ?? null, yield: menu.servingYield ?? null,
            price: menu.sellingPriceSen ?? null, basis: menu.sellingPriceBasis ?? null,
            photo: menu.photoId ?? null, recipe: menu.savedRecipeId ?? null,
            links: (menu.ingredientRequirements ?? []).map(({itemId, quantity, unit}) => ({itemId, quantity, unit}))};
        }
        case 'bindings': {
          const {namespace, kind, externalId, fingerprint, createdId} = row;
          if (!['ingredient', 'menu'].includes(kind) || typeof namespace !== 'string' ||
              typeof externalId !== 'string' || typeof createdId !== 'string' ||
              !/^[a-f0-9]{64}$/.test(fingerprint ?? '') ||
              digest([namespace, kind, externalId]) !== id) importError('data-loss');
          return {id, namespace, kind, externalId, fingerprint, createdId,
            original: exportPayload(row.originalPayload)};
        }
        case 'imports':
          if (row.datasetId !== id) importError('data-loss');
          return {id};
        case 'receipts':
          if (!['ingredient', 'menu'].includes(row.kind) || typeof row.createdId !== 'string' ||
              typeof row.row !== 'string' || typeof row.originalPayload !== 'string' ||
              digest(['dataset-row-v1', importId, row.row]) !== id) importError('data-loss');
          const original = exportPayload(row.originalPayload);
          if (!original || digest(original) !== row.payloadHash) importError('data-loss');
          return {id, kind: row.kind, createdId: row.createdId, original};
        default: {
          const projected = event(row);
          const path = `${base}/sales_events/`;
          const marker = row.type === 'sale' ? related.get(`${path}reversed_${id}`) : null;
          if (marker && (marker.type !== 'reversal_marker' || marker.cafeId !== cafeId ||
              marker.originalEventId !== id)) importError('data-loss');
          const other = row.type === 'reversal'
            ? event(related.get(path + row.originalEventId))
            : marker ? event(related.get(path + marker.reversalEventId)) : null;
          if (other) {
            const original = row.type === 'sale' ? projected : other;
            const reversal = row.type === 'reversal' ? projected : other;
            if (original.type !== 'sale' || reversal.type !== 'reversal' ||
                reversal.originalId !== original.id || reversal.menuId !== original.menuId ||
                reversal.quantity !== -original.quantity || reversal.revenueSen !== -original.revenueSen ||
                reversal.unitPriceSen !== original.unitPriceSen) importError('data-loss');
          }
          return {...projected, linked: other};
        }
      }
    });
    const last = batch.at(-1);
    return {schemaVersion: 1, cafeId, section, start, end, snapshot, rows,
      nextCursor: page.length > limit ? {scope, id: last.id,
        date: section === 'sales' ? last.data.businessDate : null} : null};
  }, snapshot);
  await store.runTransaction(tx => sales.authorizeSalesTransaction(tx, uid, episode, true));
  return result;
}

export const menuReadRoutes = Object.freeze([...menuReads.map(menuRoute), menuRoute('status'), photoRead, exportRead]);
export const menuRoutes = Object.freeze([...menuReadRoutes, ...menuWrites.map(menuRoute), photoWrite, photoReconcile]);

export const salesRoutes = Object.freeze([
  '/sales/record',
  '/sales/correct',
  '/sales/status',
  '/sales/activity',
]);

export function createSalesHttp({
  projectId,
  storeProjectId,
  realWorker,
  enableIntegratedSale = false,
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
      'dataset-review-required': 409,
      'dataset-identity-conflict': 409,
    },
  };

  return request => {
    const guard = () => {
      if (request.signal?.aborted) throw Error('Request closed');
    };

    const guardedStore = {
      ...store,
      runTransaction: async (callback, readTime = null) => {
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
        }, readTime);
      },
    };

    const service = sales.createSalesService({
      store: guardedStore,
      timestamp,
      now,
      enableIntegratedSale,
      validatePhoto: id => photoIds.has(id),
    });

    const routes = new Map([
      ...(realWorker ? [
        [exportRead, ({auth, data}) => readDatasetExport(guardedStore, auth.uid, data, now)],
        ...menuReads.map(operation => [menuRoute(operation),
          ({auth, data}) => service.readMenu(auth.uid, operation, data)]),
        ...menuWrites.map(operation => [menuRoute(operation),
          ({auth, data}) => service.mutateMenu(auth.uid, operation, data)]),
        [photoRead, ({auth, data}) => service.menuPhoto(auth.uid, 'photo-read', data)],
        [photoWrite, ({auth, data}) => service.menuPhoto(auth.uid, 'photo-write', data)],
        [photoReconcile, ({auth, data}) => service.menuPhoto(auth.uid, 'photo-reconcile', data)],
        [menuRoute('status'), ({auth, data}) => {
          if (Object.keys(data).length !== 2 || !Object.hasOwn(data, 'operation') ||
              !Object.hasOwn(data, 'original')) {
            throw new sales.SalesError('invalid-argument', 'Invalid recovery request.');
          }
          return service.mutateMenu(auth.uid, data.operation, data.original, true);
        }],
      ] : []),
      ['/sales/activity', ({auth, data}) => readSalesActivity(guardedStore, auth.uid, data)],
      [insightsRoute, ({auth, data}) => readMonthly(guardedStore, auth.uid, data, guard)],
      ['/sales/record', ({auth, data}) => {
        guard();
        return service.recordSale(auth.uid, data, auth);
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
    return createAuthenticatedJsonHttp({
      ...common,
      verifyIdentity,
      ...(path === photoWrite ? {maxRequestBytes: 48 * 1024} : {}),
      routes,
    })(request);
  };
}
