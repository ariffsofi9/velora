import groq from '../src/secure-groq-handler.js';

function resetDelay(value) {
  // Groq reset values are durations, for example 2m59.56s or 7.66s.
  const match = /^(?:(\d+)d)?(?:(\d+)h)?(?:(\d+)m)?(?:(\d+(?:\.\d+)?)s)?(?:(\d+(?:\.\d+)?)ms)?$/.exec(value ?? '');
  if (!match || !value) return 0;
  const [, days = 0, hours = 0, minutes = 0, seconds = 0, millis = 0] = match;
  const delay = Math.ceil((Number(days) * 86400 + Number(hours) * 3600 +
    Number(minutes) * 60 + Number(seconds)) * 1000 + Number(millis));
  return Number.isSafeInteger(delay) ? delay : 0;
}

// Trusted backend wiring for the canonical AI handler.
export function createWorkerGroqDependencies(env, fetcher = globalThis.fetch, now = Date.now) {
  if (typeof fetcher !== 'function') throw Error('Invalid recipe provider setup');

  const getSecret = () => {
    const key = env?.VELORA_GROQ_API_KEY;
    return typeof key === 'string' && /^[A-Za-z0-9_-]{16,256}$/.test(key) ? key : null;
  };

  let limitedUntil = 0;
  const isProviderLimited = () => now() < limitedUntil;

  const transport = async (url, {method, headers, body, redirect, signal} = {}) => {
    const key = getSecret();
    if (!key || url !== groq.GROQ_COMPLETIONS_URL || method !== 'POST' ||
        redirect !== 'error' || headers?.Authorization !== `Bearer ${key}` ||
        typeof body !== 'string' || Buffer.byteLength(body) > 32768 ||
        body.includes(key) || !signal || signal.aborted) {
      throw Error('Recipe provider unavailable');
    }
    try {
      const response = await fetcher(groq.GROQ_COMPLETIONS_URL, {
        method: 'POST',
        headers: {'Content-Type': 'application/json', Authorization: `Bearer ${key}`},
        // workerd exposes redirects in manual mode. The handler rejects every
        // non-success status and never forwards this bearer to a Location URL.
        body, redirect: 'manual', signal,
      });
      if (response.ok || response.status === 429) {
        const headers = response.headers;
        const retryAfter = response.status === 429 ? headers.get('retry-after') : null;
        const delays = [
          retryAfter !== null && /^\d+(?:\.\d+)?$/.test(retryAfter)
            ? Math.ceil(Number(retryAfter) * 1000) : 0,
          ...['requests', 'tokens'].map(kind =>
            /^0+$/.test(headers.get(`x-ratelimit-remaining-${kind}`) ?? '')
              ? resetDelay(headers.get(`x-ratelimit-reset-${kind}`)) : 0),
        ];
        const observedAt = now();
        for (const delay of delays) {
          if (delay > 0 && Number.isSafeInteger(observedAt + delay)) {
            limitedUntil = Math.max(limitedUntil, observedAt + delay);
          }
        }
      }
      return response;
    } catch {
      throw Error('Recipe provider unavailable');
    }
  };
  return Object.freeze({getSecret, transport, isProviderLimited});
}
