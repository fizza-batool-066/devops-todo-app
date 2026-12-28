const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');
const { JSDOM } = require('jsdom');

const read = (name) => fs.readFileSync(path.join(__dirname, '..', name), 'utf8');

// Loads the real page and script against a fake API.
function page(t, { tasks = [], loggedIn = false, status = {} } = {}) {
  const dom = new JSDOM(read('index.html'), { url: 'http://localhost/', runScripts: 'outside-only' });
  t.after(() => dom.window.close());
  const calls = [];
  dom.window.fetch = async (url, options) => {
    calls.push({ url, method: options.method, body: options.body && JSON.parse(options.body) });
    const code = status[url] ?? 200;
    const data = code >= 400 ? { error: 'Wrong username or password' }
      : url === '/api/login' ? { token: 'abc' } : options.method === 'GET' ? tasks : {};
    return { ok: code < 400, status: code, json: async () => data };
  };
  if (loggedIn) dom.window.sessionStorage.setItem('token', 'abc');
  dom.window.eval(read('app.js'));
  const $ = (s) => dom.window.document.querySelector(s);
  const submit = (form) => $(form).dispatchEvent(new dom.window.Event('submit', { cancelable: true }));
  const settle = () => new Promise((resolve) => setTimeout(resolve, 20));
  return { $, submit, settle, calls, window: dom.window };
}

test('shows the login form when logged out', (t) => {
  const { $ } = page(t);
  assert.strictEqual($('#login-form').hidden, false);
  assert.strictEqual($('#board').hidden, true);
});

test('logging in shows the board with the tasks', async (t) => {
  const { $, submit, settle, calls } = page(t, { tasks: [{ id: 1, title: 'Write tests', done: false }] });
  $('[name=username]').value = 'admin';
  $('[name=password]').value = 'x';
  submit('#login-form');
  await settle();
  assert.deepStrictEqual(calls[0], { url: '/api/login', method: 'POST', body: { username: 'admin', password: 'x' } });
  assert.strictEqual($('#board').hidden, false);
  assert.strictEqual($('#tasks span').textContent, 'Write tests');
});

test('a wrong password shows the error', async (t) => {
  const { $, submit, settle } = page(t, { status: { '/api/login': 401 } });
  $('[name=username]').value = 'admin';
  $('[name=password]').value = 'x';
  submit('#login-form');
  await settle();
  assert.strictEqual($('#error').textContent, 'Wrong username or password');
  assert.strictEqual($('#board').hidden, true);
});

test('a title containing HTML stays text', async (t) => {
  const { $, settle } = page(t, { loggedIn: true, tasks: [{ id: 1, title: '<img src=x>', done: true }] });
  await settle();
  assert.strictEqual($('#tasks img'), null);
  assert.strictEqual($('#tasks span').textContent, '<img src=x>');
  assert.ok($('#tasks li').classList.contains('done'));
});

test('adding a task posts it', async (t) => {
  const { $, submit, settle, calls } = page(t, { loggedIn: true });
  await settle();
  $('#task-form [name=title]').value = 'Deploy';
  submit('#task-form');
  await settle();
  assert.ok(calls.some((c) => c.method === 'POST' && c.url === '/api/tasks' && c.body.title === 'Deploy'));
});
