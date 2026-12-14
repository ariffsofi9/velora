import {createWorkerGroqDependencies} from './discover-groq-dependencies.mjs';
import {createWorkerDeepSeekDependencies} from './discover-deepseek-dependencies.mjs';
import {createWorkerGeminiDependencies} from './discover-gemini-dependencies.mjs';

// Provider choice remains exclusively trusted server configuration.
function createLegacyGeminiRouter(env, fetcher = globalThis.fetch) {
  const gemini = createWorkerGeminiDependencies(env, fetcher);
  const groq = createWorkerGroqDependencies(env, fetcher);
  return Object.freeze({
    ...gemini,
    providerName: 'gemini',
    ...(gemini.getSecret() && groq.getSecret() ? {
      fallback: Object.freeze({...groq, providerName: 'groq'}),
    } : {}),
  });
}


// Canonical REAL Discover: independent provider availability.
export function createDiscoverGenerationRouter(env, fetcher = globalThis.fetch) {
  const gemini = createWorkerGeminiDependencies(env, fetcher);
  const groq = createWorkerGroqDependencies(env, fetcher);

  const providers = [
    Object.freeze({...gemini, providerName: 'gemini'}),
    Object.freeze({...groq, providerName: 'groq'})
  ].filter(provider => {
    try {
      return Boolean(provider.getSecret());
    } catch {
      return false;
    }
  });

  const primary = providers[0] ??
    Object.freeze({...gemini, providerName: 'gemini'});

  return Object.freeze({
    ...primary,
    ...(providers.length
      ? {parallelProviders: Object.freeze(providers)}
      : {})
  });
}
// Retained for the legacy sequential integration.
export function createDiscoverProviderRouter(env, fetcher = globalThis.fetch) {
  const gemini = createLegacyGeminiRouter(env, fetcher);
  if (gemini?.getSecret()) return gemini;
  const groq = createWorkerGroqDependencies(env, fetcher);
  const deepseek = createWorkerDeepSeekDependencies(env, fetcher);

  // Temporary migration compatibility.
  // Retire DeepSeek after real Gemini acceptance.
  if (groq.getSecret()) {
    return Object.freeze({
      ...groq,
      providerName: 'groq',
      ...(deepseek.getSecret() ? {
        fallback: Object.freeze({
          ...deepseek,
          providerName: 'deepseek',
        }),
      } : {}),
    });
  }

  return Object.freeze({
    ...deepseek,
    providerName: 'deepseek',
  });
}
