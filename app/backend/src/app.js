const crypto = require('node:crypto');
const express = require('express');
const client = require('prom-client');

const TOKEN_LIFETIME_MS = 8 * 60 * 60 * 1000;
const MAX_TITLE = 200;
const MAX_ID = 2147483647; // largest PostgreSQL integer

function sameText(a, b) {
  const hash = (v) => crypto.createHash('sha256').update(String(v)).digest();
  return crypto.timingSafeEqual(hash(a), hash(b));
}

function createApp({ store, user, password, secret }) {
  const registry = new client.Registry();
  client.collectDefaultMetrics({ register: registry });
  const duration = new client.Histogram({
    name: 'http_request_duration_seconds',
    help: 'Request duration in seconds (its count is the request count)',
    labelNames: ['method', 'route', 'status'],
    registers: [registry],
  });

  const sign = (expires) =>
    crypto.createHmac('sha256', secret).update(String(expires)).digest('base64url');

  function requireToken(req, res, next) {
    const [expires, signature] = (req.get('authorization') ?? '').replace(/^Bearer /, '').split('.');
    if (signature && sameText(signature, sign(expires)) && Number(expires) > Date.now()) return next();
    res.status(401).json({ error: 'Please log in' });
  }

  function taskId(req, res, next) {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id < 1 || id > MAX_ID) return res.status(404).json({ error: 'Task not found' });
    req.taskId = id;
    next();
  }

  const app = express();
  app.disable('x-powered-by');
  app.use((req, res, next) => {
    const end = duration.startTimer();
    res.on('finish', () =>
      end({ method: req.method, route: req.route?.path ?? 'other', status: res.statusCode }));
    next();
  });
  app.use(express.json({ limit: '10kb' }));

  app.get('/health', async (req, res) => {
    try {
      await store.ping();
      res.json({ status: 'ok' });
    } catch {
      res.status(503).json({ status: 'database unavailable' });
    }
  });

  app.get('/metrics', async (req, res) => {
    res.type(registry.contentType).send(await registry.metrics());
  });

  app.post('/api/login', (req, res) => {
    const { username = '', password: given = '' } = req.body ?? {};
    const userOk = sameText(username, user);
    const passwordOk = sameText(given, password);
    if (!userOk || !passwordOk) return res.status(401).json({ error: 'Wrong username or password' });
    const expires = Date.now() + TOKEN_LIFETIME_MS;
    res.json({ token: `${expires}.${sign(expires)}` });
  });

  app.get('/api/tasks', requireToken, async (req, res) => {
    res.json(await store.list());
  });

  app.post('/api/tasks', requireToken, async (req, res) => {
    const title = typeof req.body?.title === 'string' ? req.body.title.trim() : '';
    if (!title || title.length > MAX_TITLE) {
      return res.status(400).json({ error: `Task must be 1 to ${MAX_TITLE} characters` });
    }
    res.status(201).json(await store.add(title));
  });

  app.patch('/api/tasks/:id', requireToken, taskId, async (req, res) => {
    const task = await store.setDone(req.taskId, req.body?.done === true);
    if (!task) return res.status(404).json({ error: 'Task not found' });
    res.json(task);
  });

  app.delete('/api/tasks/:id', requireToken, taskId, async (req, res) => {
    if (!(await store.remove(req.taskId))) return res.status(404).json({ error: 'Task not found' });
    res.status(204).end();
  });

  return app;
}

module.exports = { createApp };
