'use strict';

const {RecipeError, assertIsolated} = require('./recipe-service');

// Explicit fixture, not generated advice and never a fallback for provider errors.
async function fakeProvider({items}) {
  const banana = items.find((item) => item.name.toLowerCase() === 'banana');
  const milk = items.find((item) => item.name.toLowerCase() === 'milk');
  if (!banana || !milk) return [];
  return [{title: 'Banana Milk Smoothie', ingredientItemIds: [banana.id, milk.id],
    steps: ['Peel the banana.', 'Blend the banana with milk.', 'Serve immediately.'],
    whyRecommended: 'AI-1 test fixture using available banana and milk; not AI-generated.'}];
}

function assertMock(env = process.env) {
  assertIsolated(env);
  if (env.AI1_MOCK_RECIPES !== 'true' || env.AI_RECIPE_PROVIDER !== 'fake' ||
      env.AI2_PROVIDER_PIPE || env.AI2_RELAY_CREDENTIAL) {
    throw new RecipeError('failed-precondition', 'Isolated AI1 mock profile required.');
  }
}

async function mockProvider({items}) {
  const banana = items.find(i => i.name.toLowerCase() === 'banana');
  const milk = items.find(i => i.name.toLowerCase() === 'milk');
  if (!banana || !milk) return [];
  return [{title: 'Mock Banana Milk Smoothie', ingredients: [
    {itemId: banana.id, quantity: Math.min(banana.quantity, 1), unit: banana.unit},
    {itemId: milk.id, quantity: Math.min(milk.quantity, milk.unit === 'L' ? 0.25 : 1), unit: milk.unit},
    ],
    steps: ['Combine the synthetic fixture ingredients.'],
    whyRecommended: 'Mock fixture only; not real Groq output.',
  }];
}

module.exports = {fakeProvider, assertMock, mockProvider};
