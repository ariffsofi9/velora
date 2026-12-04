import groq from '../src/secure-groq-handler.js';

export const DEEPSEEK_COMPLETIONS_URL =
  'https://api.deepseek.com/chat/completions';

export const DEEPSEEK_MODEL = 'deepseek-flash';

const unavailable = () => Error('Recipe provider unavailable');

const record = value =>
  value !== null &&
  typeof value === 'object' &&
  !Array.isArray(value);

const exact = (value, allowed) =>
  record(value) &&
  Object.keys(value).every(key => allowed.includes(key));

export function createWorkerDeepSeekDependencies(
  env,
  fetcher = globalThis.fetch,
) {
  if (typeof fetcher !== 'function') throw unavailable();

  const getSecret = () => {
    const key = env?.VELORA_DEEPSEEK_API_KEY;
    return typeof key === 'string' &&
      /^[A-Za-z0-9_-]{16,256}$/.test(key)
      ? key
      : null;
  };

  const transport = async (
    url,
    {method, headers, body, redirect, signal} = {},
  ) => {
    const key = getSecret();

    // Accept the existing trusted recipe-handler request contract.
    // Never accept a caller-selected outbound destination.
    if (
      !key ||
      url !== groq.GROQ_COMPLETIONS_URL ||
      method !== 'POST' ||
      redirect !== 'error' ||
      headers?.Authorization !== `Bearer ${key}` ||
      headers?.['Content-Type'] !== 'application/json' ||
      typeof body !== 'string' ||
      Buffer.byteLength(body) > 32768 ||
      body.includes(key) ||
      !signal ||
      signal.aborted
    ) {
      throw unavailable();
    }

    let payload;
    try {
      payload = JSON.parse(body);
    } catch {
      throw unavailable();
    }

    if (
      !exact(payload, [
        'model',
        'temperature',
        'reasoning_effort',
        'include_reasoning',
        'max_completion_tokens',
        'response_format',
        'messages',
      ]) ||
      payload.model !== 'openai/gpt-oss-20b' ||
      payload.temperature !== 0.2 ||
      payload.reasoning_effort !== 'low' ||
      payload.include_reasoning !== false ||
      payload.max_completion_tokens !== 2048 ||
      !exact(payload.response_format, ['type']) ||
      payload.response_format.type !== 'json_object' ||
      !Array.isArray(payload.messages) ||
      payload.messages.length !== 2
    ) {
      throw unavailable();
    }

    for (const [index, role] of ['system', 'user'].entries()) {
      const message = payload.messages[index];
      if (
        !exact(message, ['role', 'content']) ||
        message.role !== role ||
        typeof message.content !== 'string' ||
        !message.content.length ||
        message.content.includes(key)
      ) {
        throw unavailable();
      }
    }

    const requestBody = JSON.stringify({
      model: DEEPSEEK_MODEL,
      thinking: {type: 'disabled'},
      max_tokens: 2048,
      temperature: 0.2,
      response_format: {type: 'json_object'},
      messages: payload.messages,
      stream: false,
    });

    if (
      Buffer.byteLength(requestBody) > 32768 ||
      requestBody.includes(key) ||
      signal.aborted
    ) {
      throw unavailable();
    }

    try {
      // Keep the provider response unmodified.
      // The canonical recipe handler must validate it.
      return await fetcher(DEEPSEEK_COMPLETIONS_URL, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${key}`,
        },
        body: requestBody,
        redirect: 'manual',
        signal,
      });
    } catch {
      // Never expose provider credentials or raw transport errors.
      throw unavailable();
    }
  };

  return Object.freeze({
    getSecret,
    transport,
  });
}
