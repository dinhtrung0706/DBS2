# `docker/` — MySQL 8 for DBS2

Implements **D-011** (`DECISIONS.md`): one reproducible MySQL 8 server in a container named
`dbs2-mysql`, published on `127.0.0.1:3306`, data in the named volume `dbs2_mysql_data`.
No native MySQL is installed anywhere in this project.

| File | Purpose |
| --- | --- |
| `compose.yaml` | the server definition (`dbs2-mysql` + `dbs2-phpmyadmin` on `127.0.0.1:8080`) |
| `.env.example` | credentials and ports (`MYSQL_PORT`, `PMA_PORT`); copy to `.env` |
| `reset.sh` | throw the containers and volume away, start an empty server |
| `README.md` | this runbook |

## Quick start (from the repository root)

```bash
cp docker/.env.example docker/.env
docker compose -f docker/compose.yaml up -d --wait
docker compose -f docker/compose.yaml ps          # state must be "healthy"
```

The **first** start creates the schema `dbs2` and the account `dbs2_app` (granted `ALL` on `dbs2.*`,
which includes `EXECUTE`) because the data directory is empty. Later starts reuse the volume.

The schema and the seed data are **not** applied by the container. Run them from the repository root:

```bash
bash db/run_all.sh        # 00_drop -> 05_seed (docs/04-database.md §7)
```

There is deliberately no `/docker-entrypoint-initdb.d` mount: the scripts have to run in the order fixed by
D-009, and the seed must execute *after* the triggers exist so that it exercises them.

## Everyday commands

| Task | Command |
| --- | --- |
| start / stop | `docker compose -f docker/compose.yaml start` · `docker compose -f docker/compose.yaml stop` |
| logs | `docker logs -f dbs2-mysql` |
| shell inside MySQL | `docker exec -it dbs2-mysql mysql -u dbs2_app -pdbs2_password dbs2` |
| apply the SQL scripts | `bash db/run_all.sh` |
| backup (routines + triggers included) | `docker exec dbs2-mysql mysqldump -u root -proot --routines --triggers --single-transaction dbs2 > dbs2_backup.sql` |
| restore | `docker exec -i dbs2-mysql mysql -u root -proot dbs2 < dbs2_backup.sql` |
| factory reset | `bash docker/reset.sh` then `bash db/run_all.sh` |

`dbs2_backup.sql` is git-ignored; the scripts under `db/` are not.

## Fallback without Compose

Compose v2 (`docker compose`, not the legacy `docker-compose`) is required. If it is unavailable, the same
server can be started by hand — keep the values identical to `compose.yaml`:

```bash
docker run -d --name dbs2-mysql \
  -p 127.0.0.1:3306:3306 \
  -e MYSQL_ROOT_PASSWORD=root \
  -e MYSQL_DATABASE=dbs2 \
  -e MYSQL_USER=dbs2_app \
  -e MYSQL_PASSWORD=dbs2_password \
  -e TZ=Asia/Ho_Chi_Minh \
  -v dbs2_mysql_data:/var/lib/mysql \
  mysql:8.0 \
  --character-set-server=utf8mb4 --collation-server=utf8mb4_0900_ai_ci
```

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| `Bind for 127.0.0.1:3306 failed: port is already allocated` | set `MYSQL_PORT=3307` in `docker/.env` **and** `DB_PORT=3307` in `src/.env` |
| `no matching manifest for linux/arm64` or the container exits immediately on Apple Silicon | uncomment `platform: linux/amd64` in `compose.yaml` |
| `Conflict. The container name "/dbs2-mysql" is already in use` | it was created by hand earlier: `docker rm -f dbs2-mysql` |
| `unknown flag: --wait` | Compose v2 is too old — update Docker Desktop and check `docker compose version` |
| MySQL is up but the tables are missing | the schema was never applied: `bash db/run_all.sh` |
| a script failed halfway and the data looks wrong | `bash docker/reset.sh -y && bash db/run_all.sh` — never patch by hand |
