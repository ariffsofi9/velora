'use strict';

const {parseMissingIngredients} = require('./recipe-missing-ingredients');

class RecipeError extends Error {
  constructor(code, message, reason) { super(message); this.code = code; this.reason = reason; }
}
function reject(code, message, reason = 'recipe-shape') { throw new RecipeError(code, message, reason); }

const object = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);

const text = (value, max) => typeof value === 'string' && value.trim() === value &&
  value.length > 0 && value.length <= max && value.isWellFormed() && !/\p{Cc}/u.test(value);
const exact = (value, fields) => object(value) &&
  Object.keys(value).every((key) => fields.includes(key));

function validateRecipes(value, items, max, providerName = 'fake') {
  if (!Array.isArray(value) || value.length > max) {
    reject('internal', 'Invalid recipe provider response.');
  }
  const ids = new Set(items.map((item) => item.id));
  return value.map((recipe) => {
    const live = ['groq', 'deepseek', 'gemini'].includes(providerName);
    const ingredientIds = live && Array.isArray(recipe?.ingredients) ?
      recipe.ingredients.map((i) => i?.itemId) : recipe?.ingredientItemIds;
    if (Array.isArray(ingredientIds) && ingredientIds.some(id => !ids.has(id))) {
      reject('internal', 'Invalid recipe provider response.', 'ingredient-id');
    }
    const invalid = reason =>
      reject('internal', 'Invalid recipe provider response.', reason);

    if (!exact(recipe, ['title', live ? 'ingredients' : 'ingredientItemIds', 'steps', 'whyRecommended',
        ...(live ? ['missingIngredients'] : [])])) invalid('recipe-fields');

    if (!text(recipe.title, 100)) invalid('recipe-title');
    if (!text(recipe.whyRecommended, 300)) invalid('recipe-recommendation');

    if (!Array.isArray(ingredientIds) || ingredientIds.length < 1 ||
        ingredientIds.length > 10) invalid('recipe-ingredient-count');

    if (new Set(ingredientIds).size !== ingredientIds.length) {
      invalid('recipe-duplicate-ingredient');
    }

    if (!Array.isArray(recipe.steps) || recipe.steps.length < 1 ||
        recipe.steps.length > 8) invalid('recipe-step-count');

    if (recipe.steps.some(step => !text(step, 300))) {
      invalid('recipe-step-text');
    }
    if (live) {
      const stock = new Map(items.map((i) => [i.id, i]));
      const ingredients = recipe.ingredients.map((i) => {
        const item = stock.get(i.itemId);
        const numeric = Number.isFinite(i.quantity);
        const exactQuantity = numeric && (i.unit === 'kg' || i.unit === 'L'
          ? /^[0-9]+(?:\.[0-9]{1,3})?$/.test(String(i.quantity))
          : ['g', 'ml', 'pcs'].includes(i.unit) && Number.isInteger(i.quantity));
        if (!exact(i, ['itemId', 'quantity', 'unit']) ||
            !numeric || i.quantity <= 0 || i.quantity > 1000000 ||
            i.quantity > item.quantity || i.unit !== item.unit ||
            !exactQuantity) {
          const reason = i.unit !== item.unit ? 'ingredient-unit' :
            numeric && i.quantity > item.quantity ? 'insufficient-stock' :
            i.unit === 'pcs' && numeric && !Number.isInteger(i.quantity) ? 'fractional-pcs' : 'ingredient-quantity';
          reject('internal', 'Invalid recipe ingredient quantities or units.', reason);
        }
        return {itemId: i.itemId, quantity: i.quantity, unit: i.unit};
      });
      const missing = Object.hasOwn(recipe, 'missingIngredients')
        ? parseMissingIngredients(recipe.missingIngredients, () =>
          reject('internal', 'Invalid missing ingredients.', 'missing-ingredients'))
        : [];
      const normalize = name => name.normalize('NFKC').toLowerCase().trim().replace(/\s+/gu, ' ');
      const availableNames = new Set(items
        .filter(item => typeof item.name === 'string')
        .map(item => normalize(item.name)));
      if (missing.some(item => availableNames.has(normalize(item.name)))) {
        reject('internal', 'Invalid missing ingredients.', 'missing-ingredient-in-stock');
      }
      if (ingredients.length + missing.length > 10) {
        reject('internal', 'Invalid recipe ingredient count.');
      }
      return {title: recipe.title, ingredients, steps: [...recipe.steps],
        whyRecommended: recipe.whyRecommended,
        ...(missing.length ? {missingIngredients: missing} : {})};
    }
    return {title: recipe.title, ingredientItemIds: [...ingredientIds],
      steps: [...recipe.steps], whyRecommended: recipe.whyRecommended};
  });
}


const unitAliases = new Map([
  ['kg', ['kg', 'kilogram', 'kilograms']],
  ['g', ['g', 'gram', 'grams']],
  ['L', ['l', 'liter', 'liters', 'litre', 'litres']],
  ['ml', ['ml', 'milliliter', 'milliliters', 'millilitre', 'millilitres']],
  ['pcs', ['pc', 'pcs', 'piece', 'pieces']],
].flatMap(([unit, aliases]) => aliases.map(alias => [alias, unit])));

const canonicalUnit = value =>
  typeof value === 'string' ? unitAliases.get(value.trim().toLowerCase()) ?? value : value;
const unitPair = new Map([['kg', 'g'], ['L', 'ml']]);

// Normalize only fresh provider output. Stored recipes keep strict validation.
function normalizeProviderRecipe(recipe, items) {
  if (!object(recipe)) return recipe;
  const trimmed = value => typeof value === 'string' ? value.trim() : value;
  const stock = new Map(items.map(item => [item.id, item]));
  const normalizeIngredient = ingredient => {
    if (!object(ingredient)) return ingredient;
    const target = stock.get(ingredient.itemId)?.unit;
    const unit = canonicalUnit(ingredient.unit);
    const quantity = ingredient.quantity;
    const shift = unitPair.get(unit) === target ? 3 : unitPair.get(target) === unit ? -3 : 0;
    if (!target || !unit || !shift || !Number.isFinite(quantity) || quantity <= 0) {
      return {...ingredient, unit};
    }
    // Shift the decimal exponent without rounding against available stock.
    const [digits, exponent = '0'] = String(quantity).split('e');
    return {...ingredient, unit: target, quantity: Number(`${digits}e${Number(exponent) + shift}`)};
  };
  return {
    ...recipe,
    title: trimmed(recipe.title),
    whyRecommended: trimmed(recipe.whyRecommended),
    steps: Array.isArray(recipe.steps)
      ? recipe.steps.map(step => typeof step === 'string'
        ? step.replace(/[\r\n\t]+/g, ' ').replace(/ {2,}/g, ' ').trim()
        : step)
      : recipe.steps,
    ingredients: Array.isArray(recipe.ingredients)
      ? recipe.ingredients.map(normalizeIngredient) : recipe.ingredients,
    ...(Array.isArray(recipe.missingIngredients) ? {
      missingIngredients: recipe.missingIngredients.map(ingredient => object(ingredient) ? {
        ...ingredient, name: trimmed(ingredient.name), unit: canonicalUnit(ingredient.unit),
      } : ingredient),
    } : {}),
  };
}

module.exports = {RecipeError, normalizeProviderRecipe, validateRecipes};
