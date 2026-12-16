import test from 'node:test';
import assert from 'node:assert/strict';
import {createDiscoverGenerationRouter} from '../runtime/discover-provider-router.mjs';

test('canonical generation configures exactly one Groq provider', async () => {
  const key = 'synthetic-groq-placeholder';
  const legacy = {
    VELORA_GEMINI_API_KEY: 'AIza' + 'A'.repeat(35),
    VELORA_DEEPSEEK_API_KEY: 'synthetic-deepseek-placeholder',
  };

  let calls = 0;
  const deny = async () => {
    calls++;
    throw Error('Unexpected provider dispatch');
  };

  for (const [env, expected] of [
    [{}, null],
    [legacy, null],
    [{...legacy, VELORA_GROQ_API_KEY: 'invalid key'}, null],
    [{VELORA_GROQ_API_KEY: key}, key],
    [{...legacy, VELORA_GROQ_API_KEY: key}, key],
  ]) {
    const router = createDiscoverGenerationRouter(env, deny);

    assert.equal(router.getSecret(), expected);
    assert.deepEqual(Object.keys(router).sort(), ['getSecret', 'transport']);
    assert.equal(Object.isFrozen(router), true);

    await assert.rejects(() => router.transport(
      'https://example.invalid', {}
    ));
  }

  assert.equal(calls, 0);
});

test('canonical Groq adapter rejects unsafe dispatch and preserves HTTP status', async () => {
  const key = 'synthetic-groq-placeholder';
  const endpoint = 'https://api.groq.com/openai/v1/chat/completions';
  const calls = [];

  const router = createDiscoverGenerationRouter({
    VELORA_GROQ_API_KEY: key,
  }, async (url, init) => {
    calls.push({url, init});
    return {status: 429};
  });

  const request = {
    method: 'POST',
    headers: {Authorization: `Bearer ${key}`},
    body: JSON.stringify({messages: []}),
    redirect: 'error',
    signal: new AbortController().signal,
  };

  await assert.rejects(() => router.transport(
    'https://example.invalid', request
  ));

  await assert.rejects(() => router.transport(endpoint, {
    ...request, method: 'GET',
  }));

  await assert.rejects(() => router.transport(endpoint, {
    ...request, headers: {Authorization: 'Bearer invalid'},
  }));

  await assert.rejects(() => router.transport(endpoint, {
    ...request, body: JSON.stringify({credential: key}),
  }));

  await assert.rejects(() => router.transport(endpoint, {
    ...request, body: 'x'.repeat(32769),
  }));

  const controller = new AbortController();
  controller.abort();

  await assert.rejects(() => router.transport(endpoint, {
    ...request, signal: controller.signal,
  }));

  assert.equal(calls.length, 0);

  const response = await router.transport(endpoint, request);

  assert.equal(response.status, 429);
  assert.equal(calls.length, 1);
  assert.equal(calls[0].url, endpoint);
  assert.equal(calls[0].init.redirect, 'manual');
});
