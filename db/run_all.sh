#!/usr/bin/env bash
# Apply db/ scripts in deterministic D-009 order against dbs2-mysql (or $MYSQL_CMD).
# Owner: Đinh Đức Trung (Integration) | spec: docs/04 §3, §7
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DB_DIR="$ROOT_DIR/db"

DB_NAME="${DB_NAME:-dbs2}"
DB_USER="${DB_USER:-dbs2_app}"
DB_PASSWORD="${DB_PASSWORD:-dbs2_password}"
CONTAINER_NAME="${CONTAINER_NAME:-dbs2-mysql}"

if [[ -n "${MYSQL_CMD:-}" ]]; then
  MYSQL="$MYSQL_CMD"
else
  MYSQL="docker exec -i $CONTAINER_NAME mysql --default-character-set=utf8mb4 -u $DB_USER -p$DB_PASSWORD $DB_NAME"
fi

SCRIPTS=(
  "00_drop.sql"
  "01_schema.sql"
  "02_triggers.sql"
  "03_procedures.sql"
  "04_functions.sql"
  "05_seed.sql"
)

for f in "${SCRIPTS[@]}"; do
  echo "--> Applying db/$f ..."
  $MYSQL < "$DB_DIR/$f"
done

echo "--> Deployed object summary in '$DB_NAME':"
$MYSQL -t -e "
SELECT 'tables' AS kind, COUNT(*) AS total FROM information_schema.tables WHERE table_schema = DATABASE()
UNION ALL
SELECT 'triggers', COUNT(*) FROM information_schema.triggers WHERE trigger_schema = DATABASE()
UNION ALL
SELECT 'procedures', COUNT(*) FROM information_schema.routines WHERE routine_schema = DATABASE() AND routine_type = 'PROCEDURE'
UNION ALL
SELECT 'functions', COUNT(*) FROM information_schema.routines WHERE routine_schema = DATABASE() AND routine_type = 'FUNCTION';
"
