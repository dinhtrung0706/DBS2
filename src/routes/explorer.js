const express = require('express');
const db = require('../db');

const router = express.Router();

// Whitelisted SQL operations matching docs/05 & refDocs/workload.md (R5: no raw DML in src/).
const OPERATIONS = [
  {
    id: 'sp_transaction_insert',
    kind: 'CALL',
    part: '2.1 CRUD',
    owner: 'Cát',
    title: 'sp_transaction_insert',
    summary: 'Thêm giao dịch mới (validate 9 bước + cập nhật wallet.current_balance qua trigger).',
    sqlTemplate: 'CALL sp_transaction_insert(?, ?, ?, ?, ?, ?, ?, ?)',
    execType: 'procedure',
    params: [
      { name: 'p_actor_user_id', type: 'text', defaultValue: 'U001' },
      { name: 'p_transaction_id', type: 'text', defaultValue: 'TX9001' },
      { name: 'p_wallet_id', type: 'text', defaultValue: 'W01' },
      { name: 'p_category_id', type: 'text', defaultValue: 'CAT-EXP-FOOD' },
      { name: 'p_amount', type: 'number', defaultValue: '250000' },
      { name: 'p_transaction_type', type: 'select', options: ['expense', 'income', 'invalid'], defaultValue: 'expense' },
      { name: 'p_occurred_on', type: 'text', defaultValue: '2026-11-02 12:30:00' },
      { name: 'p_note', type: 'text', defaultValue: 'Ăn trưa demo' },
    ],
    presets: [
      { label: 'Hợp lệ (Chi)', values: { p_actor_user_id: 'U001', p_transaction_id: 'TX9001', p_wallet_id: 'W01', p_category_id: 'CAT-EXP-FOOD', p_amount: '250000', p_transaction_type: 'expense', p_occurred_on: '2026-11-02 12:30:00', p_note: 'Ăn trưa' } },
      { label: 'Lỗi TRX-008 (Sai loại)', values: { p_actor_user_id: 'U001', p_transaction_id: 'TX9002', p_wallet_id: 'W01', p_category_id: 'CAT-EXP-FOOD', p_amount: '250000', p_transaction_type: 'income', p_occurred_on: '2026-11-02 12:30:00', p_note: 'Sai loại' } },
      { label: 'Lỗi TRX-005 (Tiền = 0)', values: { p_actor_user_id: 'U001', p_transaction_id: 'TX9003', p_wallet_id: 'W01', p_category_id: 'CAT-EXP-FOOD', p_amount: '0', p_transaction_type: 'expense', p_occurred_on: '2026-11-02 12:30:00', p_note: 'Số tiền 0' } },
      { label: 'Lỗi TRX-003 (Ví U002)', values: { p_actor_user_id: 'U002', p_transaction_id: 'TX9004', p_wallet_id: 'W01', p_category_id: 'CAT-EXP-FOOD', p_amount: '100000', p_transaction_type: 'expense', p_occurred_on: '2026-11-02 09:00:00', p_note: '' } },
    ],
  },
  {
    id: 'sp_transaction_update',
    kind: 'CALL',
    part: '2.1 CRUD',
    owner: 'Cát',
    title: 'sp_transaction_update',
    summary: 'Sửa hoặc hủy giao dịch (status = cancelled). Từ chối dòng đã hủy (TRX-011).',
    sqlTemplate: 'CALL sp_transaction_update(?, ?, ?, ?, ?, ?, ?, ?, ?)',
    execType: 'procedure',
    params: [
      { name: 'p_actor_user_id', type: 'text', defaultValue: 'U001' },
      { name: 'p_transaction_id', type: 'text', defaultValue: 'TX9001' },
      { name: 'p_wallet_id', type: 'text', defaultValue: 'W01' },
      { name: 'p_category_id', type: 'text', defaultValue: 'CAT-EXP-FOOD' },
      { name: 'p_amount', type: 'number', defaultValue: '250000' },
      { name: 'p_transaction_type', type: 'select', options: ['expense', 'income'], defaultValue: 'expense' },
      { name: 'p_occurred_on', type: 'text', defaultValue: '2026-11-02 12:30:00' },
      { name: 'p_note', type: 'text', defaultValue: 'Cập nhật ghi chú' },
      { name: 'p_status', type: 'select', options: ['recorded', 'cancelled', 'invalid'], defaultValue: 'recorded' },
    ],
    presets: [
      { label: 'Sửa -> 300k', values: { p_actor_user_id: 'U001', p_transaction_id: 'TX9001', p_wallet_id: 'W01', p_category_id: 'CAT-EXP-FOOD', p_amount: '300000', p_transaction_type: 'expense', p_occurred_on: '2026-11-02 12:30:00', p_note: 'Đã sửa', p_status: 'recorded' } },
      { label: 'Hủy (cancelled)', values: { p_actor_user_id: 'U001', p_transaction_id: 'TX9001', p_wallet_id: 'W01', p_category_id: 'CAT-EXP-FOOD', p_amount: '300000', p_transaction_type: 'expense', p_occurred_on: '2026-11-02 12:30:00', p_note: 'Hủy hoàn số dư', p_status: 'cancelled' } },
    ],
  },
  {
    id: 'sp_transaction_delete',
    kind: 'CALL',
    part: '2.1 CRUD',
    owner: 'Cát',
    title: 'sp_transaction_delete',
    summary: 'Xóa giao dịch theo chính sách D-010 (từ chối dòng có tag/hóa đơn với mã TRX-012).',
    sqlTemplate: 'CALL sp_transaction_delete(?, ?)',
    execType: 'procedure',
    params: [
      { name: 'p_actor_user_id', type: 'text', defaultValue: 'U001' },
      { name: 'p_transaction_id', type: 'text', defaultValue: 'TX9001' },
    ],
    presets: [
      { label: 'Xóa sạch (TX9001)', values: { p_actor_user_id: 'U001', p_transaction_id: 'TX9001' } },
      { label: 'Lỗi TRX-012 (TX0003)', values: { p_actor_user_id: 'U001', p_transaction_id: 'TX0003' } },
    ],
  },
  {
    id: 'sp_transaction_search',
    kind: 'QUERY',
    part: '2.3 Search',
    owner: 'Vũ',
    title: 'sp_transaction_search',
    summary: 'Tìm kiếm & sắp xếp giao dịch trên 3 bảng với WHERE động và ORDER BY whitelist.',
    sqlTemplate: 'CALL sp_transaction_search(?, ?, ?, ?, ?, ?, ?, ?, ?)',
    execType: 'procedure',
    params: [
      { name: 'p_actor_user_id', type: 'text', defaultValue: 'U001' },
      { name: 'p_from_date', type: 'text', defaultValue: '2026-10-01' },
      { name: 'p_to_date', type: 'text', defaultValue: '2026-11-05' },
      { name: 'p_keyword', type: 'text', defaultValue: '' },
      { name: 'p_transaction_type', type: 'select', options: ['', 'income', 'expense'], defaultValue: '' },
      { name: 'p_status', type: 'select', options: ['', 'recorded', 'cancelled'], defaultValue: '' },
      { name: 'p_wallet_id', type: 'text', defaultValue: '' },
      { name: 'p_category_id', type: 'text', defaultValue: '' },
      { name: 'p_sort_key', type: 'select', options: ['date_desc', 'date_asc', 'amount_desc', 'amount_asc', 'bad_sort'], defaultValue: 'date_desc' },
    ],
    presets: [
      { label: 'Tất cả (U001)', values: { p_actor_user_id: 'U001', p_from_date: '2026-10-01', p_to_date: '2026-11-05', p_keyword: '', p_transaction_type: '', p_status: '', p_wallet_id: '', p_category_id: '', p_sort_key: 'date_desc' } },
      { label: 'Lỗi QRY-001 (from > to)', values: { p_actor_user_id: 'U001', p_from_date: '2026-11-10', p_to_date: '2026-10-01', p_keyword: '', p_transaction_type: '', p_status: '', p_wallet_id: '', p_category_id: '', p_sort_key: 'date_desc' } },
      { label: 'Lỗi QRY-002 (sort sai)', values: { p_actor_user_id: 'U001', p_from_date: '', p_to_date: '', p_keyword: '', p_transaction_type: '', p_status: '', p_wallet_id: '', p_category_id: '', p_sort_key: 'bad_sort' } },
    ],
  },
  {
    id: 'sp_category_spending_report',
    kind: 'QUERY',
    part: '2.3 Aggregate',
    owner: 'Trung',
    title: 'sp_category_spending_report',
    summary: 'Báo cáo tổng chi theo danh mục (WHERE + GROUP BY + HAVING p_min_total + ORDER BY).',
    sqlTemplate: 'CALL sp_category_spending_report(?, ?, ?, ?)',
    execType: 'procedure',
    params: [
      { name: 'p_actor_user_id', type: 'text', defaultValue: 'U001' },
      { name: 'p_from_date', type: 'text', defaultValue: '2026-10-01' },
      { name: 'p_to_date', type: 'text', defaultValue: '2026-11-05' },
      { name: 'p_min_total', type: 'number', defaultValue: '0' },
    ],
    presets: [
      { label: 'Toàn kỳ (min = 0)', values: { p_actor_user_id: 'U001', p_from_date: '2026-10-01', p_to_date: '2026-11-05', p_min_total: '0' } },
      { label: 'HAVING >= 500k', values: { p_actor_user_id: 'U001', p_from_date: '2026-10-01', p_to_date: '2026-11-05', p_min_total: '500000' } },
      { label: 'Lỗi QRY-003 (min < 0)', values: { p_actor_user_id: 'U001', p_from_date: '2026-10-01', p_to_date: '2026-11-05', p_min_total: '-100' } },
    ],
  },
  {
    id: 'fn_wallet_balance',
    kind: 'FUNC',
    part: '2.4 + 2.2.2',
    owner: 'DMinh / QMinh',
    title: 'fn_wallet_balance(p_wallet_id)',
    summary: 'Hàm cursor tính số dư ví từ gốc và đối chiếu trực tiếp với wallet.current_balance (trigger).',
    sqlTemplate: 'SELECT w.wallet_id, w.wallet_name, w.initial_balance, w.current_balance AS trigger_balance, fn_wallet_balance(?) AS cursor_fn_balance FROM wallet w WHERE w.wallet_id = ?',
    execType: 'select',
    duplicateParamIndex: [0, 0],
    params: [{ name: 'p_wallet_id', type: 'text', defaultValue: 'W01' }],
    presets: [
      { label: 'Đối chiếu W01', values: { p_wallet_id: 'W01' } },
      { label: 'Đối chiếu W02', values: { p_wallet_id: 'W02' } },
    ],
  },
  {
    id: 'fn_wallet_balance_raw',
    kind: 'FUNC',
    part: '2.4 Function',
    owner: 'DMinh',
    title: 'SELECT fn_wallet_balance(?)',
    summary: 'Gọi trực tiếp hàm scalar fn_wallet_balance để kiểm tra cả lỗi ví không tồn tại (FN-001).',
    sqlTemplate: 'SELECT fn_wallet_balance(?) AS recomputed_balance',
    execType: 'select',
    params: [{ name: 'p_wallet_id', type: 'text', defaultValue: 'W01' }],
    presets: [
      { label: 'W01', values: { p_wallet_id: 'W01' } },
      { label: 'Lỗi FN-001 (W999)', values: { p_wallet_id: 'W999' } },
    ],
  },
  {
    id: 'fn_budget_usage',
    kind: 'FUNC',
    part: '2.4 Function',
    owner: 'DMinh',
    title: 'SELECT fn_budget_usage(?, ?)',
    summary: 'Hàm cursor tính tổng chi tiêu thuộc danh mục trong kỳ ngân sách (RC-07).',
    sqlTemplate: 'SELECT fn_budget_usage(?, ?) AS used_amount',
    execType: 'select',
    params: [
      { name: 'p_budget_id', type: 'text', defaultValue: 'B01' },
      { name: 'p_category_id', type: 'text', defaultValue: 'CAT-EXP-FOOD' },
    ],
    presets: [
      { label: 'B01 · CAT-EXP-FOOD', values: { p_budget_id: 'B01', p_category_id: 'CAT-EXP-FOOD' } },
      { label: 'Lỗi FN-002 (B999)', values: { p_budget_id: 'B999', p_category_id: 'CAT-EXP-FOOD' } },
    ],
  },
];


const VERIFY_OPS = [
  {
    id: 'verify_row_counts',
    kind: 'CHECK',
    part: '1.2 Seed',
    owner: 'Cát / Trung',
    title: 'Kiểm tra số dòng 15 bảng (>= 5 dòng)',
    summary: 'Truy vấn đối soát số lượng mẫu của 15 bảng theo docs/04 §8.',
    sqlTemplate: `SELECT 'user' AS table_name, COUNT(*) AS row_count FROM \`user\`
UNION ALL SELECT 'user_phone', COUNT(*) FROM user_phone
UNION ALL SELECT 'personal_user', COUNT(*) FROM personal_user
UNION ALL SELECT 'admin', COUNT(*) FROM admin
UNION ALL SELECT 'user_setting', COUNT(*) FROM user_setting
UNION ALL SELECT 'login_session', COUNT(*) FROM login_session
UNION ALL SELECT 'notification', COUNT(*) FROM notification
UNION ALL SELECT 'category', COUNT(*) FROM category
UNION ALL SELECT 'wallet', COUNT(*) FROM wallet
UNION ALL SELECT 'wallet_transaction', COUNT(*) FROM wallet_transaction
UNION ALL SELECT 'transaction_attachment', COUNT(*) FROM transaction_attachment
UNION ALL SELECT 'tag', COUNT(*) FROM tag
UNION ALL SELECT 'transaction_tag', COUNT(*) FROM transaction_tag
UNION ALL SELECT 'budget', COUNT(*) FROM budget
UNION ALL SELECT 'budget_item', COUNT(*) FROM budget_item
ORDER BY row_count ASC`,
    execType: 'select',
    params: [],
    presets: [],
  },
  {
    id: 'verify_balance_rc08',
    kind: 'CHECK',
    part: '2.2.2 Trigger',
    owner: 'QMinh',
    title: 'Đối soát wallet.current_balance vs SUM (RC-08)',
    summary: 'Hiển thị số dư lưu trữ của trigger và số dư tính lại; cột diff phải bằng 0.',
    sqlTemplate: `SELECT w.wallet_id, w.wallet_name, w.initial_balance, w.current_balance AS stored_balance,
  w.initial_balance + COALESCE(SUM(
    CASE WHEN t.status = 'recorded' AND t.transaction_type = 'income' THEN t.amount
         WHEN t.status = 'recorded' AND t.transaction_type = 'expense' THEN -t.amount
         ELSE 0 END
  ), 0) AS expected_balance
FROM wallet w LEFT JOIN wallet_transaction t ON t.wallet_id = w.wallet_id
GROUP BY w.wallet_id, w.wallet_name, w.initial_balance, w.current_balance
ORDER BY w.wallet_id`,
    execType: 'select',
    params: [],
    presets: [],
  },
  {
    id: 'verify_rc03_integrity',
    kind: 'CHECK',
    part: '2.2.1 Trigger',
    owner: 'QMinh',
    title: 'Kiểm tra toàn vẹn RC-03 (expect 0 rows)',
    summary: 'Tìm giao dịch có transaction_type khác category_type (kỳ vọng 0 dòng).',
    sqlTemplate: `SELECT t.transaction_id, t.transaction_type, t.category_id, c.category_type
FROM wallet_transaction t JOIN category c ON c.category_id = t.category_id
WHERE t.transaction_type <> c.category_type`,
    execType: 'select',
    params: [],
    presets: [],
  },
];

const ALL_OPERATIONS = [...OPERATIONS, ...VERIFY_OPS];
const OP_MAP = new Map(ALL_OPERATIONS.map((op) => [op.id, op]));

router.get(['/', '/explorer'], async (req, res) => {
  const readiness = await db.getSchemaReadiness();
  res.render('explorer', {
    title: 'SQL Explorer (Swagger)',
    activeTab: 'explorer',
    readiness,
    operations: ALL_OPERATIONS,
  });
});

router.post('/explorer/execute', async (req, res) => {
  const { opId, params: rawParams = {} } = req.body || {};
  const op = OP_MAP.get(opId);
  if (!op) {
    return res.status(400).json({ ok: false, error: { code: 'UNKNOWN_OP', message: `Không tìm thấy operation '${opId || ''}'.` } });
  }

  const orderedArgs = op.params.map((p) => {
    const val = rawParams[p.name];
    if (val === undefined || val === null || String(val).trim() === '') return null;
    if (p.type === 'number') {
      const parsed = db.parseMoneyInput(val);
      return Number.isNaN(parsed) ? String(val) : parsed;
    }
    return String(val).trim();
  });

  const sqlArgs = op.duplicateParamIndex ? op.duplicateParamIndex.map((idx) => orderedArgs[idx]) : orderedArgs;
  const started = Date.now();
  try {
    const rows = op.execType === 'procedure'
      ? await db.callProcedure(op.sqlTemplate, sqlArgs)
      : await db.queryReadOnly(op.sqlTemplate, sqlArgs);
    return res.json({
      ok: true,
      opId: op.id,
      sqlPreview: op.sqlTemplate,
      params: sqlArgs,
      durationMs: Date.now() - started,
      rows: Array.isArray(rows) ? rows : [rows],
    });
  } catch (err) {
    const norm = db.normalizeSqlError(err);
    return res.status(norm.status >= 400 ? norm.status : 400).json({
      ok: false,
      opId: op.id,
      sqlPreview: op.sqlTemplate,
      params: sqlArgs,
      durationMs: Date.now() - started,
      error: norm,
    });
  }
});

module.exports = router;
