-- =============================================================================
-- db/02_triggers.sql — Derived-balance & cross-table rule triggers (Part 2.2)
-- Owner: Lê Quang Minh (Member 2) | spec: docs/03 §3–§4, docs/05 §7
-- Creation order is execution order in MySQL — keep sections 1 -> 2 -> 3 -> 4!
-- Use DELIMITER $$ ... $$ DELIMITER ; around every trigger.
-- =============================================================================
SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- -----------------------------------------------------------------------------
-- ORDER 1 & 2: Derived attribute wallet.current_balance (Part 2.2.2, D-005)
-- Recompute from wallet.initial_balance + SUM(recorded income - expense)
-- -----------------------------------------------------------------------------

-- >>> trg_wallet_bi_init_balance | author: QMinh | task: 2.2.2 (O-11) | spec: docs/05 §7.2
-- TODO (QMinh): BEFORE INSERT ON wallet -> SET NEW.current_balance = NEW.initial_balance;
-- <<< trg_wallet_bi_init_balance

-- >>> trg_wtx_ai_balance | author: QMinh | task: 2.2.2 (O-12) | spec: docs/05 §7.2
-- TODO (QMinh): AFTER INSERT ON wallet_transaction -> recompute wallet.current_balance for NEW.wallet_id
-- <<< trg_wtx_ai_balance

-- >>> trg_wtx_au_balance | author: QMinh | task: 2.2.2 (O-13) | spec: docs/05 §7.2
-- TODO (QMinh): AFTER UPDATE ON wallet_transaction -> recompute NEW.wallet_id AND OLD.wallet_id if wallet_id changed
-- <<< trg_wtx_au_balance

-- >>> trg_wtx_ad_balance | author: QMinh | task: 2.2.2 (O-14) | spec: docs/05 §7.2
-- TODO (QMinh): AFTER DELETE ON wallet_transaction -> recompute wallet.current_balance for OLD.wallet_id
-- <<< trg_wtx_ad_balance

-- -----------------------------------------------------------------------------
-- ORDER 3: Business rule RC-03 category_type == transaction_type (Part 2.2.1)
-- -----------------------------------------------------------------------------

-- >>> trg_wtx_bi_category_type | author: QMinh | task: 2.2.1 (O-08) | spec: docs/05 §7.1
-- TODO (QMinh): BEFORE INSERT ON wallet_transaction
--   - Missing category -> SIGNAL '45000' '[TRX-007] Danh mục không tồn tại.'
--   - Type mismatch    -> SIGNAL '45000' '[TRX-008] Loại danh mục không khớp với loại giao dịch.'
-- <<< trg_wtx_bi_category_type

-- >>> trg_wtx_bu_category_type | author: QMinh | task: 2.2.1 (O-09) | spec: docs/05 §7.1
-- TODO (QMinh): BEFORE UPDATE ON wallet_transaction (same TRX-007 / TRX-008 checks)
-- <<< trg_wtx_bu_category_type

-- >>> trg_cat_bu_type_guard | author: QMinh | task: 2.2.1 (O-10) | spec: docs/05 §7.1
-- TODO (QMinh): BEFORE UPDATE ON category
--   - If NEW.category_type <> OLD.category_type AND transactions exist -> SIGNAL '45000' [TRG-002]
-- <<< trg_cat_bu_type_guard

-- -----------------------------------------------------------------------------
-- ORDER 4: Optional RC triggers (RC-04, RC-05, RC-06, RC-11, RC-12)
-- -----------------------------------------------------------------------------

-- >>> trg_cat_bi_hierarchy | author: QMinh | task: RC-04 (O-15) | spec: docs/03 §3.2
-- TODO (QMinh): BEFORE INSERT/UPDATE ON category -> parent same type & no ancestor cycle -> SIGNAL [TRG-003]
-- <<< trg_cat_bi_hierarchy

-- >>> trg_bitem_bi_expense_category | author: QMinh | task: RC-05 (O-16) | spec: docs/03 §2
-- TODO (QMinh): BEFORE INSERT/UPDATE ON budget_item -> category_type must be 'expense' -> SIGNAL [TRG-004]
-- <<< trg_bitem_bi_expense_category

-- >>> trg_bitem_bi_no_overlap | author: QMinh | task: RC-06 (O-17) | spec: docs/03 §3.3
-- TODO (QMinh): BEFORE INSERT/UPDATE ON budget_item -> no overlapping budgets for same user+category -> SIGNAL [TRG-005]
-- <<< trg_bitem_bi_no_overlap

-- >>> trg_txtag_bi_ownership | author: QMinh | task: RC-11 (O-18) | spec: docs/03 §3.4
-- TODO (QMinh): BEFORE INSERT ON transaction_tag -> tag.user_id must match wallet.user_id -> SIGNAL [TRG-001]
-- <<< trg_txtag_bi_ownership

-- >>> trg_user_au_revoke_sessions | author: QMinh | task: RC-12 (O-19) | spec: docs/03 §3.5
-- TODO (QMinh): AFTER UPDATE ON user -> when status becomes 'locked', set active login_sessions to 'revoked'
-- <<< trg_user_au_revoke_sessions
