#!/usr/bin/env bash
set -e
source "$(dirname "$0")/../hideploy.sh"
INFRA_DIR=$(mktemp -d)
trap 'rm -rf "$INFRA_DIR"' EXIT
NGINX_DIR="$INFRA_DIR/nginx"
mkdir -p "$NGINX_DIR/conf.d" "$NGINX_DIR/letsencrypt/live/hooks.example.org"
echo dummy > "$NGINX_DIR/letsencrypt/live/hooks.example.org/fullchain.pem"
dualpath() { echo hooks-managed; }
relay_socket() { :; }
docker() { :; }
curl() { :; }
nginx_test_reload() { :; }
install_shared_nginx() { :; }
refresh_schedules() { :; }
if webhook_relay origin 'localhost:80;bad'; then exit 1; fi
if webhook_relay origin service:65536; then exit 1; fi
webhook_relay origin app:3000
dir="$INFRA_DIR/webhook-relay"
grep -q '127.0.0.1:19445:8080' "$dir/compose.yaml"
if grep -q telegram "$dir/relay.conf"; then exit 1; fi
rm "$dir/relay.conf"
step_nginx_install
grep -Fq 'set $backend http://app:3000;' "$dir/relay.conf"
webhook_relay origin app:3000 with-telegram mcp.example.org
webhook_relay restore
grep -Fq 'server_name mcp.example.org;' "$dir/relay.conf"
grep -Fq 'location = /api/telegram/webhook' "$dir/relay.conf"
rm "$dir/settings"
conf="$NGINX_DIR/conf.d/hooks.example.org.conf"
echo unrelated > "$conf"
if webhook_relay edge hooks.example.org; then exit 1; fi
grep -qx unrelated "$conf"
rm "$conf"
webhook_relay edge hooks.example.org with-telegram
grep -Fq 'location = /api/telegram/webhook' "$conf"
grep -Fq 'if ($request_method != POST)' "$conf"
grep -Fq 'proxy_pass http://unix:' "$conf"
mkdir -p "$NGINX_DIR/letsencrypt/live/mcp.example.org"
echo dummy > "$NGINX_DIR/letsencrypt/live/mcp.example.org/fullchain.pem"
webhook_relay edge hooks.example.org with-telegram mcp.example.org
webhook_relay restore
mcpconf="$NGINX_DIR/conf.d/mcp.example.org.conf"
grep -Fq 'api/mcp/oauth/token' "$mcpconf"
grep -Fq 'proxy_set_header Cookie "";' "$mcpconf"
if grep -Eq 'telegram|webhooks|oauth/authorize' "$mcpconf" || grep -q 'api/mcp' "$conf"; then exit 1; fi
if webhook_relay edge hooks.example.org with-telegram hooks.example.org; then exit 1; fi
nginx_test_reload() { return 1; }
if webhook_relay edge hooks.example.org; then exit 1; fi
grep -Fq 'location = /api/telegram/webhook' "$conf"
echo 'Relay restore and rollback checks passed'
