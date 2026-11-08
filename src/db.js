const path = require('path');
const mysql = require('mysql2/promise');
require('dotenv').config({ path: path.join(__dirname, '.env') });

const pool = mysql.createPool({
  host: process.env.DB_HOST || '127.0.0.1',
  port: Number(process.env.DB_PORT || 3306),
  user: process.env.DB_USER || 'dbs2_app',
  password: process.env.DB_PASSWORD || 'dbs2_password',
  database: process.env.DB_NAME || 'dbs2',
  waitForConnections: true,
  connectionLimit: 10,
  multipleStatements: false,
  charset: 'utf8mb4',
});

async function withConn(fn) {
  const conn = await pool.getConnection();
  try {
    await conn.query("SET time_zone = '+07:00'");
    return await fn(conn);
  } finally {
    conn.release();
  }
}

async function queryReadOnly(sql, params = []) {
  return withConn(async (conn) => {
    const [rows] = await conn.query(sql, params);
    return rows;
  });
}

async function callProcedure(sql, params = []) {
  return withConn(async (conn) => {
    const [result] = await conn.query(sql, params);
    return Array.isArray(result) && Array.isArray(result[0]) ? result[0] : result;
  });
}

const CODE_TO_FIELD = {
  'TRX-001': 'actor',
  'TRX-002': 'wallet_id',
  'TRX-003': 'wallet_id',
  'TRX-004': 'transaction_id',
  'TRX-005': 'amount',
  'TRX-006': 'transaction_type',
  'TRX-007': 'category_id',
  'TRX-008': 'category_id',
  'TRX-009': 'occurred_on',
  'TRX-013': 'status',
  'QRY-001': 'from_date',
  'QRY-002': 'sort_key',
  'QRY-003': 'min_total',
};

function normalizeSqlError(err) {
  const msg = err?.sqlMessage || err?.message || 'Lỗi không xác định.';
  const m = msg.match(/^\[([A-Z]+-\d+)\]/);
  const code = m ? m[1] : null;
  const field = code ? (CODE_TO_FIELD[code] || null) : null;
  const base = { code, field, sqlState: err?.sqlState || null, errno: err?.errno || null, rawCode: err?.code || null };

  if (err?.sqlState === '45000') return { ...base, status: 400, message: msg };
  if (err?.code === 'ER_DUP_ENTRY') return { ...base, status: 400, code: 'ER_DUP_ENTRY', field: 'transaction_id', message: 'Mã đã tồn tại, vui lòng chọn mã khác.' };
  if (err?.code === 'ER_NO_REFERENCED_ROW_2') return { ...base, status: 400, code: 'ER_NO_REFERENCED_ROW_2', message: 'Dữ liệu tham chiếu không tồn tại.' };
  if (err?.code === 'ER_ROW_IS_REFERENCED_2') return { ...base, status: 400, code: 'ER_ROW_IS_REFERENCED_2', message: 'Không thể xóa vì dữ liệu đang được tham chiếu.' };
  if (err?.errno === 3819 || err?.code === 'ER_CHECK_CONSTRAINT_VIOLATED') return { ...base, status: 400, code: 'CHECK_3819', message: `Vi phạm ràng buộc CHECK: ${msg}` };
  if (err?.code === 'ER_NO_SUCH_TABLE' || err?.code === 'ER_SP_DOES_NOT_EXIST' || err?.errno === 1146 || err?.errno === 1305) {
    return { ...base, status: 503, code: 'NOT_DEPLOYED', message: `Đối tượng SQL chưa tồn tại (${msg}). Hoàn thành TODO trong db/ và chạy: bash db/run_all.sh` };
  }
  if (err?.code === 'ECONNREFUSED' || err?.code === 'ETIMEDOUT') {
    return { ...base, status: 503, code: err.code, message: 'Không kết nối được cơ sở dữ liệu, kiểm tra MySQL (docker start dbs2-mysql).' };
  }
  return { ...base, status: 500, code: err?.code || 'SQL_ERROR', message: msg };
}

async function getSchemaReadiness() {
  try {
    const [tables, routines, triggers] = await Promise.all([
      queryReadOnly('SELECT table_name, table_rows FROM information_schema.tables WHERE table_schema = DATABASE() ORDER BY table_name'),
      queryReadOnly('SELECT routine_name, routine_type FROM information_schema.routines WHERE routine_schema = DATABASE() ORDER BY routine_type, routine_name'),
      queryReadOnly('SELECT trigger_name, event_object_table, action_timing, event_manipulation FROM information_schema.triggers WHERE trigger_schema = DATABASE() ORDER BY trigger_name'),
    ]);
    return { connected: true, tables, routines, triggers, error: null };
  } catch (err) {
    return { connected: false, tables: [], routines: [], triggers: [], error: normalizeSqlError(err).message };
  }
}

function formatVnd(value) {
  if (value === null || value === undefined || value === '') return '—';
  const num = Number(value);
  return Number.isNaN(num) ? String(value) : `${new Intl.NumberFormat('vi-VN', { maximumFractionDigits: 0 }).format(num)} ₫`;
}

function formatDateVi(value) {
  if (!value) return '—';
  const d = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(d.getTime())) return String(value);
  return `${String(d.getDate()).padStart(2, '0')}/${String(d.getMonth() + 1).padStart(2, '0')}/${d.getFullYear()}`;
}

function formatDateTimeInput(value) {
  if (!value) return '';
  const d = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(d.getTime())) return String(value).replace(' ', 'T').slice(0, 16);
  const p = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}T${p(d.getHours())}:${p(d.getMinutes())}`;
}

function parseMoneyInput(raw) {
  if (raw === null || raw === undefined) return null;
  const cleaned = String(raw).trim().replace(/\./g, '').replace(/,/g, '.').replace(/\s+/g, '');
  if (!cleaned) return null;
  const num = Number(cleaned);
  return Number.isFinite(num) ? num : NaN;
}

module.exports = {
  pool,
  withConn,
  queryReadOnly,
  callProcedure,
  normalizeSqlError,
  getSchemaReadiness,
  formatVnd,
  formatDateVi,
  formatDateTimeInput,
  parseMoneyInput,
};
