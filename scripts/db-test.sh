#!/usr/bin/env bash
# Prueba la base de datos de Clutch desde cero en un Postgres 16 EFÍMERO (no toca ningún Supabase).
#   1) crea un clúster temporal   2) stub de Supabase   3) aplica supabase/migrations/*.sql en orden
#   4) carga supabase/seed.sql    5) ejecuta supabase/tests/*.sql
# Salida: solo fallos y totales. Código de salida != 0 si algo falla.
# Uso: scripts/db-test.sh [-v] [--reference]
#   -v          mostrar también cada PASS
#   --reference regenerar docs/database/REFERENCE.md desde el esquema real
set -uo pipefail
cd "$(dirname "$0")/.."
VERBOSE=0; REFERENCE=0
for a in "$@"; do [[ $a == -v ]] && VERBOSE=1; [[ $a == --reference ]] && REFERENCE=1; done

PGBIN=${PGBIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}
[[ -x "$PGBIN/initdb" ]] || { echo "No encuentro Postgres (define PGBIN=/ruta/a/bin)"; exit 2; }

ROOT=$(pwd)
TMP=$(mktemp -d /tmp/clutch-dbtest.XXXXXX)
chmod 755 "$TMP"
RUN=()
if [[ $EUID -eq 0 ]]; then                       # Postgres no arranca como root
  id postgres >/dev/null 2>&1 || useradd -m postgres
  chown postgres "$TMP"
  RUN=(runuser -u postgres --)
fi
PORT=${PGPORT:-54329}
PGDATA="$TMP/data"; SOCK="$TMP"
cleanup() { "${RUN[@]}" "$PGBIN/pg_ctl" -D "$PGDATA" -m immediate stop >/dev/null 2>&1; rm -rf "$TMP"; }
trap cleanup EXIT

"${RUN[@]}" "$PGBIN/initdb" -D "$PGDATA" -U postgres --auth=trust -E UTF8 >/dev/null || exit 2
"${RUN[@]}" "$PGBIN/pg_ctl" -D "$PGDATA" -o "-p $PORT -k $SOCK -c listen_addresses='' -c fsync=off" -l "$TMP/pg.log" -w start >/dev/null || { cat "$TMP/pg.log"; exit 2; }

PSQL() { "${RUN[@]}" "$PGBIN/psql" -h "$SOCK" -p "$PORT" -U postgres -d clutch_test -X -q -v ON_ERROR_STOP=1 "$@"; }
"${RUN[@]}" "$PGBIN/createdb" -h "$SOCK" -p "$PORT" -U postgres clutch_test || exit 2

# psql lo lanza el usuario postgres: copiamos el repo a un sitio legible por él
cp -r "$ROOT/supabase" "$TMP/supabase"; chmod -R a+rX "$TMP/supabase"

run_file() { # $1 = archivo, $2 = etiqueta
  local out; out=$(PSQL -f "$1" 2>&1); local rc=$?
  PASS=$((PASS + $(grep -c 'PASS:' <<<"$out")))
  if [[ $VERBOSE -eq 1 ]]; then grep 'PASS:' <<<"$out"; fi
  if [[ $rc -ne 0 ]]; then
    FAILED=$((FAILED+1)); echo "✗ $2"; grep -vE 'PASS:|^$' <<<"$out" | sed 's/^/    /' | head -20; return 1
  fi
}
PASS=0; FAILED=0

echo "== Esquema =="
for f in "$TMP"/supabase/tests/support/*.sql; do run_file "$f" "support/$(basename "$f")" || exit 1; done
for f in "$TMP"/supabase/migrations/*.sql;     do run_file "$f" "migración $(basename "$f")" || { echo "Migración rota: abortando"; exit 1; }; done
echo "   $(ls supabase/migrations/*.sql | wc -l) migraciones aplicadas"
run_file "$TMP/supabase/seed.sql" "seed.sql" || exit 1
echo "   seed ficticio cargado"

if [[ $REFERENCE -eq 1 ]]; then
  cp "$ROOT/scripts/reference.sql" "$TMP/reference.sql"; chmod a+r "$TMP/reference.sql"
  PSQL -f "$TMP/reference.sql" > "$TMP/REFERENCE.md" && cp "$TMP/REFERENCE.md" "$ROOT/docs/database/REFERENCE.md" && echo "   docs/database/REFERENCE.md regenerado"
fi

echo "== Tests =="
for f in "$TMP"/supabase/tests/[0-9]*.sql; do
  run_file "$f" "$(basename "$f")" && echo "✓ $(basename "$f")"
done
echo "-----"
echo "Aserciones OK: $PASS · Ficheros con fallo: $FAILED"
[[ $FAILED -eq 0 ]]
