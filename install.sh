#!/usr/bin/env bash
# =============================================================================
# HiDeploy installer
#   curl -fsSL https://raw.githubusercontent.com/hesami/hideploy/main/install.sh | sudo bash
#
# Downloads hideploy.sh, verifies it, and installs it as /usr/local/bin/hideploy.
# It never touches your projects, containers or databases, so it is safe to
# re-run at any time to update.
#
# Optional environment variables:
#   HIDEPLOY_REPO   GitHub repository (default: hesami/hideploy)
#   HIDEPLOY_REF    branch or tag to install (default: latest GitHub release)
# =============================================================================
set -euo pipefail

REPO="${HIDEPLOY_REPO:-hesami/hideploy}"
REF="${HIDEPLOY_REF:-}"
BIN_PATH="/usr/local/bin/hideploy"

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
    echo "Please run as root:  curl -fsSL <url> | sudo bash" >&2
    exit 1
fi

if [ -r /etc/os-release ] && ! grep -qiE 'ubuntu|debian' /etc/os-release; then
    echo "Warning: HiDeploy is designed for Ubuntu/Debian. Other systems are not supported." >&2
fi

version_of() { grep -m1 '^HIDEPLOY_VERSION=' "$1" 2>/dev/null | cut -d'"' -f2 || true; }

if [ -z "$REF" ]; then
    # GitHub redirects /releases/latest to the published release's tag.
    release_url="$(curl -fsS --retry 3 --connect-timeout 15 -o /dev/null -w '%{redirect_url}' "https://github.com/$REPO/releases/latest")" || release_url=""
    if [[ ! "$release_url" =~ /releases/tag/(v?[0-9]+\.[0-9]+\.[0-9]+)$ ]]; then
        echo "Could not resolve the latest HiDeploy release. Retry or set HIDEPLOY_REF to a specific tag. Nothing was changed." >&2
        exit 1
    fi
    REF="${BASH_REMATCH[1]}"
fi
if [[ "$REF" =~ ^v?([0-9]+\.[0-9]+\.[0-9]+)$ ]]; then
    version="${BASH_REMATCH[1]}"
elif [[ "$REF" =~ ^[A-Za-z0-9._/-]+$ ]]; then
    version="$REF"
else
    echo "Invalid HiDeploy reference. Nothing was changed." >&2
    exit 1
fi
URL="https://raw.githubusercontent.com/${REPO}/${REF}/hideploy.sh"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

echo "Downloading HiDeploy (${REPO}@${REF})..."
if ! curl -fsSL --retry 3 --connect-timeout 15 "$URL" -o "$tmp"; then
    echo "Download failed. Your existing installation (if any) was not changed." >&2
    exit 1
fi

# Verify before replacing anything: must be a non-empty bash script with valid syntax
if [ ! -s "$tmp" ] || ! head -n1 "$tmp" | grep -q '^#!/usr/bin/env bash'; then
    echo "The downloaded file is not a HiDeploy script. Nothing was changed." >&2
    exit 1
fi
# Stamp the downloaded copy only. Older releases may contain a stale version.
sed -i "s|^HIDEPLOY_VERSION=.*|HIDEPLOY_VERSION=\"$version\"|" "$tmp"
if [ "$(version_of "$tmp")" != "$version" ]; then
    echo "Missing HiDeploy version marker. Nothing was changed." >&2
    exit 1
fi
if ! bash -n "$tmp"; then
    echo "The downloaded script has a syntax error. Nothing was changed." >&2
    exit 1
fi

old="$(version_of "$BIN_PATH")"
new="$(version_of "$tmp")"

install -m 755 "$tmp" "$BIN_PATH"

if [ -n "$old" ] && [ "$old" != "$new" ]; then
    echo "HiDeploy updated: ${old} -> ${new:-unknown}"
elif [ -n "$old" ]; then
    echo "HiDeploy $new reinstalled."
else
    echo "HiDeploy ${new:-unknown} installed successfully!"
fi
echo "Run it with:  sudo hideploy"
