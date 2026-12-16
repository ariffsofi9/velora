'use strict';

const {test} = require('node:test');
const assert = require('node:assert/strict');

const {
  MAX_RECIPES,
  RETENTION_MS,
  activeEntries,
  appendHistory,
  persistHistory,
} = require('../src/recipe-history');

const {
  AiTransactionStore,
} = require('./helpers/ai-transaction-store');

const start = Date.UTC(2026, 11, 6);

const recipe = title => ({
  title,
  ingredients: [
    {itemId: 'item-1', quantity: 1, unit: 'pcs'},
  ],
  steps: ['Prepare safely.'],
  whyRecommended: 'Uses available inventory.',
});

const ticket = n => n.toString(16).padStart(64, '0');

function append(previous, n, now = start + n) {
  return appendHistory({
    previous,
    recipes: [recipe(`Recipe ${n}`)],
    provider: 'gemini',
    ticketId: ticket(n),
    now,
  });
}

test('history retains only 50 newest recipes', () => {
  let entries = [];

  for (let i = 1; i <= 60; i++) {
    entries = append(entries, i);
  }

  assert.equal(entries.length, MAX_RECIPES);
  assert.equal(entries[0].recipe.title, 'Recipe 60');
  assert.equal(entries[49].recipe.title, 'Recipe 11');
});

test('history expires at exactly 30 days', () => {
  const entries = append([], 1, start);

  assert.equal(
    activeEntries(entries, start + RETENTION_MS - 1).length,
    1,
  );

  assert.equal(
    activeEntries(entries, start + RETENTION_MS).length,
    0,
  );
});

test('new generation removes expired entries', () => {
  const entries = append([], 1, start);

  const next = append(
    entries,
    2,
    start + RETENTION_MS,
  );

  assert.equal(next.length, 1);
  assert.equal(next[0].recipe.title, 'Recipe 2');
});

test('same generation does not duplicate history', () => {
  const entries = append([], 1, start);
  const repeated = append(entries, 1, start + 1000);

  assert.equal(repeated.length, 1);
  assert.equal(repeated[0].generatedAt, start);
});

test('history persistence remains workspace scoped', async () => {
  const store = new AiTransactionStore();

  for (const cafeId of ['cafe-a', 'cafe-b']) {
    await store.runTransaction(tx => persistHistory(tx, {
      cafeId,
      recipes: [recipe(cafeId)],
      provider: 'gemini',
      ticketId: ticket(1),
      now: start,
    }));
  }

  const a = store.docs.get(
    'cafes/cafe-a/recipe_history/current',
  );

  const b = store.docs.get(
    'cafes/cafe-b/recipe_history/current',
  );

  assert.equal(a.entries[0].recipe.title, 'cafe-a');
  assert.equal(b.entries[0].recipe.title, 'cafe-b');
  assert.equal(store.docs.size, 2);
});

test('empty generation creates no history document', async () => {
  const store = new AiTransactionStore();

  await store.runTransaction(tx => persistHistory(tx, {
    cafeId: 'cafe-a',
    recipes: [],
    provider: 'gemini',
    ticketId: ticket(1),
    now: start,
  }));

  assert.equal(store.docs.size, 0);
});

test('concurrent history updates preserve both recipes', async () => {
  const store = new AiTransactionStore();

  await Promise.all([1, 2].map(n =>
    store.runTransaction(tx => persistHistory(tx, {
      cafeId: 'cafe-a',
      recipes: [recipe(`Recipe ${n}`)],
      provider: 'gemini',
      ticketId: ticket(n),
      now: start + n,
    }))
  ));

  const doc = store.docs.get(
    'cafes/cafe-a/recipe_history/current',
  );

  assert.equal(doc.entries.length, 2);
});

test('history writes never modify inventory', async () => {
  const store = new AiTransactionStore();

  const path = 'cafes/cafe-a/inventory/item-1';
  const item = {quantity: 10, unit: 'pcs'};

  store.put(path, item);

  await store.runTransaction(tx => persistHistory(tx, {
    cafeId: 'cafe-a',
    recipes: [recipe('Dish')],
    provider: 'gemini',
    ticketId: ticket(1),
    now: start,
  }));

  assert.deepEqual(store.docs.get(path), item);
});

test('History capacity rejects oversized document', async () => {
  const store = new AiTransactionStore();

  const oversized = {
    ...recipe('Oversized synthetic recipe'),
    steps: ['x'.repeat(660000)],
  };

  await assert.rejects(
    store.runTransaction(tx => persistHistory(tx, {
      cafeId: 'cafe-a',
      recipes: [oversized],
      provider: 'gemini',
      ticketId: ticket(1),
      now: start,
    })),
    /Recipe history capacity exceeded/,
  );

  assert.equal(store.docs.size, 0);
});

test('History capacity supports 50 representative recipes', async () => {
  const store = new AiTransactionStore();

  for (let i = 1; i <= 50; i++) {
    await store.runTransaction(tx => persistHistory(tx, {
      cafeId: 'cafe-a',
      recipes: [{
        ...recipe(`Recipe ${i}`),
        steps: Array.from(
          {length: 10},
          (_, index) => `Step ${index}: ${'x'.repeat(200)}`,
        ),
      }],
      provider: 'gemini',
      ticketId: ticket(i),
      now: start + i,
    }));
  }

  const history = store.docs.get(
    'cafes/cafe-a/recipe_history/current',
  );

  assert.equal(history.entries.length, 50);

  assert.ok(
    Buffer.byteLength(JSON.stringify(history)) <= 650000,
  );
});


test('R7 normalizes recent titles and expires them at 24 hours', () => {
  const {recentRecipeTitleRecords} = require('../src/recipe-history');
  const now = 1800000000000;

  const records = recentRecipeTitleRecords({
    entries: [],
    recentRecipeTitles: [
      {title: 'Nasi Goreng Ayam', generatedAt: now - 1000},
      {title: 'nasi-goreng ayam', generatedAt: now - 500},
      {title: 'Roti Canai', generatedAt: now - 86400000},
    ],
  }, now);

  assert.equal(records.length, 1);
  assert.equal(records[0].generatedAt, now - 500);
});

test('R7 reads recent titles from legacy history documents', () => {
  const {recentRecipeTitleRecords} = require('../src/recipe-history');
  const now = 1800000000000;

  const records = recentRecipeTitleRecords({
    entries: [
      {
        recipe: {title: 'Nasi Lemak'},
        generatedAt: now - 1000,
      },
      {
        recipe: {title: 'Ayam Masak Merah'},
        generatedAt: now - 86400000,
      },
    ],
  }, now);

  assert.equal(records.length, 1);
  assert.equal(records[0].title, 'Nasi Lemak');
});

test('R7 preserves duplicate metadata beyond the 50 full recipe limit', () => {
  const {recentRecipeTitleRecords} = require('../src/recipe-history');
  const now = 1800000000000;

  const records = recentRecipeTitleRecords({
    entries: [],
    recentRecipeTitles: Array.from({length: 90}, (_, i) => ({
      title: 'Dish ' + i,
      generatedAt: now - i - 1,
    })),
  }, now);

  assert.equal(records.length, 90);
});

test('R7 fails closed rather than silently evicting active title metadata', () => {
  const {recentRecipeTitleRecords} = require('../src/recipe-history');
  const now = 1800000000000;

  assert.throws(() => recentRecipeTitleRecords({
    entries: [],
    recentRecipeTitles: Array.from({length: 181}, (_, i) => ({
      title: 'Dish ' + i,
      generatedAt: now - i - 1,
    })),
  }, now), /Recent recipe title capacity exceeded/);
});
