const express = require('express');
const db = require('../db');

const router = express.Router();

// S3 — Category spending aggregate report (sp_category_spending_report) + fn_budget_usage + fn_wallet_balance
router.get('/reports', async (req, res) => {
  const actorId = res.locals.actorUserId;
  const fromDate = req.query.from_date ?? '2026-10-01';
  const toDate = req.query.to_date ?? '2026-11-05';
  const minTotalRaw = req.query.min_total ?? '0';
  const minTotalNum = db.parseMoneyInput(minTotalRaw);

  let budgetId = req.query.budget_id || '';
  let categoryId = req.query.category_id || '';

  let banner = null;
  let spendingRows = [];
  let maxSpending = 0;
  let totalSpending = 0;
  let budgetOptions = [];
  let budgetCard = null;
  let budgetItems = [];
  let budgetTotals = { limit: 0, used: 0, remaining: 0 };
  let walletChecks = [];

  try {
    const reportResult = await db.callProcedure(
      'CALL sp_category_spending_report(?, ?, ?, ?)',
      [actorId, fromDate || null, toDate || null, Number.isNaN(minTotalNum) ? -1 : (minTotalNum ?? 0)],
    );
    spendingRows = Array.isArray(reportResult) ? reportResult : [];
    for (const r of spendingRows) {
      const val = Number(r.total_amount || 0);
      totalSpending += val;
      if (val > maxSpending) maxSpending = val;
    }
  } catch (err) {
    banner = { type: 'error', text: db.normalizeSqlError(err).message };
  }

  try {
    budgetOptions = await db.queryReadOnly(
      `SELECT b.budget_id, b.budget_name, b.start_date, b.end_date,
              bi.item_no, bi.category_id, c.category_name, bi.limit_amount
       FROM budget b
       JOIN budget_item bi ON bi.budget_id = b.budget_id
       JOIN category c ON c.category_id = bi.category_id
       WHERE b.user_id = ?
       ORDER BY b.budget_id, bi.item_no`,
      [actorId],
    );

    if (budgetOptions.length) {
      const chosen = budgetOptions.find((b) => b.budget_id === budgetId && b.category_id === categoryId)
        || budgetOptions.find((b) => b.budget_id === budgetId)
        || budgetOptions[0];
      budgetId = chosen.budget_id;
      categoryId = chosen.category_id;

      const fnRows = await db.queryReadOnly('SELECT fn_budget_usage(?, ?) AS used_amount', [budgetId, categoryId]);
      const used = Number(fnRows[0]?.used_amount || 0);
      const limit = Number(chosen.limit_amount || 0);
      const pct = limit > 0 ? Math.round((used / limit) * 100) : 0;
      const state = pct > 100 ? 'over' : pct >= 80 ? 'warn' : 'ok';
      budgetCard = {
        ...chosen,
        used_amount: used,
        pct,
        state,
        overspend: Math.max(0, used - limit),
      };
      const itemRows = await db.queryReadOnly(
        `SELECT bi.item_no,
                bi.category_id,
                c.category_name,
                bi.limit_amount,
                fn_budget_usage(?, bi.category_id) AS used_amount
           FROM budget_item bi
           JOIN category c ON c.category_id = bi.category_id
          WHERE bi.budget_id = ?
          ORDER BY bi.item_no`,
        [budgetId, budgetId],
      );
      const cents = (v) => Math.round(Number(v || 0) * 100);
      budgetItems = itemRows.map((r) => {
        const usedC = cents(r.used_amount);
        const limitC = cents(r.limit_amount);
        let status = "CHUA_CHI";
        if (usedC > 0 && usedC < limitC) status = "TRONG_HAN_MUC";
        else if (usedC > 0 && usedC === limitC) status = "DAT_HAN_MUC";
        else if (usedC > limitC) status = "VUOT_HAN_MUC";
        const state =
          status === "VUOT_HAN_MUC"
            ? "over"
            : status === "DAT_HAN_MUC"
              ? "warn"
              : "ok";
        return {
          ...r,
          used_amount: usedC / 100,
          remaining_amount: (limitC - usedC) / 100,
          pct: limitC > 0 ? Math.round((usedC / limitC) * 100) : 0,
          status,
          state,
        };
      });
      budgetTotals = budgetItems.reduce(
        (acc, it) => ({
          limit: acc.limit + cents(it.limit_amount) / 100,
          used: acc.used + it.used_amount,
          remaining: acc.remaining + it.remaining_amount,
        }),
        { limit: 0, used: 0, remaining: 0 },
      );
    }
  } catch (err) {
    if (!banner) banner = { type: 'error', text: db.normalizeSqlError(err).message };
  }

  try {
    walletChecks = await db.queryReadOnly(
      `SELECT wallet_id, wallet_name, initial_balance, current_balance,
              fn_wallet_balance(wallet_id) AS fn_balance
       FROM wallet
       WHERE user_id = ?
       ORDER BY wallet_id`,
      [actorId],
    );
  } catch (err) {
    if (!banner) banner = { type: 'error', text: db.normalizeSqlError(err).message };
  }

  res.render("reports/index", {
    title: "Báo cáo & Hàm SQL (S3)",
    activeTab: "s3",
    filters: {
      from_date: fromDate,
      to_date: toDate,
      min_total: minTotalRaw,
      budget_id: budgetId,
      category_id: categoryId,
    },
    banner,
    spendingRows,
    maxSpending,
    totalSpending,
    budgetOptions,
    budgetCard,
    budgetItems,
    budgetTotals,
    walletChecks,
  });
});

module.exports = router;
