#!/usr/bin/env bash
# Destroy the DBS2 MySQL container and its data volume, then start an empty server.
# Schema and seed are applied afterwards:  bash db/run_all.sh
#
#   bash docker/reset.sh        # asks for confirmation
#   bash docker/reset.sh -y     # no prompt (scripts, demo rehearsal)
set -euo pipefail

cd "$(dirname "$0")"

if [[ "${1:-}" != "-y" && "${1:-}" != "--yes" ]]; then
  read -r -p "This deletes the dbs2-mysql container and the dbs2_mysql_data volume. Continue? [y/N] " answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "Aborted."; exit 1 ;;
  esac
fi

docker rm -f dbs2-phpmyadmin dbs2-mysql >/dev/null 2>&1 || true
docker volume rm dbs2_mysql_data >/dev/null 2>&1 || true

docker compose up -d --wait

echo
echo "dbs2-mysql recreated empty (schema ${MYSQL_DATABASE:-dbs2}, account ${MYSQL_USER:-dbs2_app})."
echo "Next: bash db/run_all.sh"
