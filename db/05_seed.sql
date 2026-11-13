-- =============================================================================
-- db/05_seed.sql — Meaningful sample data (>= 5 rows per table, Part 1.2)
-- Owner: Nguyễn Phúc Cát (Member 1) | spec: docs/04 §6
-- =============================================================================
SET NAMES utf8mb4;
SET time_zone = '+07:00';

-- >>> seed_users | author: Cát | task: 1.2 | spec: docs/04 §6
-- 10 users: 5 personal_user (U005 locked) + 5 admin so every subclass table has >= 5 rows
INSERT INTO `user` (user_id, email, password_hash, created_at, status, last_name, middle_name, first_name) VALUES
('U001', 'cat.nguyen@hcmut.edu.vn',   '$2b$12$eImiTXuWVxfM37uY4JANjQ0000000000000000000000000000001', '2026-10-01 08:00:00', 'active', 'Nguyễn', 'Phúc',  'Cát'),
('U002', 'duyminh.le@hcmut.edu.vn',   '$2b$12$eImiTXuWVxfM37uY4JANjQ0000000000000000000000000000002', '2026-10-01 08:10:00', 'active', 'Lê',     'Duy',   'Minh'),
('U003', 'quangminh.le@hcmut.edu.vn', '$2b$12$eImiTXuWVxfM37uY4JANjQ0000000000000000000000000000003', '2026-10-01 08:20:00', 'active', 'Lê',     'Quang', 'Minh'),
('U004', 'trung.dinh@hcmut.edu.vn',   '$2b$12$eImiTXuWVxfM37uY4JANjQ0000000000000000000000000000004', '2026-10-01 08:30:00', 'active', 'Đinh',   'Đức',   'Trung'),
('U005', 'quangvu.le@hcmut.edu.vn',   '$2b$12$eImiTXuWVxfM37uY4JANjQ0000000000000000000000000000005', '2026-10-01 08:40:00', 'locked', 'Lê',     'Quang', 'Vũ'),
('A001', 'admin.super@moneylover.vn', '$2b$12$eImiTXuWVxfM37uY4JANjQ0000000000000000000000000000006', '2026-10-01 07:00:00', 'active', 'Trần',   'Văn',   'Quản'),
('A002', 'admin.cat@moneylover.vn',   '$2b$12$eImiTXuWVxfM37uY4JANjQ0000000000000000000000000000007', '2026-10-01 07:10:00', 'active', 'Phạm',   'Thị',   'Trang'),
('A003', 'admin.ops@moneylover.vn',   '$2b$12$eImiTXuWVxfM37uY4JANjQ0000000000000000000000000000008', '2026-10-01 07:20:00', 'active', 'Hoàng',  'Minh',  'Tuấn'),
('A004', 'admin.audit@moneylover.vn', '$2b$12$eImiTXuWVxfM37uY4JANjQ0000000000000000000000000000009', '2026-10-01 07:30:00', 'active', 'Võ',     'Hoài',  'Nam'),
('A005', 'admin.care@moneylover.vn',  '$2b$12$eImiTXuWVxfM37uY4JANjQ0000000000000000000000000000010', '2026-10-01 07:40:00', 'active', 'Đặng',   'Thu',   'Thảo');

INSERT INTO personal_user (user_id, default_currency) VALUES
('U001', 'VND'),
('U002', 'VND'),
('U003', 'VND'),
('U004', 'VND'),
('U005', 'VND');

INSERT INTO `admin` (user_id, admin_level) VALUES
('A001', 'super'),
('A002', 'editor'),
('A003', 'editor'),
('A004', 'editor'),
('A005', 'editor');

-- U001 has 2 phones, U005 has 0 phones
INSERT INTO user_phone (user_id, phone_number) VALUES
('U001', '0901234567'),
('U001', '0987654321'),
('U002', '0912345678'),
('U003', '0933445566'),
('U004', '0977889900'),
('A001', '0909000111');

INSERT INTO user_setting (user_id, language, date_format, notification_enabled) VALUES
('U001', 'vi', 'DD/MM/YYYY', 1),
('U002', 'vi', 'DD/MM/YYYY', 1),
('U003', 'en', 'YYYY-MM-DD', 1),
('U004', 'vi', 'DD/MM/YYYY', 0),
('U005', 'vi', 'DD/MM/YYYY', 0),
('A001', 'vi', 'DD/MM/YYYY', 1);

INSERT INTO login_session (session_id, started_at, ended_at, session_status, user_id) VALUES
('SES001', '2026-10-01 08:05:00', '2026-10-01 10:30:00', 'ended',   'U001'),
('SES002', '2026-11-01 09:00:00', NULL,                  'active',  'U001'),
('SES003', '2026-10-15 13:00:00', '2026-10-15 15:00:00', 'ended',   'U002'),
('SES004', '2026-11-02 08:30:00', NULL,                  'active',  'U002'),
('SES005', '2026-11-03 19:00:00', NULL,                  'active',  'U004'),
('SES006', '2026-10-10 08:00:00', '2026-10-10 08:45:00', 'revoked', 'U005');

INSERT INTO notification (notification_id, title, body, created_at, is_read, user_id) VALUES
('NOT001', 'Chào mừng đến với Money Lover', 'Tài khoản quản lý tài chính cá nhân của bạn đã sẵn sàng.', '2026-10-01 08:05:00', 1, 'U001'),
('NOT002', 'Cảnh báo vượt ngân sách Ăn uống', 'Chi tiêu danh mục Ăn uống tháng 10/2026 đã vượt hạn mức 1.500.000 ₫.', '2026-10-28 20:00:00', 0, 'U001'),
('NOT003', 'Sắp chạm ngưỡng ngân sách Hóa đơn', 'Chi tiêu danh mục Hóa đơn & Tiện ích đã vượt 80% hạn mức tháng 10/2026.', '2026-10-25 18:00:00', 0, 'U001'),
('NOT004', 'Nhắc nhở ghi chép giao dịch', 'Đừng quên ghi nhận các khoản chi tiêu hàng ngày của bạn.', '2026-10-20 21:00:00', 1, 'U002'),
('NOT005', 'Tổng kết tài chính tháng 10', 'Báo cáo thu chi tháng 10/2026 của bạn đã được cập nhật.', '2026-11-01 07:30:00', 0, 'U003'),
('NOT006', 'Tài khoản bị tạm khóa', 'Tài khoản U005 đã bị khóa và thu hồi các phiên đăng nhập.', '2026-10-10 08:45:00', 1, 'U005');
-- <<< seed_users

-- >>> seed_categories | author: Cát | task: 1.2 | spec: docs/04 §6
-- 10 categories: 4 income + 6 expense (parent-child same type per RC-04)
INSERT INTO category (category_id, category_name, category_type, description, admin_id, parent_category_id) VALUES
('CAT-INC-SALARY',    'Lương chính',            'income',  'Thu nhập lương cố định hàng tháng',        'A001', NULL),
('CAT-INC-BONUS',     'Thưởng & Phụ cấp',       'income',  'Thưởng dự án, phụ cấp ăn trưa, chuyên cần', 'A001', 'CAT-INC-SALARY'),
('CAT-INC-FREELANCE', 'Thu nhập tự do',         'income',  'Thu nhập làm thêm và dự án ngoài',         'A002', 'CAT-INC-SALARY'),
('CAT-INC-INVEST',    'Đầu tư & Lãi tiết kiệm', 'income',  'Cổ tức và lãi suất tiền gửi ngân hàng',    'A002', NULL),
('CAT-EXP-FOOD',      'Ăn uống',                'expense', 'Chi tiêu ăn uống hàng ngày',               'A001', NULL),
('CAT-EXP-CAFE',      'Cà phê & Đồ uống',       'expense', 'Cà phê, trà sữa, nước giải khát',          'A002', 'CAT-EXP-FOOD'),
('CAT-EXP-GROCERY',   'Đi chợ & Siêu thị',      'expense', 'Thực phẩm tươi sống và nhu yếu phẩm',      'A002', 'CAT-EXP-FOOD'),
('CAT-EXP-TRANS',     'Đi lại & Xăng xe',       'expense', 'Xăng xe, gửi xe, vé xe buýt, đặt xe',      'A003', NULL),
('CAT-EXP-STUDY',     'Học tập & Sách vở',      'expense', 'Học phí, giáo trình, khóa học trực tuyến', 'A004', NULL),
('CAT-EXP-BILL',      'Hóa đơn & Tiện ích',     'expense', 'Tiền điện, nước, Internet, thuê nhà',      'A005', NULL);
-- <<< seed_categories

-- >>> seed_wallets | author: Cát | task: 1.2 | spec: docs/04 §6
-- Pass 0.00 for current_balance so BEFORE INSERT trigger initializes it
INSERT INTO wallet (wallet_id, wallet_name, initial_balance, current_balance, created_at, user_id) VALUES
('W01', 'Ví tiền mặt',                5000000.00, 0.00, '2026-10-01 08:00:00', 'U001'),
('W02', 'Tài khoản Vietcombank',     15000000.00, 0.00, '2026-10-01 08:05:00', 'U001'),
('W03', 'Ví MoMo Duy Minh',           3000000.00, 0.00, '2026-10-01 08:15:00', 'U002'),
('W04', 'Thẻ Techcombank Quang Minh', 8000000.00, 0.00, '2026-10-01 08:25:00', 'U003'),
('W05', 'Ví cá nhân Đức Trung',       4000000.00, 0.00, '2026-10-01 08:35:00', 'U004'),
('W06', 'Ví tiết kiệm Quang Vũ',      2000000.00, 0.00, '2026-10-01 08:45:00', 'U005');
-- <<< seed_wallets

-- >>> seed_tags | author: Cát | task: 1.2 | spec: docs/04 §6
INSERT INTO tag (tag_id, tag_name, color, created_at, user_id) VALUES
('TAG01', 'Thiết yếu',  '#1B8A5A', '2026-10-01 09:00:00', 'U001'),
('TAG02', 'Công việc',  '#1D5BD6', '2026-10-01 09:05:00', 'U001'),
('TAG03', 'Cuối tuần',  '#B86E00', '2026-10-01 09:10:00', 'U001'),
('TAG04', 'Học kỳ 261', '#6B38D4', '2026-10-02 09:00:00', 'U002'),
('TAG05', 'Gia đình',   '#C92A2A', '2026-10-02 09:15:00', 'U003'),
('TAG06', 'Dự án nhóm', '#0EA5E9', '2026-10-02 09:30:00', 'U004');
-- <<< seed_tags

-- >>> seed_transactions | author: Cát | task: 1.2 | spec: docs/04 §6
-- 16 transactions: TX0003 has attachment+tag (tests TRX-012), TX0006 is cancelled, TX0007 on budget end_date
INSERT INTO wallet_transaction (transaction_id, amount, transaction_type, occurred_on, note, status, wallet_id, category_id) VALUES
('TX0001', 18000000.00, 'income',  '2026-10-05 09:00:00', 'Lương tháng 10/2026 chuyển khoản',        'recorded',  'W02', 'CAT-INC-SALARY'),
('TX0002',  3000000.00, 'income',  '2026-10-12 10:00:00', 'Thưởng hoàn thành sprint dự án',         'recorded',  'W02', 'CAT-INC-BONUS'),
('TX0003',   650000.00, 'expense', '2026-10-08 12:15:00', 'Đặt tiệc trưa nhóm BTL (có hóa đơn)',    'recorded',  'W01', 'CAT-EXP-FOOD'),
('TX0004',   750000.00, 'expense', '2026-10-18 19:00:00', 'Ăn tối cuối tuần và lẩu',                'recorded',  'W01', 'CAT-EXP-FOOD'),
('TX0005',   350000.00, 'expense', '2026-10-20 08:00:00', 'Đổ xăng và vé gửi xe tháng 10',          'recorded',  'W01', 'CAT-EXP-TRANS'),
('TX0006',   500000.00, 'expense', '2026-10-21 14:00:00', 'Giao dịch nhập nhầm đã hủy',             'cancelled', 'W01', 'CAT-EXP-FOOD'),
('TX0007',   450000.00, 'expense', '2026-10-31 19:30:00', 'Ăn tối ngày cuối tháng (biên ngân sách)', 'recorded',  'W01', 'CAT-EXP-FOOD'),
('TX0008',   120000.00, 'expense', '2026-11-01 08:30:00', 'Cà phê sáng đầu tháng 11',               'recorded',  'W01', 'CAT-EXP-CAFE'),
('TX0009',  1250000.00, 'expense', '2026-10-25 16:00:00', 'Thanh toán tiền điện, nước và Internet', 'recorded',  'W02', 'CAT-EXP-BILL'),
('TX0010',   420000.00, 'expense', '2026-11-03 18:15:00', 'Mua thực phẩm siêu thị tuần 1 tháng 11', 'recorded',  'W02', 'CAT-EXP-GROCERY'),
('TX0011',  8000000.00, 'income',  '2026-10-06 09:30:00', 'Thu nhập dự án freelance tháng 10',      'recorded',  'W03', 'CAT-INC-FREELANCE'),
('TX0012',   950000.00, 'expense', '2026-10-14 15:00:00', 'Mua giáo trình và tài liệu Hệ CSDL',     'recorded',  'W03', 'CAT-EXP-STUDY'),
('TX0013', 12000000.00, 'income',  '2026-10-05 10:00:00', 'Lương tháng 10 Quang Minh',              'recorded',  'W04', 'CAT-INC-SALARY'),
('TX0014',  1100000.00, 'expense', '2026-10-22 20:00:00', 'Tiệc sinh nhật gia đình',                'recorded',  'W04', 'CAT-EXP-FOOD'),
('TX0015',  1500000.00, 'income',  '2026-10-19 11:00:00', 'Lãi tiết kiệm định kỳ quý 3',            'recorded',  'W05', 'CAT-INC-INVEST'),
('TX0016',   480000.00, 'expense', '2026-10-27 17:45:00', 'Chi phí đi lại công tác nội thành',      'recorded',  'W05', 'CAT-EXP-TRANS');

INSERT INTO transaction_attachment (transaction_id, file_no, file_name, storage_path, uploaded_at) VALUES
('TX0001', 1, 'bang_luong_t10_2026.pdf',   '/uploads/U001/bang_luong_t10_2026.pdf',   '2026-10-05 09:10:00'),
('TX0003', 1, 'hoa_don_tiec_nhom.jpg',     '/uploads/U001/hoa_don_tiec_nhom.jpg',     '2026-10-08 13:00:00'),
('TX0009', 1, 'hoa_don_dien_nuoc_t10.pdf', '/uploads/U001/hoa_don_dien_nuoc_t10.pdf', '2026-10-25 16:10:00'),
('TX0012', 1, 'bien_lai_nha_sach.png',     '/uploads/U002/bien_lai_nha_sach.png',     '2026-10-14 15:20:00'),
('TX0014', 1, 'hoa_don_nha_hang.jpg',      '/uploads/U003/hoa_don_nha_hang.jpg',      '2026-10-22 21:00:00');

INSERT INTO transaction_tag (transaction_id, tag_id, tagged_at) VALUES
('TX0001', 'TAG02', '2026-10-05 09:15:00'),
('TX0003', 'TAG01', '2026-10-08 13:05:00'),
('TX0004', 'TAG03', '2026-10-18 19:30:00'),
('TX0009', 'TAG01', '2026-10-25 16:15:00'),
('TX0012', 'TAG04', '2026-10-14 15:25:00'),
('TX0014', 'TAG05', '2026-10-22 21:05:00');
-- <<< seed_transactions

-- >>> seed_budgets | author: Cát | task: 1.2 | spec: docs/04 §6
-- B01 items cover over-limit (FOOD: 1.85M / 1.5M) and under-limit (TRANS: 350k / 1M)
INSERT INTO budget (budget_id, budget_name, start_date, end_date, user_id) VALUES
('B01', 'Ngân sách sinh hoạt T10/2026', '2026-10-01', '2026-10-31', 'U001'),
('B02', 'Ngân sách sinh hoạt T11/2026', '2026-11-01', '2026-11-30', 'U001'),
('B03', 'Ngân sách học tập T10/2026',   '2026-10-01', '2026-10-31', 'U002'),
('B04', 'Ngân sách gia đình T10/2026',  '2026-10-01', '2026-10-31', 'U003'),
('B05', 'Ngân sách đi lại T10/2026',    '2026-10-01', '2026-10-31', 'U004');

INSERT INTO budget_item (budget_id, item_no, limit_amount, category_id) VALUES
('B01', 1, 1500000.00, 'CAT-EXP-FOOD'),
('B01', 2, 1000000.00, 'CAT-EXP-TRANS'),
('B01', 3, 1500000.00, 'CAT-EXP-BILL'),
('B02', 1, 2000000.00, 'CAT-EXP-FOOD'),
('B03', 1, 1500000.00, 'CAT-EXP-STUDY'),
('B04', 1, 2500000.00, 'CAT-EXP-FOOD'),
('B05', 1, 1200000.00, 'CAT-EXP-TRANS');
-- <<< seed_budgets