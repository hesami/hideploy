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
grep -q 'ghcr.io/sockudo/sockudo:5.3.0@sha256:' "$dir/docker-compose.yml"
grep -q '6001/up' "$dir/docker-compose.yml"
! grep -q 'ports:' "$dir/docker-compose.yml" || exit 1
test "$(stat -c %a "$dir")" = 700
cp "$dir/sockudo.json" "$INFRA_DIR/original"
ws_manage install
cmp "$dir/sockudo.json" "$INFRA_DIR/original"
if ws_manage add <<<alpha; then exit 1; fi
if ws_manage add <<<'../bad'; then exit 1; fi
ws_manage add <<<beta
python3 - "$dir/sockudo.json" <<'PY'
import json, sys
apps = json.load(open(sys.argv[1]))["app_manager"]["array"]["apps"]
assert [a["id"] for a in apps] == ["alpha", "beta"]
for field in ("secret", "key"):
    assert apps[0][field] != apps[1][field]
assert not any(a["policy"]["features"]["enable_client_messages"] for a in apps)
PY
ws_manage remove <<<beta
cmp "$dir/sockudo.json" "$INFRA_DIR/original"
# Simulate the original HiDeploy configuration and verify rollback and migration.
echo 'image: quay.io/soketi/soketi:1.6.1-16-alpine' > "$dir/docker-compose.yml"
echo '{"appManager.array.apps":[{"id":"alpha","key":"key-alpha","secret":"secret-alpha","enabled":true,"enableClientMessages":false}]}' > "$dir/config.json"
ws_up() { grep -q 'quay.io/soketi/' docker-compose.yml; }
if ws_manage install; then exit 1; fi
grep -q 'quay.io/soketi/' "$dir/docker-compose.yml"
test -s "$dir/config.json"
ws_up() { :; }
ws_manage install
test ! -e "$dir/config.json"
python3 - "$dir/sockudo.json" <<'PYTEST'
import json, sys
app, = json.load(open(sys.argv[1]))["app_manager"]["array"]["apps"]
assert (app["id"], app["key"], app["secret"]) == ("alpha", "key-alpha", "secret-alpha")
assert not app["policy"]["features"]["enable_client_messages"]
PYTEST
cp "$dir/sockudo.json" "$INFRA_DIR/original"
ws_up() { cmp -s sockudo.json "$INFRA_DIR/original"; }
if ws_manage add <<<gamma; then exit 1; fi
cmp "$dir/sockudo.json" "$INFRA_DIR/original"
echo "WebSocket tests passed"
