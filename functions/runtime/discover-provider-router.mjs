import {createWorkerGroqDependencies} from './discover-groq-dependencies.mjs';

// Canonical REAL Discover uses one Groq request per recipe allocation.
export function createDiscoverGenerationRouter(env, fetcher = globalThis.fetch) {
  return Object.freeze(createWorkerGroqDependencies(env, fetcher));
}
