'use strict';

const {SalesError} = require('./sales.js');

const fail = message => {
  throw new SalesError('invalid-argument', message);
};

const record = value =>
  value !== null &&
  typeof value === 'object' &&
  !Array.isArray(value);

const safeInteger = value => Number.isSafeInteger(value);

function monthRange(month) {
  if (typeof month !== 'string' ||
      !/^[2-9]\d{3}-(0[1-9]|1[0-2])$/.test(month)) {
    fail('Invalid business month.');
  }

  const [year, number] = month.split('-').map(Number);
  const days = new Date(Date.UTC(year, number, 0)).getUTCDate();

  return {
    month,
    start: `${month}-01`,
    end: `${month}-${String(days).padStart(2, '0')}`,
    days,
  };
}

function add(a, b) {
  const result = a + b;

  if (!safeInteger(result)) {
    fail('Analytics total exceeds safe integer range.');
  }

  return result;
}

function validDate(value) {
  if (typeof value !== 'string' ||
      !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;

  const parsed = new Date(`${value}T00:00:00.000Z`);

  return Number.isFinite(parsed.getTime()) &&
    parsed.toISOString().slice(0, 10) === value;
}

function emptyTotals() {
  return {
    quantity: 0,
    revenueSen: 0,
    knownGrossProfitSen: 0,
    unknownCostQuantity: 0,
  };
}

function accumulate(target, event) {
  target.quantity = add(target.quantity, event.quantity);
  target.revenueSen = add(target.revenueSen, event.revenueSen);

  if (event.grossProfitSen === null) {
    target.unknownCostQuantity = add(
      target.unknownCostQuantity, event.quantity
    );
  } else {
    target.knownGrossProfitSen = add(
      target.knownGrossProfitSen, event.grossProfitSen
    );
  }
}

function finalize(totals, complete) {
  if (totals.quantity < 0 ||
      totals.revenueSen < 0 ||
      totals.unknownCostQuantity < 0 ||
      totals.unknownCostQuantity > totals.quantity) {
    fail('Inconsistent sales totals.');
  }

  return {
    ...totals,
    grossProfitSen:
      complete && totals.unknownCostQuantity === 0
        ? totals.knownGrossProfitSen
        : null,
  };
}

function validateEvent(event) {
  if (!record(event) ||
      event.schemaVersion !== 1 ||
      !['sale', 'reversal'].includes(event.type) ||
      typeof event.eventId !== 'string' ||
      !event.eventId ||
      typeof event.menuId !== 'string' ||
      !event.menuId ||
      typeof event.menuName !== 'string' ||
      !event.menuName.trim() ||
      !validDate(event.businessDate) ||
      !safeInteger(event.quantity) ||
      event.quantity === 0 ||
      !safeInteger(event.unitPriceSen) ||
      event.unitPriceSen < 0 ||
      !safeInteger(event.revenueSen) ||
      (event.unitCostSen !== null &&
        (!safeInteger(event.unitCostSen) ||
          event.unitCostSen < 0))) {
    fail('Invalid sales ledger event.');
  }

  if ((event.type === 'sale' && event.quantity < 0) ||
      (event.type === 'reversal' && event.quantity > 0)) {
    fail('Invalid event direction.');
  }

  if (event.revenueSen !== event.quantity * event.unitPriceSen) {
    fail('Inconsistent event revenue.');
  }

  const expectedProfit = event.unitCostSen === null
    ? null
    : event.quantity * (event.unitPriceSen - event.unitCostSen);

  if (event.grossProfitSen !== expectedProfit ||
      (expectedProfit !== null && !safeInteger(expectedProfit))) {
    fail('Inconsistent event gross profit.');
  }
}

function monthlySales({
  cafeId,
  month,
  events,
  complete = false,
}) {
  if (typeof cafeId !== 'string' || !cafeId ||
      !Array.isArray(events) ||
      typeof complete !== 'boolean') {
    fail('Invalid analytics input.');
  }

  const range = monthRange(month);
  const totals = emptyTotals();
  const byMenu = new Map();
  const byDay = new Map();
  const seen = new Set();
  const sales = new Map();
  const reversed = new Set();
  const selected = [];

  for (const event of events) {
    if (!record(event) || event.cafeId !== cafeId) {
      throw new SalesError(
        'permission-denied', 'Workspace mismatch.'
      );
    }

    if (['menu_identity', 'reversal_marker'].includes(event.type)) {
      continue;
    }

    validateEvent(event);

    if (seen.has(event.eventId)) {
      fail('Duplicate ledger event.');
    }

    seen.add(event.eventId);

    if (event.businessDate < range.start ||
        event.businessDate > range.end) {
      continue;
    }

    selected.push(event);

    if (event.type === 'sale') {
      sales.set(event.eventId, event);
    }
  }

  // Reversals must match their original sale.
  for (const event of selected) {
    if (event.type !== 'reversal') continue;

    const original = sales.get(event.originalEventId);

    if (!original ||
        reversed.has(event.originalEventId) ||
        original.menuId !== event.menuId ||
        original.businessDate !== event.businessDate ||
        original.quantity !== -event.quantity ||
        original.unitPriceSen !== event.unitPriceSen ||
        original.unitCostSen !== event.unitCostSen ||
        original.revenueSen !== -event.revenueSen ||
        original.grossProfitSen !== (
          event.grossProfitSen === null
            ? null : -event.grossProfitSen
        )) {
      fail('Unqualified reversal or incomplete ledger.');
    }

    reversed.add(event.originalEventId);
  }

  // Reversed events remain in the ledger but are excluded
  // from effective monthly sales totals.
  for (const event of selected) {
    if (event.type !== 'sale' || reversed.has(event.eventId)) {
      continue;
    }

    accumulate(totals, event);

    if (!byDay.has(event.businessDate)) {
      byDay.set(event.businessDate, emptyTotals());
    }

    accumulate(byDay.get(event.businessDate), event);

    if (!byMenu.has(event.menuId)) {
      byMenu.set(event.menuId, {
        menuId: event.menuId,
        menuName: event.menuName,
        photoId: event.photoId ?? null,
        savedRecipeId: event.savedRecipeId ?? null,
        labelDate: event.businessDate,
        labelEventId: event.eventId,
        ...emptyTotals(),
      });
    }

    const menu = byMenu.get(event.menuId);

    // Deterministic historical display snapshot.
    // Not a claim about the current menu association.
    if (event.businessDate > menu.labelDate ||
        (event.businessDate === menu.labelDate &&
          event.eventId > menu.labelEventId)) {
      menu.menuName = event.menuName;
      menu.photoId = event.photoId ?? null;
      menu.savedRecipeId = event.savedRecipeId ?? null;
      menu.labelDate = event.businessDate;
      menu.labelEventId = event.eventId;
    }

    accumulate(menu, event);
  }

  const menus = [...byMenu.values()].map(menu => {
    const {labelDate, labelEventId, ...data} = menu;
    return finalize(data, complete);
  });

  menus.sort((a, b) =>
    b.quantity - a.quantity ||
    b.revenueSen - a.revenueSen ||
    a.menuId.localeCompare(b.menuId)
  );

  const daily = [];

  for (let day = 1; day <= range.days; day++) {
    const date = `${month}-${String(day).padStart(2, '0')}`;
    const observed = byDay.get(date);

    daily.push({
      date,
      ...(observed
        ? finalize(observed, complete)
        : {
            quantity: null,
            revenueSen: null,
            grossProfitSen: null,
          }),
      status: observed ? 'recorded' : 'unobserved',
    });
  }

  return {
    schemaVersion: 1,
    cafeId,
    month,
    coverage: complete ? 'query-complete' : 'partial',
    totals: finalize(totals, complete),
    daily,
    menus,
    bestSelling: complete ? menus.slice(0, 5) : [],
    slowMoving: complete
      ? [...menus].sort((a, b) =>
          a.quantity - b.quantity ||
          a.menuId.localeCompare(b.menuId)
        ).slice(0, 5)
      : [],
    recordedMenuCount: menus.length,
    hasRecordedSales: totals.quantity > 0,
    demandForecast: null,
    promotionRecommendation: null,
  };
}

module.exports = {
  monthRange,
  monthlySales,
};

/*
 * Normalized inventory movement calculation contract.
 * REST adapter must qualify timestamps, units, movement
 * identity and Cook Now provenance before invoking it.
 * No inventory mutation is performed here.
 */

function normalizeMovementQuantity(quantity, unit) {
  if (typeof quantity !== 'number' ||
      !Number.isFinite(quantity) ||
      quantity <= 0 ||
      typeof unit !== 'string') {
    fail('Invalid inventory movement quantity.');
  }

  const normalized = unit.trim().toLowerCase();

  const units = {
    g: ['mass', 'g', 1],
    kg: ['mass', 'g', 1000],
    ml: ['volume', 'ml', 1],
    l: ['volume', 'ml', 1000],
    pcs: ['count', 'pcs', 1],
  };

  if (!Object.hasOwn(units, normalized)) {
    fail('Unsupported inventory unit.');
  }

  const [dimension, baseUnit, multiplier] = units[normalized];

  const value = quantity * multiplier;

  if (!Number.isFinite(value) ||
      value > Number.MAX_SAFE_INTEGER) {
    fail('Inventory quantity exceeds supported range.');
  }

  if (dimension === 'count' && !Number.isSafeInteger(value)) {
    fail('Invalid piece quantity.');
  }

  return {dimension, unit: baseUnit, quantity: value};
}

function malaysiaBusinessDate(timestamp) {
  if (typeof timestamp !== 'string' ||
      !/^\d{4}-\d{2}-\d{2}T/.test(timestamp) ||
      !/(Z|[+-]\d{2}:\d{2})$/.test(timestamp)) {
    fail('Qualified movement timestamp required.');
  }

  if (!validDate(timestamp.slice(0, 10))) {
    fail('Invalid movement calendar date.');
  }

  const parsed = Date.parse(timestamp);

  if (!Number.isFinite(parsed)) {
    fail('Invalid movement timestamp.');
  }

  return new Date(parsed + 28800000)
    .toISOString().slice(0, 10);
}

function movementTotals() {
  return {
    stockIn: 0,
    stockOut: 0,
    cookNowStockOut: 0,
    otherStockOut: 0,
  };
}

function addMovement(totals, field, quantity) {
  const next = totals[field] + quantity;

  if (!Number.isFinite(next) ||
      next > Number.MAX_SAFE_INTEGER) {
    fail('Inventory movement total exceeds supported range.');
  }

  totals[field] = next;
}

function accumulateMovement(totals, movement, quantity) {
  if (movement.direction === 'in') {
    addMovement(totals, 'stockIn', quantity);
  } else {
    addMovement(totals, 'stockOut', quantity);

    addMovement(
      totals,
      movement.cookNowVerified === true
        ? 'cookNowStockOut'
        : 'otherStockOut',
      quantity
    );
  }
}

function monthlyInventory({
  cafeId,
  month,
  movements,
  complete = false,
}) {
  if (typeof cafeId !== 'string' ||
      !cafeId ||
      !Array.isArray(movements) ||
      typeof complete !== 'boolean') {
    fail('Invalid inventory analytics input.');
  }

  const range = monthRange(month);
  const seen = new Set();
  const items = new Map();

  for (const movement of movements) {
    if (!record(movement) || movement.cafeId !== cafeId) {
      throw new SalesError(
        'permission-denied', 'Workspace mismatch.'
      );
    }

    if (typeof movement.movementId !== 'string' ||
        !movement.movementId ||
        typeof movement.itemId !== 'string' ||
        !movement.itemId ||
        !['in', 'out'].includes(movement.direction) ||
        (movement.cookNowVerified !== undefined &&
          typeof movement.cookNowVerified !== 'boolean') ||
        (movement.direction === 'in' &&
          movement.cookNowVerified === true)) {
      fail('Invalid normalized inventory movement.');
    }

    if (seen.has(movement.movementId)) {
      fail('Duplicate inventory movement.');
    }

    seen.add(movement.movementId);

    const date = malaysiaBusinessDate(movement.createdAt);

    if (date < range.start || date > range.end) continue;

    const normalized = normalizeMovementQuantity(
      movement.quantity, movement.unit
    );

    if (!items.has(movement.itemId)) {
      items.set(movement.itemId, {
        itemId: movement.itemId,
        dimension: normalized.dimension,
        unit: normalized.unit,
        totals: movementTotals(),
        days: new Map(),
      });
    }

    const item = items.get(movement.itemId);

    if (item.dimension !== normalized.dimension) {
      fail('Incompatible units for inventory item.');
    }

    accumulateMovement(
      item.totals, movement, normalized.quantity
    );

    if (!item.days.has(date)) {
      item.days.set(date, movementTotals());
    }

    accumulateMovement(
      item.days.get(date), movement, normalized.quantity
    );
  }

  const result = [...items.values()].map(item => {
    const daily = [];

    for (let day = 1; day <= range.days; day++) {
      const date = `${month}-${String(day).padStart(2, '0')}`;
      const observed = item.days.get(date);

      daily.push({
        date,
        ...(observed ?? {
          stockIn: null,
          stockOut: null,
          cookNowStockOut: null,
          otherStockOut: null,
        }),
        status: observed ? 'recorded' : 'unobserved',
      });
    }

    return {
      itemId: item.itemId,
      unit: item.unit,
      dimension: item.dimension,
      totals: item.totals,
      daily,
    };
  });

  result.sort((a, b) => a.itemId.localeCompare(b.itemId));

  return {
    schemaVersion: 1,
    cafeId,
    month,
    coverage: complete ? 'query-complete' : 'partial',
    items: result,
    recordedItemCount: result.length,
    hasRecordedMovements: result.length > 0,
    openingStock: null,
    closingStock: null,
    wastage: null,
    actualConsumption: null,
  };
}

module.exports.monthlyInventory = monthlyInventory;
module.exports.normalizeMovementQuantity = normalizeMovementQuantity;
module.exports.malaysiaBusinessDate = malaysiaBusinessDate;

function inventoryLedgerHash(value) {
  return require('node:crypto')
    .createHash('sha256')
    .update(value)
    .digest('hex');
}

function inventoryLedgerTime(value) {
  if (!(value instanceof Date) ||
      !Number.isFinite(value.getTime())) {
    fail('Invalid inventory ledger timestamp.');
  }
  return value.toISOString();
}

function normalizeInventoryLedger({
  cafeId,
  movements,
  receipts,
  movementsComplete = false,
  receiptsComplete = false,
}) {
  if (typeof cafeId !== 'string' || !cafeId ||
      !Array.isArray(movements) ||
      !Array.isArray(receipts) ||
      typeof movementsComplete !== 'boolean' ||
      typeof receiptsComplete !== 'boolean') {
    fail('Invalid inventory ledger input.');
  }

  const hex = value =>
    typeof value === 'string' && /^[a-f0-9]{64}$/.test(value);

  const identity = value =>
    typeof value === 'string' &&
    value.length > 0 &&
    value.length <= 1500 &&
    !value.includes('/') &&
    !value.includes('\0');

  const positive = value =>
    Number.isSafeInteger(value) && value > 0;

  const nonnegative = value =>
    Number.isSafeInteger(value) && value >= 0;

  const proofs = new Map();
  const receiptIds = new Set();

  for (const row of receipts) {
    const receipt = row?.data;

    if (!record(receipt) ||
        receipt.cafeId !== cafeId) {
      throw new SalesError(
        'permission-denied', 'Receipt workspace mismatch.'
      );
    }

    if (!hex(row.id) ||
        receiptIds.has(row.id) ||
        receipt.schemaVersion !== 1 ||
        !identity(receipt.actorUid) ||
        !identity(receipt.operationId) ||
        !nonnegative(receipt.generation) ||
        !hex(receipt.payloadHash) ||
        !Array.isArray(receipt.results) ||
        receipt.results.length < 1 ||
        receipt.results.length > 100) {
      fail('Invalid recipe stock receipt.');
    }

    receiptIds.add(row.id);

    const operationHash = inventoryLedgerHash(
      `recipe-stock-out.v1\0${receipt.actorUid}\0${cafeId}\0${receipt.operationId}`
    );

    if (operationHash !== row.id) {
      fail('Recipe receipt identity mismatch.');
    }

    const createdAt = inventoryLedgerTime(receipt.createdAt);
    const items = new Set();

    for (const item of receipt.results) {
      if (!record(item) ||
          !identity(item.itemId) ||
          items.has(item.itemId) ||
          !positive(item.quantity) ||
          !positive(item.version) ||
          !nonnegative(item.resultingQuantity)) {
        fail('Invalid recipe receipt result.');
      }

      normalizeMovementQuantity(item.quantity, item.unit);
      items.add(item.itemId);

      const childKey = inventoryLedgerHash(
        `${operationHash}\0${item.itemId}`
      );

      const requestHash = inventoryLedgerHash(
        `${receipt.actorUid}\0${cafeId}\0${childKey}`
      );

      const movementId = `stock_${requestHash}`;

      if (proofs.has(movementId)) {
        fail('Duplicate recipe movement proof.');
      }

      proofs.set(movementId, {
        ...item,
        actorUid: receipt.actorUid,
        payloadHash: receipt.payloadHash,
        requestHash,
        createdAt,
        cursorTime: row.cursorTime ?? null,
      });
    }
  }

  const seen = new Set();
  const normalized = [];
  let unmatchedRecipeMovements = 0;

  for (const row of movements) {
    const movement = row?.data;

    if (!record(movement) ||
        movement.cafeId !== cafeId) {
      throw new SalesError(
        'permission-denied', 'Movement workspace mismatch.'
      );
    }

    if (!identity(row.id) ||
        seen.has(row.id) ||
        movement.schemaVersion !== 1 ||
        !identity(movement.itemId) ||
        !identity(movement.actorUid) ||
        !hex(movement.requestHash) ||
        !['initial_stock', 'stock_in', 'stock_out'].includes(movement.type)) {
      fail('Invalid inventory movement.');
    }

    seen.add(row.id);

    const initial = movement.type === 'initial_stock';

    if (!initial &&
        row.id !== `stock_${movement.requestHash}`) {
      fail('Stock movement identity mismatch.');
    }

    const direction = movement.type === 'stock_out'
      ? 'out' : 'in';

    if (!initial &&
        (movement.direction !== direction ||
          movement.delta !== (
            direction === 'in'
              ? movement.quantity
              : -movement.quantity
          ))) {
      fail('Stock movement direction mismatch.');
    }

    const createdAt = inventoryLedgerTime(movement.createdAt);

    // A zero-quantity initial record is not a stock movement.
    if (initial && movement.quantity === 0) continue;

    normalizeMovementQuantity(movement.quantity, movement.unit);

    const proof = proofs.get(row.id);

    const cookNowVerified =
      direction === 'out' &&
      !!proof &&
      proof.itemId === movement.itemId &&
      proof.actorUid === movement.actorUid &&
      proof.requestHash === movement.requestHash &&
      proof.payloadHash === movement.payloadHash &&
      proof.quantity === movement.quantity &&
      proof.unit === movement.unit &&
      proof.version === movement.resultVersion &&
      proof.resultingQuantity === movement.resultingQuantity &&
      proof.createdAt === createdAt &&
      proof.cursorTime !== null &&
      proof.cursorTime === row.cursorTime &&
      movement.reason === `Recipe stock-out ${proof.payloadHash}`;

    if (direction === 'out' &&
        !cookNowVerified &&
        (proof ||
          (typeof movement.reason === 'string' &&
            movement.reason.startsWith('Recipe stock-out ')))) {
      unmatchedRecipeMovements++;
    }

    normalized.push({
      movementId: row.id,
      itemId: movement.itemId,
      cafeId,
      direction,
      quantity: movement.quantity,
      unit: movement.unit,
      createdAt,
      cookNowVerified,
    });
  }

  return {
    movements: normalized,
    complete: movementsComplete && receiptsComplete &&
      unmatchedRecipeMovements === 0,
    movementsComplete,
    receiptsComplete,
    unmatchedRecipeMovements,
  };
}

module.exports.normalizeInventoryLedger = normalizeInventoryLedger;
