-- db/demo/rc08_balance.sql — Owner: Lê Quang Minh (QMinh) & DMinh | spec: docs/05 §7.2, §8
-- TODO (QMinh):
--   1. SELECT wallet_id, current_balance, fn_wallet_balance(wallet_id) FROM wallet;
--   2. Insert tx -> balance moves; update amount/wallet -> balance moves; cancel -> balance returns; delete -> balance returns.
--   3. Verify wallet.current_balance = fn_wallet_balance(wallet_id) after every DML.
SET NAMES utf8mb4;
SET time_zone = '+07:00';
