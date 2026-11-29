#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

"$ROOT/scripts/up.sh"

echo "Running parity checks..."
docker compose exec -T postgres \
  psql -U migrator -d retail_pg -v ON_ERROR_STOP=1 \
  -f - < "$ROOT/tests/sql/01_parity_checks.sql"

echo "OK"
