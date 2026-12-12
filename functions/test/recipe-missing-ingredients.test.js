'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const {validateRecipes} = require('../src/recipe-validation');
const saved = require('../src/saved-recipe-model');

const items = [{id: 'i1', name: 'Chicken', quantity: 5, unit: 'kg'}];
const base = {
  title: 'Chicken Curry',
  ingredients: [{itemId: 'i1', quantity: 0.5, unit: 'kg'}],
  steps: ['Cook chicken until safely done.'],
  whyRecommended: 'Uses available chicken.',
};
const missing = {name: 'Curry Powder', quantity: 20, unit: 'g'};

for (const provider of ['groq', 'gemini', 'deepseek']) {
  test(`${provider}: accepts two missing ingredients`, () => {
    const input = {...base, missingIngredients: [
      missing, {name: 'Coconut Milk', quantity: 0.25, unit: 'L'},
    ]};
    assert.deepEqual(validateRecipes([input], items, 1, provider), [input]);
  });

  test(`${provider}: preserves legacy recipe shape`, () => {
    assert.deepEqual(validateRecipes([base], items, 1, provider), [base]);
    assert.deepEqual(validateRecipes(
      [{...base, missingIngredients: []}], items, 1, provider), [base]);
  });

  test(`${provider}: accepts one missing ingredient without changing its name`, () => {
    const input = {...base, missingIngredients: [{...missing, name: 'Cafe\u0301 Spice'}]};
    assert.deepEqual(validateRecipes([input], items, 1, provider), [input]);
  });

  test(`${provider}: rejects three missing ingredients`, () => {
    assert.throws(() => validateRecipes([{...base, missingIngredients: [
      missing, {...missing, name: 'Salt'}, {...missing, name: 'Oil'},
    ]}], items, 1, provider));
  });

  test(`${provider}: rejects missing ingredient matching stock`, () => {
    assert.throws(() => validateRecipes([{...base, missingIngredients: [
      {...missing, name: 'CHICKEN'},
    ]}], items, 1, provider));
  });

  test(`${provider}: rejects fake inventory ID`, () => {
    assert.throws(() => validateRecipes([{...base,
      ingredients: [{itemId: 'fake-id', quantity: 1, unit: 'kg'}],
      missingIngredients: [missing],
    }], items, 1, provider));
  });
}

test('saved recipe legacy canonical content remains identical', () => {
  const original = JSON.stringify([
    'velora.saved-recipe.content.v1', base.title,
    [['i1', 0.5, 'kg']], base.steps, base.whyRecommended,
  ]);
  assert.equal(saved.canonicalContent(base), original);
  assert.equal(saved.canonicalContent({...base, missingIngredients: []}), original);
  assert.deepEqual(
    saved.identity('velora-73222', 'cafe1', base),
    saved.identity('velora-73222', 'cafe1', {...base, missingIngredients: []}),
  );
});

test('saved recipe retains missing ingredients and distinct identity', () => {
  const input = {...base, missingIngredients: [missing]};
  assert.deepEqual(saved.parseRecipe(input), input);
  assert.notEqual(saved.canonicalContent(input), saved.canonicalContent(base));
  assert.notEqual(
    saved.identity('velora-73222', 'cafe1', input).recipeId,
    saved.identity('velora-73222', 'cafe1', base).recipeId,
  );
});

test('invalid missing ingredients rejected by both validators', () => {
  for (const value of [
    null,
    {},
    [missing, {...missing, name: 'curry powder'}],
    [missing, {...missing, name: '\uff23urry\u00a0 Powder'}],
    [{...missing, name: 'Caf\u00e9'}, {...missing, name: 'Cafe\u0301'}],
    [{...missing, itemId: 'fake'}],
    [{...missing, name: ''}],
    [{...missing, quantity: 0}],
    [{...missing, quantity: -1}],
    [{...missing, quantity: 1.5, unit: 'pcs'}],
    [{...missing, quantity: 0.0001, unit: 'kg'}],
    [{...missing, unit: 'cup'}],
  ]) {
    const input = {...base, missingIngredients: value};
    assert.throws(() => saved.parseRecipe(input));
    assert.throws(() => validateRecipes([input], items, 1, 'groq'));
  }
});

test('combined count is limited to ten inventory and missing ingredients', () => {
  const inventory = Array.from({length: 10}, (_, index) => ({
    id: `i${index}`, name: `Stock ${index}`, quantity: 5, unit: 'kg',
  }));
  const input = {...base, ingredients: inventory.map(({id, unit}) => ({
    itemId: id, quantity: 1, unit,
  })), missingIngredients: [missing]};
  const atLimit = {...input, ingredients: input.ingredients.slice(0, 9)};
  assert.deepEqual(saved.parseRecipe(atLimit), atLimit);
  assert.deepEqual(validateRecipes([atLimit], inventory, 1, 'groq'), [atLimit]);
  assert.throws(() => saved.parseRecipe(input));
  assert.throws(() => validateRecipes([input], inventory, 1, 'groq'));
});
