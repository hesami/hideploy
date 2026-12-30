#!/usr/bin/env bash
set -e
source "$(dirname "$0")/../hideploy.sh"
t=$(mktemp -d)
trap 'rm -rf -- "$t"' EXIT
reject() { if "$@"; then echo "unexpected success: $1"; exit 1; fi; }
egress_valid generativelanguage.googleapis.com
for name in 'a.com:443' '*.example.com' 'a..example.com' 'a.com;' '127.0.0.1' '../evil'; do reject egress_valid "$name"; done
reject egress_manage apply demo demo_private a.example.com a.example.com
reject egress_manage list '../test'
PROJECTS_DIR="$t/projects"
INFRA_DIR="$t/infra"
BK_DIR="$INFRA_DIR/backup"
docker() { echo occupied; }
reject dr_clean_host
mkdir -p "$t/etc/dualpath" "$t/app"
echo 'DATABASE_URL="postgresql://owner:p%40ss@global-postgres:5432/app_db"' >"$t/app/.env"
test "$(dr_password "$t/app")" = 'p@ss'
echo '{"ROLE":"iran","LOCAL_IP":"1.1.1.1","REMOTE_IP":"8.8.8.8"}' >"$t/etc/dualpath/config"
printf 'local_addrs = 1.1.1.1\nremote_addrs = 8.8.8.8\n' >"$t/etc/dualpath/dualpath.conf"
echo '{"uids":[789]}' >"$t/etc/dualpath/worker.json"
echo '{"789":"root"}' >"$t/accounts.json"
dr_tunnel_plan "$t" 8.8.8.8 1.1.1.1
grep -q '^local_addrs = 8.8.8.8$' "$t/etc/dualpath/dualpath.conf"
grep -Fq '"uids": [0]' "$t/etc/dualpath/worker.json"
reject dr_tunnel_plan "$t" 127.0.0.1 8.8.8.8
mkdir "$t/input"
ln -s /etc/passwd "$t/input/bad"
tar -C "$t/input" -czf "$t/bad.tar.gz" .
reject dr_extract "$t/bad.tar.gz" "$t/out" 2>/dev/null
test ! -L "$t/out/bad"
echo 'Recovery and egress checks passed'
