// Клиент OpenAI Chat Completions API. Ключ берётся только из .env на сервере.
const config = require('./config');

const OPENAI_URL = 'https://api.openai.com/v1/chat/completions';

class AppError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

function mapOpenAIError(status, body) {
  const apiMsg = body && body.error && body.error.message ? body.error.message : '';
  if (status === 401) return new AppError(502, 'OPENAI_AUTH', 'Неверный API-ключ OpenAI на сервере');
  if (status === 429) return new AppError(503, 'OPENAI_LIMIT', 'Превышен лимит или закончился баланс OpenAI');
  if (status >= 500) return new AppError(502, 'OPENAI_UNAVAILABLE', 'Сервис OpenAI временно недоступен');
  return new AppError(502, 'OPENAI_ERROR', `Ошибка OpenAI: ${apiMsg || status}`);
}

function ensureKey() {
  if (!config.mockMode && !config.openaiKey) {
    throw new AppError(500, 'NO_API_KEY', 'На сервере не задан OPENAI_API_KEY в файле .env');
  }
}

async function request(messages, stream) {
  ensureKey();
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), config.openaiTimeoutMs);
  let res;
  try {
    res = await fetch(OPENAI_URL, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${config.openaiKey}`,
      },
      body: JSON.stringify({
        model: config.openaiModel,
        messages,
        temperature: 0.7,
        stream,
        ...(stream ? { stream_options: { include_usage: true } } : {}),
      }),
      signal: controller.signal,
    });
  } catch (e) {
    clearTimeout(timer);
    if (e.name === 'AbortError') throw new AppError(504, 'TIMEOUT', 'OpenAI не ответил вовремя (таймаут)');
    throw new AppError(502, 'OPENAI_NETWORK', 'Сервер не может связаться с OpenAI');
  }
  if (!res.ok) {
    clearTimeout(timer);
    let body = null;
    try {
      body = await res.json();
    } catch (_) {}
    throw mapOpenAIError(res.status, body);
  }
  return { res, timer, controller };
}

function mockReply(messages) {
  const last = messages[messages.length - 1].content;
  return `(тестовый режим) Вы спросили: «${last}». Включите реальный ключ OpenAI в .env, чтобы получать ответы ИИ.`;
}

/** Обычный ответ целиком. Возвращает { reply, usage }. */
async function complete(messages) {
  if (config.mockMode) return { reply: mockReply(messages), usage: { prompt_tokens: 0, completion_tokens: 0 } };
  const { res, timer } = await request(messages, false);
  try {
    const data = await res.json();
    const reply = data.choices && data.choices[0] && data.choices[0].message.content;
    if (!reply) throw new AppError(502, 'OPENAI_EMPTY', 'OpenAI вернул пустой ответ');
    return { reply, usage: data.usage || {} };
  } finally {
    clearTimeout(timer);
  }
}

/** Потоковый ответ (Streaming Response). onDelta вызывается на каждый кусочек текста. */
async function stream(messages, onDelta) {
  if (config.mockMode) {
    const text = mockReply(messages);
    for (const word of text.split(' ')) {
      onDelta(word + ' ');
      await new Promise((r) => setTimeout(r, 40));
    }
    return { reply: text, usage: { prompt_tokens: 0, completion_tokens: 0 } };
  }
  const { res, timer } = await request(messages, true);
  let reply = '';
  let usage = {};
  let buffer = '';
  const decoder = new TextDecoder();
  try {
    for await (const chunk of res.body) {
      buffer += decoder.decode(chunk, { stream: true });
      const lines = buffer.split('\n');
      buffer = lines.pop();
      for (const raw of lines) {
        const line = raw.trim();
        if (!line.startsWith('data:')) continue;
        const payload = line.slice(5).trim();
        if (payload === '[DONE]') continue;
        try {
          const json = JSON.parse(payload);
          if (json.usage) usage = json.usage;
          const delta = json.choices && json.choices[0] && json.choices[0].delta && json.choices[0].delta.content;
          if (delta) {
            reply += delta;
            onDelta(delta);
          }
        } catch (_) {
          // неполная строка — пропускаем
        }
      }
    }
  } catch (e) {
    if (e.name === 'AbortError') throw new AppError(504, 'TIMEOUT', 'OpenAI не ответил вовремя (таймаут)');
    throw e;
  } finally {
    clearTimeout(timer);
  }
  if (!reply) throw new AppError(502, 'OPENAI_EMPTY', 'OpenAI вернул пустой ответ');
  return { reply, usage };
}

module.exports = { complete, stream, AppError };
