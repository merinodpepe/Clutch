#!/usr/bin/env bash
# scripts/db-test.sh — Pruebas de la base de datos de Clutch.
#
# Modo efímero (por defecto): levanta un Postgres 16 temporal (socket unix, puerto libre, directorio
#   temporal), aplica el stub de Supabase, las migraciones, el seed y los tests, y lo destruye al acabar.
# Modo URL: contra un Supabase local real (el stub NO se aplica).
#     scripts/db-test.sh --url postgresql://postgres:postgres@127.0.0.1:54322/postgres
#   Asume que la BD ya tiene migraciones + seed (p. ej. `supabase db reset`). Con --apply las aplica
#   (solo para una BD vacía). Los tests escriben datos: cada test va en BEGIN/ROLLBACK, así que no
#   deberían dejar rastro.
#
# Salida: solo fallos y totales. Código de salida 0 = todo OK.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PG_BIN="${PG_BIN:-/usr/lib/postgresql/16/bin}"
URL=""
APPLY=0
KEEP=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --url) URL="$2"; shift 2 ;;
    --apply) APPLY=1; shift ;;
    --keep) KEEP=1; shift ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) echo "Argumento desconocido: $1" >&2; exit 2 ;;
  esac
done
URL="${URL:-${DATABASE_URL:-}}"

TMP=""
PSQL_CONN=()
LOG="$(mktemp)"

cleanup() {
  if [[ -z "$URL" && -n "$TMP" && -d "$TMP/data" ]]; then
    as_pg "$PG_BIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true
  fi
  if [[ -n "$TMP" && $KEEP -eq 0 ]]; then rm -rf "$TMP"; fi
  rm -f "$LOG"
}
trap cleanup EXIT

as_pg() { # ejecuta como usuario no root (initdb/postgres lo exigen)
  if [[ "$(id -u)" -eq 0 ]]; then
    runuser -u postgres -- "$@"
  else
    "$@"
  fi
}

psql_run() { psql -X -q "${PSQL_CONN[@]}" "$@"; }

if [[ -z "$URL" ]]; then
  [[ -x "$PG_BIN/initdb" ]] || { echo "No encuentro $PG_BIN/initdb (define PG_BIN)" >&2; exit 2; }
  TMP="$(mktemp -d)"
  chmod 755 "$TMP"
  [[ "$(id -u)" -eq 0 ]] && chown postgres:postgres "$TMP"
  PORT="$(python3 - <<'PY' 2>/dev/null || echo 54329
import socket
s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1]); s.close()
PY
)"
  as_pg "$PG_BIN/initdb" -D "$TMP/data" -U postgres -A trust -E UTF8 --locale=C >"$TMP/initdb.log" 2>&1 \
    || { cat "$TMP/initdb.log"; exit 2; }
  as_pg "$PG_BIN/pg_ctl" -D "$TMP/data" -l "$TMP/pg.log" -w \
    -o "-p $PORT -k $TMP -c listen_addresses='' -c fsync=off -c synchronous_commit=off -c full_page_writes=off" start >/dev/null \
    || { cat "$TMP/pg.log"; exit 2; }
  PSQL_CONN=(-h "$TMP" -p "$PORT" -U postgres -d postgres)
  APPLY=1
  echo "[db-test] Postgres efímero en $TMP (puerto $PORT, solo socket unix)"
  psql_run -v ON_ERROR_STOP=1 -f "$ROOT/supabase/tests/00_supabase_stub.sql" || { echo "Falló el stub"; exit 2; }
else
  PSQL_CONN=("$URL")
  echo "[db-test] Modo URL (stub NO aplicado)"
fi

if [[ $APPLY -eq 1 ]]; then
  for f in "$ROOT"/supabase/migrations/*.sql; do
    psql_run -v ON_ERROR_STOP=1 -1 -f "$f" >"$LOG" 2>&1 || { echo "[db-test] FALLO migración $(basename "$f")"; cat "$LOG"; exit 2; }
  done
  psql_run -v ON_ERROR_STOP=1 -f "$ROOT/supabase/seed.sql" >"$LOG" 2>&1 || { echo "[db-test] FALLO seed"; cat "$LOG"; exit 2; }
  echo "[db-test] Migraciones y seed aplicados"
fi

psql_run -v ON_ERROR_STOP=1 -f "$ROOT/supabase/tests/01_test_helpers.sql" >"$LOG" 2>&1 \
  || { echo "[db-test] FALLO helpers de test"; cat "$LOG"; exit 2; }

PASS=0; FAIL=0; ERRS=0
FAIL_LINES=()
ERR_LINES=()
for t in "$ROOT"/supabase/tests/[1-9][0-9]_*.sql; do
  [[ -e "$t" ]] || continue
  out="$(psql_run -v ON_ERROR_STOP=0 -f "$t" 2>&1)"
  while IFS= read -r line; do
    case "$line" in
      *CLUTCH_TEST\|PASS\|*) PASS=$((PASS+1)) ;;
      *CLUTCH_TEST\|FAIL\|*) FAIL=$((FAIL+1)); FAIL_LINES+=("$(basename "$t"): ${line#*CLUTCH_TEST|FAIL|}") ;;
      *ERROR:*|*FATAL:*) ERRS=$((ERRS+1)); ERR_LINES+=("$(basename "$t"): $line") ;;
    esac
  done <<<"$out"
done

psql_run -c "drop schema if exists test_support cascade" >/dev/null 2>&1 || true

if [[ $FAIL -gt 0 ]]; then
  echo "---- FALLOS ----"; printf '%s\n' "${FAIL_LINES[@]}"
fi
if [[ $ERRS -gt 0 ]]; then
  echo "---- ERRORES SQL NO ESPERADOS ----"; printf '%s\n' "${ERR_LINES[@]}"
fi
echo "[db-test] Totales: pass=$PASS fail=$FAIL errores_sql=$ERRS"
[[ $FAIL -eq 0 && $ERRS -eq 0 && $PASS -gt 0 ]]
