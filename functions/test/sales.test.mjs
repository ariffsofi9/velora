import test from 'node:test';
import assert from 'node:assert/strict';
import sales from '../src/sales.js';

const {
  validateRecord,
  authorizeSales,
  operationIdentity,
  newMenuId,
  assertReplay,
} = sales;

const now = Date.parse('2026-12-23T00:00:00Z');

const input = {
  expectedCafeId: 'cafe-a',
  expectedMembershipGeneration: 7,
  idempotencyKey: 'sales-operation-0001',
  menuName: 'Chicken Rice',
  quantity: 3,
  unitPriceSen: 850,
  businessDate: '2026-12-23',
};

const valid = patch =>
  validateRecord({...input, ...patch}, now);

function membership(uid, role, cafeId = 'cafe-a') {
  return {
    uid,
    role,
    cafeId,
    status: 'active',
    schemaVersion: 1,
    membershipGeneration: 7,
  };
}

function context(role = 'staff') {
  const uid = role === 'owner' ? 'owner-a' : 'staff-a';
  const member = membership(uid, role);
  const owner = membership('owner-a', 'owner');

  return {
    uid,
    cafeId: 'cafe-a',
    cafe: {ownerUid: 'owner-a'},
    mapping: {...member},
    member,
    ownerMapping: {...owner},
    ownerMember: owner,
    episode: valid().episode,
  };
}

test('sales use exact integer MYR sen', () => {
  const result = valid({unitCostSen: 400}).payload;
  assert.equal(result.revenueSen, 2550);
  assert.equal(result.grossProfitSen, 1350);
});

test('unknown cost is not zero cost', () => {
  assert.equal(valid().payload.grossProfitSen, null);
  assert.equal(valid({unitCostSen: 0}).payload.grossProfitSen, 2550);
});

test('negative gross profit is preserved', () => {
  assert.equal(valid({unitCostSen: 900}).payload.grossProfitSen, -150);
});

for (const quantity of [0, -1, 1.5, '3', Infinity]) {
  test(`reject invalid quantity ${quantity}`, () => {
    assert.throws(() => valid({quantity}), {
      code: 'invalid-argument',
    });
  });
}

for (const date of [
  '2026-02-30',
  '2026-13-01',
  '2026-12-24',
  '23/12/2026',
]) {
  test(`reject invalid or future date ${date}`, () => {
    assert.throws(() => valid({businessDate: date}), {
      code: 'invalid-argument',
    });
  });
}

test('Malaysia calendar rollover', () => {
  const result = validateRecord({
    ...input,
    businessDate: '2026-12-24',
  }, Date.parse('2026-12-23T16:00:00Z'));

  assert.equal(result.payload.businessDate, '2026-12-24');
});

for (const patch of [
  {actorUid: 'owner-a'},
  {cafeId: 'cafe-b'},
  {revenueSen: 999},
  {grossProfitSen: 999},
  {createdAt: 'fake'},
  {menuId: '../other'},
  {photoId: 'https://example.invalid/photo'},
  {unitPriceSen: -1},
  {unitCostSen: 1.5},
  {menuName: ' '},
]) {
  test(`reject invalid field ${Object.keys(patch)[0]}`, () => {
    assert.throws(() => valid(patch), {
      code: 'invalid-argument',
    });
  });
}

test('both active roles can record sales', () => {
  assert.equal(authorizeSales(context()).role, 'staff');
  assert.equal(authorizeSales(context('owner')).role, 'owner');
});

test('Owner-only permission denies Staff', () => {
  assert.throws(() => authorizeSales({
    ...context(),
    ownerOnly: true,
  }), {code: 'permission-denied'});

  assert.equal(authorizeSales({
    ...context('owner'),
    ownerOnly: true,
  }).role, 'owner');
});

test('revoked membership is denied', () => {
  const c = context();
  c.member.status = 'removed';

  assert.throws(() => authorizeSales(c), {
    code: 'permission-denied',
  });
});

test('cross-workspace membership is denied', () => {
  const c = context();
  c.mapping.cafeId = 'cafe-b';

  assert.throws(() => authorizeSales(c), {
    code: 'permission-denied',
  });
});

test('invalid owner pair is denied', () => {
  const c = context();
  c.ownerMember.status = 'removed';

  assert.throws(() => authorizeSales(c), {
    code: 'permission-denied',
  });
});

test('stale membership generation is denied', () => {
  const c = context();
  c.episode = {
    ...c.episode,
    expectedMembershipGeneration: 6,
  };

  assert.throws(() => authorizeSales(c), {
    code: 'aborted',
  });
});

test('stable operation identity and replay', () => {
  const actor = authorizeSales(context());
  const first = operationIdentity(actor, valid());
  const replay = operationIdentity(actor, valid());

  assert.deepEqual(first, replay);
  assert.deepEqual(assertReplay(first, replay), first);
});

test('same key with changed payload conflicts', () => {
  const actor = authorizeSales(context());
  const first = operationIdentity(actor, valid());
  const changed = operationIdentity(
    actor, valid({quantity: 5})
  );

  assert.equal(first.eventId, changed.eventId);
  assert.notEqual(first.payloadHash, changed.payloadHash);

  assert.throws(() => assertReplay(first, changed), {
    code: 'aborted',
  });
});

test('operation identity isolates actor and workspace', () => {
  const actor = authorizeSales(context());
  const first = operationIdentity(actor, valid());

  assert.notEqual(first.eventId, operationIdentity({
    ...actor, uid: 'other',
  }, valid()).eventId);

  assert.notEqual(first.eventId, operationIdentity({
    ...actor, cafeId: 'cafe-b',
  }, valid()).eventId);
});

test('menu photo is independent from stable menu ID', () => {
  const menuId = newMenuId();
  const a = valid({menuId, photoId: 'photo-a'});
  const b = valid({menuId, photoId: 'photo-b'});

  assert.equal(a.payload.menuId, b.payload.menuId);
  assert.notEqual(a.payload.photoId, b.payload.photoId);
  assert.notEqual(newMenuId(), menuId);
});

function ledgerFixture() {
  const records = new Map();
  let writeCount = 0;
  let loseCommit = false;

  const copy = value => structuredClone(value);

  for (const role of ['owner', 'staff']) {
    const uid = `${role}-a`;
    const member = membership(uid, role);

    records.set(`user_cafe_memberships/${uid}`, copy(member));
    records.set(`cafes/cafe-a/members/${uid}`, copy(member));
  }

  records.set('cafes/cafe-a', {ownerUid: 'owner-a'});

  records.set('cafes/cafe-a/inventory/rice', {
    quantity: 20,
    unit: 'kg',
  });

  records.set('cafes/cafe-a/saved_recipes/recipe-a', {
    cafeId: 'cafe-a',
    isArchived: false,
  });

  const store = {
    async runTransaction(callback) {
      const writes = [];
      let writing = false;

      const result = await callback({
        async get(path) {
          assert.equal(writing, false, 'Read after write');
          return records.has(path)
            ? copy(records.get(path))
            : null;
        },
        async getMany(paths) {
          assert.equal(writing, false, 'Read after write');
          return paths.map(path => copy(records.get(path)));
        },
        create(path, value) {
          writing = true;
          assert.ok(!records.has(path));
          writes.push([path, copy(value)]);
        },
        update(path, value) {
          writing = true;
          assert.ok(records.has(path));
          writes.push([
            path,
            {...records.get(path), ...copy(value)},
          ]);
        },
      });

      const guardPath = 'cafes/cafe-a/dataset_imports/historical-periods-v1';
      const paths = new Set();
      for (const [path, value] of writes) {
        assert.ok(!paths.has(path), 'Duplicate transaction write');
        paths.add(path);
        if (path === guardPath) {
          assert.deepEqual(value, {
            schemaVersion: 1,
            cafeId: 'cafe-a',
            periods: records.get(guardPath)?.periods ?? [],
            updatedAt: new Date(now),
          });
        } else {
          assert.match(path, /^cafes\/cafe-a\/sales_events\/[^/]+$/);
        }
      }

      for (const [path, value] of writes) {
        records.set(path, value);
        writeCount++;
      }

      if (loseCommit && writes.length) {
        loseCommit = false;
        throw Error('Synthetic lost acknowledgement');
      }

      return result;
    },
  };

  const service = sales.createSalesService({
    store,
    timestamp: () => new Date(now),
    now: () => now,
    validatePhoto: id => ['photo-a', 'photo-b'].includes(id),
  });

  return {
    service,
    records,
    writes: () => writeCount,
    loseNextCommit: () => { loseCommit = true; },
  };
}

const saleInput = patch => ({
  ...input,
  unitCostSen: 400,
  photoId: 'photo-a',
  ...patch,
});

const reversalInput = (eventId, patch = {}) => ({
  expectedCafeId: 'cafe-a',
  expectedMembershipGeneration: 7,
  idempotencyKey: 'reverse-operation-0001',
  originalEventId: eventId,
  reason: 'Incorrect sale entry',
  ...patch,
});

test('transactional Staff sale records menu and event', async () => {
  const f = ledgerFixture();
  const result = await f.service.recordSale('staff-a', saleInput());

  assert.equal(result.type, 'sale');
  assert.deepEqual(f.records.get('cafes/cafe-a/dataset_imports/historical-periods-v1').periods, []);
  assert.equal(result.revenueSen, 2550);
  assert.equal(result.unitCostSen, null);
  assert.equal(result.grossProfitSen, null);
  assert.equal(f.records.get(`cafes/cafe-a/sales_events/${result.eventId}`).grossProfitSen, 1350);
  assert.equal(f.writes(), 3);
  assert.equal(f.records.get('cafes/cafe-a/inventory/rice').quantity, 20);
});

test('transactional replay never duplicates a sale', async () => {
  const f = ledgerFixture();
  const first = await f.service.recordSale('staff-a', saleInput());
  const replay = await f.service.recordSale('staff-a', saleInput());

  assert.equal(replay.eventId, first.eventId);
  assert.equal(replay.menuId, first.menuId);
  assert.equal(replay.replayed, true);
  assert.equal(f.writes(), 3);
});

test('changed payload cannot reuse operation key', async () => {
  const f = ledgerFixture();
  await f.service.recordSale('staff-a', saleInput());

  await assert.rejects(
    f.service.recordSale('staff-a', saleInput({quantity: 9})),
    {code: 'aborted'}
  );

  assert.equal(f.writes(), 3);
});

test('menu photo changes preserve historical snapshots', async () => {
  const f = ledgerFixture();
  const first = await f.service.recordSale('staff-a', saleInput());

  const second = await f.service.recordSale('owner-a', saleInput({
    menuId: first.menuId,
    photoId: 'photo-b',
    idempotencyKey: 'sales-operation-0002',
  }));

  assert.equal(first.menuId, second.menuId);
  assert.equal(second.photoId, 'photo-b');

  const old = f.records.get(
    `cafes/cafe-a/sales_events/${first.eventId}`
  );

  assert.equal(old.photoId, 'photo-a');
});

test('unknown workspace menu is rejected', async () => {
  const f = ledgerFixture();

  await assert.rejects(
    f.service.recordSale('staff-a', saleInput({menuId: 'unknown'})),
    {code: 'not-found'}
  );

  assert.equal(f.writes(), 0);
});

test('unknown photo cannot be associated', async () => {
  const f = ledgerFixture();

  await assert.rejects(
    f.service.recordSale('staff-a', saleInput({photoId: 'unknown'})),
    {code: 'invalid-argument'}
  );

  assert.equal(f.writes(), 0);
});

test('saved recipe association is workspace scoped', async () => {
  const f = ledgerFixture();

  const result = await f.service.recordSale('staff-a', saleInput({
    savedRecipeId: 'recipe-a',
  }));

  assert.equal(result.savedRecipeId, 'recipe-a');

  await assert.rejects(
    f.service.recordSale('staff-a', saleInput({
      savedRecipeId: 'foreign-recipe',
      idempotencyKey: 'sales-operation-0002',
    })),
    {code: 'not-found'}
  );
});

test('Staff cannot reverse a sale', async () => {
  const f = ledgerFixture();
  const first = await f.service.recordSale('staff-a', saleInput());

  await assert.rejects(
    f.service.reverseSale('staff-a', reversalInput(first.eventId)),
    {code: 'permission-denied'}
  );

  assert.equal(f.writes(), 3);
});

test('Owner reversal preserves original event and negates totals', async () => {
  const f = ledgerFixture();
  const first = await f.service.recordSale('staff-a', saleInput());

  const originalPath = `cafes/cafe-a/sales_events/${first.eventId}`;
  const original = structuredClone(f.records.get(originalPath));

  const reversal = await f.service.reverseSale(
    'owner-a', reversalInput(first.eventId)
  );

  assert.equal(reversal.quantity, -first.quantity);
  assert.equal(reversal.revenueSen, -first.revenueSen);
  assert.equal(reversal.grossProfitSen, -original.grossProfitSen);
  assert.deepEqual(f.records.get(originalPath), original);
  assert.equal(f.writes(), 5);
});

test('double reversal is rejected without additional writes', async () => {
  const f = ledgerFixture();
  const first = await f.service.recordSale('staff-a', saleInput());

  const request = reversalInput(first.eventId);
  await f.service.reverseSale('owner-a', request);

  const replay = await f.service.reverseSale('owner-a', request);
  assert.equal(replay.replayed, true);

  await assert.rejects(
    f.service.reverseSale('owner-a', {
      ...request,
      idempotencyKey: 'reverse-operation-0002',
    }),
    {code: 'aborted'}
  );

  assert.equal(f.writes(), 5);
});

test('lost acknowledgement recovers original committed operation', async () => {
  const f = ledgerFixture();

  f.loseNextCommit();

  await assert.rejects(
    f.service.recordSale('staff-a', saleInput()),
    /Synthetic lost acknowledgement/
  );

  const observed = await f.service.status(
    'staff-a', 'record', saleInput()
  );

  assert.equal(observed.status, 'committed');
  assert.equal(observed.result.revenueSen, 2550);
  assert.equal(f.writes(), 3);
});

test('status does not create a missing sale', async () => {
  const f = ledgerFixture();

  assert.equal(
    (await f.service.status('staff-a', 'record', saleInput())).status,
    'unknown'
  );

  assert.equal(f.writes(), 0);
});

test('revoked membership blocks original-operation recovery', async () => {
  const f = ledgerFixture();

  await f.service.recordSale('staff-a', saleInput());

  f.records.get('cafes/cafe-a/members/staff-a').status = 'removed';

  await assert.rejects(
    f.service.status('staff-a', 'record', saleInput()),
    {code: 'permission-denied'}
  );

  assert.equal(f.writes(), 3);
});

test('cross-workspace request cannot dispatch writes', async () => {
  const f = ledgerFixture();

  await assert.rejects(
    f.service.recordSale('staff-a', saleInput({
      expectedCafeId: 'cafe-b',
    })),
    {code: 'permission-denied'}
  );

  assert.equal(f.writes(), 0);
});

test('unknown cost remains unknown after reversal', async () => {
  const f = ledgerFixture();

  const first = await f.service.recordSale('staff-a', saleInput({
    unitCostSen: null,
  }));

  const reversal = await f.service.reverseSale(
    'owner-a', reversalInput(first.eventId)
  );

  assert.equal(reversal.grossProfitSen, null);
});

import insights from '../src/insights.js';

const {monthlySales, monthRange} = insights;

function analyticsEvent(patch = {}) {
  return {
    schemaVersion: 1,
    cafeId: 'cafe-a',
    type: 'sale',
    eventId: 'event-a',
    menuId: 'menu-a',
    menuName: 'Chicken Rice',
    photoId: 'photo-a',
    savedRecipeId: null,
    quantity: 3,
    unitPriceSen: 850,
    unitCostSen: 400,
    revenueSen: 2550,
    grossProfitSen: 1350,
    businessDate: '2026-12-23',
    ...patch,
  };
}

const analyze = (events, patch = {}) => monthlySales({
  cafeId: 'cafe-a',
  month: '2026-12',
  complete: true,
  events,
  ...patch,
});

test('monthly analytics uses calendar month boundaries', () => {
  assert.equal(monthRange('2024-02').days, 29);
  assert.equal(monthRange('2026-02').days, 28);
  assert.equal(monthRange('2026-12').days, 31);

  assert.throws(() => monthRange('2026-13'), {
    code: 'invalid-argument',
  });
});

test('monthly totals preserve exact MYR sen', () => {
  const result = analyze([analyticsEvent()]);

  assert.equal(result.totals.quantity, 3);
  assert.equal(result.totals.revenueSen, 2550);
  assert.equal(result.totals.grossProfitSen, 1350);
});

test('monthly analytics excludes other months', () => {
  const result = analyze([
    analyticsEvent(),
    analyticsEvent({
      eventId: 'event-b',
      businessDate: '2026-11-30',
    }),
  ]);

  assert.equal(result.totals.quantity, 3);
});

test('unobserved days are not fabricated zero demand', () => {
  const result = analyze([analyticsEvent()]);

  assert.equal(result.daily.length, 31);
  assert.equal(result.daily[0].quantity, null);
  assert.equal(result.daily[0].status, 'unobserved');
  assert.equal(result.daily[22].quantity, 3);
});

test('empty ledger has no observed sales', () => {
  const result = analyze([]);

  assert.equal(result.hasRecordedSales, false);
  assert.equal(result.recordedMenuCount, 0);
  assert.equal(result.daily[0].quantity, null);
  assert.deepEqual(result.bestSelling, []);
});

test('missing cost prevents complete gross profit claim', () => {
  const result = analyze([
    analyticsEvent({
      unitCostSen: null,
      grossProfitSen: null,
    }),
  ]);

  assert.equal(result.totals.grossProfitSen, null);
  assert.equal(result.totals.unknownCostQuantity, 3);
});

test('negative gross profit is retained', () => {
  const result = analyze([
    analyticsEvent({
      unitCostSen: 900,
      grossProfitSen: -150,
    }),
  ]);

  assert.equal(result.totals.grossProfitSen, -150);
});

test('stable menu identity groups renamed menu snapshots', () => {
  const result = analyze([
    analyticsEvent(),
    analyticsEvent({
      eventId: 'event-b',
      menuName: 'Special Chicken Rice',
      photoId: 'photo-b',
      businessDate: '2026-12-24',
    }),
  ]);

  assert.equal(result.menus.length, 1);
  assert.equal(result.menus[0].quantity, 6);
  assert.equal(result.menus[0].photoId, 'photo-b');
});

test('menu ranking uses recorded quantities', () => {
  const result = analyze([
    analyticsEvent(),
    analyticsEvent({
      eventId: 'event-b',
      menuId: 'menu-b',
      menuName: 'Nasi Lemak',
      quantity: 1,
      revenueSen: 850,
      grossProfitSen: 450,
    }),
  ]);

  assert.equal(result.bestSelling[0].menuId, 'menu-a');
  assert.equal(result.slowMoving[0].menuId, 'menu-b');
});

test('partial coverage does not qualify rankings', () => {
  const result = analyze([analyticsEvent()], {
    complete: false,
  });

  assert.equal(result.coverage, 'partial');
  assert.equal(result.totals.grossProfitSen, null);
  assert.deepEqual(result.bestSelling, []);
  assert.deepEqual(result.slowMoving, []);
});

test('reversal removes original sale from effective totals', () => {
  const original = analyticsEvent();

  const reversal = analyticsEvent({
    type: 'reversal',
    eventId: 'reversal-a',
    originalEventId: original.eventId,
    quantity: -3,
    revenueSen: -2550,
    grossProfitSen: -1350,
  });

  const result = analyze([reversal, original]);

  assert.equal(result.totals.quantity, 0);
  assert.equal(result.totals.revenueSen, 0);
  assert.equal(result.menus.length, 0);
});

test('unmatched reversal cannot qualify analytics', () => {
  assert.throws(() => analyze([
    analyticsEvent({
      type: 'reversal',
      originalEventId: 'missing',
      quantity: -3,
      revenueSen: -2550,
      grossProfitSen: -1350,
    }),
  ]), {code: 'invalid-argument'});
});

test('duplicate event cannot inflate revenue', () => {
  assert.throws(() => analyze([
    analyticsEvent(),
    analyticsEvent(),
  ]), {code: 'invalid-argument'});
});

test('foreign workspace event is denied', () => {
  assert.throws(() => analyze([
    analyticsEvent({cafeId: 'cafe-b'}),
  ]), {code: 'permission-denied'});
});

test('ledger metadata is not counted as sales', () => {
  const result = analyze([
    analyticsEvent(),
    {cafeId: 'cafe-a', type: 'menu_identity'},
    {cafeId: 'cafe-a', type: 'reversal_marker'},
  ]);

  assert.equal(result.totals.quantity, 3);
});

test('tampered revenue is rejected', () => {
  assert.throws(() => analyze([
    analyticsEvent({revenueSen: 999999}),
  ]), {code: 'invalid-argument'});
});

test('forecast and promotion remain unqualified', () => {
  const result = analyze([analyticsEvent()]);

  assert.equal(result.demandForecast, null);
  assert.equal(result.promotionRecommendation, null);
});

const {
  monthlyInventory,
  normalizeMovementQuantity,
  malaysiaBusinessDate,
} = insights;

function inventoryMovement(patch = {}) {
  return {
    cafeId: 'cafe-a',
    movementId: 'movement-a',
    itemId: 'rice',
    direction: 'in',
    quantity: 2,
    unit: 'kg',
    createdAt: '2026-12-23T02:00:00Z',
    ...patch,
  };
}

const inventoryAnalysis = (movements, patch = {}) =>
  monthlyInventory({
    cafeId: 'cafe-a',
    month: '2026-12',
    movements,
    complete: true,
    ...patch,
  });

test('inventory normalizes compatible mass units', () => {
  const result = inventoryAnalysis([
    inventoryMovement(),
    inventoryMovement({
      movementId: 'movement-b',
      direction: 'out',
      quantity: 500,
      unit: 'g',
    }),
  ]);

  assert.equal(result.items[0].unit, 'g');
  assert.equal(result.items[0].totals.stockIn, 2000);
  assert.equal(result.items[0].totals.stockOut, 500);
});

test('inventory normalizes compatible volume units', () => {
  assert.deepEqual(normalizeMovementQuantity(1.5, 'L'), {
    dimension: 'volume',
    unit: 'ml',
    quantity: 1500,
  });
});

test('inventory preserves separate item dimensions', () => {
  const result = inventoryAnalysis([
    inventoryMovement(),
    inventoryMovement({
      movementId: 'movement-b',
      itemId: 'milk',
      quantity: 1,
      unit: 'L',
    }),
  ]);

  assert.equal(result.items.length, 2);
  assert.equal(result.items.find(i => i.itemId === 'milk').unit, 'ml');
  assert.equal(result.items.find(i => i.itemId === 'rice').unit, 'g');
});

test('inventory rejects incompatible units for same item', () => {
  assert.throws(() => inventoryAnalysis([
    inventoryMovement(),
    inventoryMovement({
      movementId: 'movement-b',
      unit: 'ml',
    }),
  ]), {code: 'invalid-argument'});
});

test('inventory rejects fractional pieces', () => {
  assert.throws(() => normalizeMovementQuantity(1.5, 'pcs'), {
    code: 'invalid-argument',
  });
});

test('inventory rejects unknown unit', () => {
  assert.throws(() => normalizeMovementQuantity(1, 'unknown'), {
    code: 'invalid-argument',
  });
});

test('inventory uses Malaysia month boundary', () => {
  assert.equal(
    malaysiaBusinessDate('2026-11-30T16:00:00Z'),
    '2026-12-01'
  );

  const result = inventoryAnalysis([
    inventoryMovement({
      createdAt: '2026-11-30T16:00:00Z',
    }),
  ]);

  assert.equal(result.items[0].daily[0].stockIn, 2000);
});

test('inventory excludes movements outside selected month', () => {
  const result = inventoryAnalysis([
    inventoryMovement({
      createdAt: '2026-11-30T15:59:59Z',
    }),
  ]);

  assert.equal(result.recordedItemCount, 0);
});

test('inventory rejects timezone-free timestamp', () => {
  assert.throws(() => malaysiaBusinessDate(
    '2026-12-23T02:00:00'
  ), {code: 'invalid-argument'});
});

test('inventory rejects invalid calendar timestamp', () => {
  assert.throws(() => malaysiaBusinessDate(
    '2026-02-30T02:00:00Z'
  ), {code: 'invalid-argument'});
});

test('inventory rejects duplicate movement', () => {
  assert.throws(() => inventoryAnalysis([
    inventoryMovement(),
    inventoryMovement(),
  ]), {code: 'invalid-argument'});
});

test('inventory rejects cross-workspace movement', () => {
  assert.throws(() => inventoryAnalysis([
    inventoryMovement({cafeId: 'cafe-b'}),
  ]), {code: 'permission-denied'});
});

test('qualified Cook Now remains separate from other Stock Out', () => {
  const result = inventoryAnalysis([
    inventoryMovement({
      direction: 'out',
      quantity: 300,
      unit: 'g',
      cookNowVerified: true,
    }),
    inventoryMovement({
      movementId: 'movement-b',
      direction: 'out',
      quantity: 200,
      unit: 'g',
    }),
  ]);

  const totals = result.items[0].totals;

  assert.equal(totals.stockOut, 500);
  assert.equal(totals.cookNowStockOut, 300);
  assert.equal(totals.otherStockOut, 200);
  assert.equal(result.wastage, null);
  assert.equal(result.actualConsumption, null);
});

test('inventory does not infer Cook Now from arbitrary reason', () => {
  const result = inventoryAnalysis([
    inventoryMovement({
      direction: 'out',
      reason: 'Recipe stock-out fake',
    }),
  ]);

  assert.equal(result.items[0].totals.cookNowStockOut, 0);
  assert.equal(result.items[0].totals.otherStockOut, 2000);
});

test('inventory preserves missing daily observations', () => {
  const result = inventoryAnalysis([inventoryMovement()]);

  assert.equal(result.items[0].daily[0].stockIn, null);
  assert.equal(result.items[0].daily[0].status, 'unobserved');
  assert.equal(result.items[0].daily[22].stockIn, 2000);
});

test('inventory partial coverage is explicit', () => {
  const result = inventoryAnalysis(
    [inventoryMovement()],
    {complete: false}
  );

  assert.equal(result.coverage, 'partial');
});

test('inventory does not fabricate opening or closing stock', () => {
  const result = inventoryAnalysis([inventoryMovement()]);

  assert.equal(result.openingStock, null);
  assert.equal(result.closingStock, null);
});

test('empty inventory movements do not imply zero demand', () => {
  const result = inventoryAnalysis([]);

  assert.equal(result.hasRecordedMovements, false);
  assert.deepEqual(result.items, []);
});

// AI03C-R1: shared authenticated Sales HTTP boundary.
{
  const {test: httpTest} = await import('node:test');
  const {default: httpAssert} = await import('node:assert/strict');
  const {
    createSalesHttp,
    salesRoutes,
  } = await import('../https/sales-http.mjs');

  const projectId = 'velora-spark-test';

  function fixture(verified = true) {
    let transactions = 0;

    const verifyIdentity = Object.assign(async () => ({
      uid: 'sales-test-user',
      token: {
        sub: 'sales-test-user',
        aud: projectId,
        iss: `https://securetoken.google.com/${projectId}`,
        email_verified: verified,
      },
    }), {projectId});

    const store = {
      projectId,
      capabilities: {serverTimestamps: true},
      async runTransaction() {
        transactions++;
        throw Error('Unexpected transaction dispatch');
      },
    };

    const handler = createSalesHttp({
      projectId,
      storeProjectId: projectId,
      verifyIdentity,
      store,
      timestamp: () => new Date(),
    });

    return {handler, transactions: () => transactions};
  }

  function request(path, {
    method = 'POST',
    token = 'test-token',
    body = '{}',
    contentType = 'application/json',
  } = {}) {
    return new Request(`https://example.test${path}`, {
      method,
      headers: {
        'content-type': contentType,
        ...(token ? {authorization: `Bearer ${token}`} : {}),
      },
      ...(method === 'GET' ? {} : {body}),
    });
  }

  httpTest('sales HTTP exposes only three approved operations', () => {
    httpAssert.deepEqual(salesRoutes, [
      '/sales/record', '/sales/correct', '/sales/status',
    ]);
  });

  for (const path of salesRoutes) {
    httpTest(`${path} rejects missing bearer without writes`, async () => {
      const f = fixture();
      const r = await f.handler(request(path, {token: null}));
      httpAssert.equal(r.status, 401);
      httpAssert.equal(f.transactions(), 0);
    });

    httpTest(`${path} rejects unverified email`, async () => {
      const f = fixture(false);
      const r = await f.handler(request(path));
      httpAssert.equal(r.status, 401);
      httpAssert.equal(f.transactions(), 0);
    });

    httpTest(`${path} rejects GET`, async () => {
      const f = fixture();
      const r = await f.handler(request(path, {method: 'GET'}));
      httpAssert.equal(r.status, 405);
      httpAssert.equal(f.transactions(), 0);
    });

    httpTest(`${path} rejects malformed JSON`, async () => {
      const f = fixture();
      const r = await f.handler(request(path, {body: '{'}));
      httpAssert.equal(r.status, 400);
      httpAssert.equal(f.transactions(), 0);
    });

    httpTest(`${path} rejects query parameters`, async () => {
      const f = fixture();
      const r = await f.handler(request(`${path}?uid=other`));
      httpAssert.equal(r.status, 404);
      httpAssert.equal(f.transactions(), 0);
    });
  }

  httpTest('sales HTTP rejects oversized request', async () => {
    const f = fixture();
    const r = await f.handler(request('/sales/record', {
      body: JSON.stringify({value: 'x'.repeat(9000)}),
    }));
    httpAssert.equal(r.status, 413);
    httpAssert.equal(f.transactions(), 0);
  });

  httpTest('sales recovery rejects invalid operation', async () => {
    const f = fixture();
    const r = await f.handler(request('/sales/status', {
      body: JSON.stringify({
        operation: 'delete',
        original: {},
      }),
    }));
    httpAssert.equal(r.status, 400);
    httpAssert.equal(f.transactions(), 0);
  });

  httpTest('sales recovery rejects client actor override', async () => {
    const f = fixture();
    const r = await f.handler(request('/sales/status', {
      body: JSON.stringify({
        operation: 'record',
        original: {},
        actorUid: 'other-user',
      }),
    }));
    httpAssert.equal(r.status, 400);
    httpAssert.equal(f.transactions(), 0);
  });

  httpTest('sales HTTP rejects unsupported routes', async () => {
    const f = fixture();
    const r = await f.handler(request('/sales/delete'));
    httpAssert.equal(r.status, 404);
    httpAssert.equal(f.transactions(), 0);
  });
}

test('Inventory Ledger normalizes initial stock and verified Cook Now', async () => {
  const {normalizeInventoryLedger} =
    (await import('../src/insights.js')).default;

  const {createHash} = await import('node:crypto');
  const hash = value =>
    createHash('sha256').update(value).digest('hex');

  const cafeId = 'cafe';
  const actorUid = 'owner';
  const operationId = 'recipe-operation-0001';
  const itemId = 'ingredient';
  const payloadHash = hash('payload');
  const createdAt = new Date('2026-12-01T00:00:00.000Z');
  const cursorTime = '2026-12-01T00:00:00.000000000Z';

  const receiptId = hash(
    `recipe-stock-out.v1\0${actorUid}\0${cafeId}\0${operationId}`
  );

  const child = hash(`${receiptId}\0${itemId}`);
  const requestHash = hash(`${actorUid}\0${cafeId}\0${child}`);

  const initial = {
    id: 'initial-record',
    cursorTime,
    data: {
      cafeId, actorUid, itemId, createdAt,
      schemaVersion: 1,
      type: 'initial_stock',
      quantity: 10,
      unit: 'kg',
      requestHash: hash('initial'),
    },
  };

  const movement = {
    id: `stock_${requestHash}`,
    cursorTime,
    data: {
      cafeId, actorUid, itemId, createdAt,
      schemaVersion: 1,
      type: 'stock_out',
      direction: 'out',
      quantity: 2,
      delta: -2,
      unit: 'kg',
      requestHash,
      payloadHash,
      resultVersion: 2,
      resultingQuantity: 8,
      reason: `Recipe stock-out ${payloadHash}`,
    },
  };

  const receipt = {
    id: receiptId,
    cursorTime,
    data: {
      cafeId, actorUid, operationId, createdAt,
      schemaVersion: 1,
      generation: 1,
      payloadHash,
      results: [{
        itemId,
        quantity: 2,
        unit: 'kg',
        version: 2,
        resultingQuantity: 8,
      }],
    },
  };

  const input = {
    cafeId,
    movements: [initial, movement],
    receipts: [receipt],
    movementsComplete: true,
    receiptsComplete: true,
  };

  const result = normalizeInventoryLedger(input);

  assert.equal(result.complete, true);
  assert.equal(result.movements[0].direction, 'in');
  assert.equal(result.movements[0].cookNowVerified, false);
  assert.equal(result.movements[1].cookNowVerified, true);

  const missing = normalizeInventoryLedger({
    ...input,
    receipts: [],
    receiptsComplete: false,
  });

  assert.equal(missing.complete, false);
  assert.equal(missing.movements[1].cookNowVerified, false);
  assert.equal(missing.unmatchedRecipeMovements, 1);

  for (const patch of [
    {quantity: 3, delta: -3},
    {actorUid: 'another-owner'},
    {resultVersion: 3},
    {resultingQuantity: 7},
    {payloadHash: hash('different')},
    {reason: 'Manual adjustment'},
  ]) {
    const mismatch = normalizeInventoryLedger({
      ...input,
      movements: [{
        ...movement,
        data: {...movement.data, ...patch},
      }],
    });

    assert.equal(mismatch.movements[0].cookNowVerified, false);
    assert.equal(mismatch.complete, false);
  }

  const timeMismatch = normalizeInventoryLedger({
    ...input,
    movements: [{
      ...movement,
      cursorTime: '2026-12-01T00:00:00.000001000Z',
    }],
  });

  assert.equal(timeMismatch.movements[0].cookNowVerified, false);

  assert.throws(() => normalizeInventoryLedger({
    ...input,
    movements: [initial, initial],
  }));

  assert.throws(() => normalizeInventoryLedger({
    ...input,
    receipts: [receipt, receipt],
  }));

  assert.throws(() => normalizeInventoryLedger({
    ...input,
    movements: [{
      ...movement,
      data: {...movement.data, cafeId: 'foreign'},
    }],
  }));

  assert.throws(() => normalizeInventoryLedger({
    ...input,
    receipts: [{
      ...receipt,
      data: {...receipt.data, cafeId: 'foreign'},
    }],
  }));

  assert.throws(() => normalizeInventoryLedger({
    ...input,
    receipts: [{...receipt, id: hash('invalid-receipt')}],
  }));
});

test('Inventory Ledger does not convert zero initial stock into consumption', async () => {
  const {normalizeInventoryLedger} =
    (await import('../src/insights.js')).default;

  const result = normalizeInventoryLedger({
    cafeId: 'cafe',
    movements: [{
      id: 'initial-zero',
      data: {
        cafeId: 'cafe',
        actorUid: 'owner',
        itemId: 'ingredient',
        schemaVersion: 1,
        type: 'initial_stock',
        quantity: 0,
        unit: 'pcs',
        requestHash: 'a'.repeat(64),
        createdAt: new Date('2026-12-01T00:00:00.000Z'),
      },
    }],
    receipts: [],
    movementsComplete: true,
    receiptsComplete: true,
  });

  assert.deepEqual(result.movements, []);
  assert.equal(result.complete, true);
});

const menuInput = {
  expectedCafeId: 'cafe-a',
  expectedMembershipGeneration: 7,
  idempotencyKey: 'menu-create-000001',
  menuName: 'Registered Rice',
  ingredientRequirements: [{itemId: 'rice', unit: 'g', quantity: '100000'}],
  servingYield: 4,
  sellingPriceSen: 950,
};

test('registered menu persists without stock or sales and survives replay and archival', async () => {
  const f = ledgerFixture();
  const create = await f.service.mutateMenu('owner-a', 'create', menuInput);
  const {menuId} = create;
  const menu = (uid, patch = {}) => f.service.readMenu(uid, 'get', {
    expectedCafeId: 'cafe-a', expectedMembershipGeneration: 7, menuId, ...patch,
  });
  assert.equal((await menu('staff-a')).menu.sellingPriceSen, 950);
  assert.equal(f.records.get('cafes/cafe-a/inventory/rice').quantity, 20);
  assert.equal([...f.records.values()].filter(row => row.type === 'sale').length, 0);
  assert.equal((await f.service.mutateMenu('owner-a', 'create', menuInput)).menuId, menuId);
  await assert.rejects(f.service.mutateMenu('owner-a', 'create', {...menuInput, sellingPriceSen: 1000}), {code: 'aborted'});
  await assert.rejects(f.service.mutateMenu('staff-a', 'create', menuInput), {code: 'permission-denied'});
  await assert.rejects(menu('staff-a', {expectedMembershipGeneration: 6}), {code: 'aborted'});

  const sale = saleInput({menuId, menuName: 'Client label', photoId: 'photo-b'});
  const event = await f.service.recordSale('staff-a', sale);
  assert.equal(event.menuName, menuInput.menuName);
  assert.equal(event.photoId, null);
  assert.equal(event.unitPriceSen, 850);

  const {expectedCafeId, expectedMembershipGeneration} = menuInput;
  const archive = {expectedCafeId, expectedMembershipGeneration, menuId,
    expectedVersion: 1, idempotencyKey: 'menu-archive-00001'};
  assert.equal((await f.service.mutateMenu('owner-a', 'archive', archive)).state, 'archived');
  assert.equal((await f.service.recordSale('staff-a', sale)).replayed, true);
  await assert.rejects(f.service.recordSale('staff-a', {...sale, idempotencyKey: 'new-sale-operation'}), {code: 'failed-precondition'});
  const restore = {...archive, idempotencyKey: 'menu-restore-00001'};
  await assert.rejects(f.service.mutateMenu('owner-a', 'restore', restore), {code: 'aborted'});
  assert.equal((await f.service.mutateMenu('owner-a', 'restore', {...restore, expectedVersion: 2})).version, 3);
  assert.equal(f.records.get('cafes/cafe-a/sales_events/' + event.eventId).unitPriceSen, 850);
});

test('persistent menu category and price basis survive recovery without changing legacy or sale snapshots', async () => {
  const f = ledgerFixture();
  await assert.rejects(f.service.mutateMenu('owner-a', 'create',
    {...menuInput, categoryId: 'drink'}), {code: 'invalid-argument'});
  await assert.rejects(f.service.mutateMenu('owner-a', 'create',
    {...menuInput, sellingPriceBasis: 'per_batch'}), {code: 'invalid-argument'});
  const configuration = {...menuInput, categoryId: 'beverage', sellingPriceBasis: 'per_serving'};
  await assert.rejects(f.service.mutateMenu('staff-a', 'create', configuration),
    {code: 'permission-denied'});
  const created = await f.service.mutateMenu('owner-a', 'create', configuration);
  assert.equal((await f.service.mutateMenu('owner-a', 'create', configuration)).replayed, true);
  const get = () => f.service.readMenu('staff-a', 'get', {
    menuId: created.menuId, expectedCafeId: 'cafe-a', expectedMembershipGeneration: 7,
  });
  assert.equal((await get()).menu.categoryId, 'beverage');
  assert.equal((await get()).menu.sellingPriceBasis, 'per_serving');
  const sale = await f.service.recordSale('staff-a', saleInput({menuId: created.menuId}));
  const salePath = 'cafes/cafe-a/sales_events/' + sale.eventId;
  const historical = structuredClone(f.records.get(salePath));

  await f.service.mutateMenu('owner-a', 'update', {...menuInput,
    menuId: created.menuId, expectedVersion: 1,
    idempotencyKey: 'legacy-menu-update-001', sellingPriceSen: 1000,
  });
  assert.equal((await get()).menu.categoryId, 'beverage');
  assert.equal((await get()).menu.sellingPriceBasis, null);
  assert.deepEqual(f.records.get(salePath), historical);
});
