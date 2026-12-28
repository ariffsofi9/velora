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
const importPreflight = '/dataset-import/preflight';
const exportRead = '/dataset-export/read';
// Match the shared authenticated JSON request ceiling.
const maxImportBytes = 64 * 1024;
const maxImportRows = 500;
// One bounded Firestore batch per graph read category.
const maxMixedRows = 100;
const compactBounds = Object.freeze({catalog: 120, sales: 445, rows: 565,
  links: 228, references: 120, decodedBytes: 128 * 1024});
const encoder = new TextEncoder();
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
  exactFields(manifest, ['ingredients', 'menus'], ['sourceIdentity']);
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

function datasetSourceIdentity(manifest, rows) {
  let identity;
  if (Object.hasOwn(manifest, 'sourceIdentity')) {
    const {sourceIdentity} = manifest;
    exactFields(sourceIdentity, ['namespace', 'rows']);
    const {namespace, rows: entries} = sourceIdentity;
    if (typeof namespace !== 'string' || !/^[a-z0-9][a-z0-9._-]{0,63}$/.test(namespace) ||
        !Array.isArray(entries) || entries.length !== rows.length) importError();
    const ids = new Map();
    const keys = new Set(rows.map(row => row.key));
    const seen = new Set();
    for (const entry of entries) {
      exactFields(entry, ['row', 'externalId']);
      const {row, externalId} = entry;
      if (!keys.has(row) || ids.has(row) || typeof externalId !== 'string' ||
          !/^[A-Za-z0-9][A-Za-z0-9._:-]{0,99}$/.test(externalId)) importError();
      const key = row.split(':', 1)[0] + ':' + externalId;
      if (seen.has(key)) importError('dataset-identity-conflict');
      seen.add(key);
      ids.set(row, externalId);
    }
    identity = {namespace, ids};
  }
  return identity;
}

function catalogDatasetId(rows, identity) {
  return digest(identity
    ? ['dataset-source-v1', identity.namespace, rows.map(row => [row, identity.ids.get(row.key)])]
    : ['dataset-v1', rows]);
}

function datasetRowIdentity(datasetId, key, episode, uid) {
  const rowId = digest(['dataset-row-v1', datasetId, key]);
  return {rowId, operationKey: digest(['dataset-operation-v1', rowId, episode, uid])};
}

function sourceBinding(cafeId, identity, selected) {
  const kind = selected.key.startsWith('ingredient:') ? 'ingredient' : 'menu';
  const identityBinding = identity && {schemaVersion: 1, cafeId, kind,
    namespace: identity.namespace, externalId: identity.ids.get(selected.key)};
  const identityPath = identityBinding &&
    `cafes/${cafeId}/dataset_source_records/${digest([identityBinding.namespace, kind, identityBinding.externalId])}`;
  const fingerprint = identityBinding && digest(kind === 'ingredient' ? selected.config : {
    ...selected.config,
    ingredientRequirements: selected.config.ingredientRequirements.map(link =>
      [link.itemId ? 'canonical' : 'source', link.itemId ?? identity.ids.get(link.key),
        link.unit, link.quantity]).sort((a, b) => byKey({key: JSON.stringify(a)}, {key: JSON.stringify(b)})),
  });
  return {identityBinding, identityPath, fingerprint, kind};
}

async function readSourceBinding(tx, cafeId, identity, selected) {
  const binding = sourceBinding(cafeId, identity, selected);
  const priorIdentity = binding.identityPath ? await tx.get(binding.identityPath) : null;
  return {...binding, priorIdentity: validateSourceBinding(binding, priorIdentity)};
}

function validateSourceBinding({identityBinding}, priorIdentity) {
  if (priorIdentity && (Object.entries(identityBinding).some(([key, value]) => priorIdentity[key] !== value) ||
      !/^[a-f0-9]{64}$/.test(priorIdentity.fingerprint ?? ''))) importError('dataset-identity-conflict');
  return priorIdentity;
}

function compactTuple(value, size) {
  if (!Array.isArray(value) || value.length !== size) importError();
  return value;
}

function decodeCompactManifest(wire) {
  exactFields(wire, ['v', 'n', 'i', 'm', 'p', 's']);
  if (wire.v !== 1 || !Array.isArray(wire.i) || !Array.isArray(wire.m) ||
      !Array.isArray(wire.s) || wire.i.length + wire.m.length > compactBounds.catalog ||
      wire.s.length > compactBounds.sales) importError();
  const sourceRows = [];
  const ingredients = wire.i.map(value => {
    const [name, category, quantity, unit, expiryDate, externalId, purchaseCost, imageUrl] =
      compactTuple(value, 8);
    if (typeof name !== 'string') importError();
    sourceRows.push({row: 'ingredient:' + name, externalId});
    return {name, category, quantity, unit, expiryDate,
      ...(purchaseCost === null ? {} : {purchaseCost}), ...(imageUrl === null ? {} : {imageUrl})};
  });
  let linkCount = 0;
  const menus = wire.m.map(value => {
    const [menuName, servingYield, sellingPriceSen, sellingPriceBasis, categoryId,
      links, externalId, photoId] = compactTuple(value, 8);
    if (typeof menuName !== 'string' || !Array.isArray(links) || !links.length || links.length > 10 ||
        (linkCount += links.length) > compactBounds.links) importError();
    sourceRows.push({row: 'menu:' + menuName, externalId});
    const ingredientRequirements = links.map(link => {
      if (link?.[0] === 0) {
        const [, ingredientName, quantity, unit] = compactTuple(link, 4);
        return {ingredientName, quantity, unit};
      }
      if (link?.[0] !== 1) importError();
      const [, itemId, itemName, itemUnit, quantity, unit] = compactTuple(link, 6);
      return {itemId, itemName, itemUnit, quantity, unit};
    });
    return {menuName, servingYield, sellingPriceSen, sellingPriceBasis, categoryId,
      ingredientRequirements, ...(photoId === null ? {} : {photoId})};
  });
  const period = wire.p === null ? null : compactTuple(wire.p, 3);
  const historicalSales = wire.s.map(value => {
    const [sourceId, businessDate, menuSourceId, menuId, quantity, unitPriceSen] = compactTuple(value, 6);
    if ((menuId === null) === (menuSourceId === null)) importError();
    return {sourceId, businessDate, quantity, unitPriceSen, ...(menuId === null ? {menuSourceId} : {menuId})};
  });
  const manifest = {catalog: {ingredients, menus, sourceIdentity: {namespace: wire.n, rows: sourceRows}},
    period: period === null ? null : {source: period[0], start: period[1], end: period[2]}, historicalSales};
  if (encoder.encode(JSON.stringify(manifest)).length > compactBounds.decodedBytes) importError();
  return manifest;
}

const decisionCode = Object.freeze({add: 'a', skip: 's', review: 'r'});

function mixedAdmissionResponse(datasetId, rows, compact) {
  return {schemaVersion: 1, datasetId, rows: compact
    ? rows.map(({row, decision, operationKey}) => [row, decisionCode[decision], operationKey])
    : rows};
}

function mixedGraph(wire, episode, uid, now) {
  const compact = wire != null && Object.hasOwn(wire, 'v');
  const manifest = compact ? decodeCompactManifest(wire) : wire;
  exactFields(manifest, ['catalog', 'period', 'historicalSales']);
  const {catalog, historicalSales} = manifest;
  if (!Array.isArray(historicalSales) || historicalSales.length > maxImportRows ||
      (!compact && !historicalSales.length) ||
      ((manifest.period !== null) !== (historicalSales.length > 0))) importError();
  const salesOnly = compact && catalog.ingredients.length === 0 && catalog.menus.length === 0;
  const rows = salesOnly ? [] : validatedImport(catalog);
  if ((!rows.length && !historicalSales.length) ||
      rows.length + historicalSales.length > (compact ? compactBounds.rows : maxMixedRows)) importError();
  if (salesOnly && (catalog.sourceIdentity.namespace !== '' || catalog.sourceIdentity.rows.length)) importError();
  const identity = salesOnly ? undefined : datasetSourceIdentity(catalog, rows);
  if (!salesOnly && !identity) importError();
  const menus = new Map(rows.filter(row => row.key.startsWith('menu:'))
    .map(row => [identity.ids.get(row.key), row.key]));
  const requestTime = now();
  const period = manifest.period === null ? null : sales.historicalPeriod(manifest.period, requestTime);
  const checkedDates = new Set();
  const salesRows = historicalSales.map(raw => {
    exactFields(raw, ['sourceId', 'businessDate', 'quantity', 'unitPriceSen'], ['menuId', 'menuSourceId']);
    const {menuSourceId, ...values} = raw;
    const prospective = Object.hasOwn(raw, 'menuSourceId');
    const dependency = prospective ? menus.get(menuSourceId) : undefined;
    if (prospective ? !dependency || Object.hasOwn(raw, 'menuId') : !Object.hasOwn(raw, 'menuId')) importError();
    const config = sales.validateHistoricalSale({...values,
      menuId: prospective ? 'dataset-menu-reference' : values.menuId}, period, requestTime, checkedDates);
    return {key: 'sale:' + config.sourceId, config, ...(dependency ? {dependency} : {})};
  }).sort(byKey);
  if (new Set(salesRows.map(row => row.key)).size !== salesRows.length) importError();
  const catalogId = catalogDatasetId(rows, identity);
  const datasetId = digest(['mixed-dataset-v1', episode, uid, catalogId, period, salesRows]);
  const ordered = [...rows, ...salesRows];
  const widest = ordered.reduce((length, row) =>
    Math.max(length, encoder.encode(JSON.stringify(row.key)).length), 0);
  const overhead = encoder.encode(JSON.stringify({...episode, manifest: wire, row: '',
    datasetId, operationKey: datasetId})).length - 2;
  if (overhead + widest > maxImportBytes) importError();
  if (compact) {
    // Decisions have identical wire widths. Check the full response before admitting any child.
    const response = mixedAdmissionResponse(datasetId, ordered.map(row =>
      ({row: row.key, decision: 'add', operationKey: datasetId})), true);
    if (encoder.encode(JSON.stringify(response)).length > maxImportBytes) importError();
  }
  return {rows, salesRows, ordered, period, identity, catalogId, datasetId, catalog, compact};
}

function requireDatasetItem(item, cafeId, unit, name) {
  if (!item || (item.cafeId !== undefined && item.cafeId !== cafeId) ||
      (item.schemaVersion !== undefined && item.schemaVersion !== 1) ||
      (item.lifecycleState ?? 'active') !== 'active' ||
      !Number.isSafeInteger(item.quantity) || item.quantity < 0 ||
      !inventoryStock.sameRecipeStockUnit(item.unit, unit) ||
      (name !== undefined && (typeof item.name !== 'string' ||
        item.name.trim().replace(/\s+/g, ' ') !== name))) importError('failed-precondition');
}

function requireDatasetMenu(menu, cafeId, id) {
  if (!menu || menu.cafeId !== cafeId || menu.type !== 'menu_identity' ||
      menu.schemaVersion !== 2 || menu.menuId !== id ||
      typeof menu.menuName !== 'string' || !menu.menuName.trim()) importError('failed-precondition');
}

function mixedOperationKey(graph, row, episode, uid) {
  const root = row.key.startsWith('sale:') ? graph.datasetId : graph.catalogId;
  return datasetRowIdentity(root, row.key, episode, uid).operationKey;
}

async function inspectMixedGraph(tx, actor, graph, episode) {
  const {cafeId, uid} = actor;
  const base = `cafes/${cafeId}`;
  const sources = graph.rows.map(row => sourceBinding(cafeId, graph.identity, row));
  const records = await sales.readDatasetDocuments(tx, sources.map(source => source.identityPath));
  const bound = new Map();
  const decisions = new Map();
  const targets = new Set();
  for (const [index, row] of graph.rows.entries()) {
    const source = sources[index];
    const prior = validateSourceBinding(source, records[index]);
    const decision = !prior ? 'add' : prior.fingerprint === source.fingerprint ? 'skip' : 'review';
    decisions.set(row.key, decision);
    if (prior) {
      const id = importItemId(prior.createdId);
      const path = source.kind === 'ingredient' ? `inventory/${id}` : `sales_events/menu_${id}`;
      if (targets.has(path)) importError('dataset-identity-conflict');
      targets.add(path);
      bound.set(row.key, id);
    }
  }
  for (const row of graph.rows) {
    for (const link of row.config.ingredientRequirements ?? []) {
      if (link.itemId) targets.add(`inventory/${link.itemId}`);
    }
  }
  for (const row of graph.salesRows) {
    if (!row.dependency) targets.add(`sales_events/menu_${row.config.menuId}`);
  }
  if (targets.size > (graph.compact ? compactBounds.references : maxMixedRows)) importError();
  const paths = [...targets];
  const documents = await sales.readDatasetDocuments(tx, paths.map(path => `${base}/${path}`));
  const canonical = new Map(paths.map((path, index) => [path, documents[index]]));
  const rowsByKey = new Map(graph.rows.map(row => [row.key, row]));
  for (const row of graph.rows) {
    const id = bound.get(row.key);
    if (row.key.startsWith('ingredient:')) {
      if (id) requireDatasetItem(canonical.get(`inventory/${id}`), cafeId,
        decisions.get(row.key) === 'review' ? canonical.get(`inventory/${id}`)?.unit : row.config.unit);
      continue;
    }
    if (id) requireDatasetMenu(canonical.get(`sales_events/menu_${id}`), cafeId, id);
    const linked = new Set();
    for (const link of row.config.ingredientRequirements) {
      const itemId = link.itemId ?? bound.get(link.key);
      const identity = itemId ? `canonical:${itemId}` : link.key;
      if (linked.has(identity)) importError();
      linked.add(identity);
      if (itemId) {
        const item = canonical.get(`inventory/${itemId}`);
        if (!link.itemId && decisions.get(link.key) === 'review') continue;
        requireDatasetItem(item, cafeId, link.unit, link.itemName);
        if (link.itemId && !inventoryStock.sameRecipeStockUnit(item.unit, link.itemUnit)) importError();
      } else if (!inventoryStock.sameRecipeStockUnit(rowsByKey.get(link.key)?.config.unit, link.unit)) {
        importError();
      }
    }
  }
  const historical = graph.salesRows.map(row => {
    if (!row.dependency) requireDatasetMenu(canonical.get(`sales_events/menu_${row.config.menuId}`), cafeId, row.config.menuId);
    return row.dependency ? {...row.config, menuId: bound.get(row.dependency) ?? null} : row.config;
  });
  const receipts = graph.period ? await sales.inspectHistoricalSales(tx, cafeId, graph.period, historical) : [];
  graph.salesRows.forEach((row, index) => decisions.set(row.key, receipts[index] ? 'skip' : 'add'));
  return graph.ordered.map(row => ({row: row.key, decision: decisions.get(row.key),
    operationKey: mixedOperationKey(graph, row, episode, uid)}));
}

async function mixedDatasetOperation({auth, data}, {store, timestamp, now, preflight, observe}) {
  const {episode, payload} = episodes.mutationEpisode(data, sales.SalesError);
  exactFields(payload, preflight ? ['manifest'] : ['manifest', 'row', 'datasetId', 'operationKey']);
  const graph = mixedGraph(payload.manifest, episode, auth.uid, now);
  const row = preflight ? undefined : graph.ordered.find(entry => entry.key === payload.row);
  if (!preflight && (!row || payload.datasetId !== graph.datasetId ||
      payload.operationKey !== mixedOperationKey(graph, row, episode, auth.uid))) importError('failed-precondition');
  return store.runTransaction(async tx => {
    const actor = await sales.authorizeSalesTransaction(tx, auth.uid, episode, true);
    if (preflight || !observe) {
      const rows = await inspectMixedGraph(tx, actor, graph, episode);
      if (preflight) return mixedAdmissionResponse(graph.datasetId, rows, graph.compact);
      if (rows.some(entry => entry.decision === 'review')) importError('dataset-review-required');
    }
    const originalCatalogRow = (key, observation) => datasetOperation({auth, data: {
      ...episode, manifest: graph.catalog, row: key,
      ...(observation ? {} : {datasetId: graph.catalogId,
        operationKey: datasetRowIdentity(graph.catalogId, key, episode, auth.uid).operationKey}),
    }}, {store: {...store, runTransaction: callback => callback(tx)}, timestamp, now, observe: observation});
    if (!row.key.startsWith('sale:')) {
      return {...await originalCatalogRow(row.key, observe), datasetId: graph.datasetId};
    }
    const response = {schemaVersion: 1, datasetId: graph.datasetId,
      operationKey: payload.operationKey, kind: 'sale'};
    let config = row.config;
    if (row.dependency) {
      const menu = await originalCatalogRow(row.dependency, true);
      if (menu.status !== 'committed') return {...response, status: observe ? 'unknown' : 'blocked-dependency'};
      config = {...config, menuId: menu.createdId};
    }
    const id = await sales.importHistoricalSale(tx, actor, graph.period, config, {timestamp, observe});
    return {...response, status: id ? 'committed' : 'unknown', ...(id ? {createdId: id} : {})};
  });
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
  const identity = !period ? datasetSourceIdentity(payload.manifest, rows) : undefined;
  const datasetId = period ? digest(['historical-dataset-v1', period, rows]) : catalogDatasetId(rows, identity);
  const {rowId, operationKey} = datasetRowIdentity(datasetId, selected.key, episode, auth.uid);
  const payloadHash = digest(selected.config);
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

    const {identityBinding, identityPath, fingerprint, priorIdentity} =
      await readSourceBinding(tx, cafeId, identity, selected);
    if (priorIdentity && priorIdentity.fingerprint !== fingerprint) importError('dataset-review-required');

    // The domain callbacks join the enclosing transaction. No durable claim
    // exists without the corresponding domain writes and committed outcome.
    const atomicStore = {...store, runTransaction: callback => callback(tx)};
    let config = selected.config;
    let createdId;
    if (priorIdentity) {
      createdId = importItemId(priorIdentity.createdId);
      const path = kind === 'ingredient' ? `inventory/${createdId}` : `sales_events/menu_${createdId}`;
      const target = await tx.get(`cafes/${cafeId}/${path}`);
      if (!target || target.cafeId !== cafeId ||
          (kind === 'menu' && (target.type !== 'menu_identity' || target.menuId !== createdId))) {
        importError('dataset-identity-conflict');
      }
    } else if (kind === 'ingredient') {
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
    if (identityPath && !priorIdentity) {
      tx.create(identityPath, {...identityBinding, fingerprint, createdId,
        originalPayload: JSON.stringify(selected.config), createdAt: timestamp()});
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

export const menuReadRoutes = Object.freeze([...menuReads.map(menuRoute), menuRoute('status'), photoRead, importStatus, importPreflight, exportRead]);
export const menuRoutes = Object.freeze([...menuReadRoutes, ...menuWrites.map(menuRoute), photoWrite, photoReconcile, importRow]);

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
    if (realWorker && (path === importRow || path === importStatus || path === importPreflight)) {
      return createAuthenticatedJsonHttp({
        ...common, verifyIdentity, maxRequestBytes: maxImportBytes,
        domainErrorTypes: [...common.domainErrorTypes, inventoryCreate.InventoryCreationError],
        routes: new Map([[path, input => {
          const options = {store: guardedStore, timestamp, now, observe: path === importStatus,
            preflight: path === importPreflight};
          return options.preflight || Object.hasOwn(input.data?.manifest ?? {}, 'catalog') ||
            Object.hasOwn(input.data?.manifest ?? {}, 'v')
            ? mixedDatasetOperation(input, options)
            : datasetOperation(input, options);
        }]]),
      })(request);
    }
    return createAuthenticatedJsonHttp({
      ...common,
      verifyIdentity,
      ...(path === photoWrite ? {maxRequestBytes: 48 * 1024} : {}),
      routes,
    })(request);
  };
}
