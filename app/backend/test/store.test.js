const test = require('node:test');
const assert = require('node:assert');
const { postgresStore } = require('../src/store');

test('init retries until the database is ready', async () => {
  let calls = 0;
  const pool = {
    on() {},
    query: async () => {
      if (++calls < 3) throw new Error('not ready');
      return { rows: [] };
    },
  };
  await postgresStore(pool).init(5, 1);
  assert.strictEqual(calls, 3);
});

test('init gives up after the last attempt', async () => {
  const pool = { on() {}, query: async () => { throw new Error('down'); } };
  await assert.rejects(postgresStore(pool).init(2, 1), /down/);
});
