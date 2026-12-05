-- db/demo/rc12_lock_user.sql — Owner: Lê Quang Minh (QMinh) | spec: docs/03 §3.5, docs/05 §8
-- TODO (QMinh): Lock a user with active login_session -> verify trg_user_au_revoke_sessions sets session_status = 'revoked'.
SET NAMES utf8mb4;
SET time_zone = '+07:00';

DROP PROCEDURE IF EXISTS dbs2_demo_rc12;
DELIMITER $$
CREATE PROCEDURE dbs2_demo_rc12()
BEGIN
    DECLARE v_suffix CHAR(12) DEFAULT LEFT(REPLACE(UUID(), '-', ''), 12);
    DECLARE v_user, v_other_user VARCHAR(20);
    DECLARE v_active, v_future, v_ended, v_expired, v_other_session VARCHAR(20);
    DECLARE v_started DATETIME DEFAULT NOW() - INTERVAL 2 HOUR;
    DECLARE v_ended_at DATETIME DEFAULT NOW() - INTERVAL 1 HOUR;
    DECLARE v_future_start DATETIME DEFAULT NOW() + INTERVAL 1 DAY;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    SET v_user = CONCAT('d12u_', v_suffix);
    SET v_other_user = CONCAT('d12v_', v_suffix);
    SET v_active = CONCAT('d12a_', v_suffix);
    SET v_future = CONCAT('d12f_', v_suffix);
    SET v_ended = CONCAT('d12e_', v_suffix);
    SET v_expired = CONCAT('d12x_', v_suffix);
    SET v_other_session = CONCAT('d12o_', v_suffix);

    INSERT INTO `user` (user_id, email, password_hash, status, last_name, first_name)
    VALUES (v_user, CONCAT(v_user, '@example.test'), 'demo-only-credential-hash', 'active', 'Demo', 'A'),
           (v_other_user, CONCAT(v_other_user, '@example.test'), 'demo-only-credential-hash', 'active', 'Demo', 'B');

    INSERT INTO login_session (session_id, user_id, started_at, ended_at, session_status)
    VALUES (v_active, v_user, v_started, NULL, 'active'),
           (v_future, v_user, v_future_start, NULL, 'active'),
           (v_ended, v_user, v_started, v_ended_at, 'ended'),
           (v_expired, v_user, v_started, v_ended_at, 'expired'),
           (v_other_session, v_other_user, v_started, NULL, 'active');

    UPDATE `user` SET first_name = 'A đã sửa' WHERE user_id = v_user;
    IF (SELECT COUNT(*) FROM login_session
        WHERE user_id = v_user AND session_status = 'active' AND ended_at IS NULL) <> 2 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FAIL RC-12: sửa tên không được thu hồi phiên.';
    END IF;
    SELECT 'PASS' AS result, 'Sửa thông tin tài khoản vẫn giữ hai phiên active' AS test_case;

    UPDATE `user` SET status = 'locked' WHERE user_id = v_user;
    IF (SELECT COUNT(*) FROM login_session
        WHERE session_id IN (v_active, v_future) AND session_status = 'revoked'
          AND ended_at >= started_at) <> 2 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FAIL RC-12: khóa tài khoản phải thu hồi hai phiên active.';
    END IF;
    SELECT 'PASS' AS result, 'Khóa tài khoản thu hồi hai phiên active' AS test_case;

    IF (SELECT COUNT(*) FROM login_session
        WHERE (session_id = v_ended AND session_status = 'ended' AND ended_at = v_ended_at)
           OR (session_id = v_expired AND session_status = 'expired' AND ended_at = v_ended_at)
           OR (session_id = v_other_session AND session_status = 'active' AND ended_at IS NULL)) <> 3 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FAIL RC-12: phiên kết thúc, hết hạn hoặc của người khác bị sửa.';
    END IF;
    SELECT 'PASS' AS result, 'Giữ nguyên phiên ended, expired và phiên của người khác' AS test_case;

    UPDATE `user` SET status = 'active' WHERE user_id = v_user;
    IF (SELECT COUNT(*) FROM login_session
        WHERE user_id = v_user AND session_status = 'revoked') <> 2 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FAIL RC-12: mở khóa không khôi phục các phiên bị thu hồi.';
    END IF;
    SELECT 'PASS' AS result, 'Mở khóa tài khoản vẫn giữ trạng thái revoked' AS test_case;

    ROLLBACK;
END$$
DELIMITER ;

CALL dbs2_demo_rc12();
DROP PROCEDURE dbs2_demo_rc12;
