import test from 'node:test';
import assert from 'node:assert/strict';
import groq from '../src/secure-groq-handler.js';
import {
  GEMINI_GENERATE_URL,
  createWorkerGeminiDependencies,
} from '../runtime/discover-gemini-dependencies.mjs';

const key = 'synthetic-gemini-placeholder';
const env = {VELORA_GEMINI_API_KEY: key};

const payload = {
  model: 'openai/gpt-oss-20b',
  temperature: 0.2,
  reasoning_effort: 'low',
  include_reasoning: false,
  max_completion_tokens: 2048,
  response_format: {type: 'json_object'},
  messages: [
    {role: 'system', content: 'Return valid recipe JSON.'},
    {role: 'user', content: '{"inventory":[]}'},
  ],
};

function request() {
  return {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${key}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(payload),
    redirect: 'error',
    signal: new AbortController().signal,
  };
}

const completion = (content, reason = 'STOP') => ({
  candidates: [{
    finishReason: reason,
    content: {parts: [{text: content}]},
  }],
});

test('Gemini translates trusted request and response envelopes', async () => {
  let calls = 0;

  const deps = createWorkerGeminiDependencies(env, async (url, options) => {
    calls++;
    assert.equal(url, GEMINI_GENERATE_URL);
    assert.equal(options.method, 'POST');
    assert.equal(options.redirect, 'manual');
    assert.equal(options.headers['x-goog-api-key'], key);
    assert.equal(options.headers.Authorization, undefined);
    assert.equal(options.body.includes(key), false);

    const sent = JSON.parse(options.body);

    assert.equal(sent.generationConfig.responseMimeType, 'application/json');
    assert.equal(sent.generationConfig.maxOutputTokens, 2048);
    const recipe = sent.generationConfig.responseSchema.properties.recipes.items;
    assert.deepEqual(recipe.required, ['title', 'ingredients', 'steps', 'whyRecommended']);
    assert.deepEqual(recipe.properties.ingredients.items.required, ['itemId', 'quantity', 'unit']);
    assert.equal(recipe.properties.ingredients.items.properties.quantity.type, 'NUMBER');
    assert.equal(sent.systemInstruction.parts[0].text, payload.messages[0].content);
    assert.equal(sent.contents[0].parts[0].text, payload.messages[1].content);

    return Response.json(completion('{"recipes":[]}'));
  });

  const response = await deps.transport(
    groq.GROQ_COMPLETIONS_URL,
    request(),
  );

  assert.equal(calls, 1);
  assert.deepEqual(await response.json(), {
    choices: [{
      finish_reason: 'stop',
      message: {content: '{"recipes":[]}'},
    }],
  });
});

test('Gemini preserves explicit HTTP rejection statuses', async () => {
  for (const status of [400, 401, 403, 429, 500, 503]) {
    const deps = createWorkerGeminiDependencies(env, async () =>
      new Response('private provider error', {status}),
    );

    const response = await deps.transport(
      groq.GROQ_COMPLETIONS_URL,
      request(),
    );

    assert.equal(response.status, status);
    assert.equal(await response.text(), '');
  }
});

test('Gemini rejects caller-selected destination', async () => {
  let calls = 0;

  const deps = createWorkerGeminiDependencies(env, async () => {
    calls++;
    throw Error('unexpected dispatch');
  });

  await assert.rejects(
    deps.transport('https://unexpected.invalid', request()),
    /Recipe provider unavailable/,
  );

  assert.equal(calls, 0);
});

test('Gemini rejects missing secret without dispatch', async () => {
  let calls = 0;

  const deps = createWorkerGeminiDependencies({}, async () => {
    calls++;
  });

  assert.equal(deps.getSecret(), null);

  await assert.rejects(
    deps.transport(groq.GROQ_COMPLETIONS_URL, request()),
    /Recipe provider unavailable/,
  );

  assert.equal(calls, 0);
});

test('Gemini rejects incomplete or blocked completion', async () => {
  const invalid = [
    completion('{"recipes":[]}', 'MAX_TOKENS'),
    {candidates: []},
    {promptFeedback: {blockReason: 'SAFETY'}},
    {candidates: [
      completion('{}').candidates[0],
      completion('{}').candidates[0],
    ]},
  ];

  for (const body of invalid) {
    const deps = createWorkerGeminiDependencies(
      env,
      async () => Response.json(body),
    );

    await assert.rejects(
      deps.transport(groq.GROQ_COMPLETIONS_URL, request()),
      /Recipe provider unavailable/,
    );
  }
});

test('Gemini rejects secret echo and oversized response', async () => {
  for (const content of [key, 'x'.repeat(70000)]) {
    const deps = createWorkerGeminiDependencies(
      env,
      async () => Response.json(completion(content)),
    );

    await assert.rejects(
      deps.transport(groq.GROQ_COMPLETIONS_URL, request()),
      /Recipe provider unavailable/,
    );
  }
});

test('Gemini never retries network failure or exposes raw error', async () => {
  let calls = 0;

  const deps = createWorkerGeminiDependencies(env, async () => {
    calls++;
    throw Error(`private failure ${key}`);
  });

  await assert.rejects(
    deps.transport(groq.GROQ_COMPLETIONS_URL, request()),
    error => error.message === 'Recipe provider unavailable',
  );

  assert.equal(calls, 1);
});

test('Gemini rejects an already aborted request', async () => {
  let calls = 0;
  const controller = new AbortController();
  controller.abort();

  const deps = createWorkerGeminiDependencies(env, async () => {
    calls++;
  });

  await assert.rejects(
    deps.transport(groq.GROQ_COMPLETIONS_URL, {
      ...request(),
      signal: controller.signal,
    }),
    /Recipe provider unavailable/,
  );

  assert.equal(calls, 0);
});
