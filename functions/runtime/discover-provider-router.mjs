import {createWorkerGroqDependencies} from './discover-groq-dependencies.mjs';
import {createWorkerDeepSeekDependencies} from './discover-deepseek-dependencies.mjs';

// Provider choice is exclusively trusted server configuration.
export function createDiscoverProviderRouter(env, fetcher = globalThis.fetch) {
  const groq = createWorkerGroqDependencies(env, fetcher);
  const deepseek = createWorkerDeepSeekDependencies(env, fetcher);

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
