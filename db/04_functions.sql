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
DROP FUNCTION IF EXISTS fn_wallet_balance;
DELIMITER $$
CREATE FUNCTION fn_wallet_balance(p_wallet_id VARCHAR(20))
RETURNS DECIMAL(18,2)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_wallet_count INT           DEFAULT 0;
  DECLARE v_initial      DECIMAL(18,2) DEFAULT 0;
  DECLARE v_balance      DECIMAL(18,2) DEFAULT 0;
  DECLARE v_type         VARCHAR(10);
  DECLARE v_amount       DECIMAL(18,2);
  DECLARE v_done         TINYINT       DEFAULT 0;
  DECLARE v_verify       DECIMAL(18,2);
  DECLARE v_msg          VARCHAR(128);

  -- Mọi giao dịch đang ghi nhận của đúng ví đó, cũ nhất trước.
  DECLARE c_tx CURSOR FOR
      SELECT t.transaction_type, t.amount
        FROM wallet_transaction t
       WHERE t.wallet_id = p_wallet_id
         AND t.status    = 'recorded'
       ORDER BY t.occurred_on, t.transaction_id;

  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

  -- kiểm tra tham số đầu vào (FN-001).
  IF p_wallet_id IS NULL OR TRIM(p_wallet_id) = '' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '[FN-001] Mã ví không được để trống.';
  END IF;

  --  ví phải tồn tại, đọc số dư ban đầu.
  SELECT COUNT(*), COALESCE(MAX(w.initial_balance), 0)
    INTO v_wallet_count, v_initial
    FROM wallet w
   WHERE w.wallet_id = p_wallet_id;

  IF v_wallet_count = 0 THEN
    SET v_msg = CONCAT('[FN-001] Ví không tồn tại: ', p_wallet_id);
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = v_msg;
  END IF;

  SET v_balance = v_initial;

  -- con trỏ + vòng lặp + IF cộng/trừ theo loại giao dịch.
  OPEN c_tx;
  read_balance: LOOP
    FETCH c_tx INTO v_type, v_amount;

    IF v_done = 1 THEN
      LEAVE read_balance;
    END IF;

    IF v_type = 'income' THEN
      SET v_balance = v_balance + v_amount;
    ELSEIF v_type = 'expense' THEN
      SET v_balance = v_balance - v_amount;
    END IF;
  END LOOP read_balance;
  CLOSE c_tx;

  -- truy vấn đối chiếu độc lập với kết quả vừa cộng bằng con trỏ.
  SELECT v_initial
         + COALESCE(SUM(CASE t.transaction_type
                          WHEN 'income'  THEN  t.amount
                          WHEN 'expense' THEN -t.amount
                          ELSE 0
                        END), 0)
    INTO v_verify
    FROM wallet w
    LEFT JOIN wallet_transaction t
           ON t.wallet_id = w.wallet_id
          AND t.status    = 'recorded'
   WHERE w.wallet_id = p_wallet_id;

  IF v_verify <> v_balance THEN
    SET v_msg = CONCAT('[FN-005] Số dư con trỏ (', v_balance,
                       ') khác truy vấn đối chiếu (', v_verify, ').');
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = v_msg;
  END IF;

  --  trả số dư tính lại từ gốc.
  RETURN v_balance;
END$$
DELIMITER ;
-- <<< fn_wallet_balance

-- >>> fn_budget_usage | author: DMinh | task: 2.4 (O-07) | spec: docs/05 §6.2
DROP FUNCTION IF EXISTS fn_budget_usage;
DELIMITER $$
CREATE FUNCTION fn_budget_usage(
  p_budget_id   VARCHAR(20),
  p_category_id VARCHAR(20)
)
RETURNS DECIMAL(18,2)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_budget_count INT           DEFAULT 0;
  DECLARE v_item_count   INT           DEFAULT 0;
  DECLARE v_user_id      VARCHAR(20);
  DECLARE v_start_date   DATE;
  DECLARE v_end_date     DATE;
  DECLARE v_used         DECIMAL(18,2) DEFAULT 0;
  DECLARE v_amount       DECIMAL(18,2);
  DECLARE v_done         TINYINT       DEFAULT 0;
  DECLARE v_verify       DECIMAL(18,2);
  DECLARE v_msg          VARCHAR(128);

  -- Chi tiêu đang ghi nhận đúng danh mục, thuộc mọi ví của chủ ngân sách.
  DECLARE c_expense CURSOR FOR
      SELECT t.amount
        FROM wallet_transaction t
        JOIN wallet w ON w.wallet_id = t.wallet_id
       WHERE w.user_id          = v_user_id
         AND t.category_id      = p_category_id
         AND t.transaction_type = 'expense'
         AND t.status           = 'recorded'
         AND t.occurred_on     >= v_start_date
         AND t.occurred_on     <  v_end_date + INTERVAL 1 DAY
       ORDER BY t.occurred_on, t.transaction_id;

  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

  -- kiểm tra tham số đầu vào.
  IF p_budget_id IS NULL OR TRIM(p_budget_id) = '' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '[FN-002] Mã ngân sách không được để trống.';
  END IF;

  IF p_category_id IS NULL OR TRIM(p_category_id) = '' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '[FN-003] Mã danh mục không được để trống.';
  END IF;

  -- ngân sách phải tồn tại và có khoảng ngày hợp lệ.
  SELECT COUNT(*)
    INTO v_budget_count
    FROM budget b
   WHERE b.budget_id = p_budget_id;

  IF v_budget_count = 0 THEN
    SET v_msg = CONCAT('[FN-002] Ngân sách không tồn tại: ', p_budget_id);
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = v_msg;
  END IF;

  SELECT b.user_id, b.start_date, b.end_date
    INTO v_user_id, v_start_date, v_end_date
    FROM budget b
   WHERE b.budget_id = p_budget_id;

  IF v_start_date > v_end_date THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '[FN-004] Ngân sách có ngày bắt đầu sau ngày kết thúc.';
  END IF;

  -- danh mục phải là một mục của ngân sách này.
  -- caller tự join budget_item để so với hạn mức trong reports.js.)
  SELECT COUNT(*)
    INTO v_item_count
    FROM budget_item bi
   WHERE bi.budget_id   = p_budget_id
     AND bi.category_id = p_category_id;

  IF v_item_count = 0 THEN
    SET v_msg = CONCAT('[FN-003] Danh mục không nằm trong ngân sách ',
                       p_budget_id, ': ', p_category_id);
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = v_msg;
  END IF;

  -- con trỏ + vòng lặp cộng dồn các khoản chi.
  OPEN c_expense;
  read_usage: LOOP
    FETCH c_expense INTO v_amount;

    IF v_done = 1 THEN
      LEAVE read_usage;
    END IF;

    IF v_amount > 0 THEN
      SET v_used = v_used + v_amount;
    END IF;
  END LOOP read_usage;
  CLOSE c_expense;

  -- Truy vấn đối chiếu: tổng hợp lại bằng SQL, không dùng con trỏ.
  SELECT COALESCE(SUM(t.amount), 0)
    INTO v_verify
    FROM wallet_transaction t
    JOIN wallet w ON w.wallet_id = t.wallet_id
   WHERE w.user_id          = v_user_id
     AND t.category_id      = p_category_id
     AND t.transaction_type = 'expense'
     AND t.status           = 'recorded'
     AND t.occurred_on     >= v_start_date
     AND t.occurred_on     <  v_end_date + INTERVAL 1 DAY;

  IF v_verify <> v_used THEN
    SET v_msg = CONCAT('[FN-006] Tổng chi con trỏ (', v_used,
                       ') khác truy vấn đối chiếu (', v_verify, ').');
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = v_msg;
  END IF;

  -- trả mức đã sử dụng. Việc so với limit_amount/đánh giá vượt hạn mức trong report.js
  RETURN v_used;
END$$
DELIMITER ;
-- <<< fn_budget_usage
