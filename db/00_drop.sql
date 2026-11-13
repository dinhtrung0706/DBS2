-- =============================================================================
-- db/00_drop.sql — Reset schema objects before recreating (D-009)
-- Owner: Nguyễn Phúc Cát (Member 1) | spec: docs/04 §3
-- =============================================================================
SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- >>> drop_all | author: Cát | task: 1.1 | spec: docs/04 §3
-- 1. Drop routines first
DROP PROCEDURE IF EXISTS sp_transaction_insert;
DROP PROCEDURE IF EXISTS sp_transaction_update;
DROP PROCEDURE IF EXISTS sp_transaction_delete;
DROP PROCEDURE IF EXISTS sp_transaction_search;
DROP PROCEDURE IF EXISTS sp_category_spending_report;

DROP FUNCTION IF EXISTS fn_wallet_balance;
DROP FUNCTION IF EXISTS fn_budget_usage;

-- 2. Drop tables in reverse FK dependency order (triggers drop with their tables)
DROP TABLE IF EXISTS budget_item;
DROP TABLE IF EXISTS budget;
DROP TABLE IF EXISTS transaction_tag;
DROP TABLE IF EXISTS tag;
DROP TABLE IF EXISTS transaction_attachment;
DROP TABLE IF EXISTS wallet_transaction;
DROP TABLE IF EXISTS wallet;
DROP TABLE IF EXISTS category;
DROP TABLE IF EXISTS notification;
DROP TABLE IF EXISTS login_session;
DROP TABLE IF EXISTS user_setting;
DROP TABLE IF EXISTS `admin`;
DROP TABLE IF EXISTS personal_user;
DROP TABLE IF EXISTS user_phone;
DROP TABLE IF EXISTS `user`;
-- <<< drop_all