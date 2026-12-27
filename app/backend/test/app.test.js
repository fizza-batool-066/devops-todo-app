const test = require('node:test');
const assert = require('node:assert');
const crypto = require('node:crypto');
const { createApp } = require('../src/app');

// Credentials are random per run, so none are stored in the repository.
const user = 'tester';
const password = crypto.randomUUID();
const secret = crypto.randomUUID();

function memoryStore() {
  let next = 1;
  const tasks = new Map();
  return {
    ping: async () => {},
    list: async () => [...tasks.values()],
    add: async (title) => {
      const task = { id: next++, title, done: false };
      tasks.set(task.id, task);
      return task;
    },
    setDone: async (id, done) => {
      const task = tasks.get(id);
      if (!task) return null;
      task.done = done;
      return task;
    },
    remove: async (id) => tasks.delete(id),
  };
}

async function start(t) {
  const server = createApp({ store: memoryStore(), user, password, secret }).listen(0);
  t.after(() => server.close());
  const base = `http://127.0.0.1:${server.address().port}`;
  const call = async (method, path, body, token) => {
    const res = await fetch(base + path, {
      method,
      headers: {
        'content-type': 'application/json',
        ...(token && { authorization: `Bearer ${token}` }),
      },
      body: body && JSON.stringify(body),
    });
    const text = await res.text();
    const json = res.headers.get('content-type')?.includes('json');
    return { status: res.status, body: json ? JSON.parse(text) : text };
  };
  const login = async () => (await call('POST', '/api/login', { username: user, password })).body.token;
  return { call, login };
}

test('wrong password is rejected', async (t) => {
  const { call } = await start(t);
  const res = await call('POST', '/api/login', { username: user, password: 'nope' });
  assert.strictEqual(res.status, 401);
});

test('tasks need a valid token', async (t) => {
  const { call, login } = await start(t);
  assert.strictEqual((await call('GET', '/api/tasks')).status, 401);
  const forged = `${(await login()).split('.')[0]}.forged`;
  assert.strictEqual((await call('GET', '/api/tasks', null, forged)).status, 401);
});

test('add, list, complete and delete a task', async (t) => {
  const { call, login } = await start(t);
  const token = await login();
  const added = await call('POST', '/api/tasks', { title: '  Write Dockerfiles ' }, token);
  assert.strictEqual(added.status, 201);
  assert.strictEqual(added.body.title, 'Write Dockerfiles');
  assert.strictEqual((await call('GET', '/api/tasks', null, token)).body.length, 1);
  const done = await call('PATCH', `/api/tasks/${added.body.id}`, { done: true }, token);
  assert.strictEqual(done.body.done, true);
  assert.strictEqual((await call('DELETE', `/api/tasks/${added.body.id}`, null, token)).status, 204);
  assert.deepStrictEqual((await call('GET', '/api/tasks', null, token)).body, []);
});

test('empty, over-long and non-text titles are rejected', async (t) => {
  const { call, login } = await start(t);
  const token = await login();
  for (const title of ['', '   ', 'x'.repeat(201), 42]) {
    assert.strictEqual((await call('POST', '/api/tasks', { title }, token)).status, 400);
  }
});

test('unknown or non-numeric ids give 404', async (t) => {
  const { call, login } = await start(t);
  const token = await login();
  for (const id of ['999', 'abc', '99999999999']) {
    assert.strictEqual((await call('DELETE', `/api/tasks/${id}`, null, token)).status, 404);
  }
});

test('health and metrics are public', async (t) => {
  const { call } = await start(t);
  assert.strictEqual((await call('GET', '/health')).status, 200);
  const metrics = await call('GET', '/metrics');
  assert.match(metrics.body, /http_request_duration_seconds/);
});
