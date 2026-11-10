-- =============================================================================
-- db/03_procedures.sql — Part 2.1 CRUD & Part 2.3 Query Procedures
-- Authors:
--   - Nguyễn Phúc Cát (Member 1): sp_transaction_insert, sp_transaction_update, sp_transaction_delete (2.1)
--   - Lê Quang Vũ (Member 3): sp_transaction_search (2.3)
--   - Đinh Đức Trung (Member 5): sp_category_spending_report (2.3)
-- Spec: docs/05 §2, §4, §5
-- Rules:
--   - Use DELIMITER $$ ... $$ DELIMITER ;
--   - Error messages must match docs/05 §2.3 codes verbatim via SIGNAL SQLSTATE '45000'
--   - Writers wrap DML in START TRANSACTION / COMMIT with EXIT HANDLER rollback+RESIGNAL
-- =============================================================================
SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- >>> sp_transaction_insert | author: Cát | task: 2.1 (O-01) | spec: docs/05 §4.1
-- TODO (Cát):
-- CREATE PROCEDURE sp_transaction_insert(
--   IN p_actor_user_id    VARCHAR(20),
--   IN p_transaction_id   VARCHAR(20),
--   IN p_wallet_id        VARCHAR(20),
--   IN p_category_id      VARCHAR(20),
--   IN p_amount           DECIMAL(18,2),
--   IN p_transaction_type VARCHAR(10),
--   IN p_occurred_on      DATETIME,
--   IN p_note             TEXT
-- ) MODIFIES SQL DATA
-- Validation order:
--   1. Actor active personal_user -> TRX-001
--   2. Duplicate p_transaction_id -> TRX-004
--   3. p_amount > 0               -> TRX-005
--   4. p_transaction_type valid   -> TRX-006
--   5. p_occurred_on NOT NULL     -> TRX-009
--   6. Wallet exists              -> TRX-002
--   7. Wallet owned by actor      -> TRX-003
--   8. Category exists            -> TRX-007
--   9. Category type == tx type   -> TRX-008
-- Then INSERT INTO wallet_transaction (..., status = 'recorded', ...).
-- <<< sp_transaction_insert

-- >>> sp_transaction_update | author: Cát | task: 2.1 (O-02) | spec: docs/05 §4.2
-- TODO (Cát):
-- CREATE PROCEDURE sp_transaction_update(
--   IN p_actor_user_id    VARCHAR(20),
--   IN p_transaction_id   VARCHAR(20),
--   IN p_wallet_id        VARCHAR(20),
--   IN p_category_id      VARCHAR(20),
--   IN p_amount           DECIMAL(18,2),
--   IN p_transaction_type VARCHAR(10),
--   IN p_occurred_on      DATETIME,
--   IN p_note             TEXT,
--   IN p_status           VARCHAR(10)
-- ) MODIFIES SQL DATA
-- Extra checks on top of 4.1:
--   A. Transaction exists         -> TRX-010
--   B. Existing wallet owned      -> TRX-003
--   C. Existing row != cancelled  -> TRX-011
--   D. p_status IN ('recorded','cancelled') -> TRX-013
--   E. Target wallet exists+owned -> TRX-002, TRX-003
-- <<< sp_transaction_update

-- >>> sp_transaction_delete | author: Cát | task: 2.1 (O-03) | spec: docs/05 §4.3, D-010
-- TODO (Cát):
-- CREATE PROCEDURE sp_transaction_delete(
--   IN p_actor_user_id  VARCHAR(20),
--   IN p_transaction_id VARCHAR(20)
-- ) MODIFIES SQL DATA
-- Checks:
--   - Actor active personal_user  -> TRX-001
--   - Transaction exists          -> TRX-010
--   - Wallet owned by actor       -> TRX-003
--   - Row != cancelled            -> TRX-011
--   - No attachment and no tag    -> TRX-012 (D-010: cancel instead)
-- Then DELETE FROM wallet_transaction WHERE transaction_id = p_transaction_id.
-- <<< sp_transaction_delete

-- >>> sp_transaction_search | author: Vũ | task: 2.3 (O-04) | spec: docs/05 §5.1
-- TODO (Vũ):
-- CREATE PROCEDURE sp_transaction_search(
--   IN p_actor_user_id    VARCHAR(20),
--   IN p_from_date        DATE,
--   IN p_to_date          DATE,
--   IN p_keyword          VARCHAR(100),
--   IN p_transaction_type VARCHAR(10),
--   IN p_status           VARCHAR(10),
--   IN p_wallet_id        VARCHAR(20),
--   IN p_category_id      VARCHAR(20),
--   IN p_sort_key         VARCHAR(20)
-- ) READS SQL DATA
-- Validate:
--   - Actor active personal_user -> TRX-001
--   - p_from_date > p_to_date    -> QRY-001
--   - p_sort_key in ('date_desc','date_asc','amount_desc','amount_asc','') -> QRY-002
-- Query >= 2 tables (wallet_transaction JOIN wallet JOIN category) with WHERE filters + CASE ORDER BY.
-- Return: transaction_id, occurred_on, wallet_id, wallet_name, category_id, category_name,
--         transaction_type, amount, status, note.
-- <<< sp_transaction_search

-- >>> sp_category_spending_report | author: Trung | task: 2.3 (O-05) | spec: docs/05 §5.2
DROP PROCEDURE IF EXISTS sp_category_spending_report;
DELIMITER $$
CREATE PROCEDURE sp_category_spending_report(
  IN p_actor_user_id VARCHAR(20),
  IN p_from_date     DATE,
  IN p_to_date       DATE,
  IN p_min_total     DECIMAL(18,2)
)
READS SQL DATA
BEGIN
  DECLARE v_actor_id VARCHAR(20) DEFAULT NULL;

  SELECT MAX(u.user_id)
    INTO v_actor_id
  FROM user u
  JOIN personal_user pu ON pu.user_id = u.user_id
  WHERE u.user_id = p_actor_user_id
    AND u.status = 'active'
  LIMIT 1;

  IF v_actor_id IS NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '[TRX-001] Người dùng không tồn tại, đã bị khóa hoặc không phải người dùng cá nhân.';
  END IF;

  IF p_from_date IS NOT NULL AND p_to_date IS NOT NULL AND p_from_date > p_to_date THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '[QRY-001] Khoảng thời gian không hợp lệ: ngày bắt đầu phải trước hoặc bằng ngày kết thúc.';
  END IF;

  IF p_min_total IS NOT NULL AND p_min_total < 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '[QRY-003] Hạn mức tối thiểu không được âm.';
  END IF;

  SELECT c.category_id,
         c.category_name,
         COUNT(*)           AS transaction_count,
         SUM(t.amount)      AS total_amount,
         MIN(t.occurred_on) AS first_at,
         MAX(t.occurred_on) AS last_at
  FROM wallet_transaction t
  JOIN wallet   w ON w.wallet_id   = t.wallet_id
  JOIN category c ON c.category_id = t.category_id
  WHERE w.user_id = p_actor_user_id
    AND t.status = 'recorded'
    AND t.transaction_type = 'expense'
    AND (p_from_date IS NULL OR t.occurred_on >= p_from_date)
    AND (p_to_date   IS NULL OR t.occurred_on <  p_to_date + INTERVAL 1 DAY)
  GROUP BY c.category_id, c.category_name
  HAVING SUM(t.amount) >= COALESCE(p_min_total, 0)
  ORDER BY total_amount DESC;
END$$
DELIMITER ;
-- <<< sp_category_spending_report
