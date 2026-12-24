import sales from '../src/sales.js';
import insights from '../src/insights.js';
import episodes from '../src/mutation-episode.js';

export const insightsRoute = '/business-insights/read';
const maxMonthlyPages = 4;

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
export const menuReadRoutes = Object.freeze([...menuReads, 'status'].map(menuRoute));
export const menuRoutes = Object.freeze([...menuReadRoutes, ...menuWrites.map(menuRoute)]);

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

    return createAuthenticatedJsonHttp({
      ...common,
      verifyIdentity,
      routes,
    })(request);
  };
}
