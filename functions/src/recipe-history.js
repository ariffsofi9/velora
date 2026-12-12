'use strict';

const {createHash} = require('node:crypto');

const MAX_RECIPES = 50;
const RETENTION_MS = 30 * 24 * 60 * 60 * 1000;
const historyId = (ticketId, index) => createHash('sha256')
  .update(`${ticketId}:${index}`).digest('hex');

function activeEntries(entries, now) {
  if (!Array.isArray(entries)) {
    throw Error('Invalid recipe history');
  }

  return entries.filter(entry =>
    entry &&
    typeof entry.id === 'string' &&
    Number.isSafeInteger(entry.generatedAt) &&
    entry.generatedAt <= now &&
    now - entry.generatedAt < RETENTION_MS
  ).sort((a, b) =>
    b.generatedAt - a.generatedAt ||
    a.id.localeCompare(b.id)
  ).slice(0, MAX_RECIPES);
}

function appendHistory({
  previous = [],
  recipes,
  provider,
  recipeProviders,
  ticketId,
  now,
}) {
  if (!Number.isSafeInteger(now) || now < 0 ||
      !Array.isArray(recipes) || recipes.length > 3 ||
      !(provider === 'mixed' ? Array.isArray(recipeProviders) &&
        recipeProviders.length === recipes.length && new Set(recipeProviders).size === 2 &&
        recipeProviders.every(p => ['groq','gemini'].includes(p)) :
        ['gemini', 'groq', 'deepseek'].includes(provider) && recipeProviders === undefined) ||
      !/^[a-f0-9]{64}$/.test(ticketId)) {
    throw Error('Invalid history input');
  }

  const current = activeEntries(previous, now);

  const incoming = recipes.map((recipe, index) => ({
    id: historyId(ticketId, index),
    generatedAt: now,
    provider: recipeProviders?.[index] ?? provider,
    recipe,
  }));

  const merged = new Map(
    current.map(entry => [entry.id, entry])
  );

  for (const entry of incoming) {
    if (!merged.has(entry.id)) {
      merged.set(entry.id, entry);
    }
  }

  return activeEntries([...merged.values()], now);
}

async function persistHistory(tx, {
  cafeId,
  recipes,
  provider,
  recipeProviders,
  previousHistory,
  ticketId,
  now,
}) {
  if (recipes.length === 0) return;

  const path = `cafes/${cafeId}/recipe_history/current`;
  const previous = previousHistory === undefined ? await tx.get(path) : previousHistory;

  if (previous !== null && previous !== undefined &&
      (previous.schemaVersion !== 1 ||
       previous.cafeId !== cafeId ||
       !Array.isArray(previous.entries))) {
    throw Error('Invalid stored history');
  }

  const entries = appendHistory({
    previous: previous?.entries ?? [],
    recipes,
    provider,
    recipeProviders,
    ticketId,
    now,
  });

  // A bounded history can evict rows at the timestamp tie boundary.
  // Only publish a result receipt if every new row will actually be stored.
  if (previousHistory !== undefined && recipes.some((recipe, index) => {
    const entry = entries.find(row => row.id === historyId(ticketId, index));
    return !entry || entry.generatedAt !== now || entry.provider !== (recipeProviders?.[index] ?? provider) ||
      JSON.stringify(entry.recipe) !== JSON.stringify(recipe);
  })) throw Error('Incomplete generation history');

  const document = {
    schemaVersion: 1,
    cafeId,
    entries,
    updatedAt: now,
  };

  // Conservative guard against oversized Firestore writes.
  if (Buffer.byteLength(JSON.stringify(document)) > 650000) {
    throw Error('Recipe history capacity exceeded');
  }

  if (previous == null) {
    tx.create(path, document);
  } else {
    tx.update(path, document);
  }
}

module.exports = {
  historyId,
  MAX_RECIPES,
  RETENTION_MS,
  activeEntries,
  appendHistory,
  persistHistory,
};
