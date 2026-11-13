-- =============================================================================
-- db/01_schema.sql — 15 tables with PK, FK, UNIQUE, CHECK constraints (Part 1.1)
-- Owner: Nguyễn Phúc Cát (Member 1) | spec: docs/02 §4, docs/03 §2 & §6, docs/04 §4–§5
-- =============================================================================
SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- >>> user | author: Cát | task: 1.1 | spec: docs/02 §4.1, docs/04 §5
CREATE TABLE `user` (
  user_id       VARCHAR(20)  NOT NULL,
  email         VARCHAR(255) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  status        VARCHAR(20)  NOT NULL DEFAULT 'active',
  last_name     VARCHAR(50)  NOT NULL,
  middle_name   VARCHAR(50)  NULL,
  first_name    VARCHAR(50)  NOT NULL,
  CONSTRAINT pk_user PRIMARY KEY (user_id),
  -- RC-01: Email duy nhất, đúng định dạng và mật khẩu lưu dạng băm
  CONSTRAINT uq_user_email UNIQUE (email),
  CONSTRAINT chk_user_email_format CHECK (email REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$'),
  CONSTRAINT chk_user_password_hash CHECK (CHAR_LENGTH(TRIM(password_hash)) >= 16),
  CONSTRAINT chk_user_status CHECK (status IN ('active', 'locked', 'inactive'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< user

-- >>> user_phone | author: Cát | task: 1.1 | spec: docs/02 §4.2, docs/04 §5
CREATE TABLE user_phone (
  user_id      VARCHAR(20) NOT NULL,
  phone_number VARCHAR(20) NOT NULL,
  CONSTRAINT pk_user_phone PRIMARY KEY (user_id, phone_number),
  CONSTRAINT fk_up_user FOREIGN KEY (user_id) REFERENCES `user`(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_phone_format CHECK (phone_number REGEXP '^\\+?[0-9]{9,15}$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< user_phone

-- >>> personal_user | author: Cát | task: 1.1 | spec: docs/02 §4.3, docs/04 §5
CREATE TABLE personal_user (
  user_id          VARCHAR(20) NOT NULL,
  default_currency VARCHAR(10) NOT NULL DEFAULT 'VND',
  CONSTRAINT pk_personal_user PRIMARY KEY (user_id),
  CONSTRAINT fk_pu_user FOREIGN KEY (user_id) REFERENCES `user`(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_pu_currency CHECK (default_currency IN ('VND', 'USD', 'EUR', 'JPY'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< personal_user

-- >>> admin | author: Cát | task: 1.1 | spec: docs/02 §4.4, docs/04 §5
CREATE TABLE `admin` (
  user_id     VARCHAR(20) NOT NULL,
  admin_level VARCHAR(20) NOT NULL DEFAULT 'editor',
  CONSTRAINT pk_admin PRIMARY KEY (user_id),
  CONSTRAINT fk_admin_user FOREIGN KEY (user_id) REFERENCES `user`(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_admin_level CHECK (admin_level IN ('super', 'editor'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< admin

-- >>> user_setting | author: Cát | task: 1.1 | spec: docs/02 §4.5, docs/04 §5
CREATE TABLE user_setting (
  user_id              VARCHAR(20) NOT NULL,
  language             VARCHAR(10) NOT NULL DEFAULT 'vi',
  date_format          VARCHAR(20) NOT NULL DEFAULT 'DD/MM/YYYY',
  notification_enabled TINYINT(1)  NOT NULL DEFAULT 1,
  CONSTRAINT pk_user_setting PRIMARY KEY (user_id),
  CONSTRAINT fk_us_user FOREIGN KEY (user_id) REFERENCES `user`(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_us_language CHECK (language IN ('vi', 'en')),
  CONSTRAINT chk_us_date_format CHECK (date_format IN ('DD/MM/YYYY', 'YYYY-MM-DD', 'MM/DD/YYYY')),
  CONSTRAINT chk_us_notif_bool CHECK (notification_enabled IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< user_setting

-- >>> login_session | author: Cát | task: 1.1 | spec: docs/02 §4.6, docs/04 §5
CREATE TABLE login_session (
  session_id     VARCHAR(20) NOT NULL,
  started_at     DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  ended_at       DATETIME    NULL,
  session_status VARCHAR(20) NOT NULL DEFAULT 'active',
  user_id        VARCHAR(20) NOT NULL,
  CONSTRAINT pk_login_session PRIMARY KEY (session_id),
  CONSTRAINT fk_ls_user FOREIGN KEY (user_id) REFERENCES `user`(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  -- RC-12: Thời điểm kết thúc không trước thời điểm bắt đầu
  CONSTRAINT chk_session_times CHECK (ended_at IS NULL OR ended_at >= started_at),
  CONSTRAINT chk_session_status CHECK (session_status IN ('active', 'ended', 'revoked', 'expired'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< login_session

-- >>> notification | author: Cát | task: 1.1 | spec: docs/02 §4.7, docs/04 §5
CREATE TABLE notification (
  notification_id VARCHAR(20)  NOT NULL,
  title           VARCHAR(200) NOT NULL,
  body            TEXT         NOT NULL,
  created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  is_read         TINYINT(1)   NOT NULL DEFAULT 0,
  user_id         VARCHAR(20)  NOT NULL,
  CONSTRAINT pk_notification PRIMARY KEY (notification_id),
  CONSTRAINT fk_notif_user FOREIGN KEY (user_id) REFERENCES `user`(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_notif_is_read CHECK (is_read IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< notification

-- >>> category | author: Cát | task: 1.1 | spec: docs/02 §4.8, docs/04 §5
CREATE TABLE category (
  category_id        VARCHAR(20)  NOT NULL,
  category_name      VARCHAR(100) NOT NULL,
  category_type      VARCHAR(10)  NOT NULL,
  description        VARCHAR(255) NULL,
  admin_id           VARCHAR(20)  NOT NULL,
  parent_category_id VARCHAR(20)  NULL,
  CONSTRAINT pk_category PRIMARY KEY (category_id),
  CONSTRAINT fk_cat_admin FOREIGN KEY (admin_id) REFERENCES `admin`(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_cat_parent FOREIGN KEY (parent_category_id) REFERENCES category(category_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_cat_type CHECK (category_type IN ('income', 'expense')),
  -- RC-04: Danh mục không được tự làm cha của chính nó
  CONSTRAINT chk_cat_not_self CHECK (parent_category_id IS NULL OR parent_category_id <> category_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< category

-- >>> wallet | author: Cát | task: 1.1 | spec: docs/02 §4.9, docs/04 §5
CREATE TABLE wallet (
  wallet_id       VARCHAR(20)    NOT NULL,
  wallet_name     VARCHAR(100)   NOT NULL,
  initial_balance DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
  current_balance DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
  created_at      DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
  user_id         VARCHAR(20)    NOT NULL,
  CONSTRAINT pk_wallet PRIMARY KEY (wallet_id),
  CONSTRAINT fk_wallet_user FOREIGN KEY (user_id) REFERENCES personal_user(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_wallet_init_balance CHECK (initial_balance >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< wallet

-- >>> wallet_transaction | author: Cát | task: 1.1 | spec: docs/02 §4.10, docs/04 §4–§5
CREATE TABLE wallet_transaction (
  transaction_id   VARCHAR(20)    NOT NULL,
  amount           DECIMAL(18, 2) NOT NULL,
  transaction_type VARCHAR(10)    NOT NULL,
  occurred_on      DATETIME       NOT NULL,
  note             TEXT           NULL,
  status           VARCHAR(10)    NOT NULL DEFAULT 'recorded',
  wallet_id        VARCHAR(20)    NOT NULL,
  category_id      VARCHAR(20)    NOT NULL,
  CONSTRAINT pk_wallet_transaction PRIMARY KEY (transaction_id),
  -- RC-02: Số tiền > 0, miền giá trị loại giao dịch và trạng thái hợp lệ
  CONSTRAINT chk_wtx_amount_positive CHECK (amount > 0),
  CONSTRAINT chk_wtx_type CHECK (transaction_type IN ('income', 'expense')),
  CONSTRAINT chk_wtx_status CHECK (status IN ('recorded', 'cancelled')),
  CONSTRAINT fk_wtx_wallet FOREIGN KEY (wallet_id) REFERENCES wallet(wallet_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_wtx_category FOREIGN KEY (category_id) REFERENCES category(category_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  INDEX idx_wtx_wallet_date (wallet_id, occurred_on),
  INDEX idx_wtx_category_date (category_id, occurred_on),
  INDEX idx_wtx_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< wallet_transaction

-- >>> transaction_attachment | author: Cát | task: 1.1 | spec: docs/02 §4.11, docs/04 §5
CREATE TABLE transaction_attachment (
  transaction_id VARCHAR(20)  NOT NULL,
  file_no        INT          NOT NULL,
  file_name      VARCHAR(255) NOT NULL,
  storage_path   VARCHAR(500) NOT NULL,
  uploaded_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT pk_transaction_attachment PRIMARY KEY (transaction_id, file_no),
  CONSTRAINT fk_att_tx FOREIGN KEY (transaction_id) REFERENCES wallet_transaction(transaction_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_att_file_no CHECK (file_no > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< transaction_attachment

-- >>> tag | author: Cát | task: 1.1 | spec: docs/02 §4.12, docs/04 §5
CREATE TABLE tag (
  tag_id     VARCHAR(20) NOT NULL,
  tag_name   VARCHAR(50) NOT NULL,
  color      VARCHAR(7)  NOT NULL DEFAULT '#1D5BD6',
  created_at DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  user_id    VARCHAR(20) NOT NULL,
  CONSTRAINT pk_tag PRIMARY KEY (tag_id),
  CONSTRAINT fk_tag_user FOREIGN KEY (user_id) REFERENCES personal_user(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT chk_tag_color CHECK (color REGEXP '^#[0-9A-Fa-f]{6}$')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< tag

-- >>> transaction_tag | author: Cát | task: 1.1 | spec: docs/02 §4.13, docs/04 §5
CREATE TABLE transaction_tag (
  transaction_id VARCHAR(20) NOT NULL,
  tag_id         VARCHAR(20) NOT NULL,
  tagged_at      DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  -- RC-11: Khóa chính tổ hợp ngăn gắn trùng nhãn trên cùng một giao dịch
  CONSTRAINT pk_transaction_tag PRIMARY KEY (transaction_id, tag_id),
  CONSTRAINT fk_txtag_tx FOREIGN KEY (transaction_id) REFERENCES wallet_transaction(transaction_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_txtag_tag FOREIGN KEY (tag_id) REFERENCES tag(tag_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< transaction_tag

-- >>> budget | author: Cát | task: 1.1 | spec: docs/02 §4.14, docs/04 §5
CREATE TABLE budget (
  budget_id   VARCHAR(20)  NOT NULL,
  budget_name VARCHAR(100) NOT NULL,
  start_date  DATE         NOT NULL,
  end_date    DATE         NOT NULL,
  user_id     VARCHAR(20)  NOT NULL,
  CONSTRAINT pk_budget PRIMARY KEY (budget_id),
  CONSTRAINT fk_budget_user FOREIGN KEY (user_id) REFERENCES personal_user(user_id) ON DELETE CASCADE ON UPDATE CASCADE,
  -- RC-05: Ngày bắt đầu không sau ngày kết thúc
  CONSTRAINT chk_budget_dates CHECK (start_date <= end_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< budget

-- >>> budget_item | author: Cát | task: 1.1 | spec: docs/02 §4.15, docs/04 §5
CREATE TABLE budget_item (
  budget_id    VARCHAR(20)    NOT NULL,
  item_no      INT            NOT NULL,
  limit_amount DECIMAL(18, 2) NOT NULL,
  category_id  VARCHAR(20)    NOT NULL,
  CONSTRAINT pk_budget_item PRIMARY KEY (budget_id, item_no),
  -- RC-05 & RC-06: Hạn mức > 0 và không lặp danh mục trong cùng một ngân sách
  CONSTRAINT uq_bitem_category UNIQUE (budget_id, category_id),
  CONSTRAINT chk_bitem_limit_positive CHECK (limit_amount > 0),
  CONSTRAINT chk_bitem_item_no CHECK (item_no > 0),
  CONSTRAINT fk_bitem_budget FOREIGN KEY (budget_id) REFERENCES budget(budget_id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_bitem_category FOREIGN KEY (category_id) REFERENCES category(category_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
-- <<< budget_item