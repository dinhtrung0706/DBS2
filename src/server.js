const path = require('path');
const express = require('express');
const session = require('express-session');
require('dotenv').config({ path: path.join(__dirname, '.env') });

const db = require('./db');
const { router: sessionRouter, actorMiddleware } = require('./routes/session');
const explorerRouter = require('./routes/explorer');
const transactionsRouter = require('./routes/transactions');
const reportsRouter = require('./routes/reports');

function createApp() {
  const app = express();
  app.set('view engine', 'ejs');
  app.set('views', path.join(__dirname, 'views'));

  app.use(express.urlencoded({ extended: true }));
  app.use(express.json());
  app.use(express.static(path.join(__dirname, 'public')));
  app.use(
    session({
      secret: process.env.SESSION_SECRET || 'dbs2-dev-secret',
      resave: false,
      saveUninitialized: false,
    }),
  );

  app.use(actorMiddleware);
  app.use(sessionRouter);
  app.use(explorerRouter);
  app.use(transactionsRouter);
  app.use(reportsRouter);

  app.use((req, res) => {
    res.status(404).render('error', {
      title: '404 — Không tìm thấy trang',
      activeTab: '',
      message: `Đường dẫn ${req.originalUrl} không tồn tại.`,
    });
  });

  app.use((err, req, res, _next) => {
    const norm = db.normalizeSqlError(err);
    console.error('[server error]', req.method, req.originalUrl, err.code || err.message);
    if (req.originalUrl.startsWith('/explorer/execute')) {
      return res.status(norm.status).json({ ok: false, error: norm });
    }
    return res.status(norm.status).render('error', {
      title: 'Lỗi hệ thống',
      activeTab: '',
      message: norm.message,
    });
  });

  return app;
}

if (require.main === module) {
  const port = Number(process.env.PORT || 3000);
  const app = createApp();
  app.listen(port, () => {
    console.log(`DBS2 Money Lover running on http://localhost:${port}`);
  });
}

module.exports = { createApp };
