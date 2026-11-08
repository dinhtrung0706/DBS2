-- db/demo/rc02_amount.sql — Owner: Lê Quang Minh (QMinh) / Cát | spec: docs/03 §7, docs/05 §8
-- TODO (QMinh): Test amount = 0 rejected by chk_wtx_amount_positive (direct INSERT) and by [TRX-005] (CALL sp_transaction_insert).
-- Expected: ERROR 3819 (HY000): Check constraint 'chk_wtx_amount_positive' is violated. / [TRX-005] Số tiền phải lớn hơn 0.
SET NAMES utf8mb4;
SET time_zone = '+07:00';
