'use strict';

const {createHash, randomUUID} = require('node:crypto');
const {
  activeMembershipGeneration,
} = require('./membership-generation.js');
const {
  mutationEpisode,
  assertMutationEpisode,
} = require('./mutation-episode.js');

const {recipeRequirementBase, sameRecipeStockUnit, normalizePurchaseCost,
  recipeStockOut, InventoryStockError} = require('./inventory-stock.js');
const {recipeDocument} = require('./saved-recipe-model.js');

async function prepareWorkspaceRevision(tx, cafeId, {sales = false, menu = false}) {
  const path = `cafes/${cafeId}/sync/revisions`;
  const previous = await tx.get(path);
  return () => tx.set(path, {
    sales: sales ? randomUUID() : previous?.sales ?? '',
    menu: menu ? randomUUID() : previous?.menu ?? '',
  });
}

class SalesError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'SalesError';
    this.code = code;
  }
}

const fail = (message) => {
  throw new SalesError('invalid-argument', message);
};

const record = value =>
  value !== null &&
  typeof value === 'object' &&
  !Array.isArray(value);

const validId = value =>
  typeof value === 'string' &&
  value.length >= 1 &&
  value.length <= 128 &&
  value.trim() === value &&
  !['.', '..'].includes(value) &&
  !/[\\/\p{Cc}]/u.test(value);

function text(value, max, field) {
  if (typeof value !== 'string' ||
      !value.trim() ||
      value.trim().length > max ||
      /\p{Cc}/u.test(value)) {
    fail(`Invalid ${field}.`);
  }
  return value.trim();
}

function integer(value, min, max, field) {
  if (!Number.isSafeInteger(value) ||
      value < min || value > max) {
    fail(`Invalid ${field}.`);
  }
  return value;
}

function optionalId(value, field) {
  if (value === undefined || value === null) return null;
  if (!validId(value)) fail(`Invalid ${field}.`);
  return value;
}

function businessDate(value, now = Date.now()) {
  if (typeof value !== 'string' ||
      !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    fail('Invalid business date.');
  }

  const parsed = new Date(`${value}T00:00:00.000Z`);

  if (!Number.isFinite(parsed.getTime()) ||
      parsed.toISOString().slice(0, 10) !== value) {
    fail('Invalid calendar date.');
  }

  const malaysiaToday = new Date(now + 28800000)
    .toISOString().slice(0, 10);

  if (value > malaysiaToday) {
    fail('Future sales are not allowed.');
  }

  return value;
}

function validateRecord(data, now = Date.now()) {
  const {episode, payload} = mutationEpisode(data, SalesError);

  const allowed = new Set([
    'idempotencyKey',
    'menuId',
    'menuName',
    'savedRecipeId',
    'photoId',
    'quantity',
    'unitPriceSen',
    'unitCostSen',
    'businessDate',
    'registeredSale',
  ]);

  if (Object.keys(payload).some(key => !allowed.has(key))) {
    fail('Unexpected sales field.');
  }

  const key = payload.idempotencyKey;

  if (typeof key !== 'string' ||
      !/^[A-Za-z0-9_-]{16,128}$/.test(key)) {
    fail('Invalid idempotency key.');
  }

  const quantity = integer(
    payload.quantity, 1, 100000, 'quantity'
  );

  const unitPriceSen = integer(
    payload.unitPriceSen, 0, 100000000, 'unit price'
  );

  const unitCostSen =
    payload.unitCostSen === undefined ||
    payload.unitCostSen === null
      ? null
      : integer(payload.unitCostSen, 0, 100000000, 'unit cost');

  const mode = payload.registeredSale;
  if (Object.hasOwn(payload, 'registeredSale') &&
      (!record(mode) || Object.keys(mode).some(key => !['version', 'ingredients'].includes(key)) ||
        !Number.isSafeInteger(mode.version) || mode.version < 1 || quantity > 20 ||
        !payload.menuId || unitCostSen !== null ||
        (Object.hasOwn(mode, 'ingredients') && typeof mode.ingredients !== 'string'))) {
    fail('Invalid registered sale.');
  }
  const revenueSen = quantity * unitPriceSen;
  const grossProfitSen = unitCostSen === null
    ? null
    : revenueSen - quantity * unitCostSen;

  return {
    episode,
    payload: {
      idempotencyKey: key,
      menuId: optionalId(payload.menuId, 'menu ID'),
      menuName: text(payload.menuName, 120, 'menu name'),
      savedRecipeId: optionalId(
        payload.savedRecipeId, 'saved recipe ID'
      ),
      photoId: optionalId(payload.photoId, 'photo ID'),
      quantity,
      unitPriceSen,
      unitCostSen,
      businessDate: businessDate(payload.businessDate, now),
      revenueSen,
      grossProfitSen,
      ...(mode ? {registeredSale: mode} : {}),
    },
  };
}

// Pure validation only. All records supplied here must eventually
// be read by the server inside the same authorized transaction.
function authorizeSales({
  uid, cafeId, cafe, mapping, member,
  ownerMapping, ownerMember, episode, ownerOnly = false,
}) {
  const deny = () => {
    throw new SalesError('permission-denied', 'Access denied.');
  };

  if (!validId(uid) || !validId(cafeId) ||
      !record(cafe) || !validId(cafe.ownerUid)) {
    deny();
  }

  const ownerUid = cafe.ownerUid;

  const ownerGeneration = activeMembershipGeneration(
    ownerMapping, ownerMember, ownerUid, cafeId, ownerUid
  );

  const generation = activeMembershipGeneration(
    mapping, member, uid, cafeId, ownerUid
  );

  if (ownerGeneration === null || generation === null) deny();

  if (ownerOnly && member.role !== 'owner') deny();

  assertMutationEpisode(
    episode, cafeId, generation, SalesError
  );

  return {
    uid,
    cafeId,
    generation,
    role: member.role,
  };
}

function hash(parts) {
  return createHash('sha256')
    .update(JSON.stringify(parts))
    .digest('hex');
}

const historicalGuardPath = cafeId => `cafes/${cafeId}/dataset_imports/historical-periods-v1`;
const within = (date, period) => date >= period.start && date <= period.end;

async function historicalGuard(tx, cafeId) {
  const path = historicalGuardPath(cafeId);
  const previous = await tx.get(path);
  if (previous && (previous.schemaVersion !== 1 || previous.cafeId !== cafeId ||
      !Array.isArray(previous.periods) || previous.periods.length > 1000 ||
      previous.periods.some(period => !record(period) ||
        typeof period.source !== 'string' || typeof period.start !== 'string' ||
        typeof period.end !== 'string' || period.start > period.end))) {
    throw new SalesError('data-loss', 'Invalid historical admission record.');
  }
  return {path, previous, periods: previous?.periods ?? []};
}

function writeHistoricalGuard(tx, guard, cafeId, periods, timestamp) {
  const data = {schemaVersion: 1, cafeId, periods, updatedAt: timestamp()};
  if (guard.previous) tx.update(guard.path, data);
  else tx.create(guard.path, data);
}

function historicalPeriod(value, now) {
  if (!record(value) || Object.keys(value).length !== 3 ||
      typeof value.source !== 'string' || !/^[a-z0-9][a-z0-9._-]{0,63}$/.test(value.source)) {
    fail('Invalid authoritative source.');
  }
  const start = businessDate(value.start, now);
  const end = businessDate(value.end, now);
  if (start > end) fail('Invalid historical period.');
  return {source: value.source, start, end};
}

function validateHistoricalSale(raw, period, now, checkedDates) {
  if (!record(raw) || Object.keys(raw).length !== 5 ||
      !['sourceId', 'menuId', 'businessDate', 'quantity', 'unitPriceSen']
        .every(key => Object.hasOwn(raw, key)) ||
      typeof raw.sourceId !== 'string' ||
      !/^[A-Za-z0-9][A-Za-z0-9._:-]{0,99}$/.test(raw.sourceId)) {
    fail('Invalid historical sale.');
  }
  const date = raw.businessDate;
  if (!checkedDates?.has(date)) {
    businessDate(date, now);
    if (!within(date, period)) fail('Sale is outside its historical period.');
    checkedDates?.add(date);
  }
  return {sourceId: raw.sourceId, menuId: menuKey(raw.menuId, 123),
    businessDate: date, quantity: integer(raw.quantity, 1, 100000, 'quantity'),
    unitPriceSen: integer(raw.unitPriceSen, 0, 100000000, 'unit price')};
}

function historicalSaleId(cafeId, source, sourceId) {
  return hash(['historical-sale-v1', cafeId, source, sourceId]);
}

async function historicalAdmission(tx, cafeId, period) {
  const guard = await historicalGuard(tx, cafeId);
  const reserved = guard.periods.some(value =>
    value.start === period.start && value.end === period.end && value.source === period.source);
  if (!reserved && guard.periods.some(value => value.start <= period.end && period.start <= value.end)) {
    throw new SalesError('historical-period-conflict', 'Historical period already reserved.');
  }
  return {guard, reserved};
}

function requireHistoricalAvailability(guard, overlap) {
  if (overlap.length) {
    throw new SalesError('historical-period-conflict', 'Sales already exist in this period.');
  }
  if (guard.periods.length >= 1000) {
    throw new SalesError('resource-exhausted', 'Historical period capacity reached.');
  }
}

function verifyHistoricalSale(previous, eventId, cafeId, period, row, reserved) {
  if (!previous) return false;
  if (!reserved || previous.type !== 'sale' || previous.cafeId !== cafeId ||
      previous.schemaVersion !== 1 || previous.historicalSource !== period.source) {
    throw new SalesError('historical-period-conflict', 'Historical transaction belongs to another reservation.');
  }
  if (!row.menuId || previous.eventId !== eventId || previous.payloadHash !== hash([period.source, row])) {
    throw new SalesError('historical-transaction-conflict', 'Source transaction values conflict.');
  }
  if (previous.historicalSourceId != null && previous.historicalSourceId !== row.sourceId) {
    throw new SalesError('historical-transaction-conflict', 'Stored source transaction identity conflicts.');
  }
  return true;
}

async function readDatasetDocuments(tx, paths) {
  const records = [];
  // Keep every bounded batch in the caller's existing transaction snapshot.
  for (let offset = 0; offset < paths.length; offset += 100) {
    records.push(...await tx.getMany(paths.slice(offset, offset + 100)));
  }
  return records;
}

async function inspectHistoricalSales(tx, cafeId, period, rows) {
  const {guard, reserved} = await historicalAdmission(tx, cafeId, period);
  if (!reserved) requireHistoricalAvailability(guard, await tx.historicalSalesOverlap(cafeId, period));
  const ids = rows.map(row => historicalSaleId(cafeId, period.source, row.sourceId));
  const records = await readDatasetDocuments(tx, ids.map(id => `cafes/${cafeId}/sales_events/${id}`));
  return rows.map((row, index) =>
    verifyHistoricalSale(records[index], ids[index], cafeId, period, row, reserved));
}

// The dataset row handler owns the authenticated transaction and receipt read.
async function importHistoricalSale(tx, actor, period, row, {timestamp, observe}) {
  const {cafeId, uid, generation} = actor;
  const path = id => `cafes/${cafeId}/sales_events/${id}`;
  const eventId = historicalSaleId(cafeId, period.source, row.sourceId);
  const payloadHash = hash([period.source, row]);
  const {guard, reserved} = await historicalAdmission(tx, cafeId, period);
  const previous = await tx.get(path(eventId));
  if (verifyHistoricalSale(previous, eventId, cafeId, period, row, reserved)) return eventId;
  if (!reserved && (await tx.historicalSalesOverlap(cafeId, period)).length) {
    throw new SalesError('historical-period-conflict', 'Sales already exist in this period.');
  }
  if (observe) return null;
  const menu = await tx.get(path(`menu_${row.menuId}`));
  if (!menu || menu.type !== 'menu_identity' || menu.schemaVersion !== 2 ||
      menu.cafeId !== cafeId || menu.menuId !== row.menuId ||
      typeof menu.menuName !== 'string' || !menu.menuName.trim()) {
    fail('Registered menu required.');
  }
  if (!reserved) {
    if (guard.periods.length >= 1000) {
      throw new SalesError('resource-exhausted', 'Historical period capacity reached.');
    }
    writeHistoricalGuard(tx, guard, cafeId, [...guard.periods, period], timestamp);
  }
  tx.create(path(eventId), {
    schemaVersion: 1, type: 'sale', eventId, payloadHash, cafeId, actorUid: uid,
    membershipGeneration: generation, menuId: row.menuId, menuName: menu.menuName,
    savedRecipeId: menu.savedRecipeId ?? null, photoId: menu.photoId ?? null,
    quantity: row.quantity, unitPriceSen: row.unitPriceSen, unitCostSen: null,
    revenueSen: row.quantity * row.unitPriceSen, grossProfitSen: null,
    businessDate: row.businessDate, createdAt: timestamp(), historicalSource: period.source,
    historicalSourceId: row.sourceId,
  });
  return eventId;
}

function operationIdentity(actor, validated) {
  const {payload} = validated;

  return {
    eventId: hash([
      'sales-record-v1',
      actor.cafeId,
      actor.uid,
      actor.generation,
      payload.idempotencyKey,
    ]),
    payloadHash: hash([
      'sales-record-v1',
      actor.cafeId,
      actor.uid,
      actor.generation,
      payload,
    ]),
  };
}

function newMenuId() {
  return randomUUID();
}

function assertReplay(existing, identity) {
  if (!record(existing) ||
      existing.eventId !== identity.eventId ||
      existing.payloadHash !== identity.payloadHash) {
    throw new SalesError(
      'aborted', 'Conflicting sales operation.'
    );
  }
  return existing;
}

module.exports = {
  SalesError,
  validateRecord,
  authorizeSales,
  operationIdentity,
  newMenuId,
  assertReplay,
};


const menuMutations = ['create', 'update', 'archive', 'restore'];
const menuListModes = ['all', 'active', 'archived'];
const menuConfigFields = ['menuName', 'savedRecipeId', 'photoId',
  'ingredientRequirements', 'servingYield', 'sellingPriceSen', 'categoryId', 'sellingPriceBasis',
  'classificationId'];

function checkMenuFields(value, allowed) {
  if (!record(value) || Object.keys(value).some(key => !allowed.includes(key))) {
    fail('Invalid menu fields.');
  }
}

function menuKey(value, max = 128) {
  if (!validId(value) || value.length > max || !value.isWellFormed() ||
      value.includes('%') || /^__.*__$/.test(value)) fail('Invalid menu reference.');
  return value;
}

const maxThumbnailBytes = 32 * 1024;
const photoDigest = encoded => {
  const chunks = [];
  for (let offset = 0; offset < encoded.length; offset += 16000) {
    chunks.push(createHash('sha256').update(encoded.slice(offset, offset + 16000)).digest('hex'));
  }
  return createHash('sha256').update('menu-photo-jpeg-v1:' + chunks.join('')).digest('hex');
};

// Accept the single-scan baseline JPEG emitted by the app. Decode entropy
// symbols to validate the complete scan without allocating a pixel buffer.
function validateMenuThumbnail(encoded) {
  const invalid = () => fail('Invalid Menu photo.');
  if (typeof encoded !== 'string' || encoded.length > 43692) invalid();
  const bytes = Buffer.from(encoded, 'base64');
  if (bytes.length > maxThumbnailBytes || bytes.toString('base64') !== encoded ||
      bytes[0] !== 255 || bytes[1] !== 216) invalid();
  const quant = new Set(), tables = new Map();
  let offset = 2, frame;
  while (offset + 4 <= bytes.length) {
    if (bytes[offset++] !== 255) invalid();
    const marker = bytes[offset++];
    const length = bytes.readUInt16BE(offset);
    const end = offset + length;
    offset += 2;
    if (length < 2 || end > bytes.length) invalid();
    if (marker === 224) {
      // Only the fixed JFIF header, without an embedded thumbnail.
      if (length !== 16 || bytes.toString('ascii', offset, offset + 5) !== 'JFIF\x00' ||
          bytes[end - 2] || bytes[end - 1]) invalid();
    } else if (marker === 219) {
      while (offset < end) {
        const id = bytes[offset++];
        if (id > 3 || offset + 64 > end || quant.has(id) ||
            bytes.subarray(offset, offset + 64).includes(0)) invalid();
        quant.add(id);
        offset += 64;
      }
    } else if (marker === 192) {
      if (frame || length !== 17 || bytes[offset] !== 8) invalid();
      const height = bytes.readUInt16BE(offset + 1), width = bytes.readUInt16BE(offset + 3);
      if (width !== 256 || height !== 256 || bytes[offset + 5] !== 3) invalid();
      frame = new Map();
      for (let i = offset + 6; i < end; i += 3) {
        const id = bytes[i], h = bytes[i + 1] >> 4, v = bytes[i + 1] & 15;
        if (frame.has(id) || ![1, 2].includes(h) || ![1, 2].includes(v) || bytes[i + 2] > 3) invalid();
        frame.set(id, {h, v, quant: bytes[i + 2]});
      }
    } else if (marker === 196) {
      while (offset < end) {
        const id = bytes[offset++];
        if (![0, 1, 2, 3, 16, 17, 18, 19].includes(id) || tables.has(id) || offset + 16 > end) invalid();
        const counts = bytes.subarray(offset, offset + 16);
        offset += 16;
        const codes = new Map();
        let code = 0;
        for (let bits = 1; bits <= 16; bits++) {
          code <<= 1;
          for (let i = 0; i < counts[bits - 1]; i++, code++) {
            if (offset >= end || code >= (1 << bits) - 1) invalid();
            codes.set((1 << bits) | code, bytes[offset++]);
          }
        }
        if (!codes.size) invalid();
        tables.set(id, codes);
      }
    } else if (marker === 218) {
      if (!frame || length !== 12 || bytes[offset++] !== 3 ||
          bytes[end - 3] !== 0 || bytes[end - 2] !== 63 || bytes[end - 1] !== 0) invalid();
      const components = new Set();
      const scan = [];
      for (; offset < end - 3; offset += 2) {
        const id = bytes[offset], selector = bytes[offset + 1], component = frame.get(id);
        const dc = tables.get(selector >> 4), ac = tables.get(16 | (selector & 15));
        if (!component || components.has(id) || !quant.has(component.quant) || !dc || !ac) invalid();
        components.add(id);
        scan.push({...component, dc, ac});
      }
      offset = end;
      let value, remaining = 0;
      const bit = () => {
        if (!remaining) {
          if (offset >= bytes.length - 2) invalid();
          value = bytes[offset++];
          if (value === 255 && bytes[offset++] !== 0) invalid();
          remaining = 8;
        }
        return (value >> --remaining) & 1;
      };
      const symbol = table => {
        let code = 1;
        for (let i = 0; i < 16; i++) {
          code = (code << 1) | bit();
          if (table.has(code)) return table.get(code);
        }
        invalid();
      };
      const skip = count => { for (let i = 0; i < count; i++) bit(); };
      const units = 1024 / Math.max(...scan.map(c => c.h)) / Math.max(...scan.map(c => c.v));
      for (let unit = 0; unit < units; unit++) {
        for (const {h, v, dc, ac} of scan) for (let block = 0; block < h * v; block++) {
          const dcSize = symbol(dc);
          if (dcSize > 11) invalid();
          skip(dcSize);
          for (let coefficient = 1; coefficient < 64;) {
            const runSize = symbol(ac);
            if (runSize === 0) break;
            const size = runSize & 15;
            coefficient += (runSize >> 4) + 1;
            if (coefficient > 64 || size > 10 || (size === 0 && runSize !== 240)) invalid();
            skip(size);
          }
        }
      }
      const padding = (1 << remaining) - 1;
      // The app encoder emits a stuffed 0xff fill byte on byte-aligned scans.
      if (remaining === 0 && bytes[offset] === 255 && bytes[offset + 1] === 0) offset += 2;
      if ((value & padding) !== padding || offset + 2 !== bytes.length ||
          bytes[offset] !== 255 || bytes[offset + 1] !== 217) invalid();
      return;
    } else invalid();
    offset = end;
  }
  invalid();
}

const beverageClassifications = new Set(["coffee_series","tea_series","matcha_series","chocolate_series","other_beverages"]);
const foodClassifications = new Set(["breakfast","appetizers_snacks","soups","salads","sandwiches_burgers","main_courses","pasta_noodles","pizza","side_dishes","bakery_pastries","desserts","kids_meals","combos"]);
function classificationCategory(id) {
  if (beverageClassifications.has(id)) return 'beverage';
  if (foodClassifications.has(id)) return 'food';
  return null;
}

function menuConfiguration(p) {
  if (Object.hasOwn(p, 'classificationId') && p.classificationId !== null &&
      (classificationCategory(p.classificationId) === null ||
       classificationCategory(p.classificationId) !== p.categoryId)) {
    fail('Invalid menu classification.');
  }
  if (Object.hasOwn(p, 'categoryId') &&
      ![null, 'food', 'beverage'].includes(p.categoryId)) {
    fail('Invalid menu category.');
  }
  if (Object.hasOwn(p, 'sellingPriceBasis') &&
      ![null, 'per_serving'].includes(p.sellingPriceBasis)) {
    fail('Invalid selling price basis.');
  }
  const ids = new Set();
  if (!Array.isArray(p.ingredientRequirements) ||
      p.ingredientRequirements.length < 1 || p.ingredientRequirements.length > 10) {
    fail('Invalid ingredient count.');
  }
  const ingredientRequirements = p.ingredientRequirements.map(row => {
    checkMenuFields(row, ['itemId', 'unit', 'quantity']);
    const itemId = menuKey(row.itemId);
    if (ids.has(itemId)) fail('Duplicate ingredient.');
    ids.add(itemId);
    const {unit, quantity} = row;
    let base;
    try { base = recipeRequirementBase({unit, quantity}); }
    catch { fail('Invalid ingredient requirement.'); }
    if (base <= 0 || !Number.isSafeInteger(base * 20)) fail('Invalid ingredient quantity.');
    const [whole, decimals = ''] = quantity.split('.');
    const fraction = decimals.replace(/0+$/, '');
    const canonicalQuantity = fraction ? `${Number(whole)}.${fraction}` : String(Number(whole));
    return {itemId, unit, quantity: canonicalQuantity};
  });
  const savedRecipeId = p.savedRecipeId ?? null;
  if (savedRecipeId !== null &&
      (typeof savedRecipeId !== 'string' || !/^recipe_[a-f0-9]{64}$/.test(savedRecipeId))) {
    fail('Invalid saved recipe ID.');
  }
  return {
    menuName: text(p.menuName, 120, 'menu name'),
    savedRecipeId,
    photoId: p.photoId == null ? null : menuKey(p.photoId),
    ingredientRequirements,
    servingYield: integer(p.servingYield, 1, 20, 'serving yield'),
    sellingPriceSen: integer(p.sellingPriceSen, 0, 100000000, 'selling price'),
    ...(Object.hasOwn(p, 'categoryId') ? {categoryId: p.categoryId} : {}),
    ...(Object.hasOwn(p, 'sellingPriceBasis') ? {sellingPriceBasis: p.sellingPriceBasis} : {}),
    ...(Object.hasOwn(p, 'classificationId') ? {classificationId: p.classificationId} : {}),
  };
}

function publicMenu(menu, cafeId, menuId) {
  try {
    menuKey(menuId, 123);
    if (menu.type !== 'menu_identity' || menu.cafeId !== cafeId || menu.menuId !== menuId ||
        ![1, 2].includes(menu.schemaVersion)) fail('Invalid menu record.');
    const date = value => {
      if (!(value instanceof Date)) fail('Invalid menu timestamp.');
      return value.toISOString();
    };
    const createdAt = date(menu.createdAt);
    const updatedAt = date(menu.updatedAt);
    const updatedBy = menuKey(menu.updatedBy);
    if (updatedAt < createdAt) fail('Invalid menu timestamps.');
    const common = {menuId, cafeId, createdAt, updatedAt, updatedBy};
    if (menu.schemaVersion === 1) {
      if (['menuState', 'version', 'ingredientRequirements', 'servingYield', 'sellingPriceSen']
        .some(key => Object.hasOwn(menu, key))) fail('Invalid legacy menu record.');
      return {...common, configuration: 'legacy-incomplete',
        menuName: text(menu.menuName, 120, 'menu name'),
        savedRecipeId: optionalId(menu.savedRecipeId, 'saved recipe ID'),
        photoId: optionalId(menu.photoId, 'photo ID')};
    }
    if (!['active', 'archived'].includes(menu.menuState)) fail('Invalid menu state.');
    const photoVersion = integer(menu.customPhotoVersion ?? 0, 0, Number.MAX_SAFE_INTEGER, 'photo version');
    if (photoVersion && typeof menu.hasCustomPhoto !== 'boolean') fail('Invalid photo state.');
    return {...common, configuration: 'registered', ...menuConfiguration(menu),
      createdBy: menuKey(menu.createdBy), version: integer(menu.version, 1, Number.MAX_SAFE_INTEGER, 'version'),
      ...(photoVersion ? {photoVersion, hasCustomPhoto: menu.hasCustomPhoto} : {}),
      state: menu.menuState};
  } catch {
    throw new SalesError('data-loss', 'Invalid persisted menu.');
  }
}

// Sales and menu operations share the ledger and never mutate inventory.
// Match Menu Costing's exact rational sum before the Option B per-serving
// rounding. The ledger then multiplies the whole-sen rate by sale quantity.
async function registeredUnitCost(tx, cafeId, menu) {
  const rows = menu.ingredientRequirements;
  const costs = await tx.getMany(rows.map(row =>
    `cafes/${cafeId}/ingredient_cost_rates/${row.itemId}`));
  let numerator = 0n;
  let denominator = 1n;
  for (const [index, row] of rows.entries()) {
    const cost = costs[index];
    if (cost?.schemaVersion !== 1 || cost.cafeId !== cafeId || cost.itemId !== row.itemId) return null;
    let rate;
    try { rate = normalizePurchaseCost(cost.rate, row.unit, fail); }
    catch (error) { if (error instanceof SalesError) return null; throw error; }
    const purchase = BigInt(recipeRequirementBase(rate));
    const required = BigInt(recipeRequirementBase(row));
    numerator = numerator * purchase + BigInt(rate.amountSen) * required * denominator;
    denominator *= purchase;
  }
  const rounded = (2n * numerator + denominator) / (2n * denominator);
  if (rounded > 100000000n) fail('Registered ingredient cost exceeds sale limits.');
  return Number(rounded);
}

function createSalesService({
  store,
  timestamp,
  now = Date.now,
  menuIdFactory = newMenuId,
  validatePhoto,
  enableIntegratedSale = false,
}) {
  if (typeof store?.runTransaction !== 'function' ||
      typeof timestamp !== 'function' ||
      typeof now !== 'function' ||
      typeof menuIdFactory !== 'function' ||
      typeof validatePhoto !== 'function') {
    throw new TypeError('Explicit sales dependencies required.');
  }

  const conflict = message => {
    throw new SalesError('aborted', message);
  };

  const missing = () => {
    throw new SalesError('not-found', 'Sales record unavailable.');
  };

  const eventPath = (cafeId, eventId) =>
    `cafes/${cafeId}/sales_events/${eventId}`;

  const menuPath = (cafeId, menuId) =>
    eventPath(cafeId, `menu_${menuId}`);

  async function menuPhoto(uid, operation, data) {
    const {episode, payload: p} = mutationEpisode(data, SalesError);
    const read = operation === 'photo-read';
    const observe = operation === 'photo-reconcile';
    checkMenuFields(p, read ? ['menuId', 'photoVersion'] : [
      'menuId', 'expectedVersion', 'photoVersion', 'idempotencyKey', 'contentHash',
      ...(observe ? [] : ['jpeg']),
    ]);
    const menuId = menuKey(p.menuId, 123);
    const photoVersion = integer(p.photoVersion, 0, Number.MAX_SAFE_INTEGER - Number(!read), 'photo version');
    if (!read) {
      integer(p.expectedVersion, 1, Number.MAX_SAFE_INTEGER, 'menu version');
      if (typeof p.idempotencyKey !== 'string' || !/^[A-Za-z0-9_-]{16,128}$/.test(p.idempotencyKey) ||
          !(p.contentHash === null || (typeof p.contentHash === 'string' && /^[a-f0-9]{64}$/.test(p.contentHash)))) {
        fail('Invalid photo operation.');
      }
      if (!observe) {
        if (p.jpeg !== null) validateMenuThumbnail(p.jpeg);
        const digest = p.jpeg === null ? null : photoDigest(p.jpeg);
        if (digest !== p.contentHash) fail('Invalid photo content.');
      }
    }
    return store.runTransaction(async tx => {
      const {cafeId, generation, role} = await authorizeSalesTransaction(tx, uid, episode, !read);
      const path = menuPath(cafeId, menuId);
      const stored = await tx.get(path);
      if (!stored) missing();
      const menu = publicMenu(stored, cafeId, menuId);
      if (menu.configuration !== 'registered') missing();
      if (read && menu.state === 'archived' && role !== 'owner') {
        throw new SalesError('permission-denied', 'Access denied.');
      }
      const thumbnailPath = `cafes/${cafeId}/menu_photos/${menuId}`;
      const result = {schemaVersion: 1, cafeId, menuId};
      if (read) {
        const version = menu.photoVersion ?? 0;
        if (version !== photoVersion) throw new SalesError('failed-precondition', 'Photo changed.');
        if (!menu.hasCustomPhoto) return {...result, photoVersion, jpeg: null};
        const thumbnail = await tx.get(thumbnailPath);
        if (thumbnail?.photoVersion !== photoVersion || typeof thumbnail.jpeg !== 'string' ||
            thumbnail.jpeg.length > 43692) throw new SalesError('data-loss', 'Photo unavailable.');
        return {...result, photoVersion, jpeg: thumbnail.jpeg};
      }
      const key = hash(['menu-photo-v1', cafeId, uid, generation, p.idempotencyKey]);
      const receiptPath = `cafes/${cafeId}/menu_photo_receipts/${key}`;
      const payloadHash = hash([menuId, p.expectedVersion, photoVersion, p.contentHash]);
      const receipt = await tx.get(receiptPath);
      if (receipt) {
        if (receipt.payloadHash !== payloadHash || !['committed', 'cancelled'].includes(receipt.status)) {
          conflict('Conflicting photo operation.');
        }
        return {...result, status: receipt.status, photoVersion: photoVersion + Number(receipt.status === 'committed'),
          ...(receipt.status === 'committed' ? {hasCustomPhoto: p.contentHash !== null} : {})};
      }
      if (observe) {
        // Fence a delayed original request before reporting that it did not commit.
        tx.create(receiptPath, {payloadHash, status: 'cancelled', createdAt: timestamp()});
        return {...result, status: 'cancelled', photoVersion};
      }
      if (menu.version !== p.expectedVersion || (menu.photoVersion ?? 0) !== photoVersion) {
        throw new SalesError('failed-precondition', 'Menu or photo changed.');
      }
      const publishRevision = await prepareWorkspaceRevision(tx, cafeId, {menu: true});
      const next = photoVersion + 1;
      publishRevision();
      const hasCustomPhoto = p.jpeg !== null;
      tx.set(thumbnailPath, {photoVersion: next, jpeg: p.jpeg});
      tx.update(path, {customPhotoVersion: next, hasCustomPhoto});
      tx.create(receiptPath, {payloadHash, status: 'committed', createdAt: timestamp()});
      return {...result, status: 'committed', photoVersion: next, hasCustomPhoto};
    });
  }

  async function readMenu(uid, operation, data) {
    const {episode, payload: p} = mutationEpisode(data, SalesError);
    if (operation === 'get') {
      checkMenuFields(p, ['menuId']);
      const menuId = menuKey(p.menuId, 123);
      return store.runTransaction(async tx => {
        const {cafeId} = await authorizeSalesTransaction(tx, uid, episode);
        const menu = await tx.get(menuPath(cafeId, menuId));
        if (!menu) missing();
        return {schemaVersion: 1, menu: publicMenu(menu, cafeId, menuId)};
      });
    }
    if (operation !== 'list') fail('Invalid menu read.');
    checkMenuFields(p, ['mode', 'limit', 'cursor']);
    const mode = p.mode === undefined ? 'all' : p.mode;
    if (!menuListModes.includes(mode)) fail('Invalid menu filter.');
    const limit = p.limit === undefined ? 10 : integer(p.limit, 1, 20, 'menu limit');
    const cursor = p.cursor ?? null;
    if (cursor !== null) {
      checkMenuFields(cursor, ['cafeId', 'mode', 'menuId']);
      if (cursor.cafeId !== episode.expectedCafeId || cursor.mode !== mode) fail('Invalid menu cursor.');
      menuKey(cursor.menuId, 123);
    }
    return store.runTransaction(async tx => {
      const {cafeId} = await authorizeSalesTransaction(tx, uid, episode);
      if (cursor) {
        const anchor = await tx.get(menuPath(cafeId, cursor.menuId));
        if (!anchor) fail('Invalid menu cursor.');
        publicMenu(anchor, cafeId, cursor.menuId);
      }
      const rows = await tx.menuIdentities(cafeId, {mode, limit: limit + 1,
        afterId: cursor === null ? null : `menu_${cursor.menuId}`});
      const menus = rows.map(({id, data}) => publicMenu(data, cafeId, id.slice(5)));
      return {schemaVersion: 1, cafeId, menus: menus.slice(0, limit),
        nextCursor: menus.length > limit ? {cafeId, mode, menuId: menus[limit - 1].menuId} : null};
    });
  }

  async function validateMenuReferences(tx, cafeId, configuration) {
    if (configuration.savedRecipeId !== null) {
      const id = configuration.savedRecipeId;
      const recipe = await tx.get(`cafes/${cafeId}/saved_recipes/${id}`);
      let validated;
      try { validated = recipeDocument(id, recipe, store.projectId, cafeId); }
      catch { fail('Invalid saved recipe linkage.'); }
      if (validated.isArchived) fail('Invalid saved recipe linkage.');
    }
    if (configuration.photoId !== null && validatePhoto(configuration.photoId) !== true) {
      fail('Unknown recipe photo.');
    }
    const items = await tx.getMany(configuration.ingredientRequirements.map(
      row => `cafes/${cafeId}/inventory/${row.itemId}`));
    configuration.ingredientRequirements.forEach((row, index) => {
      const item = items[index];
      if (!item || (item.cafeId !== undefined && item.cafeId !== cafeId) ||
          (item.schemaVersion !== undefined && item.schemaVersion !== 1) ||
          (item.lifecycleState ?? 'active') !== 'active' ||
          !Number.isSafeInteger(item.quantity) || item.quantity < 0 ||
          !sameRecipeStockUnit(item.unit, row.unit)) {
        fail('Invalid workspace inventory reference.');
      }
    });
  }

  async function mutateMenu(uid, operation, data, observe = false) {
    if (!menuMutations.includes(operation)) fail('Invalid menu mutation.');
    const {episode, payload: p} = mutationEpisode(data, SalesError);
    const creating = operation === 'create';
    const configuring = creating || operation === 'update';
    checkMenuFields(p, ['idempotencyKey', ...(creating ? [] : ['menuId', 'expectedVersion']),
      ...(configuring ? menuConfigFields : [])]);
    if (typeof p.idempotencyKey !== 'string' || !/^[A-Za-z0-9_-]{16,128}$/.test(p.idempotencyKey)) {
      fail('Invalid idempotency key.');
    }
    const menuId = creating ? (observe ? null : menuKey(menuIdFactory(), 123)) : menuKey(p.menuId, 123);
    const expectedVersion = creating ? null : integer(p.expectedVersion, 1, Number.MAX_SAFE_INTEGER, 'expected version');
    const configuration = configuring ? menuConfiguration(p) : null;
    return store.runTransaction(async tx => {
      const actor = await authorizeSalesTransaction(tx, uid, episode, true);
      const {cafeId, generation} = actor;
      const requestHash = hash(['menu-v1', cafeId, uid, generation, p.idempotencyKey]);
      const payloadHash = hash([operation, creating ? null : menuId, expectedVersion, configuration]);
      const receiptPath = eventPath(cafeId, `menu_operation_${requestHash}`);
      const receipt = await tx.get(receiptPath);
      if (receipt) {
        if (receipt.type !== 'menu_operation' || receipt.schemaVersion !== 1 ||
            receipt.cafeId !== cafeId || receipt.actorUid !== uid || receipt.generation !== generation ||
            receipt.requestHash !== requestHash || receipt.payloadHash !== payloadHash ||
            receipt.operation !== operation || (!creating && receipt.menuId !== menuId) ||
            receipt.version !== (creating ? 1 : expectedVersion + 1) ||
            !['active', 'archived'].includes(receipt.state) ||
            !(receipt.createdAt instanceof Date) || !Number.isFinite(receipt.createdAt.getTime())) {
          conflict('Conflicting menu operation.');
        }
        menuKey(receipt.menuId, 123);
        const result = {schemaVersion: 1, menuId: receipt.menuId, cafeId,
          version: receipt.version, state: receipt.state, replayed: true};
        return observe ? {schemaVersion: 1, status: 'committed', result} : result;
      }
      if (observe) return {schemaVersion: 1, status: 'unknown'};

      const path = menuPath(cafeId, menuId);
      const existing = await tx.get(path);
      let state = 'active';
      if (creating) {
        if (existing) conflict('Menu identity collision.');
      } else {
        if (!existing) missing();
        const current = publicMenu(existing, cafeId, menuId);
        if (current.configuration !== 'registered') {
          throw new SalesError('failed-precondition', 'Menu configuration is incomplete.');
        }
        if (current.version !== expectedVersion || !Number.isSafeInteger(expectedVersion + 1)) {
          conflict('Menu version changed.');
        }
        if ((operation === 'archive' && current.state !== 'active') ||
            (operation === 'restore' && current.state !== 'archived')) {
          throw new SalesError('failed-precondition', 'Menu is already in the requested lifecycle state.');
        }
        state = operation === 'archive' ? 'archived' : operation === 'restore' ? 'active' : current.state;
      }
      if (configuring || operation === 'restore') {
        await validateMenuReferences(tx, cafeId, configuration ?? menuConfiguration(existing));
      }

      const publishRevision = await prepareWorkspaceRevision(tx, cafeId, {menu: true});
      const version = creating ? 1 : expectedVersion + 1;
      publishRevision();
      const at = timestamp();
      const update = {...configuration, menuState: state, version, updatedAt: at, updatedBy: uid};
      // An older client can edit the amount without confirming a price basis.
      if (operation === 'update' && existing.sellingPriceBasis === 'per_serving' &&
          existing.sellingPriceSen !== configuration.sellingPriceSen &&
          !Object.hasOwn(configuration, 'sellingPriceBasis')) {
        update.sellingPriceBasis = null;
      }
      if (creating) {
        tx.create(path, {type: 'menu_identity', schemaVersion: 2, cafeId, menuId, ...update,
          createdAt: at, createdBy: uid});
      } else {
        if (operation === 'update' && !Object.hasOwn(p, 'photoId')) delete update.photoId;
        if (operation === 'update' && !Object.hasOwn(p, 'classificationId') &&
            existing.classificationId != null && Object.hasOwn(p, 'categoryId') &&
            classificationCategory(existing.classificationId) !== p.categoryId) {
          update.classificationId = null;
        }
        tx.update(path, update);
      }
      tx.create(receiptPath, {type: 'menu_operation', schemaVersion: 1, cafeId,
        actorUid: uid, generation, requestHash, payloadHash, operation, menuId, version, state, createdAt: at});
      return {schemaVersion: 1, menuId, cafeId, version, state, replayed: false};
    });
  }

  async function recordSale(uid, data, auth) {
    const validated = validateRecord(data, now());
    const p = validated.payload;

    // Generated once, outside retryable transaction callback.
    const proposedMenuId = p.menuId ?? menuIdFactory();

    if (!validId(proposedMenuId)) {
      throw new TypeError('Invalid server menu identity.');
    }

    return store.runTransaction(async tx => {
      const actor = await authorizeSalesTransaction(tx, uid, validated.episode);
      const identity = operationIdentity(actor, validated);
      const path = eventPath(actor.cafeId, identity.eventId);

      const existing = await tx.get(path);

      if (existing != null) {
        return publicEvent(
          assertReplay(existing, identity), true, actor.role === 'owner'
        );
      }

      const guard = await historicalGuard(tx, actor.cafeId);
      if (guard.periods.some(period => within(p.businessDate, period))) {
        throw new SalesError('historical-period-conflict', 'Sales date is reserved for historical import.');
      }

      const menu = await tx.get(
        menuPath(actor.cafeId, proposedMenuId)
      );

      if (p.menuId !== null) {
        if (!record(menu) ||
            menu.type !== 'menu_identity' ||
            ![1, 2].includes(menu.schemaVersion) ||
            (menu.schemaVersion === 1 && Object.hasOwn(menu, 'menuState')) ||
            menu.cafeId !== actor.cafeId ||
            menu.menuId !== proposedMenuId) {
          missing();
        }
      } else if (menu != null) {
        conflict('Menu identity collision.');
      }

      const registered = menu?.schemaVersion === 2
        ? publicMenu(menu, actor.cafeId, proposedMenuId) : null;
      if (registered && registered.state !== 'active') {
        throw new SalesError('failed-precondition', 'Menu is archived.');
      }
      // Registered metadata comes from the menu. The submitted unit price is
      // the actual transaction price and stays in the original replay hash.
      const snapshot = registered ?? p;
      const mode = p.registeredSale;
      if (mode && (!registered || registered.configuration !== 'registered' ||
          registered.version !== mode.version || registered.menuName !== p.menuName ||
          registered.sellingPriceBasis !== 'per_serving' || registered.sellingPriceSen !== p.unitPriceSen)) {
        conflict('Registered menu or price changed.');
      }
      const publishRevision = await prepareWorkspaceRevision(tx, actor.cafeId, {sales: true});
      // Previously prepared servings may have used different purchase rates.
      let unitCostSen = p.unitCostSen;
      if (mode?.ingredients !== undefined) {
        if (!enableIntegratedSale) {
          throw new SalesError('failed-precondition', 'Integrated preparation is unavailable.');
        }
        unitCostSen = await registeredUnitCost(tx, actor.cafeId, registered);
        try {
          const deduction = await recipeStockOut({
            auth, transaction: tx, timestamp, now,
            data: {...validated.episode,
              idempotencyKey: identity.eventId, menuId: p.menuId,
              expectedMenuVersion: mode.version, portions: p.quantity, ingredients: mode.ingredients,
            },
          });
          if (!deduction.adjusted) conflict('Stock receipt already exists without the sale.');
        } catch (error) {
          if (error instanceof InventoryStockError) throw new SalesError(error.code, error.message);
          throw error;
        }
      }


      if (!registered && p.savedRecipeId !== null) {
        const recipe = await tx.get(
          `cafes/${actor.cafeId}/saved_recipes/${p.savedRecipeId}`
        );

        if (!record(recipe) ||
            recipe.cafeId !== actor.cafeId ||
            recipe.isArchived !== false) {
          missing();
        }
      }

      if (!registered && p.photoId !== null &&
          validatePhoto(p.photoId) !== true) {
        fail('Unknown recipe photo.');
      }

      const menuSnapshot = {
        type: 'menu_identity',
        schemaVersion: 1,
        cafeId: actor.cafeId,
        menuId: proposedMenuId,
        menuName: p.menuName,
        savedRecipeId: p.savedRecipeId,
        photoId: p.photoId,
        updatedBy: actor.uid,
        updatedAt: timestamp(),
      };

      const event = {
        schemaVersion: 1,
        type: 'sale',
        ...identity,
        cafeId: actor.cafeId,
        actorUid: actor.uid,
        membershipGeneration: actor.generation,
        menuId: proposedMenuId,
        menuName: snapshot.menuName,
        savedRecipeId: snapshot.savedRecipeId,
        photoId: snapshot.photoId,
        quantity: p.quantity,
        unitPriceSen: p.unitPriceSen,
        unitCostSen,
        revenueSen: p.revenueSen,
        grossProfitSen: unitCostSen === null ? null : p.revenueSen - p.quantity * unitCostSen,
        businessDate: p.businessDate,
        createdAt: timestamp(),
      };

      // All reads complete before writes.
      if (menu == null) {
        tx.create(
          menuPath(actor.cafeId, proposedMenuId),
          {...menuSnapshot, createdAt: timestamp()}
        );
      } else if (!registered) {
        tx.update(
          menuPath(actor.cafeId, proposedMenuId),
          menuSnapshot
        );
      }

      writeHistoricalGuard(tx, guard, actor.cafeId, guard.periods, timestamp);
      tx.create(path, event);
      publishRevision();

      return publicEvent(event, false, actor.role === 'owner');
    });
  }

  function correctionInput(data) {
    const {episode, payload} = mutationEpisode(data, SalesError);

    if (Object.keys(payload).some(key =>
      !['idempotencyKey', 'originalEventId', 'reason'].includes(key)
    )) fail('Unexpected correction field.');

    if (typeof payload.idempotencyKey !== 'string' ||
        !/^[A-Za-z0-9_-]{16,128}$/.test(payload.idempotencyKey)) {
      fail('Invalid idempotency key.');
    }

    if (typeof payload.originalEventId !== 'string' ||
        !/^[a-f0-9]{64}$/.test(payload.originalEventId)) {
      fail('Invalid original sale.');
    }

    return {
      episode,
      payload: {
        idempotencyKey: payload.idempotencyKey,
        originalEventId: payload.originalEventId,
        reason: text(payload.reason, 240, 'correction reason'),
      },
    };
  }

  function correctionIdentity(actor, p) {
    return {
      eventId: hash([
        'sales-reversal-v1',
        actor.cafeId,
        actor.uid,
        actor.generation,
        p.idempotencyKey,
      ]),
      payloadHash: hash([
        'sales-reversal-v1',
        actor.cafeId,
        actor.uid,
        actor.generation,
        p,
      ]),
    };
  }

  async function reverseSale(uid, data) {
    const {episode, payload: p} = correctionInput(data);

    return store.runTransaction(async tx => {
      const actor = await authorizeSalesTransaction(tx, uid, episode, true);
      const identity = correctionIdentity(actor, p);
      const path = eventPath(actor.cafeId, identity.eventId);

      const existing = await tx.get(path);

      if (existing != null) {
        return publicEvent(
          assertReplay(existing, identity), true, actor.role === 'owner'
        );
      }

      const original = await tx.get(
        eventPath(actor.cafeId, p.originalEventId)
      );

      if (!record(original) ||
          original.type !== 'sale' ||
          original.cafeId !== actor.cafeId ||
          original.eventId !== p.originalEventId) missing();

      const lockPath = eventPath(
        actor.cafeId, `reversed_${p.originalEventId}`
      );

      if (await tx.get(lockPath) != null) {
        conflict('Sale already reversed.');
      }

      const reversal = {
        schemaVersion: 1,
        type: 'reversal',
        ...identity,
        cafeId: actor.cafeId,
        actorUid: actor.uid,
        membershipGeneration: actor.generation,
        originalEventId: original.eventId,
        menuId: original.menuId,
        menuName: original.menuName,
        savedRecipeId: original.savedRecipeId,
        photoId: original.photoId,
        quantity: -original.quantity,
        unitPriceSen: original.unitPriceSen,
        unitCostSen: original.unitCostSen,
        revenueSen: -original.revenueSen,
        grossProfitSen: original.grossProfitSen === null
          ? null
          : -original.grossProfitSen,
        businessDate: original.businessDate,
        reason: p.reason,
        createdAt: timestamp(),
      };

      const publishRevision = await prepareWorkspaceRevision(tx, actor.cafeId, {sales: true});
      tx.create(path, reversal);
      publishRevision();

      tx.create(lockPath, {
        schemaVersion: 1,
        type: 'reversal_marker',
        cafeId: actor.cafeId,
        originalEventId: original.eventId,
        reversalEventId: reversal.eventId,
        createdAt: timestamp(),
      });

      return publicEvent(reversal);
    });
  }

  async function status(uid, operation, data) {
    if (!['record', 'correct'].includes(operation)) {
      fail('Invalid sales operation.');
    }

    const validated = operation === 'record'
      ? validateRecord(data, now())
      : correctionInput(data);

    return store.runTransaction(async tx => {
      const actor = await authorizeSalesTransaction(
        tx, uid, validated.episode, operation === 'correct'
      );

      const identity = operation === 'record'
        ? operationIdentity(actor, validated)
        : correctionIdentity(actor, validated.payload);

      const existing = await tx.get(
        eventPath(actor.cafeId, identity.eventId)
      );

      if (existing == null) {
        return {schemaVersion: 1, status: 'unknown'};
      }

      return {
        schemaVersion: 1,
        status: 'committed',
        result: publicEvent(
          assertReplay(existing, identity), true, actor.role === 'owner'
        ),
      };
    });
  }

  return Object.freeze({
    recordSale,
    reverseSale,
    status,
    mutateMenu,
    readMenu,
    menuPhoto,
  });
}

async function authorizeSalesTransaction(tx, uid, episode, ownerOnly = false) {
  const denied = () => { throw new SalesError('permission-denied', 'Access denied.'); };
  if (!validId(uid)) denied();

  const cafeId = episode.expectedCafeId;

  const mapping = await tx.get(
    `user_cafe_memberships/${uid}`
  );

  if (!record(mapping) || mapping.cafeId !== cafeId) denied();

  const cafe = await tx.get(`cafes/${cafeId}`);

  if (!record(cafe) || !validId(cafe.ownerUid)) denied();

  const member = await tx.get(
    `cafes/${cafeId}/members/${uid}`
  );

  const ownerMapping = uid === cafe.ownerUid
    ? mapping
    : await tx.get(
        `user_cafe_memberships/${cafe.ownerUid}`
      );

  const ownerMember = uid === cafe.ownerUid
    ? member
    : await tx.get(
        `cafes/${cafeId}/members/${cafe.ownerUid}`
      );

  return authorizeSales({
    uid, cafeId, cafe, mapping, member,
    ownerMapping, ownerMember, episode, ownerOnly,
  });
}

function publicEvent(event, replayed = false, includeFinancials = true) {
  return {
    schemaVersion: 1,
    eventId: event.eventId,
    menuId: event.menuId,
    menuName: event.menuName,
    savedRecipeId: event.savedRecipeId,
    photoId: event.photoId,
    quantity: event.quantity,
    unitPriceSen: event.unitPriceSen,
    unitCostSen: includeFinancials ? event.unitCostSen : null,
    revenueSen: event.revenueSen,
    grossProfitSen: includeFinancials ? event.grossProfitSen : null,
    businessDate: event.businessDate,
    type: event.type,
    originalEventId: event.originalEventId ?? null,
    replayed,
  };
}

module.exports.createSalesService = createSalesService;
module.exports.authorizeSalesTransaction = authorizeSalesTransaction;
module.exports.publicEvent = publicEvent;
module.exports.publicMenu = publicMenu;
module.exports.menuConfiguration = menuConfiguration;
module.exports.historicalPeriod = historicalPeriod;
module.exports.validateHistoricalSale = validateHistoricalSale;
module.exports.importHistoricalSale = importHistoricalSale;
module.exports.historicalSaleId = historicalSaleId;

module.exports.inspectHistoricalSales = inspectHistoricalSales;

module.exports.readDatasetDocuments = readDatasetDocuments;
