import test from 'node:test';
import assert from 'node:assert/strict';
import history from '../src/recipe-history.js';
import {encodeWrite, decode} from '../backend/firestore-codec.mjs';

const now = 1796500000000;
const cafeId = 'capacity-test';
const name = 'projects/velora-73222/databases/(default)/documents/' +
  `cafes/${cafeId}/recipe_history/current`;

const bytes = value =>
  Buffer.byteLength(JSON.stringify(value));

function fixture(unicode = false) {
  const recipe = {
    title: 'Inventory recipe',
    whyRecommended: 'Uses available inventory ingredients.',
    ingredients: Array.from({length: 10}, (_, i) => ({
      itemId: `ingredient-${i}`,
      quantity: 0.125,
      unit: 'kg',
    })),
    steps: Array.from({length: 10}, (_, i) =>
      `${i + 1}. ` + (unicode
        ? '\u98df\u6750'.repeat(100)
        : 'a'.repeat(200))),
  };

  let entries = [];

  for (let i = 0; i < 60; i++) {
    entries = history.appendHistory({
      previous: entries,
      recipes: [recipe],
      provider: 'gemini',
      ticketId: i.toString(16).padStart(64, '0'),
      now: now + i,
    });
  }

  return {
    schemaVersion: 1,
    cafeId,
    entries,
    updatedAt: now + 59,
  };
}

for (const unicode of [false, true]) {
  const label = unicode ? 'Unicode' : 'ASCII';

  test(`${label}: 50 entries survive actual codec round trip`, () => {
    const doc = fixture(unicode);

    assert.equal(doc.entries.length, 50);
    assert.ok(bytes(doc) <= 650000);

    const encoded = encodeWrite(doc, 'create');

    const decoded = decode({
      mapValue: {fields: encoded.fields},
    });

    assert.deepEqual(decoded, doc);
  });

  for (const kind of ['create', 'update']) {
    test(`${label}: encoded ${kind} fits request budget`, () => {
      const doc = fixture(unicode);
      const encoded = encodeWrite(doc, kind);

      const write = {
        update: {name, fields: encoded.fields},
        currentDocument: {exists: kind === 'update'},
        ...(kind === 'update'
          ? {updateMask: {fieldPaths: encoded.mask}}
          : {}),
      };

      const writes = [write];
      const request = {
        writes,
        transaction: 'x'.repeat(256),
      };

      assert.ok(bytes(writes) <= 1040000);
      assert.ok(bytes(request) <= 1048576);

      console.log(JSON.stringify({
        label,
        kind,
        recipes: doc.entries.length,
        rawBytes: bytes(doc),
        encodedRequestBytes: bytes(request),
      }));
    });
  }

  test(`${label}: encoded history fits batchGet response`, () => {
    const doc = fixture(unicode);
    const encoded = encodeWrite(doc, 'create');

    const response = [{
      found: {
        name,
        fields: encoded.fields,
        createTime: '2026-12-06T00:00:00Z',
        updateTime: '2026-12-06T00:00:00Z',
      },
      readTime: '2026-12-06T00:00:00Z',
    }];

    assert.ok(bytes(response) <= 1048576);

    console.log(JSON.stringify({
      label,
      recipes: doc.entries.length,
      encodedResponseBytes: bytes(response),
    }));
  });
}
