require('dotenv').config();
const fs = require('fs');
const path = require('path');
const db = require('./db');

async function main() {
  const client = await db.pool.connect();
  try {
    await client.query(`CREATE TABLE IF NOT EXISTS schema_migrations (
      filename TEXT PRIMARY KEY,
      applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    )`);
    const dir = path.join(__dirname, '..', 'migrations');
    const files = fs.readdirSync(dir).filter(x => x.endsWith('.sql') && x.length > 0 && x[0] >= '0' && x[0] <= '9').sort();
    for (const filename of files) {
      const exists = await client.query('SELECT 1 FROM schema_migrations WHERE filename=$1', [filename]);
      if (exists.rowCount) { console.log('Already applied:', filename); continue; }
      const sql = fs.readFileSync(path.join(dir, filename), 'utf8');
      await client.query('BEGIN');
      try {
        await client.query(sql);
        await client.query('INSERT INTO schema_migrations(filename) VALUES($1)', [filename]);
        await client.query('COMMIT');
        console.log('Applied:', filename);
      } catch (error) {
        await client.query('ROLLBACK');
        throw error;
      }
    }
  } finally {
    client.release();
    await db.pool.end();
  }
}
main().catch(error => { console.error('Migration failed:', error); process.exitCode = 1; });
