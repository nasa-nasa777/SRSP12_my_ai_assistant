const express = require('express');
const cors = require('cors');
const rateLimit = require('express-rate-limit');
const config = require('./config');
const storage = require('./storage');
const openai = require('./openai');
const { ROLES, getRole } = require('./roles');
const { requestLogger, log } = require('./logger');

const AppError = openai.AppError;
const app = express();

app.use(cors());
app.use(express.json({ limit: '100kb' }));
app.use(requestLogger);

// Ограничение количества запросов к ИИ (защита от спама и лишних расходов).
const chatLimiter = rateLimit({
  windowMs: config.rateLimitWindowMs,
  max: config.rateLimitMax,
  standardHeaders: true,
  legacyHeaders: false,
  handler: (req, res) =>
    res.status(429).json({ success: false, code: 'RATE_LIMIT', error: 'Слишком много запросов. Подождите минуту.' }),
});

// ---------- Валидация ----------
function validateChat(body) {
  if (!body || typeof body !== 'object') throw new AppError(400, 'BAD_REQUEST', 'Тело запроса должно быть JSON');
  const { message, conversationId, role } = body;
  if (typeof message !== 'string' || !message.trim())
    throw new AppError(400, 'EMPTY_MESSAGE', 'Поле message обязательно и не может быть пустым');
  if (message.length > 4000) throw new AppError(400, 'TOO_LONG', 'Сообщение слишком длинное (максимум 4000 символов)');
  if (conversationId !== undefined && conversationId !== null && !/^[\w-]{1,64}$/.test(String(conversationId)))
    throw new AppError(400, 'BAD_CONVERSATION_ID', 'Некорректный conversationId');
  if (role !== undefined && role !== null && !ROLES[role])
    throw new AppError(400, 'BAD_ROLE', `Неизвестная роль. Доступны: ${Object.keys(ROLES).join(', ')}`);
  return { message: message.trim(), conversationId: conversationId || null, role: role || null };
}

// Контекст диалога: System Prompt + последние N сообщений + новое сообщение.
function buildMessages(conv, message) {
  const history = conv.messages.slice(-config.contextMessages).map((m) => ({ role: m.role, content: m.content }));
  return [{ role: 'system', content: getRole(conv.role).prompt }, ...history, { role: 'user', content: message }];
}

function prepare(req) {
  const { message, conversationId, role } = validateChat(req.body);
  const conv = storage.getOrCreate(conversationId || storage.newId('conv'), role || 'assistant');
  if (role && role !== conv.role) storage.setRole(conv.id, role);
  return { conv, message, messages: buildMessages(conv, message) };
}

function saveExchange(conv, message, reply, usage, req) {
  storage.addMessage(conv.id, 'user', message);
  const aiMsg = storage.addMessage(conv.id, 'assistant', reply);
  storage.recordRequest({
    ok: true,
    role: conv.role,
    client: req.ip,
    promptTokens: usage.prompt_tokens || 0,
    completionTokens: usage.completion_tokens || 0,
  });
  return aiMsg;
}

function recordFail(req, role) {
  storage.recordRequest({ ok: false, role: role || 'assistant', client: req.ip });
}

// ---------- Маршруты ----------
app.get('/api/health', (req, res) => {
  res.json({ success: true, status: 'ok', model: config.openaiModel, mockMode: config.mockMode, hasKey: !!config.openaiKey });
});

app.get('/api/roles', (req, res) => {
  res.json({ success: true, roles: Object.entries(ROLES).map(([id, r]) => ({ id, title: r.title })) });
});

// Обязательный endpoint из задания.
app.post('/api/chat', chatLimiter, async (req, res, next) => {
  let role;
  try {
    const { conv, message, messages } = prepare(req);
    role = conv.role;
    const { reply, usage } = await openai.complete(messages);
    const aiMsg = saveExchange(conv, message, reply, usage, req);
    res.json({ success: true, reply, conversationId: conv.id, messageId: aiMsg.id, createdAt: aiMsg.createdAt });
  } catch (e) {
    if (e.status !== 400) recordFail(req, role);
    next(e);
  }
});

// Дополнительная функция: Streaming Response (Server-Sent Events).
app.post('/api/chat/stream', chatLimiter, async (req, res, next) => {
  let role;
  let started = false;
  const send = (obj) => res.write(`data: ${JSON.stringify(obj)}\n\n`);
  try {
    const { conv, message, messages } = prepare(req);
    role = conv.role;
    const startStream = () => {
      if (started) return;
      started = true;
      res.status(200).set({
        'Content-Type': 'text/event-stream; charset=utf-8',
        'Cache-Control': 'no-cache',
        Connection: 'keep-alive',
      });
      res.flushHeaders();
      send({ type: 'start', conversationId: conv.id });
    };
    const { reply, usage } = await openai.stream(messages, (text) => {
      startStream();
      send({ type: 'delta', text });
    });
    startStream();
    const aiMsg = saveExchange(conv, message, reply, usage, req);
    send({ type: 'done', reply, conversationId: conv.id, messageId: aiMsg.id, createdAt: aiMsg.createdAt });
    res.end();
  } catch (e) {
    if (e.status !== 400) recordFail(req, role);
    if (!started) return next(e);
    log({ level: 'error', code: e.code || 'STREAM_ERROR', message: e.message });
    send({ type: 'error', code: e.code || 'SERVER_ERROR', error: e.message || 'Ошибка сервера' });
    res.end();
  }
});

app.get('/api/conversations', (req, res) => {
  res.json({ success: true, conversations: storage.listConversations() });
});

app.post('/api/conversations', (req, res, next) => {
  try {
    const role = req.body && req.body.role;
    if (role && !ROLES[role]) throw new AppError(400, 'BAD_ROLE', 'Неизвестная роль');
    const conv = storage.createConversation({ role: role || 'assistant' });
    res.status(201).json({ success: true, conversation: conv });
  } catch (e) {
    next(e);
  }
});

app.get('/api/conversations/:id', (req, res, next) => {
  const conv = storage.getConversation(req.params.id);
  if (!conv) return next(new AppError(404, 'NOT_FOUND', 'Диалог не найден'));
  res.json({ success: true, conversation: conv });
});

app.delete('/api/conversations/:id', (req, res, next) => {
  if (!storage.deleteConversation(req.params.id)) return next(new AppError(404, 'NOT_FOUND', 'Диалог не найден'));
  res.json({ success: true });
});

// Дополнительная функция: панель администратора (статистика и расходы).
app.get('/api/admin/stats', (req, res) => {
  const s = storage.getStats();
  const inPrice = Number(process.env.PRICE_INPUT_PER_1M || 0.15);
  const outPrice = Number(process.env.PRICE_OUTPUT_PER_1M || 0.6);
  const cost = (s.promptTokens / 1e6) * inPrice + (s.completionTokens / 1e6) * outPrice;
  res.json({
    success: true,
    stats: {
      totalRequests: s.totalRequests,
      successRequests: s.successRequests,
      failedRequests: s.failedRequests,
      promptTokens: s.promptTokens,
      completionTokens: s.completionTokens,
      estimatedCostUsd: Number(cost.toFixed(6)),
      conversations: storage.conversationCount(),
      messages: storage.messageCount(),
      activeClients: Object.keys(s.clients).length,
      byRole: s.byRole,
      byDay: s.byDay,
      model: config.openaiModel,
    },
  });
});

app.use((req, res) => res.status(404).json({ success: false, code: 'NOT_FOUND', error: 'Маршрут не найден' }));

// Единый обработчик ошибок.
// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ success: false, code: 'BAD_JSON', error: 'Некорректный JSON' });
  }
  const status = err.status || 500;
  if (status >= 500) log({ level: 'error', code: err.code || 'SERVER_ERROR', message: err.message });
  res.status(status).json({
    success: false,
    code: err.code || 'SERVER_ERROR',
    error: status >= 500 && !err.code ? 'Внутренняя ошибка сервера' : err.message,
  });
});

module.exports = app;
