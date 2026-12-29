#!/usr/bin/env bash
# Local fixtures only. No network, containers or production credentials.
set -e
source "$(dirname "$0")/../hideploy.sh"
tmpdir=$(mktemp -d)
trap 'rm -rf -- "$tmpdir"' EXIT
export GNUPGHOME="$tmpdir/gpg"
PROJECTS_DIR="$tmpdir/projects"
BACKUP_DIR="$tmpdir/backups"
BK_LOCAL_DIR="$BACKUP_DIR/auto"
BK_DIR="$tmpdir/settings"
BK_CONF="$BK_DIR/config"
BK_PASS="$BK_DIR/pass"
INFRA_DIR="$tmpdir/absent"
pg="$PROJECTS_DIR/pg.test"
my="$PROJECTS_DIR/mysql.test"
mkdir -p "$pg" "$my" "$BK_DIR" "$BK_LOCAL_DIR" "$GNUPGHOME"
chmod 700 "$GNUPGHOME"
printf 'fixture-pass\n' > "$BK_PASS"
printf 'DB_ENGINE=postgres\nUSE_DATABASE=yes\n' > "$pg/.deploy.env"
printf 'DATABASE_URL="postgresql://owner:p%%40ss@global-postgres:5432/app_db?schema=public"\n' > "$pg/.env"
: > "$my/.deploy.env"
echo "DB_DATABASE='legacy'" > "$my/.env"
test "$(project_db_value "$pg" postgres)" = app_db
test "$(project_db_value "$pg" postgres user)" = owner
test "$(project_db_value "$my" mariadb)" = legacy
reject() { if "$@"; then echo "Unexpected success: $1" >&2; exit 1; fi; }
echo DB_DATABASE=wrong >> "$pg/.env"
reject project_db_value "$pg" postgres
echo DATABASE_URL=postgres://owner@elsewhere/app_db > "$pg/.env"
reject project_db_value "$pg" postgres
echo DATABASE_URL=mysql://owner@global-postgres/app_db > "$pg/.env"
reject project_db_value "$pg" postgres
echo DATABASE_URL=postgres://owner@global-postgres/app_db > "$pg/.env"
echo DB_DATABASE=app_db >> "$pg/.env"
test "$(project_db_value "$pg" postgres)" = app_db
sed -i '/DB_DATABASE/d' "$pg/.env"
runner_home() { echo /nonexistent; }
mail_installed() { return 1; }
bk_dest_s3() { return 1; }
bk_dest_ssh() { return 1; }
bk_prune_local() { touch "$tmpdir/pruned"; }
bk_table_count() { if [ "$1" = postgres ]; then echo 1; else echo 0; fi; }
dbx_dump() { echo 'CREATE TABLE public.test (id int);'; }
if bk_run_inner; then exit 1; fi
run=$(kv_get "$BK_DIR/last_run.txt" RUN)
dir="$BK_LOCAL_DIR/$run"
test "$(kv_get "$BK_DIR/last_run.txt" RESULT)" = failed
test ! -e "$tmpdir/pruned"
test -s "$dir/db-pg-app_db.sql.gz.gpg"
reject bk_check_dump "$dir/db-pg-app_db.sql.gz.gpg" 2
test ! -e "$dir/db-legacy.sql.gz.gpg"
grep -q 'zero tables' "$BK_DIR/last_run.txt"
project_restore_db() { test "$1" = "$pg" && gzip -t "$2"; }
bk_restore_from_run "$run" <<<1
printf 'empty\n' | gzip > "$tmpdir/empty.gz"
reject bk_check_dump "$tmpdir/empty.gz"
printf 'CREATE TABLE test' | gzip | head -c 20 > "$tmpdir/broken.gz"
reject bk_check_dump "$tmpdir/broken.gz"
echo 'USE_DATABASE=no' > "$my/.deploy.env"
BK_LOCAL_DIR="$tmpdir/second"
mkdir -p "$BK_LOCAL_DIR"
if ! bk_run_inner; then exit 1; fi
test -f "$tmpdir/pruned"
test "$(kv_get "$BK_DIR/last_run.txt" RESULT)" = ok
BK_LOCAL_DIR="$tmpdir/third"
mkdir -p "$BK_LOCAL_DIR"
dbx_dump() { echo 'CREATE TABLE public.test (id int);'; return 1; }
reject bk_run_inner
test "$(kv_get "$BK_DIR/last_run.txt" RESULT)" = failed
echo "Backup checks passed"
