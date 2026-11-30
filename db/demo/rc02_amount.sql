-- db/demo/rc02_amount.sql — Owner: Lê Quang Minh (QMinh) / Cát | spec: docs/03 §7, docs/05 §8
-- TODO (QMinh): Test amount = 0 rejected by chk_wtx_amount_positive (direct INSERT) and by [TRX-005] (CALL sp_transaction_insert).
-- Expected: ERROR 3819 (HY000): Check constraint 'chk_wtx_amount_positive' is violated. / [TRX-005] Số tiền phải lớn hơn 0.
SET NAMES utf8mb4;
SET time_zone = '+07:00';

DROP PROCEDURE IF EXISTS dbs2_demo_rc02;
DELIMITER $$
CREATE PROCEDURE dbs2_demo_rc02()
BEGIN
    DECLARE v_tx_id VARCHAR(20) DEFAULT CONCAT('d02_', LEFT(REPLACE(UUID(), '-', ''), 12));
    DECLARE v_errno INT;
    DECLARE v_message VARCHAR(128);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF NOT EXISTS (
        SELECT 1 FROM wallet AS w
        JOIN `user` AS u ON u.user_id = w.user_id
        JOIN category AS c ON c.category_id = 'CAT-EXP-FOOD'
        WHERE w.wallet_id = 'W01' AND u.user_id = 'U001'
          AND u.status = 'active' AND c.category_type = 'expense'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nạp db/05_seed.sql trước khi chạy demo RC-02.';
    END IF;

    START TRANSACTION;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
            GET STACKED DIAGNOSTICS CONDITION 1 v_errno = MYSQL_ERRNO, v_message = MESSAGE_TEXT;

        INSERT INTO wallet_transaction
            (transaction_id, amount, transaction_type, occurred_on, wallet_id, category_id)
        VALUES (v_tx_id, 0.00, 'expense', NOW(), 'W01', 'CAT-EXP-FOOD');
    END;
    ROLLBACK;

    IF v_errno IS NULL OR v_errno <> 3819
       OR LOCATE('chk_wtx_amount_positive', v_message) = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'FAIL RC-02: INSERT phải bị CHECK chk_wtx_amount_positive chặn.';
    END IF;
    SELECT 'PASS' AS result, 'INSERT số tiền bằng 0' AS test_case, v_errno AS error_code, v_message AS error_message;

    SET v_message = NULL;
    IF EXISTS (SELECT 1 FROM wallet_transaction WHERE transaction_id = v_tx_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Trùng mã demo. Chạy lại để tạo mã mới.';
    END IF;

    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
            GET STACKED DIAGNOSTICS CONDITION 1 v_message = MESSAGE_TEXT;

        CALL sp_transaction_insert(
            'U001', v_tx_id, 'W01', 'CAT-EXP-FOOD', 0.00, 'expense', NOW(), 'Demo RC-02'
        );
    END;

    IF v_message IS NULL THEN
        START TRANSACTION;
        DELETE FROM wallet_transaction WHERE transaction_id = v_tx_id;
        COMMIT;
    END IF;
    IF v_message IS NULL OR LEFT(v_message, 9) <> '[TRX-005]' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FAIL RC-02: CALL phải báo [TRX-005].';
    END IF;
    SELECT 'PASS' AS result, 'CALL thêm giao dịch có số tiền bằng 0' AS test_case, v_message AS error_message;
END$$
DELIMITER ;

CALL dbs2_demo_rc02();
DROP PROCEDURE dbs2_demo_rc02;
