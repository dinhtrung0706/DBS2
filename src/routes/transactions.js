const express = require('express');
const db = require('../db');

const router = express.Router();

async function loadLookups(actorId) {
  const [wallets, categories] = await Promise.all([
    db.queryReadOnly(
      'SELECT wallet_id, wallet_name, current_balance FROM wallet WHERE user_id = ? ORDER BY wallet_id',
      [actorId],
    ),
    db.queryReadOnly(
      'SELECT category_id, category_name, category_type, parent_category_id FROM category ORDER BY category_type, category_id',
    ),
  ]);
  return { wallets, categories };
}

async function suggestNextTxId() {
  try {
    const rows = await db.queryReadOnly("SELECT MAX(transaction_id) AS max_id FROM wallet_transaction WHERE transaction_id LIKE 'TX%'");
    const maxId = rows[0]?.max_id;
    if (!maxId) return 'TX0001';
    const num = parseInt(maxId.replace(/\D+/g, ''), 10);
    return Number.isFinite(num) ? 'TX' + String(num + 1).padStart(4, '0') : 'TX9001';
  } catch {
    return 'TX0001';
  }
}

function normalizeOccurredOn(raw) {
  if (!raw) return null;
  const s = String(raw).trim().replace('T', ' ');
  return s.length === 16 ? `${s}:00` : s;
}

// S2 — Transaction list & search (sp_transaction_search)
router.get('/transactions', async (req, res) => {
  const actorId = res.locals.actorUserId;
  const filters = {
    from_date: req.query.from_date || '',
    to_date: req.query.to_date || '',
    keyword: req.query.keyword || '',
    transaction_type: req.query.transaction_type || '',
    status: req.query.status || '',
    wallet_id: req.query.wallet_id || '',
    category_id: req.query.category_id || '',
    sort_key: req.query.sort_key || 'date_desc',
  };

  let banner = req.query.msg ? { type: 'success', text: req.query.msg } : null;
  const fieldErrors = {};
  let rows = [];
  let wallets = [];
  let categories = [];

  try {
    ({ wallets, categories } = await loadLookups(actorId));
  } catch (err) {
    banner = { type: 'error', text: db.normalizeSqlError(err).message };
    return res.render('transactions/list', {
      title: 'Danh sách giao dịch (S2)', activeTab: 's2', filters, rows, wallets, categories, banner, fieldErrors, offerCancelId: null,
    });
  }

  try {
    const result = await db.callProcedure('CALL sp_transaction_search(?, ?, ?, ?, ?, ?, ?, ?, ?)', [
      actorId,
      filters.from_date || null,
      filters.to_date || null,
      filters.keyword || null,
      filters.transaction_type || null,
      filters.status || null,
      filters.wallet_id || null,
      filters.category_id || null,
      filters.sort_key || 'date_desc',
    ]);
    rows = Array.isArray(result) ? result : [];
  } catch (err) {
    const norm = db.normalizeSqlError(err);
    banner = { type: 'error', text: norm.message };
    if (norm.field) fieldErrors[norm.field] = norm.message;
  }

  res.render('transactions/list', {
    title: 'Danh sách giao dịch (S2)', activeTab: 's2', filters, rows, wallets, categories, banner, fieldErrors, offerCancelId: null,
  });
});

// S1 — Create form
router.get('/transactions/new', async (req, res) => {
  const actorId = res.locals.actorUserId;
  let wallets = [];
  let categories = [];
  let banner = null;

  try {
    ({ wallets, categories } = await loadLookups(actorId));
  } catch (err) {
    banner = { type: 'error', text: db.normalizeSqlError(err).message };
  }

  const nextId = await suggestNextTxId();
  res.render('transactions/form', {
    title: 'Thêm giao dịch (S1)',
    activeTab: 's1',
    mode: 'create',
    wallets,
    categories,
    banner,
    fieldErrors: {},
    form: {
      transaction_id: nextId,
      wallet_id: wallets[0]?.wallet_id || '',
      transaction_type: 'expense',
      category_id: '',
      amount: '',
      occurred_on: db.formatDateTimeInput(new Date()),
      note: '',
      status: 'recorded',
    },
  });
});

// S1 — Insert via sp_transaction_insert
router.post('/transactions', async (req, res) => {
  const actorId = res.locals.actorUserId;
  const amountVal = db.parseMoneyInput(req.body.amount);
  const form = {
    transaction_id: String(req.body.transaction_id || '').trim(),
    wallet_id: String(req.body.wallet_id || '').trim(),
    category_id: String(req.body.category_id || '').trim(),
    transaction_type: String(req.body.transaction_type || '').trim(),
    amount: req.body.amount || '',
    occurred_on: req.body.occurred_on || '',
    note: req.body.note || '',
    status: 'recorded',
  };

  try {
    await db.callProcedure('CALL sp_transaction_insert(?, ?, ?, ?, ?, ?, ?, ?)', [
      actorId, form.transaction_id || null, form.wallet_id || null, form.category_id || null,
      Number.isNaN(amountVal) ? -1 : amountVal, form.transaction_type || null,
      normalizeOccurredOn(form.occurred_on), form.note.trim() || null,
    ]);
    return res.redirect('/transactions?msg=' + encodeURIComponent(`Đã thêm giao dịch ${form.transaction_id}.`));
  } catch (err) {
    const norm = db.normalizeSqlError(err);
    let wallets = [];
    let categories = [];
    try { ({ wallets, categories } = await loadLookups(actorId)); } catch {}
    return res.status(norm.status >= 400 ? 400 : 500).render('transactions/form', {
      title: 'Thêm giao dịch (S1)', activeTab: 's1', mode: 'create', wallets, categories,
      banner: { type: 'error', text: norm.message },
      fieldErrors: norm.field ? { [norm.field]: norm.message } : {},
      form,
    });
  }
});

// S1 — Edit form (read-only SELECT prefill per D-008)
router.get('/transactions/:id/edit', async (req, res) => {
  const actorId = res.locals.actorUserId;
  let wallets = [];
  let categories = [];
  try {
    ({ wallets, categories } = await loadLookups(actorId));
    const rows = await db.queryReadOnly(
      `SELECT t.transaction_id, t.wallet_id, t.category_id, t.amount, t.transaction_type,
              t.occurred_on, t.note, t.status
       FROM wallet_transaction t
       JOIN wallet w ON w.wallet_id = t.wallet_id
       WHERE t.transaction_id = ? AND w.user_id = ?`,
      [req.params.id, actorId],
    );
    if (!rows.length) {
      return res.redirect('/transactions?msg=' + encodeURIComponent('[TRX-010] Không tìm thấy giao dịch hoặc không thuộc quyền sở hữu.'));
    }
    const tx = rows[0];
    return res.render('transactions/form', {
      title: `Sửa giao dịch ${tx.transaction_id} (S1)`,
      activeTab: 's1',
      mode: 'edit',
      wallets,
      categories,
      banner: tx.status === 'cancelled' ? { type: 'warning', text: '[TRX-011] Giao dịch này đã hủy; procedure sẽ từ chối lưu thay đổi.' } : null,
      fieldErrors: {},
      form: { ...tx, occurred_on: db.formatDateTimeInput(tx.occurred_on), note: tx.note || '' },
    });
  } catch (err) {
    return res.render('transactions/form', {
      title: 'Sửa giao dịch (S1)', activeTab: 's1', mode: 'edit', wallets, categories,
      banner: { type: 'error', text: db.normalizeSqlError(err).message },
      fieldErrors: {},
      form: { transaction_id: req.params.id, wallet_id: '', category_id: '', transaction_type: 'expense', amount: '', occurred_on: '', note: '', status: 'recorded' },
    });
  }
});

// S1 — Update via sp_transaction_update
router.post('/transactions/:id', async (req, res) => {
  const actorId = res.locals.actorUserId;
  const txId = req.params.id;
  const amountVal = db.parseMoneyInput(req.body.amount);
  const form = {
    transaction_id: txId,
    wallet_id: String(req.body.wallet_id || '').trim(),
    category_id: String(req.body.category_id || '').trim(),
    transaction_type: String(req.body.transaction_type || '').trim(),
    amount: req.body.amount || '',
    occurred_on: req.body.occurred_on || '',
    note: req.body.note || '',
    status: String(req.body.status || 'recorded').trim(),
  };

  try {
    await db.callProcedure('CALL sp_transaction_update(?, ?, ?, ?, ?, ?, ?, ?, ?)', [
      actorId, txId, form.wallet_id || null, form.category_id || null,
      Number.isNaN(amountVal) ? -1 : amountVal, form.transaction_type || null,
      normalizeOccurredOn(form.occurred_on), form.note.trim() || null, form.status || 'recorded',
    ]);
    return res.redirect('/transactions?msg=' + encodeURIComponent(`Đã cập nhật giao dịch ${txId}.`));
  } catch (err) {
    const norm = db.normalizeSqlError(err);
    let wallets = [];
    let categories = [];
    try { ({ wallets, categories } = await loadLookups(actorId)); } catch {}
    return res.status(norm.status >= 400 ? 400 : 500).render('transactions/form', {
      title: `Sửa giao dịch ${txId} (S1)`, activeTab: 's1', mode: 'edit', wallets, categories,
      banner: { type: 'error', text: norm.message },
      fieldErrors: norm.field ? { [norm.field]: norm.message } : {},
      form,
    });
  }
});


// S2 — Cancel row via sp_transaction_update (status = 'cancelled')
router.post('/transactions/:id/cancel', async (req, res) => {
  const actorId = res.locals.actorUserId;
  const txId = req.params.id;
  try {
    const rows = await db.queryReadOnly(
      'SELECT wallet_id, category_id, amount, transaction_type, occurred_on, note FROM wallet_transaction WHERE transaction_id = ?',
      [txId],
    );
    if (!rows.length) {
      return res.redirect('/transactions?msg=' + encodeURIComponent('[TRX-010] Giao dịch không tồn tại.'));
    }
    const tx = rows[0];
    await db.callProcedure('CALL sp_transaction_update(?, ?, ?, ?, ?, ?, ?, ?, ?)', [
      actorId, txId, tx.wallet_id, tx.category_id, tx.amount, tx.transaction_type, tx.occurred_on, tx.note, 'cancelled',
    ]);
    return res.redirect('/transactions?msg=' + encodeURIComponent(`Đã hủy giao dịch ${txId} và cập nhật lại số dư ví.`));
  } catch (err) {
    const norm = db.normalizeSqlError(err);
    let wallets = []; let categories = []; let rows = [];
    try {
      ({ wallets, categories } = await loadLookups(actorId));
      rows = await db.callProcedure('CALL sp_transaction_search(?, NULL, NULL, NULL, NULL, NULL, NULL, NULL, ?)', [actorId, 'date_desc']);
    } catch {}
    return res.status(400).render('transactions/list', {
      title: 'Danh sách giao dịch (S2)', activeTab: 's2',
      filters: { from_date: '', to_date: '', keyword: '', transaction_type: '', status: '', wallet_id: '', category_id: '', sort_key: 'date_desc' },
      rows: Array.isArray(rows) ? rows : [], wallets, categories,
      banner: { type: 'error', text: norm.message }, fieldErrors: {}, offerCancelId: null,
    });
  }
});

// S2 — Delete row via sp_transaction_delete (offers Cancel when TRX-012)
router.post('/transactions/:id/delete', async (req, res) => {
  const actorId = res.locals.actorUserId;
  const txId = req.params.id;
  try {
    await db.callProcedure('CALL sp_transaction_delete(?, ?)', [actorId, txId]);
    return res.redirect('/transactions?msg=' + encodeURIComponent(`Đã xóa giao dịch ${txId}.`));
  } catch (err) {
    const norm = db.normalizeSqlError(err);
    let wallets = []; let categories = []; let rows = [];
    try {
      ({ wallets, categories } = await loadLookups(actorId));
      rows = await db.callProcedure('CALL sp_transaction_search(?, NULL, NULL, NULL, NULL, NULL, NULL, NULL, ?)', [actorId, 'date_desc']);
    } catch {}
    return res.status(400).render('transactions/list', {
      title: 'Danh sách giao dịch (S2)', activeTab: 's2',
      filters: { from_date: '', to_date: '', keyword: '', transaction_type: '', status: '', wallet_id: '', category_id: '', sort_key: 'date_desc' },
      rows: Array.isArray(rows) ? rows : [], wallets, categories,
      banner: { type: 'error', text: norm.message }, fieldErrors: {},
      offerCancelId: norm.code === 'TRX-012' ? txId : null,
    });
  }
});

module.exports = router;

