'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const source = fs.readFileSync(
  path.resolve(__dirname, '../src/inventory-stock.js'),
  'utf8',
);

const start = source.indexOf(
  "    if (Object.prototype.hasOwnProperty.call(item, 'schemaVersion')",
);

const end = source.indexOf(
  '    if (!Number.isSafeInteger(item.quantity)',
  start,
);

assert.ok(start >= 0 && end > start);

const guard = source.slice(start, end);

function evaluate(item) {
  class InventoryStockError extends Error {
    constructor(code, message) {
      super(message);
      this.code = code;
    }
  }

  vm.runInNewContext(guard, {
    item,
    InventoryStockError,
  });
}

test('legacy documents without explicit schema remain compatible', () => {
  assert.doesNotThrow(() => evaluate({quantity: 10}));
});

test('schema version one remains compatible', () => {
  assert.doesNotThrow(() => evaluate({schemaVersion: 1}));
});

test('unsupported inventory schemas fail closed', () => {
  for (const schemaVersion of [2, 3, 0, -1, '1', null, true]) {
    assert.throws(
      () => evaluate({schemaVersion}),
      error => error.code === 'failed-precondition',
    );
  }
});

test('guard executes before aggregate stock update', () => {
  const writer = source.indexOf('writeStockChange(', end);
  assert.ok(writer > end);
  assert.ok(source.indexOf('transaction.update(itemPath,') >= 0);
});