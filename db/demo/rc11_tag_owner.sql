-- db/demo/rc11_tag_owner.sql — Owner: Lê Quang Minh (QMinh) | spec: docs/03 §3.4, docs/05 §8
-- TODO (QMinh): Test attaching another user's tag to a transaction -> [TRG-001] Nhãn không thuộc chủ sở hữu của ví chứa giao dịch.
SET NAMES utf8mb4;
SET time_zone = '+07:00';

DROP PROCEDURE IF EXISTS dbs2_demo_rc11;
DELIMITER $$
CREATE PROCEDURE dbs2_demo_rc11()
BEGIN
    DECLARE v_suffix CHAR(12) DEFAULT LEFT(REPLACE(UUID(), '-', ''), 12);
    DECLARE v_user_a, v_user_b, v_category_id VARCHAR(20);
    DECLARE v_wallet_a, v_wallet_b, v_tx_id, v_tag_a, v_tag_a2, v_tag_b VARCHAR(20);
    DECLARE v_case INT DEFAULT 1;
    DECLARE v_label VARCHAR(100);
    DECLARE v_message, v_failure VARCHAR(128);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    SELECT MIN(user_id), MAX(user_id) INTO v_user_a, v_user_b FROM personal_user;
    SELECT MIN(category_id) INTO v_category_id FROM category WHERE category_type = 'expense';
    IF v_user_a IS NULL OR v_user_a = v_user_b OR v_category_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nạp db/05_seed.sql trước khi chạy demo RC-11.';
    END IF;

    SET v_wallet_a = CONCAT('d11a_', v_suffix);
    SET v_wallet_b = CONCAT('d11b_', v_suffix);
    SET v_tx_id = CONCAT('d11t_', v_suffix);
    SET v_tag_a = CONCAT('d11g_', v_suffix);
    SET v_tag_a2 = CONCAT('d11h_', v_suffix);
    SET v_tag_b = CONCAT('d11i_', v_suffix);

    INSERT INTO wallet (wallet_id, wallet_name, initial_balance, user_id)
    VALUES (v_wallet_a, 'Ví A demo RC-11', 100000.00, v_user_a),
           (v_wallet_b, 'Ví B demo RC-11', 100000.00, v_user_b);

    INSERT INTO tag (tag_id, tag_name, user_id)
    VALUES (v_tag_a, 'Nhãn A', v_user_a),
           (v_tag_a2, 'Nhãn A khác', v_user_a),
           (v_tag_b, 'Nhãn B', v_user_b);

    INSERT INTO wallet_transaction
        (transaction_id, amount, transaction_type, occurred_on, wallet_id, category_id)
    VALUES (v_tx_id, 10000.00, 'expense', NOW(), v_wallet_a, v_category_id);

    INSERT INTO transaction_tag (transaction_id, tag_id) VALUES (v_tx_id, v_tag_a);
    UPDATE transaction_tag SET tag_id = v_tag_a2
    WHERE transaction_id = v_tx_id AND tag_id = v_tag_a;
    IF NOT EXISTS (SELECT 1 FROM transaction_tag WHERE transaction_id = v_tx_id AND tag_id = v_tag_a2) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FAIL RC-11: không cập nhật được nhãn cùng chủ.';
    END IF;
    SELECT 'PASS' AS result, 'Gắn nhãn và đổi sang nhãn khác của cùng chủ ví' AS test_case;

    WHILE v_case <= 5 DO
        SET v_message = NULL;
        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
                GET STACKED DIAGNOSTICS CONDITION 1 v_message = MESSAGE_TEXT;

            CASE v_case
                WHEN 1 THEN
                    SET v_label = 'INSERT liên kết nhãn của người khác';
                    INSERT INTO transaction_tag (transaction_id, tag_id) VALUES (v_tx_id, v_tag_b);
                WHEN 2 THEN
                    SET v_label = 'UPDATE liên kết sang nhãn của người khác';
                    UPDATE transaction_tag SET tag_id = v_tag_b
                    WHERE transaction_id = v_tx_id AND tag_id = v_tag_a2;
                WHEN 3 THEN
                    SET v_label = 'Chuyển giao dịch đã gắn nhãn sang ví của người khác';
                    UPDATE wallet_transaction SET wallet_id = v_wallet_b WHERE transaction_id = v_tx_id;
                WHEN 4 THEN
                    SET v_label = 'Đổi chủ ví khi giao dịch còn nhãn của chủ cũ';
                    UPDATE wallet SET user_id = v_user_b WHERE wallet_id = v_wallet_a;
                WHEN 5 THEN
                    SET v_label = 'Đổi chủ nhãn khi nhãn còn gắn vào giao dịch của chủ cũ';
                    UPDATE tag SET user_id = v_user_b WHERE tag_id = v_tag_a2;
            END CASE;
        END;

        IF v_message IS NULL OR LEFT(v_message, 9) <> '[TRG-001]' THEN
            SET v_failure = LEFT(CONCAT('FAIL RC-11 ca ', v_case, ' | cần [TRG-001] | nhận ',
                COALESCE(v_message, 'không có lỗi')), 128);
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_failure;
        END IF;
        SELECT 'PASS' AS result, v_label AS test_case, v_message AS error_message;
        SET v_case = v_case + 1;
    END WHILE;

    ROLLBACK;
END$$
DELIMITER ;

CALL dbs2_demo_rc11();
DROP PROCEDURE dbs2_demo_rc11;
