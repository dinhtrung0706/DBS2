const assert = require('node:assert');
const { createApp } = require('./server');
const db = require('./db');

async function main() {
  const app = createApp();
  const server = await new Promise((resolve) => {
    const s = app.listen(0, '127.0.0.1', () => resolve(s));
  });
  const base = `http://127.0.0.1:${server.address().port}`;

  try {
    // 1. All pages render cleanly (even when db/ SQL objects are still TODO)
    for (const p of ['/', '/explorer', '/transactions', '/transactions/new', '/reports', '/demo-login']) {
      const r = await fetch(base + p);
      assert.strictEqual(r.status, 200, `GET ${p} expected 200, got ${r.status}`);
      const html = await r.text();
      assert.ok(html.includes('DBS2'), `GET ${p} missing layout`);
    }

    // 2. Swagger execute rejects unknown opId (whitelist check)
    const badOp = await fetch(base + '/explorer/execute', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ opId: 'DROP TABLE user', params: {} }),
    });
    assert.strictEqual(badOp.status, 400);
    const badJson = await badOp.json();
    assert.strictEqual(badJson.ok, false);
    assert.strictEqual(badJson.error.code, 'UNKNOWN_OP');

    // 3. Swagger execute reaches real MySQL container and normalizes SQL error cleanly
    const runSp = await fetch(base + '/explorer/execute', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ opId: 'sp_transaction_search', params: { p_actor_user_id: 'U001' } }),
    });
    const spJson = await runSp.json();
    assert.ok('ok' in spJson, 'Expected structured JSON response from /explorer/execute');
    if (!spJson.ok) {
      assert.strictEqual(spJson.error.code, 'NOT_DEPLOYED', `Unexpected SQL error: ${JSON.stringify(spJson.error)}`);
    }

    console.log('smoke-check PASSED (all routes + MySQL connection + Swagger whitelist verified).');
  } finally {
    await new Promise((resolve) => server.close(resolve));
    await db.pool.end();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
