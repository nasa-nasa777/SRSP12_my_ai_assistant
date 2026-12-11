// Хранилище истории диалогов и статистики.
// Простая файловая база данных (JSON) — данные не пропадают после перезапуска сервера.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const config = require('./config');

const DB_FILE = path.join(config.dataDir, 'db.json');

const emptyDb = () => ({
  conversations: {},
  stats: {
    totalRequests: 0,
    successRequests: 0,
    failedRequests: 0,
    promptTokens: 0,
    completionTokens: 0,
    byRole: {},
    byDay: {},
    clients: {},
  },
});

let db = load();

function load() {
  try {
    if (fs.existsSync(DB_FILE)) {
      const parsed = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
      const base = emptyDb();
      return { conversations: parsed.conversations || {}, stats: { ...base.stats, ...(parsed.stats || {}) } };
    }
  } catch (e) {
    console.error('Не удалось прочитать базу, создаю новую:', e.message);
  }
  return emptyDb();
}

function save() {
  fs.mkdirSync(config.dataDir, { recursive: true });
  const tmp = DB_FILE + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(db, null, 2), 'utf8');
  fs.renameSync(tmp, DB_FILE);
}

const newId = (prefix) => `${prefix}_${crypto.randomUUID().replace(/-/g, '').slice(0, 12)}`;

function summary(c) {
  const last = c.messages[c.messages.length - 1];
  return {
    id: c.id,
    title: c.title,
    role: c.role,
    createdAt: c.createdAt,
    updatedAt: c.updatedAt,
    messageCount: c.messages.length,
    lastMessage: last ? last.content.slice(0, 120) : '',
  };
}

module.exports = {
  newId,

  listConversations() {
    return Object.values(db.conversations)
      .sort((a, b) => b.updatedAt.localeCompare(a.updatedAt))
      .map(summary);
  },

  getConversation(id) {
    return db.conversations[id] || null;
  },

  createConversation({ id, role = 'assistant', title = 'Новый чат' } = {}) {
    const now = new Date().toISOString();
    const conv = { id: id || newId('conv'), title, role, createdAt: now, updatedAt: now, messages: [] };
    db.conversations[conv.id] = conv;
    save();
    return conv;
  },

  getOrCreate(id, role) {
    return this.getConversation(id) || this.createConversation({ id, role });
  },

  addMessage(conversationId, role, content) {
    const conv = db.conversations[conversationId];
    if (!conv) throw new Error('Диалог не найден');
    const msg = { id: newId('msg'), role, content, createdAt: new Date().toISOString() };
    conv.messages.push(msg);
    conv.updatedAt = msg.createdAt;
    if (role === 'user' && conv.title === 'Новый чат') {
      conv.title = content.length > 40 ? content.slice(0, 40) + '…' : content;
    }
    save();
    return msg;
  },

  setRole(conversationId, role) {
    const conv = db.conversations[conversationId];
    if (conv && role) {
      conv.role = role;
      save();
    }
  },

  deleteConversation(id) {
    if (!db.conversations[id]) return false;
    delete db.conversations[id];
    save();
    return true;
  },

  recordRequest({ ok, role, client, promptTokens = 0, completionTokens = 0 }) {
    const s = db.stats;
    const day = new Date().toISOString().slice(0, 10);
    s.totalRequests += 1;
    if (ok) s.successRequests += 1;
    else s.failedRequests += 1;
    s.promptTokens += promptTokens;
    s.completionTokens += completionTokens;
    s.byRole[role] = (s.byRole[role] || 0) + 1;
    s.byDay[day] = (s.byDay[day] || 0) + 1;
    if (client) s.clients[client] = new Date().toISOString();
    save();
  },

  getStats() {
    return db.stats;
  },

  conversationCount() {
    return Object.keys(db.conversations).length;
  },

  messageCount() {
    return Object.values(db.conversations).reduce((n, c) => n + c.messages.length, 0);
  },

  // только для тестов
  _reset() {
    db = emptyDb();
    save();
  },
};
