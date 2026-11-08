-- =============================================================================
-- db/00_drop.sql — Reset schema objects before recreating (D-009)
-- Owner: Nguyễn Phúc Cát (Member 1) | spec: docs/04 §3
-- =============================================================================
SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- >>> drop_all | author: Cát | task: 1.1 | spec: docs/04 §3
-- TODO (Cát): Drop routines, triggers, and tables in reverse FK dependency order
-- so `bash db/run_all.sh` can reset an existing database cleanly.
--
-- Suggested order:
--   1. DROP PROCEDURE IF EXISTS sp_transaction_insert, sp_transaction_update, sp_transaction_delete,
--      sp_transaction_search, sp_category_spending_report;
--   2. DROP FUNCTION IF EXISTS fn_wallet_balance, fn_budget_usage;
--   3. DROP TABLE IF EXISTS in reverse dependency order (triggers are dropped with their tables):
--      budget_item, budget, transaction_tag, tag, transaction_attachment,
--      wallet_transaction, wallet, category, notification, login_session,
--      user_setting, admin, personal_user, user_phone, user;
-- <<< drop_all
