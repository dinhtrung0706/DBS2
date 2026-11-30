-- db/demo/rc06_overlap.sql — Owner: Lê Quang Minh (QMinh) | spec: docs/03 §3.3, docs/05 §8
-- TODO (QMinh): Test overlapping budget period for same user + category -> [TRG-005]
SET NAMES utf8mb4;
SET time_zone = '+07:00';

DROP PROCEDURE IF EXISTS dbs2_demo_rc06;
DELIMITER $$
CREATE PROCEDURE dbs2_demo_rc06()
BEGIN
    DECLARE v_suffix CHAR(12) DEFAULT LEFT(REPLACE(UUID(), '-', ''), 12);
    DECLARE v_admin_id, v_user_a, v_user_b VARCHAR(20);
    DECLARE v_expense_a, v_expense_b, v_expense_move, v_income VARCHAR(20);
    DECLARE v_first, v_next, v_overlap, v_other, v_move_src, v_move_dst VARCHAR(20);
    DECLARE v_case INT DEFAULT 1;
    DECLARE v_label VARCHAR(100);
    DECLARE v_expected VARCHAR(9);
    DECLARE v_message, v_failure VARCHAR(128);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    SELECT MIN(user_id) INTO v_admin_id FROM `admin`;
    SELECT MIN(user_id), MAX(user_id) INTO v_user_a, v_user_b FROM personal_user;
    IF v_admin_id IS NULL OR v_user_a IS NULL OR v_user_a = v_user_b THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nạp db/05_seed.sql trước khi chạy demo RC-05/06.';
    END IF;

    SET v_expense_a = CONCAT('d06a_', v_suffix);
    SET v_expense_b = CONCAT('d06b_', v_suffix);
    SET v_expense_move = CONCAT('d06m_', v_suffix);
    SET v_income = CONCAT('d06i_', v_suffix);
    SET v_first = CONCAT('d06f_', v_suffix);
    SET v_next = CONCAT('d06n_', v_suffix);
    SET v_overlap = CONCAT('d06o_', v_suffix);
    SET v_other = CONCAT('d06u_', v_suffix);
    SET v_move_src = CONCAT('d06s_', v_suffix);
    SET v_move_dst = CONCAT('d06d_', v_suffix);

    INSERT INTO category (category_id, category_name, category_type, admin_id)
    VALUES (v_expense_a, 'Chi A demo RC-06', 'expense', v_admin_id),
           (v_expense_b, 'Chi B demo RC-06', 'expense', v_admin_id),
           (v_expense_move, 'Chi chuyển demo RC-06', 'expense', v_admin_id),
           (v_income, 'Thu demo RC-05', 'income', v_admin_id);

    INSERT INTO budget (budget_id, budget_name, start_date, end_date, user_id)
    VALUES (v_first, 'Tháng Một', '2030-01-01', '2030-01-31', v_user_a),
           (v_next, 'Tháng Hai', '2030-02-01', '2030-02-28', v_user_a),
           (v_overlap, 'Hai ngày giao kỳ', '2030-01-31', '2030-02-01', v_user_a),
           (v_other, 'Tháng Một người khác', '2030-01-01', '2030-01-31', v_user_b),
           (v_move_src, 'Chuyển từ', '2030-03-01', '2030-03-31', v_user_a),
           (v_move_dst, 'Chuyển đến', '2030-03-01', '2030-03-31', v_user_a);

    INSERT INTO budget_item (budget_id, item_no, limit_amount, category_id)
    VALUES (v_first, 1, 100000.00, v_expense_a),
           (v_next, 1, 100000.00, v_expense_a),
           (v_overlap, 1, 100000.00, v_expense_b),
           (v_other, 1, 100000.00, v_expense_a),
           (v_move_src, 1, 100000.00, v_expense_move);
    SELECT 'PASS' AS result, 'Kỳ liền kề, danh mục khác hoặc người dùng khác đều hợp lệ' AS test_case;

    UPDATE budget_item SET budget_id = v_move_dst WHERE budget_id = v_move_src AND item_no = 1;
    IF NOT EXISTS (SELECT 1 FROM budget_item WHERE budget_id = v_move_dst AND item_no = 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FAIL RC-06: không chuyển được khoản mục hợp lệ.';
    END IF;
    SELECT 'PASS' AS result, 'Chuyển khoản mục, loại trừ bản ghi cũ khi kiểm tra trùng' AS test_case;

    WHILE v_case <= 7 DO
        SET v_message = NULL;
        SET v_expected = IF(v_case <= 4, '[TRG-005]', '[TRG-004]');
        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
                GET STACKED DIAGNOSTICS CONDITION 1 v_message = MESSAGE_TEXT;

            CASE v_case
                WHEN 1 THEN
                    SET v_label = 'INSERT khoản mục trùng ngày với ngân sách khác';
                    INSERT INTO budget_item (budget_id, item_no, limit_amount, category_id)
                    VALUES (v_overlap, 2, 100000.00, v_expense_a);
                WHEN 2 THEN
                    SET v_label = 'UPDATE khoản mục sang danh mục có kỳ bị trùng';
                    UPDATE budget_item SET category_id = v_expense_a
                    WHERE budget_id = v_overlap AND item_no = 1;
                WHEN 3 THEN
                    SET v_label = 'UPDATE ngày bắt đầu trùng ngày kết thúc kỳ trước';
                    UPDATE budget SET start_date = '2030-01-31' WHERE budget_id = v_next;
                WHEN 4 THEN
                    SET v_label = 'UPDATE chủ ngân sách khiến kỳ và danh mục bị trùng';
                    UPDATE budget SET user_id = v_user_a WHERE budget_id = v_other;
                WHEN 5 THEN
                    SET v_label = 'INSERT khoản mục dùng danh mục thu';
                    INSERT INTO budget_item (budget_id, item_no, limit_amount, category_id)
                    VALUES (v_overlap, 2, 100000.00, v_income);
                WHEN 6 THEN
                    SET v_label = 'UPDATE khoản mục sang danh mục thu';
                    UPDATE budget_item SET category_id = v_income
                    WHERE budget_id = v_overlap AND item_no = 1;
                WHEN 7 THEN
                    SET v_label = 'Đổi danh mục chi đang dùng trong ngân sách thành danh mục thu';
                    UPDATE category SET category_type = 'income' WHERE category_id = v_expense_b;
            END CASE;
        END;

        IF v_message IS NULL OR LEFT(v_message, 9) <> v_expected THEN
            SET v_failure = LEFT(CONCAT('FAIL RC-05/06 ca ', v_case, ' | cần ',
                v_expected, ' | nhận ', COALESCE(v_message, 'không có lỗi')), 128);
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_failure;
        END IF;
        SELECT 'PASS' AS result, v_label AS test_case,
               v_expected AS expected_code, v_message AS error_message;
        SET v_case = v_case + 1;
    END WHILE;

    ROLLBACK;
END$$
DELIMITER ;

CALL dbs2_demo_rc06();
DROP PROCEDURE dbs2_demo_rc06;
