-- =============================================================================
-- db/04_functions.sql — Part 2.4 Scalar Functions (CURSOR + IF + LOOP)
-- Owner: Lê Duy Minh (Member 4) | spec: docs/05 §6
-- Rules:
--   - Characteristic: READS SQL DATA (NEVER DETERMINISTIC)
--   - Must validate input parameters, run verification SELECT, and use CURSOR + IF + LOOP
-- =============================================================================
SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- >>> fn_wallet_balance | author: DMinh | task: 2.4 (O-06) | spec: docs/05 §6.1
-- TODO (DMinh):
-- CREATE FUNCTION fn_wallet_balance(p_wallet_id VARCHAR(20))
-- RETURNS DECIMAL(18,2) READS SQL DATA
-- Steps:
--   1. Validate p_wallet_id IS NOT NULL and wallet exists -> else SIGNAL '45000' [FN-001]
--   2. Fetch initial_balance into v_balance
--   3. DECLARE CURSOR FOR SELECT transaction_type, amount FROM wallet_transaction
--      WHERE wallet_id = p_wallet_id AND status = 'recorded'
--   4. LOOP + FETCH + IF transaction_type = 'income' THEN add ELSE subtract
--   5. RETURN v_balance (never copy wallet.current_balance!)
-- <<< fn_wallet_balance

-- >>> fn_budget_usage | author: DMinh | task: 2.4 (O-07) | spec: docs/05 §6.2
-- TODO (DMinh):
-- CREATE FUNCTION fn_budget_usage(
--   p_budget_id   VARCHAR(20),
--   p_category_id VARCHAR(20)
-- ) RETURNS DECIMAL(18,2) READS SQL DATA
-- Steps:
--   1. Validate p_budget_id & p_category_id present
--   2. Read budget (start_date, end_date, user_id): NULL -> [FN-002]; start_date > end_date -> [FN-004]
--   3. Read budget_item (limit_amount) for (p_budget_id, p_category_id): NULL -> [FN-003]
--   4. DECLARE CURSOR over recorded expense transactions of budget.user_id in category within window:
--      t.occurred_on >= start_date AND t.occurred_on < end_date + INTERVAL 1 DAY
--   5. LOOP + FETCH + IF amount > 0 accumulate into v_used
--   6. RETURN v_used
-- <<< fn_budget_usage
