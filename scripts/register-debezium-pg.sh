#!/usr/bin/env bash
# Registers a Debezium PostgreSQL connector against the lab database.
# Useful for rehearsing the CDC cutover *pattern* without Oracle XE.
set -euo pipefail

CONNECT_URL="${CONNECT_URL:-http://localhost:8083}"

curl -sS -X POST "$CONNECT_URL/connectors" \
  -H 'Content-Type: application/json' \
  -d @migration/cutover/debezium-postgres-lab.json

echo
echo "Connector registered. List with: curl $CONNECT_URL/connectors"
