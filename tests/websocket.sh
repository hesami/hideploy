#!/usr/bin/env bash
set -e
source "$(dirname "$0")/../hideploy.sh"
INFRA_DIR=$(mktemp -d)
trap 'rm -rf "$INFRA_DIR"' EXIT
NGINX_DIR="$INFRA_DIR/nginx"
PROJECTS_DIR="$INFRA_DIR/projects"
mkdir -p "$NGINX_DIR/conf.d"
docker_ready() { :; }
net_exists() { :; }
docker() { :; }
container_running() { :; }
nginx_test_reload() { :; }
confirm() { :; }
ssl_setup() { apply_vhost "$1" "$2" https "$3"; }
ws_manage install <<<'ws.example.org
alpha'
dir="$INFRA_DIR/websocket"
host="$NGINX_DIR/conf.d/ws.example.org.conf"
grep -q 'proxy_set_header Upgrade' "$host"
grep -q 'location / { return 404; }' "$host"
grep -q 'location ~ \^/app/' "$host"
! grep -q 'ports:' "$dir/docker-compose.yml" || exit 1
test "$(stat -c %a "$dir")" = 700
cp "$dir/config.json" "$INFRA_DIR/original"
ws_manage install
cmp "$dir/config.json" "$INFRA_DIR/original"
if ws_manage add <<<alpha; then exit 1; fi
if ws_manage add <<<'../bad'; then exit 1; fi
ws_manage add <<<beta
python3 - "$dir/config.json" <<'PY'
import json, sys
apps = json.load(open(sys.argv[1]))["appManager.array.apps"]
assert [a["id"] for a in apps] == ["alpha", "beta"]
for field in ("secret", "key"):
    assert apps[0][field] != apps[1][field]
assert not any(a["enableClientMessages"] for a in apps)
PY
ws_manage remove <<<beta
cmp "$dir/config.json" "$INFRA_DIR/original"
ws_up() { return 1; }
if ws_manage add <<<gamma; then exit 1; fi
cmp "$dir/config.json" "$INFRA_DIR/original"
echo "WebSocket tests passed"
