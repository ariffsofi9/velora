import groq from '../src/secure-groq-handler.js';

export const GEMINI_MODEL = 'gemini-3.5-flash-lite';

export const GEMINI_GENERATE_URL =
  `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent`;

const unavailable = () => Error('Recipe provider unavailable');
const string = {type: 'STRING'};
const object = (properties, optional = []) => ({
  type: 'OBJECT', properties,
  required: Object.keys(properties).filter(key => !optional.includes(key)),
});
const array = items => ({type: 'ARRAY', items});
const recipeSchema = object({recipes: array(object({
  title: string,
  ingredients: array(object({itemId: string, quantity: {type: 'NUMBER'}, unit: string})),
  steps: array(string),
  whyRecommended: string,
  missingIngredients: {
    ...array(object({name: string, quantity: {type: 'NUMBER'}, unit: string})),
    maxItems: 2,
  },
}, ['missingIngredients']))});

const record = value =>
  value !== null &&
  typeof value === 'object' &&
  !Array.isArray(value);

const exact = (value, allowed) =>
  record(value) &&
  Object.keys(value).every(key => allowed.includes(key));

export function createWorkerGeminiDependencies(
  env,
  fetcher = globalThis.fetch,
) {
  if (typeof fetcher !== 'function') throw unavailable();

  const getSecret = () => {
    const raw = env?.VELORA_GEMINI_API_KEY;
    if (raw === undefined || raw === null) {
      return null;
    }
    if (typeof raw !== 'string') {
      return null;
    }
    if (!raw.trim()) {
      return null;
    }
    let key = raw.trim();
    if ((key.startsWith('"') && key.endsWith('"')) ||
        (key.startsWith("'") && key.endsWith("'"))) {
      key = key.slice(1, -1).trim();
    }
    const ready = /^[A-Za-z0-9_-]{16,256}$/.test(key);
    return ready ? key : null;
  };

  const transport = async (
    url,
    {method, headers, body, redirect, signal} = {},
  ) => {
    const key = getSecret();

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

    let receivedBody = false;
    try {
      const payload = JSON.parse(body);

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
        systemInstruction: {
          parts: [{text: payload.messages[0].content}],
        },
        contents: [{
          role: 'user',
          parts: [{text: payload.messages[1].content}],
        }],
        generationConfig: {
          temperature: 0.2,
          maxOutputTokens: 2048,
          responseMimeType: 'application/json',
          responseSchema: recipeSchema,
        },
      });

      if (
        Buffer.byteLength(requestBody) > 32768 ||
        requestBody.includes(key) ||
        signal.aborted
      ) {
        throw unavailable();
      }

      const response = await fetcher(GEMINI_GENERATE_URL, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': key,
        },
        body: requestBody,
        redirect: 'manual',
        signal,
      });

      // Preserve HTTP rejection status for canonical fallback policy.
      if (!response.ok) {
        try {
          Promise.resolve(response.body?.cancel()).catch(() => {});
        } catch (_) {}
        return new Response(null, {status: response.status});
      }

      if (!response.body?.getReader) throw unavailable();

      const reader = response.body.getReader();
      const chunks = [];
      let size = 0;

      const cancel = () => {
        try {
          Promise.resolve(reader.cancel()).catch(() => {});
        } catch (_) {}
      };

      signal.addEventListener('abort', cancel, {once: true});

      try {
        while (true) {
          if (signal.aborted) throw unavailable();

          const {done, value} = await reader.read();

          if (signal.aborted) throw unavailable();
          if (done) break;

          size += value.byteLength;
          if (size > 65536) throw unavailable();

          chunks.push(Buffer.from(value));
        }
      } finally {
        signal.removeEventListener('abort', cancel);
        cancel();
      }

      const raw = Buffer.concat(chunks).toString('utf8');
      receivedBody = true;

      if (raw.includes(key)) throw unavailable();

      const result = JSON.parse(raw);

      if (
        result.promptFeedback?.blockReason ||
        !Array.isArray(result.candidates) ||
        result.candidates.length !== 1
      ) {
        throw unavailable();
      }

      const candidate = result.candidates[0];

      if (
        candidate.finishReason !== 'STOP' ||
        !Array.isArray(candidate.content?.parts)
      ) {
        throw unavailable();
      }

      const parts = candidate.content.parts.filter(
        part => part?.thought !== true,
      );

      if (
        !parts.length ||
        parts.some(part =>
          !record(part) ||
          typeof part.text !== 'string' ||
          part.functionCall ||
          part.functionResponse ||
          part.inlineData ||
          part.executableCode
        )
      ) {
        throw unavailable();
      }

      const content = parts.map(part => part.text).join('');

      if (
        !content.length ||
        content.length > 24000 ||
        content.includes(key) ||
        signal.aborted
      ) {
        throw unavailable();
      }

      // Adapt the response envelope only.
      // Existing canonical handler validates the recipe itself.
      return Response.json({
        choices: [{
          finish_reason: 'stop',
          message: {content},
        }],
      });
    } catch (_) {
      if (receivedBody && !signal.aborted) throw new groq.ProviderOutputError();
      throw unavailable();
    }
  };

  return Object.freeze({getSecret, transport});
}
