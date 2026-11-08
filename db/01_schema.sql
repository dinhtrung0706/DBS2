-- =============================================================================
-- db/01_schema.sql — 15 tables with PK, FK, UNIQUE, CHECK constraints (Part 1.1)
-- Owner: Nguyễn Phúc Cát (Member 1) | spec: docs/02 §4, docs/03 §2 & §6, docs/04 §4–§5
-- Rules:
--   - Every table uses ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
--   - Exact table/column names from docs/02 §4; no ENUM/SET/FLOAT/DOUBLE/TIMESTAMP
--   - R3: Put every row-local CHECK / UNIQUE / FK here — NEVER in db/02_triggers.sql
-- =============================================================================
SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- >>> user | author: Cát | task: 1.1 | spec: docs/02 §4.1, docs/04 §5
-- TODO (Cát): CREATE TABLE user (
--   user_id, email, password_hash, created_at, status, last_name, middle_name, first_name
--   Constraints: pk_user, uq_user_email, chk_user_email_format, chk_user_password_hash, chk_user_status
-- )
-- <<< user

-- >>> user_phone | author: Cát | task: 1.1 | spec: docs/02 §4.2, docs/04 §5
-- TODO (Cát): CREATE TABLE user_phone (
--   user_id, phone_number
--   Constraints: pk_user_phone (user_id, phone_number), fk_up_user (ON DELETE CASCADE), chk_phone_format
-- )
-- <<< user_phone

-- >>> personal_user | author: Cát | task: 1.1 | spec: docs/02 §4.3, docs/04 §5
-- TODO (Cát): CREATE TABLE personal_user (
--   user_id, default_currency DEFAULT 'VND'
--   Constraints: pk_personal_user, fk_pu_user (ON DELETE CASCADE)
-- )
-- <<< personal_user

-- >>> admin | author: Cát | task: 1.1 | spec: docs/02 §4.4, docs/04 §5
-- TODO (Cát): CREATE TABLE admin (
--   user_id, admin_level
--   Constraints: pk_admin, fk_admin_user (ON DELETE CASCADE), chk_admin_level ('super','editor')
-- )
-- <<< admin

-- >>> user_setting | author: Cát | task: 1.1 | spec: docs/02 §4.5, docs/04 §5
-- TODO (Cát): CREATE TABLE user_setting (
--   user_id, language, date_format, notification_enabled
--   Constraints: pk_user_setting, fk_us_user (ON DELETE CASCADE)
-- )
-- <<< user_setting

-- >>> login_session | author: Cát | task: 1.1 | spec: docs/02 §4.6, docs/04 §5
-- TODO (Cát): CREATE TABLE login_session (
--   session_id, started_at, ended_at, session_status, user_id
--   Constraints: pk_login_session, fk_ls_user (ON DELETE CASCADE), chk_session_times, chk_session_status
-- )
-- <<< login_session

-- >>> notification | author: Cát | task: 1.1 | spec: docs/02 §4.7, docs/04 §5
-- TODO (Cát): CREATE TABLE notification (
--   notification_id, title, body, created_at, is_read, user_id
--   Constraints: pk_notification, fk_notif_user (ON DELETE CASCADE)
-- )
-- <<< notification

-- >>> category | author: Cát | task: 1.1 | spec: docs/02 §4.8, docs/04 §5
-- TODO (Cát): CREATE TABLE category (
--   category_id, category_name, category_type, description, admin_id, parent_category_id
--   Constraints: pk_category, fk_cat_admin (RESTRICT), fk_cat_parent (RESTRICT), chk_cat_type, chk_cat_not_self
-- )
-- <<< category

-- >>> wallet | author: Cát | task: 1.1 | spec: docs/02 §4.9, docs/04 §5
-- TODO (Cát): CREATE TABLE wallet (
--   wallet_id, wallet_name, initial_balance DECIMAL(18,2), current_balance DECIMAL(18,2), created_at, user_id
--   Constraints: pk_wallet, fk_wallet_user (ON DELETE RESTRICT)
-- )
-- <<< wallet

-- >>> wallet_transaction | author: Cát | task: 1.1 | spec: docs/02 §4.10, docs/04 §4–§5
-- TODO (Cát): CREATE TABLE wallet_transaction (
--   transaction_id, amount, transaction_type, occurred_on, note, status DEFAULT 'recorded', wallet_id, category_id
--   Constraints: pk_wallet_transaction, chk_wtx_amount_positive, chk_wtx_type, chk_wtx_status,
--                fk_wtx_wallet (RESTRICT), fk_wtx_category (RESTRICT)
--   Indexes: idx_wtx_wallet_date, idx_wtx_category_date, idx_wtx_status
-- )
-- <<< wallet_transaction

-- >>> transaction_attachment | author: Cát | task: 1.1 | spec: docs/02 §4.11, docs/04 §5
-- TODO (Cát): CREATE TABLE transaction_attachment (
--   transaction_id, file_no, file_name, storage_path, uploaded_at
--   Constraints: pk_transaction_attachment (transaction_id, file_no), fk_att_tx (ON DELETE CASCADE)
-- )
-- <<< transaction_attachment

-- >>> tag | author: Cát | task: 1.1 | spec: docs/02 §4.12, docs/04 §5
-- TODO (Cát): CREATE TABLE tag (
--   tag_id, tag_name, color, created_at, user_id
--   Constraints: pk_tag, fk_tag_user (ON DELETE CASCADE), chk_tag_color
-- )
-- <<< tag

-- >>> transaction_tag | author: Cát | task: 1.1 | spec: docs/02 §4.13, docs/04 §5
-- TODO (Cát): CREATE TABLE transaction_tag (
--   transaction_id, tag_id, tagged_at
--   Constraints: pk_transaction_tag (transaction_id, tag_id), fk_txtag_tx (CASCADE), fk_txtag_tag (CASCADE)
-- )
-- <<< transaction_tag

-- >>> budget | author: Cát | task: 1.1 | spec: docs/02 §4.14, docs/04 §5
-- TODO (Cát): CREATE TABLE budget (
--   budget_id, budget_name, start_date, end_date, user_id
--   Constraints: pk_budget, fk_budget_user (ON DELETE CASCADE), chk_budget_dates
-- )
-- <<< budget

-- >>> budget_item | author: Cát | task: 1.1 | spec: docs/02 §4.15, docs/04 §5
-- TODO (Cát): CREATE TABLE budget_item (
--   budget_id, item_no, limit_amount, category_id
--   Constraints: pk_budget_item (budget_id, item_no), uq_bitem_category (budget_id, category_id),
--                chk_bitem_limit_positive, fk_bitem_budget (CASCADE), fk_bitem_category (RESTRICT)
-- )
-- <<< budget_item
