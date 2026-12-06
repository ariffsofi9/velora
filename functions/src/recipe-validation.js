'use strict';

class RecipeError extends Error {
  constructor(code, message) { super(message); this.code = code; }
}
function reject(code, message) { throw new RecipeError(code, message); }

const object = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);

const text = (value, max) => typeof value === 'string' && value.trim() === value &&
  value.length > 0 && value.length <= max && !/\p{Cc}/u.test(value);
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
    if (!exact(recipe, ['title', live ? 'ingredients' : 'ingredientItemIds', 'steps', 'whyRecommended']) ||
        !text(recipe.title, 100) || !text(recipe.whyRecommended, 300) ||
        !Array.isArray(ingredientIds) || ingredientIds.length < 1 ||
        ingredientIds.length > 10 ||
        new Set(ingredientIds).size !== ingredientIds.length ||
        ingredientIds.some((itemId) => !ids.has(itemId)) ||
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
          reject('internal', 'Invalid recipe ingredient quantities or units.');
        }
        return {itemId: i.itemId, quantity: i.quantity, unit: i.unit};
      });
      return {title: recipe.title, ingredients, steps: [...recipe.steps],
        whyRecommended: recipe.whyRecommended};
    }
    return {title: recipe.title, ingredientItemIds: [...ingredientIds],
      steps: [...recipe.steps], whyRecommended: recipe.whyRecommended};
  });
}


module.exports = {RecipeError, validateRecipes};
