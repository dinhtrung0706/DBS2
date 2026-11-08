-- db/demo/rc12_lock_user.sql — Owner: Lê Quang Minh (QMinh) | spec: docs/03 §3.5, docs/05 §8
-- TODO (QMinh): Lock a user with active login_session -> verify trg_user_au_revoke_sessions sets session_status = 'revoked'.
SET NAMES utf8mb4;
SET time_zone = '+07:00';
