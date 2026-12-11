// Журнал запросов: каждая строка — JSON с временем, методом, путём, статусом и длительностью.
const fs = require('fs');
const path = require('path');
const config = require('./config');

fs.mkdirSync(config.logDir, { recursive: true });
const LOG_FILE = path.join(config.logDir, 'requests.log');

function write(entry) {
  const line = JSON.stringify({ time: new Date().toISOString(), ...entry });
  fs.appendFile(LOG_FILE, line + '\n', () => {});
  console.log(line);
}

function requestLogger(req, res, next) {
  const start = Date.now();
  res.on('finish', () => {
    write({
      method: req.method,
      path: req.originalUrl,
      status: res.statusCode,
      ms: Date.now() - start,
      ip: req.ip,
    });
  });
  next();
}

module.exports = { requestLogger, log: write, LOG_FILE };
