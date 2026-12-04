import test from 'node:test';
import assert from 'node:assert/strict';
import groq from '../src/secure-groq-handler.js';

import {
  createWorkerDeepSeekDependencies,
  DEEPSEEK_COMPLETIONS_URL,
  DEEPSEEK_MODEL,
} from '../runtime/discover-deepseek-dependencies.mjs';

const syntheticKey = 'unit-test-deepseek-placeholder';

function fixture() {
  const env = {
    VELORA_DEEPSEEK_API_KEY: syntheticKey,
  };

  const calls = [];
  const controller = new AbortController();

  const input = {
    model: 'openai/gpt-oss-20b',
    temperature: 0.2,
    reasoning_effort: 'low',
    include_reasoning: false,
    max_completion_tokens: 2048,
    response_format: {type: 'json_object'},
    messages: [
      {role: 'system', content: 'Return JSON recipes.'},
      {
        role: 'user',
        content: JSON.stringify({
          maxRecipes: 1,
          inventory: [
            {
              id: 'i1',
              name: 'Rice',
              quantity: 2,
              unit: 'kg',
            },
          ],
        }),
      },
    ],
  };

  let reply = async () => new Response(
    JSON.stringify({
      choices: [{
        finish_reason: 'stop',
        message: {
          content: JSON.stringify({recipes: []}),
        },
      }],
    }),
    {status: 200},
  );

  const deps = createWorkerDeepSeekDependencies(
    env,
    async (url, options) => {
      calls.push({url, options});
      return reply(url, options);
    },
  );

  const options = () => ({
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${syntheticKey}`,
    },
    body: JSON.stringify(input),
    redirect: 'error',
    signal: controller.signal,
  });

  return {
    env,
    calls,
    controller,
    input,
    deps,
    options,
    reply: fn => { reply = fn; },
    invoke: () => deps.transport(
      groq.GROQ_COMPLETIONS_URL,
      options(),
    ),
  };
}

const safeError = error =>
  error instanceof Error &&
  error.message === 'Recipe provider unavailable';

test('DeepSeek uses pinned endpoint and current model', async () => {
  const f = fixture();
  const response = await f.invoke();

  assert.equal(response.status, 200);
  assert.equal(f.calls.length, 1);

  const call = f.calls[0];
  const request = JSON.parse(call.options.body);

  assert.equal(call.url, DEEPSEEK_COMPLETIONS_URL);
  assert.equal(request.model, DEEPSEEK_MODEL);
  assert.deepEqual(request.thinking, {type: 'disabled'});
  assert.equal(request.max_tokens, 2048);
  assert.equal(request.stream, false);
  assert.deepEqual(request.response_format, {
    type: 'json_object',
  });
  assert.deepEqual(request.messages, f.input.messages);
  assert.equal(request.include_reasoning, undefined);
  assert.equal(request.max_completion_tokens, undefined);
  assert.equal(request.reasoning_effort, undefined);
  assert.equal(call.options.signal, f.controller.signal);
  assert.equal(call.options.redirect, 'manual');
  assert.equal(
    call.options.headers.Authorization,
    `Bearer ${syntheticKey}`,
  );
  assert.equal(call.options.body.includes(syntheticKey), false);
});

test('missing DeepSeek key does not dispatch', async () => {
  const f = fixture();
  delete f.env.VELORA_DEEPSEEK_API_KEY;

  assert.equal(f.deps.getSecret(), null);
  await assert.rejects(f.invoke(), safeError);
  assert.equal(f.calls.length, 0);
});

test('invalid secret does not dispatch', async () => {
  const f = fixture();
  f.env.VELORA_DEEPSEEK_API_KEY = 'invalid key';

  await assert.rejects(f.invoke(), safeError);
  assert.equal(f.calls.length, 0);
});

test('Groq secret is not accepted as a DeepSeek binding', async () => {
  const f = fixture();

  delete f.env.VELORA_DEEPSEEK_API_KEY;
  f.env.VELORA_GROQ_API_KEY = syntheticKey;

  await assert.rejects(f.invoke(), safeError);
  assert.equal(f.calls.length, 0);
});

test('caller-selected URL is rejected', async () => {
  const f = fixture();

  await assert.rejects(
    f.deps.transport(
      'https://untrusted.example/chat/completions',
      f.options(),
    ),
    safeError,
  );
  assert.equal(f.calls.length, 0);
});

test('wrong authorization is rejected', async () => {
  const f = fixture();
  const options = f.options();

  options.headers.Authorization = 'Bearer incorrect';

  await assert.rejects(
    f.deps.transport(groq.GROQ_COMPLETIONS_URL, options),
    safeError,
  );
  assert.equal(f.calls.length, 0);
});

test('unexpected content type is rejected', async () => {
  const f = fixture();
  const options = f.options();

  options.headers['Content-Type'] = 'text/plain';

  await assert.rejects(
    f.deps.transport(groq.GROQ_COMPLETIONS_URL, options),
    safeError,
  );
  assert.equal(f.calls.length, 0);
});

test('unexpected request method is rejected', async () => {
  const f = fixture();
  const options = f.options();

  options.method = 'GET';

  await assert.rejects(
    f.deps.transport(groq.GROQ_COMPLETIONS_URL, options),
    safeError,
  );
  assert.equal(f.calls.length, 0);
});

test('aborted request does not dispatch', async () => {
  const f = fixture();
  f.controller.abort();

  await assert.rejects(f.invoke(), safeError);
  assert.equal(f.calls.length, 0);
});

test('invalid JSON is rejected', async () => {
  const f = fixture();
  const options = f.options();
  options.body = '{invalid';

  await assert.rejects(
    f.deps.transport(groq.GROQ_COMPLETIONS_URL, options),
    safeError,
  );
  assert.equal(f.calls.length, 0);
});

test('caller model substitution is rejected', async () => {
  const f = fixture();
  f.input.model = 'unapproved-model';

  await assert.rejects(f.invoke(), safeError);
  assert.equal(f.calls.length, 0);
});

test('unexpected provider options are rejected', async () => {
  const f = fixture();
  f.input.tools = [];

  await assert.rejects(f.invoke(), safeError);
  assert.equal(f.calls.length, 0);
});

test('unexpected message roles are rejected', async () => {
  const f = fixture();
  f.input.messages[0].role = 'assistant';

  await assert.rejects(f.invoke(), safeError);
  assert.equal(f.calls.length, 0);
});

test('oversized request is rejected', async () => {
  const f = fixture();
  f.input.messages[1].content = 'x'.repeat(40000);

  await assert.rejects(f.invoke(), safeError);
  assert.equal(f.calls.length, 0);
});

test('secret in request payload is rejected', async () => {
  const f = fixture();
  f.input.messages[1].content = syntheticKey;

  await assert.rejects(f.invoke(), safeError);
  assert.equal(f.calls.length, 0);
});

test('JSON escaped credential is rejected after decoding', async () => {
  const f = fixture();
  f.input.messages[1].content = syntheticKey;

  const options = f.options();
  options.body = options.body.replace(
    syntheticKey,
    '\\u0075' + syntheticKey.slice(1),
  );

  assert.equal(options.body.includes(syntheticKey), false);

  await assert.rejects(
    f.deps.transport(groq.GROQ_COMPLETIONS_URL, options),
    safeError,
  );
  assert.equal(f.calls.length, 0);
});

test('provider redirect is never followed by adapter', async () => {
  const f = fixture();

  f.reply(async () => new Response(null, {
    status: 302,
    headers: {Location: 'https://untrusted.example/'},
  }));

  const response = await f.invoke();

  assert.equal(response.status, 302);
  assert.equal(f.calls.length, 1);
  assert.equal(f.calls[0].options.redirect, 'manual');
});

for (const status of [400, 401, 402, 403, 429, 500, 503]) {
  test(`HTTP ${status} remains visible to canonical handler`, async () => {
    const f = fixture();

    f.reply(async () => new Response(
      'synthetic provider error',
      {status},
    ));

    const response = await f.invoke();

    assert.equal(response.status, status);
    assert.equal(f.calls.length, 1);
  });
}

test('transport exception is sanitized and not retried', async () => {
  const f = fixture();

  f.reply(async () => {
    throw Error(`private error: ${syntheticKey}`);
  });

  await assert.rejects(f.invoke(), safeError);
  assert.equal(f.calls.length, 1);
});

test('provider response body is not rewritten', async () => {
  const f = fixture();

  const raw = JSON.stringify({
    choices: [{
      finish_reason: 'length',
      message: {content: 'invalid partial JSON'},
    }],
  });

  f.reply(async () => new Response(raw));

  const response = await f.invoke();

  assert.equal(await response.text(), raw);
  assert.equal(f.calls.length, 1);
});
