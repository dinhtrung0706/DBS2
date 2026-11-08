const express = require('express');
const db = require('../db');

const router = express.Router();

const FALLBACK_ACTORS = [
  { user_id: 'U001', full_name: 'Chế độ chờ seed (U001)', status: 'active' },
];

async function loadActors() {
  try {
    const rows = await db.queryReadOnly(`
      SELECT u.user_id,
             TRIM(CONCAT_WS(' ', u.last_name, u.middle_name, u.first_name)) AS full_name,
             u.status
      FROM personal_user p
      JOIN \`user\` u ON u.user_id = p.user_id
      ORDER BY u.user_id
    `);
    return rows.length ? rows : FALLBACK_ACTORS;
  } catch {
    return FALLBACK_ACTORS;
  }
}

async function actorMiddleware(req, res, next) {
  const actorId = req.session?.actorUserId || 'U001';
  res.locals.actorUserId = actorId;
  res.locals.formatVnd = db.formatVnd;
  res.locals.formatDateVi = db.formatDateVi;
  next();
}

router.get('/demo-login', async (req, res) => {
  const actors = await loadActors();
  res.render('demo-login', {
    title: 'Chọn người dùng Demo (RC-10)',
    activeTab: 'session',
    actors,
    banner: req.query.msg ? { type: 'success', text: req.query.msg } : null,
  });
});

router.post('/demo-login', (req, res) => {
  const userId = String(req.body.user_id || 'U001').trim() || 'U001';
  req.session.actorUserId = userId;
  const nextUrl = req.body.next || '/';
  res.redirect(nextUrl.startsWith('/') ? nextUrl : '/');
});

router.post('/demo-logout', (req, res) => {
  req.session.actorUserId = 'U001';
  res.redirect('/demo-login?msg=' + encodeURIComponent('Đã quay về người dùng mặc định U001.'));
});

module.exports = { router, actorMiddleware };
