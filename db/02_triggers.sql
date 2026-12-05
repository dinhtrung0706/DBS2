-- =============================================================================
-- db/02_triggers.sql — Derived-balance & cross-table rule triggers (Part 2.2)
-- Owner: Lê Quang Minh (Member 2) | spec: docs/03 §3–§4, docs/05 §7
-- Creation order is execution order in MySQL — keep sections 1 -> 2 -> 3 -> 4!
-- Use DELIMITER $$ ... $$ DELIMITER ; around every trigger.
-- =============================================================================
SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- -----------------------------------------------------------------------------
-- ORDER 1 & 2: Derived attribute wallet.current_balance (Part 2.2.2, D-005)
-- Recompute from wallet.initial_balance + SUM(recorded income - expense)
-- -----------------------------------------------------------------------------

-- >>> trg_wallet_bi_init_balance | author: QMinh | task: 2.2.2 (O-11) | spec: docs/05 §7.2
DROP TRIGGER IF EXISTS trg_wallet_bi_init_balance;
DELIMITER $$
CREATE TRIGGER trg_wallet_bi_init_balance
BEFORE INSERT ON wallet
FOR EACH ROW
BEGIN
    SET NEW.current_balance = NEW.initial_balance;
END$$
DELIMITER ;
-- <<< trg_wallet_bi_init_balance

-- >>> trg_wtx_ai_balance | author: QMinh | task: 2.2.2 (O-12) | spec: docs/05 §7.2
DROP TRIGGER IF EXISTS trg_wtx_ai_balance;
DELIMITER $$
CREATE TRIGGER trg_wtx_ai_balance
AFTER INSERT ON wallet_transaction
FOR EACH ROW
BEGIN
    UPDATE wallet AS w
    SET current_balance = w.initial_balance + COALESCE((
        SELECT SUM(CASE t.transaction_type
            WHEN 'income' THEN t.amount
            WHEN 'expense' THEN -t.amount
        END)
        FROM wallet_transaction AS t
        WHERE t.wallet_id = w.wallet_id AND t.status = 'recorded'
    ), 0.00)
    WHERE w.wallet_id = NEW.wallet_id;
END$$
DELIMITER ;
-- <<< trg_wtx_ai_balance

-- >>> trg_wtx_au_balance | author: QMinh | task: 2.2.2 (O-13) | spec: docs/05 §7.2
DROP TRIGGER IF EXISTS trg_wtx_au_balance;
DELIMITER $$
CREATE TRIGGER trg_wtx_au_balance
AFTER UPDATE ON wallet_transaction
FOR EACH ROW
BEGIN
    IF OLD.wallet_id <> NEW.wallet_id
       OR OLD.amount <> NEW.amount
       OR OLD.transaction_type <> NEW.transaction_type
       OR OLD.status <> NEW.status THEN
        -- Nếu đổi ví, tính lại số dư cho cả ví nguồn và ví đích.
        UPDATE wallet AS w
        SET current_balance = w.initial_balance + COALESCE((
            SELECT SUM(CASE t.transaction_type
                WHEN 'income' THEN t.amount
                WHEN 'expense' THEN -t.amount
            END)
            FROM wallet_transaction AS t
            WHERE t.wallet_id = w.wallet_id AND t.status = 'recorded'
        ), 0.00)
        WHERE w.wallet_id IN (OLD.wallet_id, NEW.wallet_id);
    END IF;
END$$
DELIMITER ;
-- <<< trg_wtx_au_balance

-- >>> trg_wtx_ad_balance | author: QMinh | task: 2.2.2 (O-14) | spec: docs/05 §7.2
DROP TRIGGER IF EXISTS trg_wtx_ad_balance;
DELIMITER $$
CREATE TRIGGER trg_wtx_ad_balance
AFTER DELETE ON wallet_transaction
FOR EACH ROW
BEGIN
    UPDATE wallet AS w
    SET current_balance = w.initial_balance + COALESCE((
        SELECT SUM(CASE t.transaction_type
            WHEN 'income' THEN t.amount
            WHEN 'expense' THEN -t.amount
        END)
        FROM wallet_transaction AS t
        WHERE t.wallet_id = w.wallet_id AND t.status = 'recorded'
    ), 0.00)
    WHERE w.wallet_id = OLD.wallet_id;
END$$
DELIMITER ;
-- <<< trg_wtx_ad_balance

-- -----------------------------------------------------------------------------
-- ORDER 3: Business rule RC-03 category_type == transaction_type (Part 2.2.1)
-- -----------------------------------------------------------------------------

-- >>> trg_wtx_bi_category_type | author: QMinh | task: 2.2.1 (O-08) | spec: docs/05 §7.1
DROP TRIGGER IF EXISTS trg_wtx_bi_category_type;
DELIMITER $$
CREATE TRIGGER trg_wtx_bi_category_type
BEFORE INSERT ON wallet_transaction
FOR EACH ROW
BEGIN
    DECLARE v_category_type VARCHAR(10);

    -- Giữ khóa chia sẻ trên danh mục để loại danh mục ổn định đến cuối giao dịch.
    SET v_category_type = (
        SELECT c.category_type
        FROM category AS c
        WHERE c.category_id = NEW.category_id
        FOR SHARE
    );

    IF v_category_type IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRX-007] Danh mục không tồn tại.';
    END IF;

    IF NOT (NEW.transaction_type <=> v_category_type) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRX-008] Loại danh mục không khớp với loại giao dịch.';
    END IF;
END$$
DELIMITER ;
-- <<< trg_wtx_bi_category_type

-- >>> trg_wtx_bu_category_type | author: QMinh | task: 2.2.1 (O-09) | spec: docs/05 §7.1
DROP TRIGGER IF EXISTS trg_wtx_bu_category_type;
DELIMITER $$
CREATE TRIGGER trg_wtx_bu_category_type
BEFORE UPDATE ON wallet_transaction
FOR EACH ROW
BEGIN
    DECLARE v_category_type VARCHAR(10);

    SET v_category_type = (
        SELECT c.category_type
        FROM category AS c
        WHERE c.category_id = NEW.category_id
        FOR SHARE
    );

    IF v_category_type IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRX-007] Danh mục không tồn tại.';
    END IF;

    IF NOT (NEW.transaction_type <=> v_category_type) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRX-008] Loại danh mục không khớp với loại giao dịch.';
    END IF;
END$$
DELIMITER ;
-- <<< trg_wtx_bu_category_type

-- >>> trg_cat_bu_type_guard | author: QMinh | task: 2.2.1 (O-10) | spec: docs/05 §7.1
DROP TRIGGER IF EXISTS trg_cat_bu_type_guard;
DELIMITER $$
CREATE TRIGGER trg_cat_bu_type_guard
BEFORE UPDATE ON category
FOR EACH ROW
BEGIN
    IF NOT (NEW.category_type <=> OLD.category_type) THEN
        -- Đọc có khóa để thấy cả các giao dịch đã commit sau snapshot của phiên.
        IF EXISTS (
            SELECT 1
            FROM wallet_transaction AS t
            WHERE t.category_id = OLD.category_id
            LIMIT 1
            FOR SHARE
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = '[TRG-002] Không thể đổi loại danh mục đã có giao dịch.';
        END IF;
    END IF;
END$$
DELIMITER ;
-- <<< trg_cat_bu_type_guard

-- Đồng bộ cả các ví đã tồn tại nếu script được chạy sau khi nạp dữ liệu.
UPDATE wallet AS w
SET current_balance = w.initial_balance + COALESCE((
    SELECT SUM(CASE t.transaction_type
        WHEN 'income' THEN t.amount
        WHEN 'expense' THEN -t.amount
    END)
    FROM wallet_transaction AS t
    WHERE t.wallet_id = w.wallet_id AND t.status = 'recorded'
), 0.00);

-- -----------------------------------------------------------------------------
-- ORDER 4: Optional RC triggers (RC-04, RC-05, RC-06, RC-11, RC-12)
-- -----------------------------------------------------------------------------

-- >>> trg_cat_bi_hierarchy | author: QMinh | task: RC-04 (O-15) | spec: docs/03 §3.2
DROP TRIGGER IF EXISTS trg_cat_bi_hierarchy;
DROP TRIGGER IF EXISTS trg_cat_bu_hierarchy;
DROP PROCEDURE IF EXISTS sp_dbs2_check_category_ancestors;

DELIMITER $$
CREATE PROCEDURE sp_dbs2_check_category_ancestors(
    IN p_category_id VARCHAR(20),
    IN p_category_type VARCHAR(10),
    IN p_parent_id VARCHAR(20)
)
READS SQL DATA
BEGIN
    DECLARE v_ancestor_id VARCHAR(20) DEFAULT p_parent_id;
    DECLARE v_ancestor_type VARCHAR(10);
    DECLARE v_next_parent_id VARCHAR(20);
    DECLARE v_visited JSON DEFAULT (JSON_ARRAY());
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_ancestor_type = NULL;

    ancestor_path: WHILE v_ancestor_id IS NOT NULL DO
        IF v_ancestor_id = p_category_id
           OR JSON_CONTAINS(v_visited, JSON_QUOTE(v_ancestor_id)) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = '[TRG-003] Danh mục cha phải cùng loại và không được tạo vòng lặp.';
        END IF;

        SET v_visited = JSON_ARRAY_APPEND(v_visited, '$', v_ancestor_id);
        SELECT c.category_type, c.parent_category_id
        INTO v_ancestor_type, v_next_parent_id
        FROM category AS c
        WHERE c.category_id = v_ancestor_id
        FOR SHARE;

        IF v_ancestor_type IS NULL THEN
            -- Khóa ngoại kiểm tra danh mục cha không tồn tại.
            LEAVE ancestor_path;
        END IF;
        IF v_ancestor_type <> p_category_type THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = '[TRG-003] Danh mục cha phải cùng loại và không được tạo vòng lặp.';
        END IF;
        SET v_ancestor_id = v_next_parent_id;
    END WHILE;
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_cat_bi_hierarchy
BEFORE INSERT ON category
FOR EACH ROW
BEGIN
    CALL sp_dbs2_check_category_ancestors(NEW.category_id, NEW.category_type, NEW.parent_category_id);
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_cat_bu_hierarchy
BEFORE UPDATE ON category
FOR EACH ROW
BEGIN
    IF NOT (NEW.parent_category_id <=> OLD.parent_category_id)
       OR NEW.category_type <> OLD.category_type
       OR NEW.category_id <> OLD.category_id THEN
        CALL sp_dbs2_check_category_ancestors(NEW.category_id, NEW.category_type, NEW.parent_category_id);
    END IF;

    IF NEW.category_type <> OLD.category_type AND EXISTS (
        SELECT 1
        FROM category AS c
        WHERE c.parent_category_id = OLD.category_id
          AND c.category_type <> NEW.category_type
        LIMIT 1
        FOR SHARE
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRG-003] Danh mục cha phải cùng loại và không được tạo vòng lặp.';
    END IF;
END$$
DELIMITER ;
-- <<< trg_cat_bi_hierarchy

-- >>> trg_bitem_bi_expense_category | author: QMinh | task: RC-05 (O-16) | spec: docs/03 §2
DROP TRIGGER IF EXISTS trg_bitem_bi_expense_category;
DROP TRIGGER IF EXISTS trg_bitem_bu_expense_category;
DROP TRIGGER IF EXISTS trg_cat_bu_budget_category;

DELIMITER $$
CREATE TRIGGER trg_bitem_bi_expense_category
BEFORE INSERT ON budget_item
FOR EACH ROW
BEGIN
    IF (SELECT c.category_type FROM category AS c
        WHERE c.category_id = NEW.category_id FOR SHARE) <> 'expense' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRG-004] Khoản mục ngân sách phải dùng danh mục chi.';
    END IF;
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_bitem_bu_expense_category
BEFORE UPDATE ON budget_item
FOR EACH ROW
BEGIN
    IF (SELECT c.category_type FROM category AS c
        WHERE c.category_id = NEW.category_id FOR SHARE) <> 'expense' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRG-004] Khoản mục ngân sách phải dùng danh mục chi.';
    END IF;
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_cat_bu_budget_category
BEFORE UPDATE ON category
FOR EACH ROW
BEGIN
    IF NEW.category_type <> 'expense' AND NEW.category_type <> OLD.category_type
       AND EXISTS (
           SELECT 1 FROM budget_item AS item
           WHERE item.category_id = OLD.category_id
           LIMIT 1
           FOR SHARE
       ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRG-004] Khoản mục ngân sách phải dùng danh mục chi.';
    END IF;
END$$
DELIMITER ;
-- <<< trg_bitem_bi_expense_category

-- >>> trg_bitem_bi_no_overlap | author: QMinh | task: RC-06 (O-17) | spec: docs/03 §3.3
DROP TRIGGER IF EXISTS trg_bitem_bi_no_overlap;
DROP TRIGGER IF EXISTS trg_bitem_bu_no_overlap;
DROP TRIGGER IF EXISTS trg_budget_bu_no_overlap;
DROP PROCEDURE IF EXISTS sp_dbs2_check_budget_item_period;

DELIMITER $$
CREATE PROCEDURE sp_dbs2_check_budget_item_period(
    IN p_budget_id VARCHAR(20),
    IN p_category_id VARCHAR(20),
    IN p_previous_budget_id VARCHAR(20),
    IN p_previous_item_no INT
)
READS SQL DATA
BEGIN
    DECLARE v_user_id, v_locked_user_id VARCHAR(20);
    DECLARE v_start_date, v_end_date DATE;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_user_id = NULL;

    SELECT b.user_id, b.start_date, b.end_date
    INTO v_user_id, v_start_date, v_end_date
    FROM budget AS b
    WHERE b.budget_id = p_budget_id
    FOR SHARE;

    IF v_user_id IS NOT NULL THEN
        -- Các lần kiểm tra ngân sách của cùng một người dùng lấy cùng một khóa.
        SET v_locked_user_id = (SELECT p.user_id FROM personal_user AS p
                                WHERE p.user_id = v_user_id FOR UPDATE);

        IF EXISTS (
            SELECT 1
            FROM budget_item AS item
            JOIN budget AS other_budget ON other_budget.budget_id = item.budget_id
            WHERE item.category_id = p_category_id
              AND other_budget.user_id = v_locked_user_id
              AND other_budget.budget_id <> p_budget_id
              AND (p_previous_budget_id IS NULL
                   OR item.budget_id <> p_previous_budget_id
                   OR item.item_no <> p_previous_item_no)
              AND other_budget.start_date <= v_end_date
              AND other_budget.end_date >= v_start_date
            LIMIT 1
            FOR SHARE
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = '[TRG-005] Hai ngân sách cùng người dùng và danh mục bị trùng thời gian.';
        END IF;
    END IF;
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_bitem_bi_no_overlap
BEFORE INSERT ON budget_item
FOR EACH ROW
BEGIN
    CALL sp_dbs2_check_budget_item_period(NEW.budget_id, NEW.category_id, NULL, NULL);
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_bitem_bu_no_overlap
BEFORE UPDATE ON budget_item
FOR EACH ROW
BEGIN
    IF NEW.budget_id <> OLD.budget_id OR NEW.category_id <> OLD.category_id THEN
        CALL sp_dbs2_check_budget_item_period(
            NEW.budget_id, NEW.category_id, OLD.budget_id, OLD.item_no
        );
    END IF;
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_budget_bu_no_overlap
BEFORE UPDATE ON budget
FOR EACH ROW
BEGIN
    DECLARE v_locked_user_id VARCHAR(20);

    IF NEW.start_date <> OLD.start_date OR NEW.end_date <> OLD.end_date
       OR NEW.user_id <> OLD.user_id THEN
        SET v_locked_user_id = (SELECT p.user_id FROM personal_user AS p
                                WHERE p.user_id = NEW.user_id FOR UPDATE);

        IF EXISTS (
            SELECT 1
            FROM budget_item AS current_item
            JOIN budget_item AS other_item ON other_item.category_id = current_item.category_id
            JOIN budget AS other_budget ON other_budget.budget_id = other_item.budget_id
            WHERE current_item.budget_id = OLD.budget_id
              AND other_budget.budget_id <> OLD.budget_id
              AND other_budget.user_id = v_locked_user_id
              AND other_budget.start_date <= NEW.end_date
              AND other_budget.end_date >= NEW.start_date
            LIMIT 1
            FOR SHARE
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = '[TRG-005] Hai ngân sách cùng người dùng và danh mục bị trùng thời gian.';
        END IF;
    END IF;
END$$
DELIMITER ;
-- <<< trg_bitem_bi_no_overlap

-- >>> trg_txtag_bi_ownership | author: QMinh | task: RC-11 (O-18) | spec: docs/03 §3.4
DROP TRIGGER IF EXISTS trg_txtag_bi_ownership;
DROP TRIGGER IF EXISTS trg_txtag_bu_ownership;
DROP TRIGGER IF EXISTS trg_wtx_bu_tag_ownership;
DROP TRIGGER IF EXISTS trg_wallet_bu_tag_ownership;
DROP TRIGGER IF EXISTS trg_tag_bu_ownership;
DROP PROCEDURE IF EXISTS sp_dbs2_check_transaction_tag_owner;

DELIMITER $$
CREATE PROCEDURE sp_dbs2_check_transaction_tag_owner(
    IN p_transaction_id VARCHAR(20),
    IN p_tag_id VARCHAR(20)
)
READS SQL DATA
BEGIN
    IF (
        SELECT g.user_id <> w.user_id
        FROM wallet_transaction AS t
        JOIN wallet AS w ON w.wallet_id = t.wallet_id
        JOIN tag AS g ON g.tag_id = p_tag_id
        WHERE t.transaction_id = p_transaction_id
        FOR SHARE
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRG-001] Nhãn không thuộc chủ sở hữu của ví chứa giao dịch.';
    END IF;
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_txtag_bi_ownership
BEFORE INSERT ON transaction_tag
FOR EACH ROW
BEGIN
    CALL sp_dbs2_check_transaction_tag_owner(NEW.transaction_id, NEW.tag_id);
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_txtag_bu_ownership
BEFORE UPDATE ON transaction_tag
FOR EACH ROW
BEGIN
    IF NEW.transaction_id <> OLD.transaction_id OR NEW.tag_id <> OLD.tag_id THEN
        CALL sp_dbs2_check_transaction_tag_owner(NEW.transaction_id, NEW.tag_id);
    END IF;
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_wtx_bu_tag_ownership
BEFORE UPDATE ON wallet_transaction
FOR EACH ROW
BEGIN
    IF NEW.wallet_id <> OLD.wallet_id AND EXISTS (
        SELECT 1
        FROM transaction_tag AS tt
        JOIN tag AS g ON g.tag_id = tt.tag_id
        JOIN wallet AS w ON w.wallet_id = NEW.wallet_id
        WHERE tt.transaction_id = OLD.transaction_id
          AND g.user_id <> w.user_id
        LIMIT 1
        FOR SHARE
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRG-001] Nhãn không thuộc chủ sở hữu của ví chứa giao dịch.';
    END IF;
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_wallet_bu_tag_ownership
BEFORE UPDATE ON wallet
FOR EACH ROW
BEGIN
    IF NEW.user_id <> OLD.user_id AND EXISTS (
        SELECT 1
        FROM wallet_transaction AS t
        JOIN transaction_tag AS tt ON tt.transaction_id = t.transaction_id
        JOIN tag AS g ON g.tag_id = tt.tag_id
        WHERE t.wallet_id = OLD.wallet_id
          AND g.user_id <> NEW.user_id
        LIMIT 1
        FOR SHARE
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRG-001] Nhãn không thuộc chủ sở hữu của ví chứa giao dịch.';
    END IF;
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER trg_tag_bu_ownership
BEFORE UPDATE ON tag
FOR EACH ROW
BEGIN
    IF NEW.user_id <> OLD.user_id AND EXISTS (
        SELECT 1
        FROM transaction_tag AS tt
        JOIN wallet_transaction AS t ON t.transaction_id = tt.transaction_id
        JOIN wallet AS w ON w.wallet_id = t.wallet_id
        WHERE tt.tag_id = OLD.tag_id
          AND w.user_id <> NEW.user_id
        LIMIT 1
        FOR SHARE
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = '[TRG-001] Nhãn không thuộc chủ sở hữu của ví chứa giao dịch.';
    END IF;
END$$
DELIMITER ;
-- <<< trg_txtag_bi_ownership

-- >>> trg_user_au_revoke_sessions | author: QMinh | task: RC-12 (O-19) | spec: docs/03 §3.5
DROP TRIGGER IF EXISTS trg_user_au_revoke_sessions;

DELIMITER $$
CREATE TRIGGER trg_user_au_revoke_sessions
AFTER UPDATE ON `user`
FOR EACH ROW
BEGIN
    IF NEW.status = 'locked' AND OLD.status <> 'locked' THEN
        UPDATE login_session
        SET session_status = 'revoked',
            ended_at = COALESCE(ended_at, GREATEST(started_at, CURRENT_TIMESTAMP))
        WHERE user_id = NEW.user_id AND session_status = 'active';
    END IF;
END$$
DELIMITER ;
-- <<< trg_user_au_revoke_sessions
