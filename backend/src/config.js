const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

const num = (v, d) => {
  const n = Number(v);
  return Number.isFinite(n) && n > 0 ? n : d;
};

module.exports = {
  port: num(process.env.PORT, 3000),
  openaiKey: (process.env.OPENAI_API_KEY || '').trim(),
  openaiModel: process.env.OPENAI_MODEL || 'gpt-4o-mini',
  openaiTimeoutMs: num(process.env.OPENAI_TIMEOUT_MS, 30000),
  contextMessages: num(process.env.CONTEXT_MESSAGES, 20),
  rateLimitWindowMs: num(process.env.RATE_LIMIT_WINDOW_MS, 60000),
  rateLimitMax: num(process.env.RATE_LIMIT_MAX, 20),
  mockMode: String(process.env.MOCK_MODE).toLowerCase() === 'true',
  dataDir: process.env.DATA_DIR || path.join(__dirname, '..', 'data'),
  logDir: process.env.LOG_DIR || path.join(__dirname, '..', 'logs'),
};
