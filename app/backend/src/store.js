const { Pool } = require('pg');

// Connection settings come from the standard PGHOST, PGUSER, PGPASSWORD and PGDATABASE variables.
function postgresStore(pool = new Pool()) {
  const first = async (sql, values) => (await pool.query(sql, values)).rows[0] ?? null;
  // Keeps the API running if the database restarts while a connection is idle.
  pool.on('error', (error) => console.error('Database connection lost:', error.message));

  return {
    async init(attempts = 30, waitMs = 2000) {
      for (let attempt = 1; ; attempt++) {
        try {
          await pool.query(
            'CREATE TABLE IF NOT EXISTS tasks (id SERIAL PRIMARY KEY, title VARCHAR(200) NOT NULL, done BOOLEAN NOT NULL DEFAULT false)');
          return;
        } catch (error) {
          if (attempt >= attempts) throw error;
          console.log(`Waiting for the database (${attempt}/${attempts})`);
          await new Promise((resolve) => setTimeout(resolve, waitMs));
        }
      }
    },
    ping: () => pool.query('SELECT 1'),
    list: async () => (await pool.query('SELECT id, title, done FROM tasks ORDER BY id')).rows,
    add: (title) => first('INSERT INTO tasks (title) VALUES ($1) RETURNING id, title, done', [title]),
    setDone: (id, done) => first('UPDATE tasks SET done = $2 WHERE id = $1 RETURNING id, title, done', [id, done]),
    remove: async (id) => (await pool.query('DELETE FROM tasks WHERE id = $1', [id])).rowCount > 0,
  };
}

module.exports = { postgresStore };
