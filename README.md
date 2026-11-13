# DBS2 — Personal finance manager (Money Lover)

Group project for **Hệ Cơ sở dữ liệu (CO2013), HCMUT** — *Bài tập lớn số 2*.

A small personal-finance web app (wallets, income/expense transactions, categories, budgets, tags, receipt
files) on **MySQL 9**. The graded work is the database itself — schema, constraints, stored procedures,
functions and triggers — and the application exists to prove they behave.

## Repository layout

| Path | Contents |
| --- | --- |
| `docker/` | MySQL 9 in Docker: `compose.yaml`, `.env.example`, `reset.sh`, runbook |
| `db/` | SQL scripts: schema, triggers, procedures, functions, seed data *(to be scaffolded)* |
| `src/` | Express application *(to be scaffolded)* |

## Prerequisites

| Tool | Version | Notes |
| --- | --- | --- |
| Docker + Compose v2 | MySQL 9.7.4 | The server runs in the `dbs2-mysql` container. There is no native MySQL install and no host `mysql` client, so scripts are applied with `docker exec -i`. |
| Node.js | 20+ | Only for the web application |

## Getting started

```bash
cp docker/.env.example docker/.env                  # demo credentials, editable
docker compose -f docker/compose.yaml up -d --wait  # MySQL 9.7.4 on 127.0.0.1:3306

bash db/run_all.sh                                  # schema + triggers + procedures + functions + seed
cd src && npm install && cp .env.example .env && npm start
```

Only the first block runs today — `db/` and `src/` are still empty. `bash docker/reset.sh` throws the server and
its data away and starts a fresh one; always rebuild with `db/run_all.sh` afterwards instead of patching by hand.

## Status

Database and application code are being written. The Docker setup is complete and verified.

## Team

| Student ID | Name |
| --- | --- |
| 2152756 | Lê Duy Minh |
| 2412062 | Lê Quang Minh |
| 2413688 | Đinh Đức Trung |
| 2414008 | Lê Quang Vũ |
| 2410368 | Nguyễn Phúc Cát |

Team decisions and workstream ownership: [`DECISIONS.md`](DECISIONS.md).


