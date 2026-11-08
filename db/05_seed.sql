-- =============================================================================
-- db/05_seed.sql — Meaningful sample data (>= 5 rows per table, Part 1.2)
-- Owner: Nguyễn Phúc Cát (Member 1) | spec: docs/04 §6
-- Rules:
--   - Fixed date window: 2026-10-01 .. 2026-11-05 (never NOW())
--   - Do NOT hand-write wallet.current_balance; let triggers compute it!
--   - Cover every scenario in docs/04 §6 table (locked user, 2 phones/0 phones,
--     parent+child categories, 2 wallets for U001, >=15 transactions, 1 cancelled,
--     over-limit & under-limit budget items, tags, attachment, active/ended/revoked sessions).
-- =============================================================================
SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- >>> seed_users | author: Cát | task: 1.2 | spec: docs/04 §6
-- TODO (Cát): INSERT >= 7 users (2 admins + 5 personal_users, at least 1 locked)
--             INSERT personal_user, admin, user_phone, user_setting, login_session, notification (>= 5 rows each)
-- <<< seed_users

-- >>> seed_categories | author: Cát | task: 1.2 | spec: docs/04 §6
-- TODO (Cát): INSERT >= 10 categories (4 income, 6 expense; at least 1 parent with 2 children)
-- <<< seed_categories

-- >>> seed_wallets | author: Cát | task: 1.2 | spec: docs/04 §6
-- TODO (Cát): INSERT >= 5 wallets (U001 owns W01, W02 with different initial_balance; pass 0 for current_balance so BEFORE INSERT trigger sets it)
-- <<< seed_wallets

-- >>> seed_tags | author: Cát | task: 1.2 | spec: docs/04 §6
-- TODO (Cát): INSERT >= 5 tags owned by personal users
-- <<< seed_tags

-- >>> seed_transactions | author: Cát | task: 1.2 | spec: docs/04 §6
-- TODO (Cát): INSERT >= 15 wallet_transaction rows (salary income, recurring expenses, 1 cancelled, 1 on budget end_date)
--             INSERT >= 5 transaction_attachment and >= 5 transaction_tag rows
-- <<< seed_transactions

-- >>> seed_budgets | author: Cát | task: 1.2 | spec: docs/04 §6
-- TODO (Cát): INSERT >= 5 budget rows and >= 5 budget_item rows (1 over-limit, 1 under-limit)
-- <<< seed_budgets
