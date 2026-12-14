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

test('real generation routes only to configured eligible Gemini and Groq integrations', () => {
  for (const [env, expected] of [
    [{}, []], [{VELORA_DEEPSEEK_API_KEY: deepseek}, []],
    [{VELORA_GROQ_API_KEY: groq, VELORA_GEMINI_API_KEY: 'invalid key'}, []],
    [{VELORA_GEMINI_API_KEY: gemini}, ['gemini']],
    [{VELORA_GEMINI_API_KEY: gemini, VELORA_GROQ_API_KEY: groq, VELORA_DEEPSEEK_API_KEY: deepseek}, ['gemini','groq']],
  ]) {
    const router = createDiscoverGenerationRouter(env, deny);
    assert.deepEqual([router?.providerName, router?.fallback?.providerName].filter(Boolean), expected);
    assert.equal(router?.parallelProviders, undefined);
  }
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
