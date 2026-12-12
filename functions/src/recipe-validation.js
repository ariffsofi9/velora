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
    if (!exact(recipe, ['title', live ? 'ingredients' : 'ingredientItemIds', 'steps', 'whyRecommended',
        ...(live ? ['missingIngredients'] : [])]) ||
        !text(recipe.title, 100) || !text(recipe.whyRecommended, 300) ||
        !Array.isArray(ingredientIds) || ingredientIds.length < 1 ||
        ingredientIds.length > 10 ||
        new Set(ingredientIds).size !== ingredientIds.length ||
        !Array.isArray(recipe.steps) || recipe.steps.length < 1 || recipe.steps.length > 8 ||
        recipe.steps.some((step) => !text(step, 300))) {
      reject('internal', 'Invalid recipe provider response.');
    }
    if (live) {
      const stock = new Map(items.map((i) => [i.id, i]));
      const ingredients = recipe.ingredients.map((i) => {
        const item = stock.get(i.itemId);
        if (!exact(i, ['itemId', 'quantity', 'unit']) ||
            !Number.isFinite(i.quantity) || i.quantity <= 0 || i.quantity > 1000000 ||
            i.quantity > item.quantity || i.unit !== item.unit ||
            (i.unit === 'pcs' && !Number.isInteger(i.quantity))) {
          const reason = i.unit !== item.unit ? 'ingredient-unit' :
            i.quantity > item.quantity ? 'insufficient-stock' :
            i.unit === 'pcs' && Number.isFinite(i.quantity) && !Number.isInteger(i.quantity) ? 'fractional-pcs' : 'ingredient-quantity';
          reject('internal', 'Invalid recipe ingredient quantities or units.', reason);
        }
        return {itemId: i.itemId, quantity: i.quantity, unit: i.unit};
      });
      const missing = Object.hasOwn(recipe, 'missingIngredients')
        ? parseMissingIngredients(recipe.missingIngredients, () =>
          reject('internal', 'Invalid missing ingredients.', 'missing-ingredients'))
        : [];
      const normalize = name => name.normalize('NFKC').toLowerCase().trim().replace(/\\s+/gu, ' ');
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


module.exports = {RecipeError, validateRecipes};
