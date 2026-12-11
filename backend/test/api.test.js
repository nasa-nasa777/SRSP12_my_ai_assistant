// Тесты API. Запуск: npm test
// OpenAI подменяется локальным фейковым сервером, настоящий ключ не нужен.
const { test, before, after } = require('node:test');
const assert = require('node:assert');
const http = require('node:http');
const os = require('node:os');
const path = require('node:path');
const fs = require('node:fs');

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'ai-test-'));
process.env.DATA_DIR = path.join(tmp, 'data');
process.env.LOG_DIR = path.join(tmp, 'logs');
process.env.OPENAI_API_KEY = 'test-key';
process.env.MOCK_MODE = 'false';
process.env.RATE_LIMIT_MAX = '1000';
process.env.OPENAI_TIMEOUT_MS = '500';

let fakeMode = 'ok';
let lastBody = null;
const realFetch = global.fetch;
global.fetch = async (url, opts) => {
  if (!String(url).includes('api.openai.com')) return realFetch(url, opts);
  lastBody = JSON.parse(opts.body);
  if (fakeMode === 'auth') return new Response(JSON.stringify({ error: { message: 'bad key' } }), { status: 401 });
  if (fakeMode === 'timeout') {
    return new Promise((_, reject) => {
      opts.signal.addEventListener('abort', () => {
        const e = new Error('aborted');
        e.name = 'AbortError';
        reject(e);
      });
    });
  }
  if (lastBody.stream) {
    const parts = ['Flu', 'tter', ' — UI'];
    const body = parts
      .map((p) => `data: ${JSON.stringify({ choices: [{ delta: { content: p } }] })}\n\n`)
      .concat([`data: ${JSON.stringify({ choices: [], usage: { prompt_tokens: 5, completion_tokens: 3 } })}\n\n`, 'data: [DONE]\n\n'])
      .join('');
    return new Response(body, { status: 200 });
  }
  return new Response(
    JSON.stringify({ choices: [{ message: { content: 'Flutter — это UI-фреймворк' } }], usage: { prompt_tokens: 10, completion_tokens: 6 } }),
    { status: 200 },
  );
};

const app = require('../src/app');
let server;
let base;

before(async () => {
  server = http.createServer(app);
  await new Promise((r) => server.listen(0, r));
  base = `http://127.0.0.1:${server.address().port}`;
});
after(() => server.close());

const post = (p, body) =>
  realFetch(base + p, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });

test('POST /api/chat возвращает ответ AI в формате задания', async () => {
  fakeMode = 'ok';
  const res = await post('/api/chat', { message: 'Что такое Flutter?', conversationId: 'conv_001' });
  const json = await res.json();
  assert.strictEqual(res.status, 200);
  assert.strictEqual(json.success, true);
  assert.strictEqual(json.reply, 'Flutter — это UI-фреймворк');
  assert.strictEqual(json.conversationId, 'conv_001');
  assert.strictEqual(lastBody.messages[0].role, 'system');
});

test('контекст диалога передаётся в OpenAI', async () => {
  await post('/api/chat', { message: 'А Dart?', conversationId: 'conv_001' });
  const roles = lastBody.messages.map((m) => m.role);
  assert.deepStrictEqual(roles, ['system', 'user', 'assistant', 'user']);
});

test('история сохраняется и удаляется', async () => {
  const list = await (await realFetch(base + '/api/conversations')).json();
  assert.ok(list.conversations.find((c) => c.id === 'conv_001'));
  const conv = await (await realFetch(base + '/api/conversations/conv_001')).json();
  assert.strictEqual(conv.conversation.messages.length, 4);
  const del = await realFetch(base + '/api/conversations/conv_001', { method: 'DELETE' });
  assert.strictEqual(del.status, 200);
  const gone = await realFetch(base + '/api/conversations/conv_001');
  assert.strictEqual(gone.status, 404);
});

test('валидация: пустое сообщение и неверная роль → 400', async () => {
  assert.strictEqual((await post('/api/chat', { message: '  ' })).status, 400);
  assert.strictEqual((await post('/api/chat', { message: 'hi', role: 'hacker' })).status, 400);
});

test('выбор роли меняет System Prompt', async () => {
  fakeMode = 'ok';
  await post('/api/chat', { message: 'hello', role: 'translator' });
  assert.match(lastBody.messages[0].content, /переводчик/);
});

test('ошибка ключа OpenAI → 502 с понятным текстом', async () => {
  fakeMode = 'auth';
  const res = await post('/api/chat', { message: 'test' });
  const json = await res.json();
  assert.strictEqual(res.status, 502);
  assert.strictEqual(json.code, 'OPENAI_AUTH');
});

test('таймаут OpenAI → 504', async () => {
  fakeMode = 'timeout';
  const res = await post('/api/chat', { message: 'test' });
  assert.strictEqual(res.status, 504);
});

test('streaming отдаёт кусочки и финальный ответ', async () => {
  fakeMode = 'ok';
  const res = await post('/api/chat/stream', { message: 'stream me', conversationId: 'conv_s' });
  const text = await res.text();
  const events = text
    .split('\n\n')
    .filter((l) => l.startsWith('data:'))
    .map((l) => JSON.parse(l.slice(5)));
  assert.deepStrictEqual(events.filter((e) => e.type === 'delta').map((e) => e.text), ['Flu', 'tter', ' — UI']);
  const done = events.find((e) => e.type === 'done');
  assert.strictEqual(done.reply, 'Flutter — UI');
});

test('панель администратора считает запросы и токены', async () => {
  const json = await (await realFetch(base + '/api/admin/stats')).json();
  assert.ok(json.stats.totalRequests >= 5);
  assert.ok(json.stats.failedRequests >= 2);
  assert.ok(json.stats.promptTokens > 0);
});
