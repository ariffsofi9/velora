'use strict';

function parseMissingIngredients(value, reject) {
  if (!Array.isArray(value) || value.length > 2 ||
      Reflect.ownKeys(value).length !== value.length + 1) {
    reject();
  }

  const seen = new Set();

  return Array.from(value, (ingredient, index) => {
    if (!Object.hasOwn(value, index) ||
        !Object.hasOwn(Object.getOwnPropertyDescriptor(value, index), 'value') ||
        !ingredient || typeof ingredient !== 'object' ||
        Array.isArray(ingredient) ||
        ![Object.prototype, null].includes(Object.getPrototypeOf(ingredient)) ||
        Reflect.ownKeys(ingredient).length !== 3 ||
        !['name', 'quantity', 'unit'].every(key =>
          Object.hasOwn(ingredient, key) &&
          Object.hasOwn(Object.getOwnPropertyDescriptor(ingredient, key), 'value'))) {
      reject();
    }

    const {name, quantity, unit} = ingredient;

    if (typeof name !== 'string' || !name.length ||
        name.length > 100 || name.trim() !== name ||
        !name.isWellFormed() || /\p{Cc}/u.test(name) ||
        typeof quantity !== 'number' ||
        !Number.isFinite(quantity) ||
        quantity <= 0 || quantity > 1000000 ||
        !['kg', 'g', 'L', 'ml', 'pcs'].includes(unit)) {
      reject();
    }

    const scaled = quantity * (['kg', 'L'].includes(unit) ? 1000 : 1);

    if (Math.abs(scaled - Math.round(scaled)) > 1e-8 ||
        Math.round(scaled) < 1) {
      reject();
    }

    const key = name.normalize('NFKC').toLowerCase().replace(/\s+/gu, ' ');

    if (seen.has(key)) reject();

    seen.add(key);

    return {name, quantity, unit};
  });
}

module.exports = {parseMissingIngredients};
