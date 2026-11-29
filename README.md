# Oracle → PostgreSQL Migration Lab

Public proof lab for **Oracle PL/SQL → PostgreSQL (AWS RDS/Aurora)** migrations.

It ships a small retail schema on Oracle, a converted PostgreSQL implementation, parity tests, a CDC cutover sketch (Debezium/Kafka), and six articles on the conversion traps that usually blow assessments and go-lives.

## Quick start (PostgreSQL lab)

```bash
./scripts/up.sh
./scripts/run-tests.sh
```

Connect:

```bash
docker compose exec -it postgres psql -U migrator -d retail_pg
```

```sql
SET search_path TO retail, public;
SELECT * FROM category_tree();
SELECT * FROM place_order(1000, 5001, 1, NULL);
```

## Repository layout

| Path | Contents |
|------|----------|
| `oracle/retail/` | Source DDL, PL/SQL packages, seed |
| `postgres/` | Target schema, converted routines, seed |
| `migration/` | Object mapping + CDC cutover configs |
| `tests/sql/` | Behaviour / parity checks |
| `articles/` | Technical write-ups of conversion traps |
| `docs/` | Architecture notes |
| `scripts/` | Local helpers |

## Conversion traps covered

1. [Packages and procedures](articles/01-packages-and-procedures.md)
2. [Autonomous transactions](articles/02-autonomous-transactions.md)
3. [CONNECT BY hierarchies](articles/03-connect-by-hierarchical.md)
4. [Empty string vs NULL](articles/04-empty-string-vs-null.md)
5. [NUMBER / numeric precision](articles/05-number-types.md)
6. [DBMS_* standard library](articles/06-dbms-packages.md)

## Optional profiles

```bash
# CDC rehearsal (Kafka + Debezium Connect)
docker compose --profile cdc up -d
./scripts/register-debezium-pg.sh

# Oracle XE source (needs RAM; first boot is slow)
docker compose --profile oracle up -d oracle
```

See `oracle/README.md` and `migration/cutover/README.md`.

## Assessment offer this lab supports

This repository is the public spine of a fixed-price **migration assessment**: inventory PL/SQL, score conversion risk, estimate licence savings, and produce a phased cutover plan — before anyone commits to a delivery quote.

## Licence

MIT — see [LICENSE](LICENSE).
