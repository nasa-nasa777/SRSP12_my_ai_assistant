const app = require('./app');
const config = require('./config');

app.listen(config.port, '0.0.0.0', () => {
  console.log(`\n  Мой AI-помощник — backend запущен: http://localhost:${config.port}`);
  console.log(`  Модель: ${config.openaiModel}`);
  if (config.mockMode) console.log('  ВНИМАНИЕ: включён тестовый режим MOCK_MODE (без OpenAI)');
  else if (!config.openaiKey) console.log('  ВНИМАНИЕ: OPENAI_API_KEY не задан в backend/.env');
  console.log('');
});
