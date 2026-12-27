const { createApp } = require('./app');
const { postgresStore } = require('./store');

const { APP_USER, APP_PASSWORD, TOKEN_SECRET, PORT = '3000' } = process.env;
if (!APP_USER || !APP_PASSWORD || !TOKEN_SECRET) {
  console.error('Set APP_USER, APP_PASSWORD and TOKEN_SECRET');
  process.exit(1);
}

const store = postgresStore();
store.init().then(() => {
  const app = createApp({ store, user: APP_USER, password: APP_PASSWORD, secret: TOKEN_SECRET });
  const server = app.listen(Number(PORT), () => console.log(`API listening on ${PORT}`));
  process.on('SIGTERM', () => server.close(() => process.exit(0)));
}).catch((error) => {
  console.error('Cannot reach the database:', error.message);
  process.exit(1);
});
