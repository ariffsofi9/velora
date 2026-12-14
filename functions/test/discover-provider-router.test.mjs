import test from 'node:test';
import assert from 'node:assert/strict';
import {createDiscoverGenerationRouter, createDiscoverProviderRouter} from '../runtime/discover-provider-router.mjs';

const groq = 'synthetic-groq-placeholder';
const deepseek = 'synthetic-deepseek-placeholder';
const deny = async () => {
  throw Error('Unexpected network dispatch');
};

test('DeepSeek-only configuration selects DeepSeek', () => {
  const router = createDiscoverProviderRouter({
    VELORA_DEEPSEEK_API_KEY: deepseek,
  }, deny);

  assert.equal(router.providerName, 'deepseek');
  assert.equal(router.getSecret(), deepseek);
  assert.equal(router.fallback, undefined);
});

test('Groq-only configuration selects Groq', () => {
  const router = createDiscoverProviderRouter({
    VELORA_GROQ_API_KEY: groq,
  }, deny);

  assert.equal(router.providerName, 'groq');
  assert.equal(router.getSecret(), groq);
  assert.equal(router.fallback, undefined);
});

test('Both credentials select Groq and DeepSeek fallback', () => {
  const router = createDiscoverProviderRouter({
    VELORA_GROQ_API_KEY: groq,
    VELORA_DEEPSEEK_API_KEY: deepseek,
  }, deny);

  assert.equal(router.providerName, 'groq');
  assert.equal(router.fallback.providerName, 'deepseek');
  assert.equal(router.fallback.getSecret(), deepseek);
});

test('Missing credentials cannot dispatch a live provider', () => {
  const router = createDiscoverProviderRouter({}, deny);

  assert.equal(router.getSecret(), null);
});

test('Invalid Groq credential selects available DeepSeek', () => {
  const router = createDiscoverProviderRouter({
    VELORA_GROQ_API_KEY: 'invalid key',
    VELORA_DEEPSEEK_API_KEY: deepseek,
  }, deny);

  assert.equal(router.providerName, 'deepseek');
  assert.equal(router.getSecret(), deepseek);
});


const gemini = 'synthetic-gemini-placeholder';

test('generation router independently selects available providers', async () => {
  const geminiKey = 'AIza' + 'A'.repeat(35);
  const groqKey = 'gsk_' + 'A'.repeat(52);
  let calls = 0;

  const deny = async () => {
    calls++;
    throw Error('Unexpected provider dispatch');
  };

  const cases = [
    [{}, []],
    [{VELORA_GEMINI_API_KEY: 'invalid'}, []],
    [{VELORA_DEEPSEEK_API_KEY: 'dummy'}, []],
    [{VELORA_GROQ_API_KEY: groqKey}, ['groq']],
    [{VELORA_GEMINI_API_KEY: 'invalid key',
      VELORA_GROQ_API_KEY: groqKey}, ['groq']],
    [{VELORA_GEMINI_API_KEY: geminiKey}, ['gemini']],
    [{VELORA_GEMINI_API_KEY: ' ' + geminiKey}, ['gemini']],
    [{VELORA_GEMINI_API_KEY: geminiKey + '\n'}, ['gemini']],
    [{VELORA_GEMINI_API_KEY: geminiKey,
      VELORA_GROQ_API_KEY: groqKey}, ['gemini', 'groq']]
  ];

  for (const [env, expected] of cases) {
    const router = createDiscoverGenerationRouter(env, deny);
    const providers = router.parallelProviders ?? [];

    assert.deepEqual(providers.map(p => p.providerName), expected);
    assert.equal(Boolean(router.getSecret()), expected.length > 0);
    assert.equal(router.fallback, undefined);

    for (const provider of providers) {
      assert.ok(provider.getSecret());
      await assert.rejects(() => provider.transport(
        'https://example.invalid', {}
      ));
    }

    await assert.rejects(() => router.transport(
      'https://example.invalid', {}
    ));
  }

  assert.equal(calls, 0);
});

test('Gemini-only configuration selects Gemini', () => {
  const router = createDiscoverProviderRouter({
    VELORA_GEMINI_API_KEY: gemini,
  }, deny);

  assert.equal(router.providerName, 'gemini');
  assert.equal(router.getSecret(), gemini);
  assert.equal(router.fallback, undefined);
});

test('Gemini takes priority and Groq is its only fallback', () => {
  const router = createDiscoverProviderRouter({
    VELORA_GEMINI_API_KEY: gemini,
    VELORA_GROQ_API_KEY: groq,
    VELORA_DEEPSEEK_API_KEY: deepseek,
  }, deny);

  assert.equal(router.providerName, 'gemini');
  assert.equal(router.fallback.providerName, 'groq');
  assert.equal(router.fallback.getSecret(), groq);
  assert.equal(router.fallback.fallback, undefined);
});

test('Gemini does not fall back to DeepSeek', () => {
  const router = createDiscoverProviderRouter({
    VELORA_GEMINI_API_KEY: gemini,
    VELORA_DEEPSEEK_API_KEY: deepseek,
  }, deny);

  assert.equal(router.providerName, 'gemini');
  assert.equal(router.fallback, undefined);
});

test('Invalid Gemini key preserves temporary legacy routing', () => {
  const router = createDiscoverProviderRouter({
    VELORA_GEMINI_API_KEY: 'invalid key',
    VELORA_GROQ_API_KEY: groq,
  }, deny);

  assert.equal(router.providerName, 'groq');
});
