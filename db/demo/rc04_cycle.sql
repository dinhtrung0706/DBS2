-- db/demo/rc04_cycle.sql — Owner: Lê Quang Minh (QMinh) | spec: docs/03 §3.2, docs/05 §8
-- TODO (QMinh): Test category self/ancestor cycle rejected -> [TRG-003] Danh mục cha phải cùng loại và không được tạo vòng lặp.
SET NAMES utf8mb4;
SET time_zone = '+07:00';

DROP PROCEDURE IF EXISTS dbs2_demo_rc04;
DELIMITER $$
CREATE PROCEDURE dbs2_demo_rc04()
BEGIN
    DECLARE v_suffix CHAR(12) DEFAULT LEFT(REPLACE(UUID(), '-', ''), 12);
    DECLARE v_admin_id, v_root, v_child, v_leaf, v_income, v_new VARCHAR(20);
    DECLARE v_case INT DEFAULT 1;
    DECLARE v_label VARCHAR(100);
    DECLARE v_message, v_failure VARCHAR(128);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    SELECT MIN(user_id) INTO v_admin_id FROM `admin`;
    IF v_admin_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Nạp db/05_seed.sql trước khi chạy demo RC-04.';
    END IF;

    SET v_root = CONCAT('d04r_', v_suffix);
    SET v_child = CONCAT('d04c_', v_suffix);
    SET v_leaf = CONCAT('d04l_', v_suffix);
    SET v_income = CONCAT('d04i_', v_suffix);
    SET v_new = CONCAT('d04n_', v_suffix);

    INSERT INTO category (category_id, category_name, category_type, admin_id, parent_category_id)
    VALUES (v_root, 'Chi gốc demo RC-04', 'expense', v_admin_id, NULL),
           (v_child, 'Chi con demo RC-04', 'expense', v_admin_id, v_root),
           (v_leaf, 'Chi cháu demo RC-04', 'expense', v_admin_id, v_child),
           (v_income, 'Thu gốc demo RC-04', 'income', v_admin_id, NULL);
    SELECT 'PASS' AS result, 'Tạo cây danh mục chi ba cấp' AS test_case;

    WHILE v_case <= 5 DO
        SET v_message = NULL;
        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
                GET STACKED DIAGNOSTICS CONDITION 1 v_message = MESSAGE_TEXT;

            CASE v_case
                WHEN 1 THEN
                    SET v_label = 'Thêm danh mục làm cha của chính nó';
                    INSERT INTO category
                        (category_id, category_name, category_type, admin_id, parent_category_id)
                    VALUES (v_new, 'Danh mục tự làm cha', 'expense', v_admin_id, v_new);
                WHEN 2 THEN
                    SET v_label = 'Thêm danh mục chi dưới danh mục thu';
                    INSERT INTO category
                        (category_id, category_name, category_type, admin_id, parent_category_id)
                    VALUES (v_new, 'Danh mục chi sai cha', 'expense', v_admin_id, v_income);
                WHEN 3 THEN
                    SET v_label = 'Đặt danh mục cháu làm cha của danh mục gốc';
                    UPDATE category SET parent_category_id = v_leaf WHERE category_id = v_root;
                WHEN 4 THEN
                    SET v_label = 'Chuyển danh mục chi sang cha là danh mục thu';
                    UPDATE category SET parent_category_id = v_income WHERE category_id = v_leaf;
                WHEN 5 THEN
                    SET v_label = 'Đổi loại danh mục cha đã có con';
                    UPDATE category SET category_type = 'income' WHERE category_id = v_root;
            END CASE;
        END;

        IF v_message IS NULL OR LEFT(v_message, 9) <> '[TRG-003]' THEN
            SET v_failure = LEFT(CONCAT('FAIL RC-04 ca ', v_case, ' | cần [TRG-003] | nhận ',
                COALESCE(v_message, 'không có lỗi')), 128);
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_failure;
        END IF;
        SELECT 'PASS' AS result, v_label AS test_case, v_message AS error_message;
        SET v_case = v_case + 1;
    END WHILE;

    ROLLBACK;
END$$
DELIMITER ;

CALL dbs2_demo_rc04();
DROP PROCEDURE dbs2_demo_rc04;
