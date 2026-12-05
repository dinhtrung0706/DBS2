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
DELIMITER $$
CREATE PROCEDURE sp_transaction_insert(
  IN p_actor_user_id    VARCHAR(20),
  IN p_transaction_id   VARCHAR(20),
  IN p_wallet_id        VARCHAR(20),
  IN p_category_id      VARCHAR(20),
  IN p_amount           DECIMAL(18,2),
  IN p_transaction_type VARCHAR(10),
  IN p_occurred_on      DATETIME,
  IN p_note             TEXT
)
MODIFIES SQL DATA
BEGIN
  DECLARE v_actor_status VARCHAR(20);
  DECLARE v_wallet_owner VARCHAR(20);
  DECLARE v_cat_type     VARCHAR(10);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  -- 1. [TRX-001] Actor phải là personal_user đang active (RC-10)
  IF p_actor_user_id IS NULL OR TRIM(p_actor_user_id) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-001] Người dùng thao tác không tồn tại hoặc đang bị khóa.';
  END IF;

  SELECT u.status INTO v_actor_status
  FROM personal_user pu
  JOIN `user` u ON u.user_id = pu.user_id
  WHERE pu.user_id = p_actor_user_id;

  IF v_actor_status IS NULL OR v_actor_status <> 'active' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-001] Người dùng thao tác không tồn tại hoặc đang bị khóa.';
  END IF;

  -- 2. [TRX-004] Kiểm tra mã giao dịch rỗng hoặc đã tồn tại
  IF p_transaction_id IS NULL OR TRIM(p_transaction_id) = ''
     OR EXISTS (SELECT 1 FROM wallet_transaction WHERE transaction_id = TRIM(p_transaction_id)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-004] Mã giao dịch không hợp lệ hoặc đã tồn tại.';
  END IF;

  -- 3. [TRX-005] Kiểm tra số tiền > 0 (RC-02)
  IF p_amount IS NULL OR p_amount <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-005] Số tiền phải lớn hơn 0.';
  END IF;

  -- 4. [TRX-006] Kiểm tra loại giao dịch hợp lệ (RC-02)
  IF p_transaction_type IS NULL OR p_transaction_type NOT IN ('income', 'expense') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-006] Loại giao dịch không hợp lệ (chỉ nhận income hoặc expense).';
  END IF;

  -- 5. [TRX-009] Kiểm tra ngày phát sinh
  IF p_occurred_on IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-009] Ngày phát sinh giao dịch không được để trống.';
  END IF;

  -- 6 & 7. [TRX-002, TRX-003] Ví phải tồn tại và thuộc quyền sở hữu của actor (RC-10)
  IF p_wallet_id IS NULL OR TRIM(p_wallet_id) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-002] Ví không tồn tại.';
  END IF;

  SELECT w.user_id INTO v_wallet_owner
  FROM wallet w
  WHERE w.wallet_id = p_wallet_id;

  IF v_wallet_owner IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-002] Ví không tồn tại.';
  END IF;

  IF v_wallet_owner <> p_actor_user_id THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-003] Ví không thuộc quyền sở hữu của người dùng thao tác.';
  END IF;

  -- 8 & 9. [TRX-007, TRX-008] Danh mục tồn tại và cùng loại với giao dịch (RC-03)
  IF p_category_id IS NULL OR TRIM(p_category_id) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-007] Danh mục không tồn tại.';
  END IF;

  SELECT c.category_type INTO v_cat_type
  FROM category c
  WHERE c.category_id = p_category_id;

  IF v_cat_type IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-007] Danh mục không tồn tại.';
  END IF;

  IF v_cat_type <> p_transaction_type THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-008] Loại danh mục không khớp với loại giao dịch.';
  END IF;

  START TRANSACTION;
  INSERT INTO wallet_transaction (
    transaction_id, amount, transaction_type, occurred_on, note, status, wallet_id, category_id
  ) VALUES (
    TRIM(p_transaction_id), p_amount, p_transaction_type, p_occurred_on, p_note, 'recorded', p_wallet_id, p_category_id
  );
  COMMIT;
END$$
DELIMITER ;
-- <<< sp_transaction_insert

-- >>> sp_transaction_update | author: Cát | task: 2.1 (O-02) | spec: docs/05 §4.2
DELIMITER $$
CREATE PROCEDURE sp_transaction_update(
  IN p_actor_user_id    VARCHAR(20),
  IN p_transaction_id   VARCHAR(20),
  IN p_wallet_id        VARCHAR(20),
  IN p_category_id      VARCHAR(20),
  IN p_amount           DECIMAL(18,2),
  IN p_transaction_type VARCHAR(10),
  IN p_occurred_on      DATETIME,
  IN p_note             TEXT,
  IN p_status           VARCHAR(10)
)
MODIFIES SQL DATA
BEGIN
  DECLARE v_actor_status    VARCHAR(20);
  DECLARE v_existing_wallet VARCHAR(20);
  DECLARE v_existing_status VARCHAR(10);
  DECLARE v_existing_owner  VARCHAR(20);
  DECLARE v_target_owner    VARCHAR(20);
  DECLARE v_cat_type        VARCHAR(10);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  -- 1. [TRX-001] Kiểm tra actor hợp lệ
  IF p_actor_user_id IS NULL OR TRIM(p_actor_user_id) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-001] Người dùng thao tác không tồn tại hoặc đang bị khóa.';
  END IF;

  SELECT u.status INTO v_actor_status
  FROM personal_user pu
  JOIN `user` u ON u.user_id = pu.user_id
  WHERE pu.user_id = p_actor_user_id;

  IF v_actor_status IS NULL OR v_actor_status <> 'active' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-001] Người dùng thao tác không tồn tại hoặc đang bị khóa.';
  END IF;

  -- A, B, C. [TRX-010, TRX-003, TRX-011] Giao dịch phải tồn tại, thuộc actor và chưa bị hủy
  IF p_transaction_id IS NULL OR TRIM(p_transaction_id) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-010] Giao dịch không tồn tại.';
  END IF;

  SELECT t.wallet_id, t.status, w.user_id
    INTO v_existing_wallet, v_existing_status, v_existing_owner
  FROM wallet_transaction t
  JOIN wallet w ON w.wallet_id = t.wallet_id
  WHERE t.transaction_id = p_transaction_id;

  IF v_existing_wallet IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-010] Giao dịch không tồn tại.';
  END IF;

  IF v_existing_owner <> p_actor_user_id THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-003] Ví không thuộc quyền sở hữu của người dùng thao tác.';
  END IF;

  IF v_existing_status = 'cancelled' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-011] Giao dịch này đã hủy; không thể chỉnh sửa.';
  END IF;

  -- D. [TRX-013] Kiểm tra trạng thái cập nhật
  IF p_status IS NULL OR p_status NOT IN ('recorded', 'cancelled') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-013] Trạng thái giao dịch không hợp lệ (chỉ nhận recorded hoặc cancelled).';
  END IF;

  -- 3, 4, 5. [TRX-005, TRX-006, TRX-009] Kiểm tra số tiền, loại và ngày phát sinh
  IF p_amount IS NULL OR p_amount <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-005] Số tiền phải lớn hơn 0.';
  END IF;

  IF p_transaction_type IS NULL OR p_transaction_type NOT IN ('income', 'expense') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-006] Loại giao dịch không hợp lệ (chỉ nhận income hoặc expense).';
  END IF;

  IF p_occurred_on IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-009] Ngày phát sinh giao dịch không được để trống.';
  END IF;

  -- E. [TRX-002, TRX-003] Ví đích phải tồn tại và thuộc quyền sở hữu của actor
  IF p_wallet_id IS NULL OR TRIM(p_wallet_id) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-002] Ví không tồn tại.';
  END IF;

  SELECT w.user_id INTO v_target_owner
  FROM wallet w
  WHERE w.wallet_id = p_wallet_id;

  IF v_target_owner IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-002] Ví không tồn tại.';
  END IF;

  IF v_target_owner <> p_actor_user_id THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-003] Ví không thuộc quyền sở hữu của người dùng thao tác.';
  END IF;

  -- 8 & 9. [TRX-007, TRX-008] Danh mục tồn tại và khớp loại giao dịch (RC-03)
  IF p_category_id IS NULL OR TRIM(p_category_id) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-007] Danh mục không tồn tại.';
  END IF;

  SELECT c.category_type INTO v_cat_type
  FROM category c
  WHERE c.category_id = p_category_id;

  IF v_cat_type IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-007] Danh mục không tồn tại.';
  END IF;

  IF v_cat_type <> p_transaction_type THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-008] Loại danh mục không khớp với loại giao dịch.';
  END IF;

  START TRANSACTION;
  UPDATE wallet_transaction
  SET wallet_id        = p_wallet_id,
      category_id      = p_category_id,
      amount           = p_amount,
      transaction_type = p_transaction_type,
      occurred_on      = p_occurred_on,
      note             = p_note,
      status           = p_status
  WHERE transaction_id = p_transaction_id;
  COMMIT;
END$$
DELIMITER ;
-- <<< sp_transaction_update

-- >>> sp_transaction_delete | author: Cát | task: 2.1 (O-03) | spec: docs/05 §4.3, D-010
DELIMITER $$
CREATE PROCEDURE sp_transaction_delete(
  IN p_actor_user_id  VARCHAR(20),
  IN p_transaction_id VARCHAR(20)
)
MODIFIES SQL DATA
BEGIN
  DECLARE v_actor_status    VARCHAR(20);
  DECLARE v_existing_wallet VARCHAR(20);
  DECLARE v_existing_status VARCHAR(10);
  DECLARE v_existing_owner  VARCHAR(20);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  -- 1. [TRX-001] Kiểm tra actor hợp lệ
  IF p_actor_user_id IS NULL OR TRIM(p_actor_user_id) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-001] Người dùng thao tác không tồn tại hoặc đang bị khóa.';
  END IF;

  SELECT u.status INTO v_actor_status
  FROM personal_user pu
  JOIN `user` u ON u.user_id = pu.user_id
  WHERE pu.user_id = p_actor_user_id;

  IF v_actor_status IS NULL OR v_actor_status <> 'active' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-001] Người dùng thao tác không tồn tại hoặc đang bị khóa.';
  END IF;

  -- 2 & 3. [TRX-010, TRX-003] Giao dịch tồn tại và thuộc ví của actor
  IF p_transaction_id IS NULL OR TRIM(p_transaction_id) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-010] Giao dịch không tồn tại.';
  END IF;

  SELECT t.wallet_id, t.status, w.user_id
    INTO v_existing_wallet, v_existing_status, v_existing_owner
  FROM wallet_transaction t
  JOIN wallet w ON w.wallet_id = t.wallet_id
  WHERE t.transaction_id = p_transaction_id;

  IF v_existing_wallet IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-010] Giao dịch không tồn tại.';
  END IF;

  IF v_existing_owner <> p_actor_user_id THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-003] Ví không thuộc quyền sở hữu của người dùng thao tác.';
  END IF;

  -- 4. [TRX-011] Không xóa giao dịch đã ở trạng thái cancelled
  IF v_existing_status = 'cancelled' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-011] Giao dịch này đã hủy; không thể xóa trực tiếp.';
  END IF;

  -- 5. [TRX-012] Chính sách D-010: Chặn xóa nếu đã có hóa đơn đính kèm hoặc nhãn (yêu cầu hủy thay vì xóa)
  IF EXISTS (SELECT 1 FROM transaction_attachment WHERE transaction_id = p_transaction_id)
     OR EXISTS (SELECT 1 FROM transaction_tag WHERE transaction_id = p_transaction_id) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '[TRX-012] Giao dịch đã có hóa đơn đính kèm hoặc nhãn; vui lòng hủy giao dịch thay vì xóa.';
  END IF;

  START TRANSACTION;
  DELETE FROM wallet_transaction
  WHERE transaction_id = p_transaction_id;
  COMMIT;
END$$
DELIMITER ;
-- <<< sp_transaction_delete

-- >>> sp_transaction_search | author: Vũ | task: 2.3 (O-04) | spec: docs/05 §5.1
DROP PROCEDURE IF EXISTS sp_transaction_search;
DELIMITER $
CREATE PROCEDURE sp_transaction_search(
  IN p_actor_user_id    VARCHAR(20),
  IN p_from_date        DATE,
  IN p_to_date          DATE,
  IN p_keyword          VARCHAR(100),
  IN p_transaction_type VARCHAR(10),
  IN p_status           VARCHAR(10),
  IN p_wallet_id        VARCHAR(20),
  IN p_category_id      VARCHAR(20),
  IN p_sort_key         VARCHAR(20)
)
READS SQL DATA
BEGIN
  DECLARE v_actor_id VARCHAR(20) DEFAULT NULL;
  DECLARE v_sort_key VARCHAR(20);

  -- Only an active personal user may search their own transactions.
  SELECT MAX(u.user_id)
    INTO v_actor_id
  FROM `user` u
  JOIN personal_user pu ON pu.user_id = u.user_id
  WHERE u.user_id = p_actor_user_id
    AND u.status = 'active';

  IF v_actor_id IS NULL THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '[TRX-001] Người dùng không tồn tại, đã bị khóa hoặc không phải người dùng cá nhân.';
  END IF;

  IF p_from_date IS NOT NULL AND p_to_date IS NOT NULL AND p_from_date > p_to_date THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '[QRY-001] Khoảng thời gian không hợp lệ: ngày bắt đầu phải trước hoặc bằng ngày kết thúc.';
  END IF;

  IF p_sort_key IS NULL OR TRIM(p_sort_key) = '' THEN
    SET v_sort_key = 'date_desc';
  ELSE
    SET v_sort_key = LOWER(TRIM(p_sort_key));
  END IF;

  IF v_sort_key NOT IN ('date_desc', 'date_asc', 'amount_desc', 'amount_asc') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '[QRY-002] Khóa sắp xếp không hợp lệ.';
  END IF;

  SELECT t.transaction_id,
         t.occurred_on,
         t.wallet_id,
         w.wallet_name,
         t.category_id,
         c.category_name,
         t.transaction_type,
         t.amount,
         t.status,
         t.note
  FROM wallet_transaction t
  JOIN wallet w ON w.wallet_id = t.wallet_id
  JOIN category c ON c.category_id = t.category_id
  WHERE w.user_id = v_actor_id
    AND (p_from_date IS NULL OR t.occurred_on >= p_from_date)
    AND (p_to_date IS NULL OR t.occurred_on < p_to_date + INTERVAL 1 DAY)
    AND (p_keyword IS NULL OR TRIM(p_keyword) = ''
         OR t.transaction_id LIKE CONCAT('%', TRIM(p_keyword), '%')
         OR t.note LIKE CONCAT('%', TRIM(p_keyword), '%')
         OR w.wallet_name LIKE CONCAT('%', TRIM(p_keyword), '%')
         OR c.category_name LIKE CONCAT('%', TRIM(p_keyword), '%'))
    AND (p_transaction_type IS NULL OR TRIM(p_transaction_type) = ''
         OR t.transaction_type = LOWER(TRIM(p_transaction_type)))
    AND (p_status IS NULL OR TRIM(p_status) = ''
         OR t.status = LOWER(TRIM(p_status)))
    AND (p_wallet_id IS NULL OR TRIM(p_wallet_id) = ''
         OR t.wallet_id = TRIM(p_wallet_id))
    AND (p_category_id IS NULL OR TRIM(p_category_id) = ''
         OR t.category_id = TRIM(p_category_id))
  ORDER BY
    CASE WHEN v_sort_key = 'date_desc'   THEN t.occurred_on END DESC,
    CASE WHEN v_sort_key = 'date_asc'    THEN t.occurred_on END ASC,
    CASE WHEN v_sort_key = 'amount_desc' THEN t.amount END DESC,
    CASE WHEN v_sort_key = 'amount_asc'  THEN t.amount END ASC,
    t.transaction_id ASC;
END$
DELIMITER ;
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
