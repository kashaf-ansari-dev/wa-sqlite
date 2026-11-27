// Fork-specific: SQLite3MultipleCiphers on top of the JavaScript VFS layer,
// plus the bundled FTS5 tokenizers.
import * as Comlink from 'comlink';
import { TestContext } from './TestContext.js';

const VFS_NAME = 'multipleciphers-demo';
const KEY_SQL = `PRAGMA key='correct horse battery staple'`;
const ROWS = 2000;

const CONFIGS = [
  { build: 'default', config: 'AccessHandlePoolVFS' },
  { build: 'asyncify', config: 'IDBBatchAtomicVFS' },
  { build: 'jspi', config: 'IDBBatchAtomicVFS' },
];

const supportsJSPI = await TestContext.supportsJSPI();

async function query(sqlite3, db, sql) {
  const rows = [];
  await sqlite3.exec(db, sql, Comlink.proxy(row => { rows.push(row); }));
  return rows;
}

describe('cipher', function() {
  for (const { build, config } of CONFIGS) {
    if (build === 'jspi' && !supportsJSPI) continue;

    describe(`${config} ${build}`, function() {
      const context = new TestContext({ build, config });
      // One worker at a time: AccessHandlePoolVFS holds its files exclusively.
      let proxy;
      async function connect(extras) {
        if (proxy) await context.destroy(proxy);
        proxy = await context.create(extras);
        return proxy;
      }

      afterEach(async function() {
        if (proxy) await context.destroy(proxy);
        proxy = null;
      });

      it('should persist an encrypted database', async function() {
        const a = await connect();
        let db = await a.sqlite3.open_v2('enc.db', undefined, VFS_NAME);
        await a.sqlite3.exec(db, KEY_SQL);
        await a.sqlite3.exec(db, `
          CREATE TABLE t(id INTEGER PRIMARY KEY, body TEXT);
          BEGIN;
          WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < ${ROWS})
            INSERT INTO t SELECT i, hex(randomblob(64)) FROM n;
          COMMIT;
          UPDATE t SET body = 'updated' WHERE id % 7 = 0;
        `);
        expect(await query(a.sqlite3, db, 'SELECT count(*) FROM t')).toEqual([[ROWS]]);
        await a.sqlite3.close(db);

        // Right key in a fresh worker.
        const b = await connect({ reset: false });
        db = await b.sqlite3.open_v2('enc.db', undefined, VFS_NAME);
        await b.sqlite3.exec(db, KEY_SQL);
        expect(await query(b.sqlite3, db, 'SELECT count(*) FROM t')).toEqual([[ROWS]]);
        expect(await query(b.sqlite3, db, 'PRAGMA integrity_check')).toEqual([['ok']]);
        await b.sqlite3.close(db);

        // No key, and the VFS without the cipher shim, must both fail.
        const c = await connect({ reset: false });
        db = await c.sqlite3.open_v2('enc.db', undefined, VFS_NAME);
        await expectAsync(query(c.sqlite3, db, 'SELECT count(*) FROM t')).toBeRejected();
        await c.sqlite3.close(db);

        db = await c.sqlite3.open_v2('enc.db', undefined, 'demo');
        await expectAsync(query(c.sqlite3, db, 'SELECT count(*) FROM t')).toBeRejected();
        await c.sqlite3.close(db);
      });

      it('should provide the FTS5 tokenizers', async function() {
        const a = await connect();
        const db = await a.sqlite3.open_v2('fts.db', undefined, VFS_NAME);
        await a.sqlite3.exec(db, KEY_SQL);
        // The init functions query the database, so they can do VFS I/O.
        for (const init of ['sqlite3Fts5BetterTrigramInit', 'sqlite3Fts5HtmlInit']) {
          const rc = await a.module.ccall(init, 'number', ['number'], [db], { async: true });
          expect(rc).toEqual(0);
        }
        await a.sqlite3.exec(db, `
          CREATE VIRTUAL TABLE f USING fts5(body, tokenize='html better_trigram');
          INSERT INTO f VALUES ('<p class="needle">hello <b>wonderful</b> world</p>');
        `);
        expect(await query(a.sqlite3, db, `SELECT count(*) FROM f WHERE f MATCH 'onderf'`)).toEqual([[1]]);
        expect(await query(a.sqlite3, db, `SELECT count(*) FROM f WHERE f MATCH 'needle'`)).toEqual([[0]]);
        await a.sqlite3.close(db);
      });
    });
  }
});
