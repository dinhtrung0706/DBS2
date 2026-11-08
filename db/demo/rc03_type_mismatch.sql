-- db/demo/rc03_type_mismatch.sql — Owner: Lê Quang Minh (QMinh) | spec: docs/05 §7.1, §8
-- TODO (QMinh): Show RC-03 blocked by:
--   1. CALL sp_transaction_insert(..., 'income', ...) with expense category -> [TRX-008]
--   2. Direct INSERT INTO wallet_transaction (...) with mismatched type -> [TRX-008] (trg_wtx_bi_category_type)
--   3. UPDATE wallet_transaction SET transaction_type = ... -> [TRX-008] (trg_wtx_bu_category_type)
--   4. UPDATE category SET category_type = ... where transactions exist -> [TRG-002] (trg_cat_bu_type_guard)
SET NAMES utf8mb4;
SET time_zone = '+07:00';
