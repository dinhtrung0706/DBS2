-- db/demo/rc04_cycle.sql — Owner: Lê Quang Minh (QMinh) | spec: docs/03 §3.2, docs/05 §8
-- TODO (QMinh): Test category self/ancestor cycle rejected -> [TRG-003] Danh mục cha phải cùng loại và không được tạo vòng lặp.
SET NAMES utf8mb4;
SET time_zone = '+07:00';
