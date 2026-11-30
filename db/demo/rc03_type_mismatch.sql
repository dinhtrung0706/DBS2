-- db/demo/rc03_type_mismatch.sql — Owner: Lê Quang Minh (QMinh) | spec: docs/05 §7.1, §8
-- TODO (QMinh): Show RC-03 blocked by:
--   1. CALL sp_transaction_insert(..., 'income', ...) with expense category -> [TRX-008]
--   2. Direct INSERT INTO wallet_transaction (...) with mismatched type -> [TRX-008] (trg_wtx_bi_category_type)
--   3. UPDATE wallet_transaction SET transaction_type = ... -> [TRX-008] (trg_wtx_bu_category_type)
--   4. UPDATE category SET category_type = ... where transactions exist -> [TRG-002] (trg_cat_bu_type_guard)
SET NAMES utf8mb4;
SET time_zone = '+07:00';

DROP PROCEDURE IF EXISTS dbs2_demo_rc03;

DELIMITER $$
CREATE PROCEDURE dbs2_demo_rc03()
BEGIN
    DECLARE v_suffix CHAR(12) DEFAULT LEFT(REPLACE(UUID(), '-', ''), 12);
    DECLARE v_user_id, v_admin_id VARCHAR(20);
    DECLARE v_seed_wallet_id, v_seed_expense_id, v_proc_tx_id VARCHAR(20);
    DECLARE v_wallet_id, v_income_id, v_expense_id, v_unused_id VARCHAR(20);
    DECLARE v_tx_id, v_attempt_id, v_missing_id VARCHAR(20);
    DECLARE v_case INT DEFAULT 1;
    DECLARE v_label VARCHAR(100);
    DECLARE v_expected VARCHAR(12);
    DECLARE v_received, v_failure VARCHAR(128);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SELECT MIN(w.wallet_id) INTO v_seed_wallet_id
    FROM wallet AS w
    JOIN personal_user AS p ON p.user_id = w.user_id
    JOIN `user` AS u ON u.user_id = p.user_id
    WHERE u.status = 'active';
    SELECT MIN(category_id) INTO v_seed_expense_id
    FROM category WHERE category_type = 'expense';
    SELECT MIN(user_id) INTO v_admin_id FROM `admin`;
    IF v_seed_wallet_id IS NULL OR v_seed_expense_id IS NULL OR v_admin_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nạp db/05_seed.sql trước khi chạy demo.';
    END IF;
    SELECT user_id INTO v_user_id FROM wallet WHERE wallet_id = v_seed_wallet_id;

    SET v_proc_tx_id = CONCAT('d03p_', v_suffix);
    IF EXISTS (SELECT 1 FROM wallet_transaction WHERE transaction_id = v_proc_tx_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Trùng mã demo. Chạy lại để tạo mã mới.';
    END IF;

    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
            GET STACKED DIAGNOSTICS CONDITION 1 v_received = MESSAGE_TEXT;

        CALL sp_transaction_insert(
            v_user_id, v_proc_tx_id, v_seed_wallet_id, v_seed_expense_id,
            10000.00, 'income', NOW(), 'Demo RC-03'
        );
    END;

    IF v_received IS NULL THEN
        START TRANSACTION;
        DELETE FROM wallet_transaction WHERE transaction_id = v_proc_tx_id;
        COMMIT;
    END IF;
    IF v_received IS NULL OR LEFT(v_received, 9) <> '[TRX-008]' THEN
        SET v_failure = LEFT(CONCAT('FAIL CALL sp_transaction_insert | cần [TRX-008] | nhận ',
            COALESCE(v_received, 'không có lỗi')), 128);
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_failure;
    END IF;
    SELECT 'PASS' AS result, 'CALL thêm khoản thu vào danh mục chi' AS test_case,
           '[TRX-008]' AS expected_code, v_received AS error_message;

    START TRANSACTION;
    SET v_wallet_id = CONCAT('d03w_', v_suffix);
    SET v_income_id = CONCAT('d03i_', v_suffix);
    SET v_expense_id = CONCAT('d03e_', v_suffix);
    SET v_unused_id = CONCAT('d03u_', v_suffix);
    SET v_missing_id = CONCAT('d03m_', v_suffix);
    SET v_tx_id = CONCAT('d03t_', v_suffix);
    SET v_attempt_id = CONCAT('d03x_', v_suffix);

    INSERT INTO wallet (wallet_id, wallet_name, initial_balance, user_id)
    VALUES (v_wallet_id, 'Ví demo RC-03', 100000.00, v_user_id);

    INSERT INTO category (category_id, category_name, category_type, admin_id)
    VALUES (v_income_id, 'Thu demo RC-03', 'income', v_admin_id),
           (v_expense_id, 'Chi demo RC-03', 'expense', v_admin_id),
           (v_unused_id, 'Danh mục demo chưa dùng', 'income', v_admin_id);

    INSERT INTO wallet_transaction
        (transaction_id, amount, transaction_type, occurred_on, wallet_id, category_id)
    VALUES (v_tx_id, 15000.00, 'expense', NOW(), v_wallet_id, v_expense_id);

    UPDATE wallet_transaction
    SET transaction_type = 'income', category_id = v_income_id
    WHERE transaction_id = v_tx_id;

    UPDATE category
    SET category_type = 'expense'
    WHERE category_id = v_unused_id;

    SELECT 'PASS' AS result, 'INSERT và UPDATE hợp lệ' AS test_case;

    WHILE v_case <= 6 DO
        SET v_received = NULL;

        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
                GET STACKED DIAGNOSTICS CONDITION 1 v_received = MESSAGE_TEXT;

            CASE v_case
                WHEN 1 THEN
                    SET v_label = 'INSERT khoản thu vào danh mục chi';
                    SET v_expected = '[TRX-008]';
                    INSERT INTO wallet_transaction
                        (transaction_id, amount, transaction_type, occurred_on, wallet_id, category_id)
                    VALUES (v_attempt_id, 10000.00, 'income', NOW(), v_wallet_id, v_expense_id);
                WHEN 2 THEN
                    SET v_label = 'UPDATE chỉ đổi loại giao dịch';
                    SET v_expected = '[TRX-008]';
                    UPDATE wallet_transaction SET transaction_type = 'expense'
                    WHERE transaction_id = v_tx_id;
                WHEN 3 THEN
                    SET v_label = 'UPDATE sang danh mục sai loại';
                    SET v_expected = '[TRX-008]';
                    UPDATE wallet_transaction SET category_id = v_expense_id
                    WHERE transaction_id = v_tx_id;
                WHEN 4 THEN
                    SET v_label = 'UPDATE loại danh mục đang được sử dụng';
                    SET v_expected = '[TRG-002]';
                    UPDATE category SET category_type = 'expense'
                    WHERE category_id = v_income_id;
                WHEN 5 THEN
                    SET v_label = 'INSERT với danh mục không tồn tại';
                    SET v_expected = '[TRX-007]';
                    INSERT INTO wallet_transaction
                        (transaction_id, amount, transaction_type, occurred_on, wallet_id, category_id)
                    VALUES (v_attempt_id, 10000.00, 'income', NOW(), v_wallet_id, v_missing_id);
                WHEN 6 THEN
                    SET v_label = 'UPDATE sang danh mục không tồn tại';
                    SET v_expected = '[TRX-007]';
                    UPDATE wallet_transaction SET category_id = v_missing_id
                    WHERE transaction_id = v_tx_id;
            END CASE;
        END;

        IF v_received IS NULL
           OR LEFT(v_received, CHAR_LENGTH(v_expected)) <> v_expected THEN
            SET v_failure = LEFT(CONCAT('FAIL ca ', v_case, ' | cần ', v_expected,
                ' | nhận ', COALESCE(v_received, 'không có lỗi')), 128);
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_failure;
        END IF;

        SELECT 'PASS' AS result, v_label AS test_case,
               v_expected AS expected_code, v_received AS error_message;
        SET v_case = v_case + 1;
    END WHILE;

    ROLLBACK;
END$$
DELIMITER ;

CALL dbs2_demo_rc03();
DROP PROCEDURE dbs2_demo_rc03;
