-- db/demo/rc08_balance.sql — Owner: Lê Quang Minh (QMinh) & DMinh | spec: docs/05 §7.2, §8
-- TODO (QMinh):
--   1. SELECT wallet_id, current_balance, fn_wallet_balance(wallet_id) FROM wallet;
--   2. Insert tx -> balance moves; update amount/wallet -> balance moves; cancel -> balance returns; delete -> balance returns.
--   3. Verify wallet.current_balance = fn_wallet_balance(wallet_id) after every DML.
SET NAMES utf8mb4;
SET time_zone = '+07:00';

  DROP PROCEDURE IF EXISTS dbs2_demo_rc08;
  DROP PROCEDURE IF EXISTS dbs2_demo_rc08_check;

  DELIMITER $$
  CREATE PROCEDURE dbs2_demo_rc08_check(
      IN p_step VARCHAR(100),
      IN p_wallet_a VARCHAR(20),
      IN p_expected_a DECIMAL(18, 2),
      IN p_wallet_b VARCHAR(20),
      IN p_expected_b DECIMAL(18, 2)
  )
  BEGIN
      DECLARE v_actual_a, v_actual_b DECIMAL(18, 2);
      DECLARE v_failure VARCHAR(128);

      SET v_actual_a = (SELECT current_balance FROM wallet WHERE wallet_id = p_wallet_a);
      SET v_actual_b = (SELECT current_balance FROM wallet WHERE wallet_id = p_wallet_b);

      IF NOT (v_actual_a <=> p_expected_a) OR NOT (v_actual_b <=> p_expected_b) THEN
          SET v_failure = LEFT(CONCAT('FAIL · ', p_step,
              ' | A: ', COALESCE(CAST(v_actual_a AS CHAR), 'NULL'), '/', p_expected_a,
              ' | B: ', COALESCE(CAST(v_actual_b AS CHAR), 'NULL'), '/', p_expected_b), 128);
          SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_failure;
      END IF;

      -- Kiểm tra thêm bằng hàm của nhóm nếu hàm đã được cài đặt.
      IF EXISTS (
          SELECT 1 FROM information_schema.routines
          WHERE routine_schema = DATABASE()
            AND routine_type = 'FUNCTION'
            AND routine_name = 'fn_wallet_balance'
      ) THEN
          SET @dbs2_rc08_wallet_a = p_wallet_a, @dbs2_rc08_wallet_b = p_wallet_b;
          PREPARE dbs2_rc08_fn FROM
              'SELECT fn_wallet_balance(?), fn_wallet_balance(?) INTO @dbs2_rc08_fn_a, @dbs2_rc08_fn_b';
          EXECUTE dbs2_rc08_fn USING @dbs2_rc08_wallet_a, @dbs2_rc08_wallet_b;
          DEALLOCATE PREPARE dbs2_rc08_fn;

          IF NOT (v_actual_a <=> @dbs2_rc08_fn_a)
             OR NOT (v_actual_b <=> @dbs2_rc08_fn_b) THEN
              SET v_failure = LEFT(CONCAT('FAIL · ', p_step, ' | lệch fn_wallet_balance'), 128);
              SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_failure;
          END IF;
      END IF;

      SELECT 'PASS' AS result, p_step AS test_case,
             p_expected_a AS expected_a, v_actual_a AS actual_a,
             p_expected_b AS expected_b, v_actual_b AS actual_b;
  END$$

  CREATE PROCEDURE dbs2_demo_rc08()
  BEGIN
      DECLARE v_suffix CHAR(12) DEFAULT LEFT(REPLACE(UUID(), '-', ''), 12);
      DECLARE v_user_id, v_admin_id VARCHAR(20);
      DECLARE v_wallet_a, v_wallet_b, v_income_id, v_expense_id VARCHAR(20);
      DECLARE v_income_tx, v_cancelled_tx, v_moved_tx VARCHAR(20);

      DECLARE EXIT HANDLER FOR SQLEXCEPTION
      BEGIN
          ROLLBACK;
          RESIGNAL;
      END;

      START TRANSACTION;

      SELECT MIN(user_id) INTO v_user_id FROM personal_user;
      SELECT MIN(user_id) INTO v_admin_id FROM `admin`;
      IF v_user_id IS NULL OR v_admin_id IS NULL THEN
          SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nạp db/05_seed.sql trước khi chạy demo.';
      END IF;

      SET v_wallet_a = CONCAT('d08a_', v_suffix);
      SET v_wallet_b = CONCAT('d08b_', v_suffix);
      SET v_income_id = CONCAT('d08i_', v_suffix);
      SET v_expense_id = CONCAT('d08e_', v_suffix);
      SET v_income_tx = CONCAT('d08x_', v_suffix);
      SET v_cancelled_tx = CONCAT('d08y_', v_suffix);
      SET v_moved_tx = CONCAT('d08z_', v_suffix);

      INSERT INTO wallet (wallet_id, wallet_name, initial_balance, current_balance, user_id)
      VALUES (v_wallet_a, 'Ví A demo RC-08', 1000000.00, 1.00, v_user_id),
             (v_wallet_b, 'Ví B demo RC-08',  300000.00, 1.00, v_user_id);
      CALL dbs2_demo_rc08_check('Tạo ví, lấy số dư ban đầu', v_wallet_a, 1000000.00, v_wallet_b, 300000.00);

      INSERT INTO category (category_id, category_name, category_type, admin_id)
      VALUES (v_income_id, 'Thu demo RC-08', 'income', v_admin_id),
             (v_expense_id, 'Chi demo RC-08', 'expense', v_admin_id);

      INSERT INTO wallet_transaction
          (transaction_id, amount, transaction_type, occurred_on, status, wallet_id, category_id)
      VALUES (v_income_tx,    100000.00, 'income',  NOW(), 'recorded',  v_wallet_a, v_income_id),
             (v_cancelled_tx,  25000.00, 'expense', NOW(), 'cancelled', v_wallet_a, v_expense_id);
      CALL dbs2_demo_rc08_check('Thêm khoản thu và khoản chi đã hủy', v_wallet_a, 1100000.00, v_wallet_b, 300000.00);

      INSERT INTO wallet_transaction
          (transaction_id, amount, transaction_type, occurred_on, wallet_id, category_id)
      VALUES (v_moved_tx, 200000.00, 'expense', NOW(), v_wallet_a, v_expense_id);
      CALL dbs2_demo_rc08_check('Chi 200.000 từ ví A', v_wallet_a, 900000.00, v_wallet_b, 300000.00);

      UPDATE wallet_transaction SET amount = 250000.00 WHERE transaction_id = v_moved_tx;
      CALL dbs2_demo_rc08_check('Sửa khoản chi thành 250.000', v_wallet_a, 850000.00, v_wallet_b, 300000.00);

      UPDATE wallet_transaction SET status = 'cancelled' WHERE transaction_id = v_moved_tx;
      CALL dbs2_demo_rc08_check('Hủy khoản chi', v_wallet_a, 1100000.00, v_wallet_b, 300000.00);

      UPDATE wallet_transaction SET status = 'recorded' WHERE transaction_id = v_moved_tx;
      CALL dbs2_demo_rc08_check('Ghi nhận lại khoản chi', v_wallet_a, 850000.00, v_wallet_b, 300000.00);

      UPDATE wallet_transaction SET wallet_id = v_wallet_b WHERE transaction_id = v_moved_tx;
      CALL dbs2_demo_rc08_check('Chuyển khoản chi sang ví B', v_wallet_a, 1100000.00, v_wallet_b, 50000.00);

      UPDATE wallet_transaction
      SET transaction_type = 'income', category_id = v_income_id
      WHERE transaction_id = v_moved_tx;
      CALL dbs2_demo_rc08_check('Đổi khoản chi ở ví B thành khoản thu', v_wallet_a, 1100000.00, v_wallet_b, 550000.00);

      DELETE FROM wallet_transaction WHERE transaction_id = v_moved_tx;
      CALL dbs2_demo_rc08_check('Xóa khoản thu ở ví B', v_wallet_a, 1100000.00, v_wallet_b, 300000.00);

      DELETE FROM wallet_transaction
      WHERE transaction_id IN (v_income_tx, v_cancelled_tx);
      CALL dbs2_demo_rc08_check('Xóa hai giao dịch còn lại ở ví A', v_wallet_a, 1000000.00, v_wallet_b, 300000.00);

      ROLLBACK;
  END$$
  DELIMITER ;

  CALL dbs2_demo_rc08();
  DROP PROCEDURE dbs2_demo_rc08;
  DROP PROCEDURE dbs2_demo_rc08_check;
