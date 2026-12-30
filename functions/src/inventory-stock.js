'use strict';
const {mutationEpisode, assertMutationEpisode} = require('./mutation-episode');
const {activeMembershipGeneration} = require('./membership-generation');

const {createHash} = require('node:crypto');

const ALLOWED_FIELDS = new Set([
  'idempotencyKey',
  'itemId',
  'direction',
  'quantity',
  'expectedVersion',
  'reason',
  'movementUnit',
]);
const FORBIDDEN_FIELDS = new Set([
  'cafeId',
  'uid',
  'actorUid',
  'ownerUid',
  'role',
  'currentQuantity',
  'previousQuantity',
  'resultingQuantity',
  'unit',
  'timestamp',
  'createdAt',
  'updatedAt',
  'movementId',
  'activityId',
  'requestHash',
  'payloadHash',
  'schemaVersion',
]);

class InventoryStockError extends Error {
  constructor(code, message, reason) {
    super(message);
    this.name = 'InventoryStockError';
    this.code = code;
    this.reason = reason;
  }
}

function invalid(message) {
  throw new InventoryStockError('invalid-argument', message);
}

function validId(value) {
  return typeof value === 'string' &&
    value.length > 0 &&
    value.length <= 128 &&
    value.trim() === value &&
    value !== '.' &&
    value !== '..' &&
    !value.includes('/') &&
    !/[\x00-\x1f]/.test(value);
}

function cleanText(value, field, {min = 0, max}) {
  if (typeof value !== 'string') invalid(`${field} must be text.`);
  const cleaned = value.trim().replace(/\s+/g, ' ');
  if (cleaned.length < min || cleaned.length > max) {
    invalid(`${field} must be between ${min} and ${max} characters.`);
  }
  if (/\p{Cc}/u.test(cleaned)) invalid(`${field} contains invalid characters.`);
  return cleaned;
}

function validateInput(raw) {
  if (raw === null || typeof raw !== 'object' || Array.isArray(raw)) {
    invalid('Stock adjustment data is required.');
  }
  for (const key of Object.keys(raw)) {
    if (FORBIDDEN_FIELDS.has(key)) invalid(`${key} cannot be supplied.`);
    if (!ALLOWED_FIELDS.has(key)) invalid(`Unsupported field: ${key}.`);
  }
  const idempotencyKey = cleanText(raw.idempotencyKey, 'Idempotency key', {
    min: 16,
    max: 128,
  });
  if (!validId(raw.itemId)) invalid('Invalid inventory item ID.');
  if (!['in', 'out'].includes(raw.direction)) invalid('Invalid stock direction.');
  if (!Number.isSafeInteger(raw.quantity) || raw.quantity <= 0) {
    invalid('Quantity must be a positive safe integer.');
  }
  if (!Number.isSafeInteger(raw.expectedVersion) || raw.expectedVersion < 1) {
    invalid('Expected version must be a positive integer.');
  }
  if (Object.hasOwn(raw, 'movementUnit') &&
      !['kg', 'g', 'L', 'ml', 'pcs'].includes(raw.movementUnit)) {
    invalid('Invalid stock movement unit.');
  }
  const reason = raw.reason == null
    ? ''
    : cleanText(raw.reason, 'Reason', {max: 200});
  return {
    idempotencyKey,
    itemId: raw.itemId,
    direction: raw.direction,
    quantity: raw.quantity,
    expectedVersion: raw.expectedVersion,
    ...(raw.movementUnit === undefined ? {} : {
      movementUnit: raw.movementUnit
    }),
    reason,
  };
}

function activeLink(data, uid, cafeId) {
  return data &&
    data.uid === uid &&
    data.cafeId === cafeId &&
    data.status === 'active' &&
    data.schemaVersion === 1;
}

async function resolveActiveMembership(transaction, uid, qualification) {
  const mapping = await transaction.get(`user_cafe_memberships/${uid}`);
  const cafeId = mapping && mapping.cafeId;
  if (!validId(cafeId) || (qualification && cafeId !== qualification.cafeId) ||
      !activeLink(mapping, uid, cafeId)) {
    throw new InventoryStockError(
      'permission-denied',
      'An active workspace membership is required.',
    );
  }
  const cafe = await transaction.get(`cafes/${cafeId}`);
  const member = await transaction.get(`cafes/${cafeId}/members/${uid}`);
  const ownerUid = cafe && cafe.ownerUid;
  if (
    !validId(ownerUid) || (qualification && ownerUid !== qualification.ownerUid) ||
    !cafe ||
    cafe.status !== 'active' ||
    cafe.schemaVersion !== 1 ||
    !activeLink(member, uid, cafeId) ||
    !['owner', 'staff'].includes(member.role) ||
    (member.role === 'owner') !== (uid === ownerUid) ||
    activeMembershipGeneration(mapping, member, uid, cafeId, ownerUid) === null
  ) {
    throw new InventoryStockError(
      'permission-denied',
      'Workspace membership could not be verified.',
    );
  }
  const ownerMember = await transaction.get(
    `cafes/${cafeId}/members/${ownerUid}`,
  );
  const ownerMapping = await transaction.get(
    `user_cafe_memberships/${ownerUid}`,
  );
  if (
    !activeLink(ownerMember, ownerUid, cafeId) ||
    ownerMember.role !== 'owner' ||
    !activeLink(ownerMapping, ownerUid, cafeId) ||
    activeMembershipGeneration(ownerMapping, ownerMember, ownerUid, cafeId, ownerUid) === null
  ) {
    throw new InventoryStockError(
      'failed-precondition',
      'Workspace ownership is inconsistent.',
    );
  }
  return {cafeId, ownerUid, generation: activeMembershipGeneration(mapping, member, uid, cafeId, ownerUid)};
}

function hash(value) {
  return createHash('sha256').update(value, 'utf8').digest('hex');
}

function replayResult({movement, activity, requestHash, payloadHash, uid, input}) {
  if (!movement && !activity) return null;
  if (!movement || !activity) {
    throw new InventoryStockError(
      'failed-precondition',
      'Stock adjustment audit is inconsistent.',
    );
  }
  const valid = movement.requestHash === requestHash &&
    movement.payloadHash === payloadHash &&
    movement.actorUid === uid &&
    movement.itemId === input.itemId &&
    activity.requestHash === requestHash &&
    activity.payloadHash === payloadHash &&
    activity.actorUid === uid &&
    activity.itemId === input.itemId &&
    movement.resultingQuantity === activity.resultingQuantity &&
    movement.resultVersion === activity.resultVersion &&
    (input.movementUnit === undefined ||
      (movement.unit === input.movementUnit &&
       activity.unit === input.movementUnit));
  if (!valid) {
    throw new InventoryStockError(
      'already-exists',
      'The idempotency key conflicts with an earlier stock adjustment.',
    );
  }
  return {
    cafeId: movement.cafeId,
    itemId: input.itemId,
    direction: movement.direction,
    quantity: movement.quantity,
    resultingQuantity: movement.resultingQuantity,
    version: movement.resultVersion,
    adjusted: false,
  };
}

function writeStockChange(transaction, {
  cafeId, uid, input, item, itemPath, movementPath, activityPath,
  requestHash, payloadHash, currentVersion, resultVersion, resultingQuantity, now,
  unit = item.unit, previousQuantity = item.quantity,
}) {
  transaction.update(itemPath, {
    quantity: resultingQuantity,
    ...(unit === item.unit ? {} : {unit}),
    version: resultVersion,
    updatedAt: now,
    updatedBy: uid,
    lastStockRequestHash: requestHash,
  });
  const commonAudit = {
    cafeId,
    itemId: input.itemId,
    actorUid: uid,
    direction: input.direction,
    quantity: input.quantity,
    previousQuantity,
    resultingQuantity,
    unit,
    fromVersion: currentVersion,
    resultVersion,
    reason: input.reason,
    requestHash,
    payloadHash,
    schemaVersion: 1,
    createdAt: now,
  };
  transaction.create(movementPath, {
    ...commonAudit,
    type: input.direction === 'in' ? 'stock_in' : 'stock_out',
    delta: input.direction === 'in' ? input.quantity : -input.quantity,
  });
  transaction.create(activityPath, {
    ...commonAudit,
    type: 'inventory_stock_adjusted',
    ...(typeof item.name === 'string' && item.name.trim() ? {itemName: item.name} : {}),
  });
}

async function adjustInventoryStock({auth, data, store, timestamp}) {
  const uid = auth && auth.uid;
  if (!validId(uid)) {
    throw new InventoryStockError('unauthenticated', 'Authentication is required.');
  }
  const {episode, payload} = mutationEpisode(data, InventoryStockError);
  const input = validateInput(payload);

  return store.runTransaction(async (transaction) => {
    const {cafeId, generation} = await resolveActiveMembership(transaction, uid);
    assertMutationEpisode(episode, cafeId, generation, InventoryStockError);
    const requestHash = hash(`${uid}\u0000${cafeId}\u0000${input.idempotencyKey}`);
    const payloadHash = hash(JSON.stringify({
      episode,
      itemId: input.itemId,
      direction: input.direction,
      quantity: input.quantity,
      expectedVersion: input.expectedVersion,
      reason: input.reason,
      ...(input.movementUnit === undefined ? {} : {
        movementUnit: input.movementUnit
      }),
    }));
    const movementId = `stock_${requestHash}`;
    const activityId = `inventory_stock_${requestHash}`;
    const movementPath =
      `cafes/${cafeId}/inventory_movements/${movementId}`;
    const activityPath = `cafes/${cafeId}/activities/${activityId}`;
    const replay = replayResult({
      movement: await transaction.get(movementPath),
      activity: await transaction.get(activityPath),
      requestHash,
      payloadHash,
      uid,
      input,
    });
    if (replay) return replay;

    const itemPath = `cafes/${cafeId}/inventory/${input.itemId}`;
    const item = await transaction.get(itemPath);
    if (!item) {
      throw new InventoryStockError('not-found', 'Inventory item not found.');
    }
    if (Object.prototype.hasOwnProperty.call(item, 'schemaVersion') &&
        item.schemaVersion !== 1) {
      throw new InventoryStockError(
        'failed-precondition',
        'Inventory schema is not supported by this stock writer.',
      );
    }
    if (!Number.isSafeInteger(item.quantity) || item.quantity < 0) {
      throw new InventoryStockError(
        'failed-precondition',
        'Stored inventory quantity is invalid.',
      );
    }
    if (typeof item.unit !== 'string' || item.unit.length === 0) {
      throw new InventoryStockError(
        'failed-precondition',
        'Stored inventory unit is invalid.',
      );
    }
    const currentVersion = item.version == null ? 1 : item.version;
    const lifecycleState = item.lifecycleState == null ? 'active' : item.lifecycleState;
    if (lifecycleState !== 'active') {
      throw new InventoryStockError(
        'failed-precondition',
        lifecycleState === 'archived'
          ? 'Archived inventory items cannot be adjusted.'
          : 'Inventory lifecycle data is invalid.',
      );
    }
    if (!Number.isSafeInteger(currentVersion) || currentVersion < 1) {
      throw new InventoryStockError(
        'failed-precondition',
        'Inventory item version is invalid.',
      );
    }
    if (currentVersion !== input.expectedVersion) {
      throw new InventoryStockError(
        'aborted',
        'Inventory item changed. Refresh it before retrying.',
      );
    }

    const unit = input.movementUnit ?? item.unit;
    const factor = unit === item.unit ? 1 :
      ((item.unit === 'kg' && unit === 'g') ||
       (item.unit === 'L' && unit === 'ml')) ? 1000 : 0;

    if (!factor) invalid('Incompatible stock movement unit.');

    if (item.quantity > Math.floor(Number.MAX_SAFE_INTEGER / factor)) {
      throw new InventoryStockError(
        'out-of-range',
        'Stock normalization exceeds the supported quantity range.'
      );
    }

    const previousQuantity = item.quantity * factor;
    let resultingQuantity;
    if (input.direction === 'in') {
      if (previousQuantity > Number.MAX_SAFE_INTEGER - input.quantity) {
        throw new InventoryStockError(
          'out-of-range',
          'Stock adjustment exceeds the supported quantity range.',
        );
      }
      resultingQuantity = previousQuantity + input.quantity;
    } else {
      if (input.quantity > previousQuantity) {
        throw new InventoryStockError(
          'failed-precondition',
          'Stock out quantity exceeds available stock.',
          'insufficient-stock',
        );
      }
      resultingQuantity = previousQuantity - input.quantity;
    }

    const resultVersion = currentVersion + 1;
    if (!Number.isSafeInteger(resultVersion)) {
      throw new InventoryStockError('failed-precondition', 'Inventory item version cannot advance safely.');
    }
    const now = timestamp();
    writeStockChange(transaction, {
      cafeId, uid, input, item, itemPath, movementPath, activityPath,
      requestHash, payloadHash, currentVersion, resultVersion, resultingQuantity, now,
      unit, previousQuantity,
    });
    return {
      cafeId,
      itemId: input.itemId,
      direction: input.direction,
      quantity: input.quantity,
      resultingQuantity,
      version: resultVersion,
      adjusted: true,
    };
  });
}

const baseUnits = new Map([
  ['g', 'g'], ['kg', 'g'], ['ml', 'ml'], ['L', 'ml'], ['pcs', 'pcs'],
]);
const scale = unit => unit === 'kg' || unit === 'L' ? 1000 : 1;
const positive = value => Number.isSafeInteger(value) && value > 0;
const record = value => value !== null && typeof value === 'object' && !Array.isArray(value);

function sameRecipeStockUnit(first, second) {
  return baseUnits.has(first) && baseUnits.get(first) === baseUnits.get(second);
}

function recipeRequirementBase({unit, quantity}) {
  if (!baseUnits.has(unit) || typeof quantity !== 'string' ||
      quantity.length > 32 || !/^\d+(?:\.\d+)?$/.test(quantity)) {
    invalid('Invalid per-portion requirement.');
  }
  const [whole, decimals = ''] = quantity.split('.');
  const fraction = decimals.replace(/0+$/, '');
  const factor = scale(unit);
  const precision = factor === 1000 ? 3 : 0;
  if (fraction.length > precision) invalid('Unsupported ingredient precision.');
  return Number(whole) * factor + Number(fraction.padEnd(precision, '0'));
}

function normalizePurchaseCost(value, stockUnit, reject, allowClear = false) {
  if (!record(value)) reject('Invalid ingredient purchase cost.');
  const keys = Object.keys(value);
  if (allowClear && keys.length === 0) return null;
  const {amountSen, quantity, unit} = value;
  if (keys.length !== 3 || !Number.isSafeInteger(amountSen) ||
      amountSen < 0 || amountSen > 100000000 || !baseUnits.has(unit) ||
      (stockUnit != null && !sameRecipeStockUnit(stockUnit, unit))) {
    reject('Invalid ingredient purchase cost.');
  }
  let base;
  try { base = recipeRequirementBase({unit, quantity}); }
  catch { reject('Invalid ingredient purchase quantity.'); }
  if (!positive(base)) reject('Invalid ingredient purchase quantity.');
  const factor = scale(unit);
  const whole = Math.floor(base / factor);
  const remainder = base % factor;
  const canonical = remainder === 0 ? String(whole) :
    whole + '.' + String(remainder).padStart(3, '0').replace(/0+$/, '');
  return {amountSen, quantity: canonical, unit};
}

function parseRecipeList(encoded) {
  if (typeof encoded !== 'string' || encoded.length > 3600) invalid('Invalid recipe ingredients.');
  let rows;
  try { rows = JSON.parse(encoded); }
  catch { invalid('Invalid recipe ingredients.'); }
  if (!Array.isArray(rows) || rows.length < 1 || rows.length > 10) invalid('Invalid ingredient count.');
  return rows;
}

function recipeInput(data) {
  const {episode, payload} = mutationEpisode(data, InventoryStockError);
  const {idempotencyKey, ingredients, portions, requirements, menuId, expectedMenuVersion} = payload;
  const menuBased = Object.hasOwn(payload, 'menuId') || Object.hasOwn(payload, 'expectedMenuVersion');
  if (menuBased && (!validId(menuId) || menuId.length > 123 || !menuId.isWellFormed() ||
      /[%\\]/.test(menuId) || /^__.*__$/.test(menuId) || !positive(expectedMenuVersion) ||
      Object.hasOwn(payload, 'requirements'))) invalid('Invalid menu operation.');
  const subset = Object.hasOwn(payload, 'subset');
  if (subset && (!menuBased || payload.subset !== true)) invalid('Invalid menu selection.');
  if (Object.keys(payload).length !== (menuBased ? 5 + Number(subset) : 4) || typeof idempotencyKey !== 'string' ||
      !/^[A-Za-z0-9_-]{16,128}$/.test(idempotencyKey) || !positive(portions) || portions > 20) {
    invalid('Invalid recipe operation.');
  }
  const amounts = menuBased ? null : parseRecipeList(requirements);
  const ids = new Set();
  const items = parseRecipeList(ingredients).map((row, index) => {
    if (!record(row) || Object.keys(row).length !== 4 || !validId(row.itemId) ||
        /[\\%]/.test(row.itemId) || !row.itemId.isWellFormed() || ids.has(row.itemId) ||
        !positive(row.expectedVersion) || !positive(row.quantity) || !baseUnits.has(row.unit)) {
      invalid('Invalid recipe stock plan.');
    }
    ids.add(row.itemId);
    if (menuBased) return {itemId: row.itemId, expectedVersion: row.expectedVersion, quantity: row.quantity, unit: row.unit};
    const requirement = amounts[index];
    if (!record(requirement) || Object.keys(requirement).length !== 2 ||
        !sameRecipeStockUnit(row.unit, requirement.unit)) {
      invalid('Invalid per-portion requirement.');
    }
    const requiredBase = recipeRequirementBase(requirement) * portions;
    if (!positive(requiredBase) || row.quantity * scale(row.unit) !== requiredBase) {
      invalid('The stock plan does not match the recipe requirement.');
    }
    return {itemId: row.itemId, expectedVersion: row.expectedVersion, quantity: row.quantity,
      unit: row.unit, requiredBase, requirement: {unit: requirement.unit, quantity: requirement.quantity}};
  });
  if (amounts && amounts.length !== items.length) invalid('Invalid ingredient count.');
  return {episode, idempotencyKey, portions, items,
    ...(menuBased ? {menu: {menuId, expectedMenuVersion, ...(subset ? {subset: true} : {})}} : {})};
}

function planRecipeStock(item, row, cafeId, businessDate) {
  if (!item) throw new InventoryStockError('not-found', 'Inventory item not found.');
  if ((item.cafeId !== undefined && item.cafeId !== cafeId) ||
      (item.schemaVersion !== undefined && item.schemaVersion !== 1) ||
      (item.lifecycleState ?? 'active') !== 'active' || !baseUnits.has(item.unit) ||
      baseUnits.get(item.unit) !== baseUnits.get(row.unit) ||
      !Number.isSafeInteger(item.quantity) || item.quantity < 0) {
    throw new InventoryStockError('failed-precondition', 'Inventory item is ineligible.');
  }
  const currentVersion = item.version ?? 1;
  if (currentVersion !== row.expectedVersion) {
    throw new InventoryStockError('aborted', 'Inventory item changed. Refresh it before retrying.');
  }
  const resultVersion = currentVersion + 1;
  const expiry = item.expiryDate instanceof Date ? item.expiryDate.getTime() : NaN;
  if (!positive(resultVersion) || !Number.isFinite(expiry) || expiry % 86400000 !== 0 || expiry < businessDate) {
    throw new InventoryStockError('failed-precondition', 'Invalid stock version or expired ingredient.');
  }
  const available = item.quantity * scale(item.unit);
  if (!Number.isSafeInteger(available)) throw new InventoryStockError('out-of-range', 'Stock exceeds the supported range.');
  if (row.requiredBase > available) {
    throw new InventoryStockError('failed-precondition', 'Stock out quantity exceeds available stock.', 'insufficient-stock');
  }
  const remaining = available - row.requiredBase;
  const unit = remaining % scale(item.unit) === 0 ? item.unit : baseUnits.get(item.unit);
  if (unit !== row.unit) throw new InventoryStockError('aborted', 'Inventory unit plan changed. Refresh it before retrying.');
  return {currentVersion, resultVersion, resultingQuantity: remaining / scale(unit),
    previousQuantity: available / scale(unit), unit};
}

async function recipeStockOut({auth, data, store, timestamp, now = Date.now, observe = false, qualify, transaction: sharedTransaction}) {
  const uid = auth?.uid;
  if (!validId(uid) || auth.token?.email_verified !== true) {
    throw new InventoryStockError('unauthenticated', 'Verified authentication is required.');
  }
  const {episode, idempotencyKey, portions, items, menu} = recipeInput(data);
  const ownerUid = qualify?.({uid, cafeId: episode.expectedCafeId,
    generation: episode.expectedMembershipGeneration, itemIds: items.map(row => row.itemId)});
  if (qualify && !ownerUid) throw new InventoryStockError('permission-denied', 'Recipe qualification is restricted.');
  const qualification = ownerUid ? {cafeId: episode.expectedCafeId, ownerUid} : undefined;
  const execute = async transaction => {
    const {cafeId, ownerUid: activeOwner, generation} = await resolveActiveMembership(transaction, uid, qualification);
    assertMutationEpisode(episode, cafeId, generation, InventoryStockError);
    if (menu?.subset && activeOwner !== uid) {
      throw new InventoryStockError('permission-denied', 'Only the Owner can modify the preparation selection.');
    }
    const prefix = `cafes/${cafeId}`;
    const operationHash = hash(`recipe-stock-out.v1\0${uid}\0${cafeId}\0${idempotencyKey}`);
    const receiptPath = `${prefix}/recipe_stock_receipts/${operationHash}`;
    const payloadHash = hash(JSON.stringify({episode, portions, items, ...(menu ? {menu} : {})}));
    const binding = {schemaVersion: 1, operationId: idempotencyKey, cafeId, actorUid: uid, generation, payloadHash};
    const receipt = await transaction.get(receiptPath);
    const result = (results, adjusted) => ({cafeId, operationId: idempotencyKey, adjusted, results});
    if (receipt) {
      const matches = Object.entries(binding).every(([key, value]) => receipt[key] === value) &&
        receipt.createdAt instanceof Date && Number.isFinite(receipt.createdAt.getTime()) &&
        Array.isArray(receipt.results) && receipt.results.length === items.length &&
        items.every((row, index) => {
          const entry = receipt.results[index];
          return record(entry) && Object.keys(entry).length === 5 && entry.itemId === row.itemId &&
            entry.quantity === row.quantity && entry.unit === row.unit && positive(entry.version) &&
            entry.version === row.expectedVersion + 1 && Number.isSafeInteger(entry.resultingQuantity) &&
            entry.resultingQuantity >= 0;
        });
      if (matches) return observe ? {state: 'committed', result: result(receipt.results, true)} : result(receipt.results, false);
      if (observe) return {state: 'unknown'};
      throw new InventoryStockError('already-exists', 'The recipe operation conflicts with an earlier receipt.');
    }
    if (observe) return {state: 'unknown'};

    let rows = items;
    if (menu) {
      const persisted = await transaction.get(`${prefix}/sales_events/menu_${menu.menuId}`);
      if (!persisted) throw new InventoryStockError('not-found', 'Menu not found.');
      let registered;
      try {
        // Sales depends on the stock quantity validators exported by this module.
        registered = require('./sales').publicMenu(persisted, cafeId, menu.menuId);
      } catch {
        throw new InventoryStockError('failed-precondition', 'Invalid registered menu.');
      }
      if (registered.configuration !== 'registered' || registered.state !== 'active' ||
          registered.version !== menu.expectedMenuVersion ||
          (menu.subset ? registered.servingYield !== portions ||
            registered.ingredientRequirements.length <= items.length :
            registered.ingredientRequirements.length !== items.length)) {
        throw new InventoryStockError('aborted', 'Menu changed or is unavailable.');
      }
      const selected = new Set(items.map(row => row.itemId));
      const requirements = menu.subset ? registered.ingredientRequirements.filter(
        row => selected.has(row.itemId)) : registered.ingredientRequirements;
      if (requirements.length !== items.length) invalid('Invalid menu ingredient selection.');
      rows = items.map((row, index) => {
        const requirement = requirements[index];
        const requiredBase = recipeRequirementBase(requirement) * portions;
        if (row.itemId !== requirement.itemId || !sameRecipeStockUnit(row.unit, requirement.unit) ||
            !positive(requiredBase) || row.quantity * scale(row.unit) !== requiredBase) {
          invalid('The stock plan does not match the registered menu.');
        }
        return {...row, requiredBase};
      });
    }

    const paths = rows.map(row => `${prefix}/inventory/${row.itemId}`);
    const stock = await transaction.getMany(paths);
    // Expiry is a UTC calendar date for the Malaysia business day.
    const day = Math.floor((now() + 28800000) / 86400000) * 86400000;
    if (!Number.isFinite(day)) throw new InventoryStockError('failed-precondition', 'Business date is unavailable.');
    const plans = rows.map((row, index) => planRecipeStock(stock[index], row, cafeId, day));
    const createdAt = timestamp();
    const results = rows.map((row, index) => {
      const childKey = hash(`${operationHash}\0${row.itemId}`);
      const requestHash = hash(`${uid}\0${cafeId}\0${childKey}`);
      const plan = plans[index];
      writeStockChange(transaction, {
        cafeId, uid, input: {...row, direction: 'out', reason: `Recipe stock-out ${payloadHash}`},
        item: stock[index], itemPath: paths[index], movementPath: `${prefix}/inventory_movements/stock_${requestHash}`,
        activityPath: `${prefix}/activities/inventory_stock_${requestHash}`, requestHash, payloadHash,
        now: createdAt, ...plan,
      });
      return {itemId: row.itemId, quantity: row.quantity, version: plan.resultVersion,
        resultingQuantity: plan.resultingQuantity, unit: plan.unit};
    });
    transaction.create(receiptPath, {...binding, createdAt, results});
    return result(results, true);
  };
  return sharedTransaction ? execute(sharedTransaction) : store.runTransaction(execute);
}

module.exports = {
  InventoryStockError,
  adjustInventoryStock,
  recipeStockOut,
  recipeRequirementBase,
  normalizePurchaseCost,
  sameRecipeStockUnit,
  validateInput,
};
