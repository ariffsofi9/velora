import {createWorkerGroqDependencies} from './discover-groq-dependencies.mjs';
import {createWorkerDeepSeekDependencies} from './discover-deepseek-dependencies.mjs';
import {createWorkerGeminiDependencies} from './discover-gemini-dependencies.mjs';

// Provider choice remains exclusively trusted server configuration.
export function createDiscoverGenerationRouter(env, fetcher = globalThis.fetch) {
  const gemini = createWorkerGeminiDependencies(env, fetcher);
  const groq = createWorkerGroqDependencies(env, fetcher);
  if (gemini.getSecret()) {
    return Object.freeze({
      ...gemini,
      providerName: 'gemini',
      ...(groq.getSecret() ? {
        fallback: Object.freeze({...groq, providerName: 'groq'}),
      } : {}),
    });
  }
  return undefined;
}

// Retained for the legacy sequential integration.
export function createDiscoverProviderRouter(env, fetcher = globalThis.fetch) {
  const gemini = createDiscoverGenerationRouter(env, fetcher);
  if (gemini) return gemini;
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
