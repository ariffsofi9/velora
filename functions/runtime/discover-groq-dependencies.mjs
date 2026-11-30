import groq from '../src/secure-groq-handler.js';

// Trusted backend wiring for the canonical AI handler.
export function createWorkerGroqDependencies(env, fetcher = globalThis.fetch) {
  if (typeof fetcher !== 'function') throw Error('Invalid recipe provider setup');

  const getSecret = () => {
    const key = env?.VELORA_GROQ_API_KEY;
    return typeof key === 'string' && /^[A-Za-z0-9_-]{16,256}$/.test(key) ? key : null;
  };

  const transport = async (url, {method, headers, body, redirect, signal} = {}) => {
    const key = getSecret();
    if (!key || url !== groq.GROQ_COMPLETIONS_URL || method !== 'POST' ||
        redirect !== 'error' || headers?.Authorization !== `Bearer ${key}` ||
        typeof body !== 'string' || Buffer.byteLength(body) > 32768 ||
        body.includes(key) || !signal || signal.aborted) {
      throw Error('Recipe provider unavailable');
    }
    try {
      return await fetcher(groq.GROQ_COMPLETIONS_URL, {
        method: 'POST',
        headers: {'Content-Type': 'application/json', Authorization: `Bearer ${key}`},
        // workerd exposes redirects in manual mode. The handler rejects every
        // non-success status and never forwards this bearer to a Location URL.
        body, redirect: 'manual', signal,
      });
    } catch {
      throw Error('Recipe provider unavailable');
    }
  };
  return Object.freeze({getSecret, transport});
}
