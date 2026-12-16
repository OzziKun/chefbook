#!/usr/bin/env bash
# Installs RTK (Rust Token Killer) into ~/.local/bin. Idempotent, checksum-verified.
set -euo pipefail
VER="${RTK_VERSION:-v1.3.0}"
BIN="$HOME/.local/bin/rtk"
if [ -x "$BIN" ] && "$BIN" --version | grep -q "${VER#v}"; then echo "rtk ${VER} already installed"; exit 0; fi
case "$(uname -m)" in x86_64) A=x86_64;; aarch64|arm64) A=aarch64;; *) echo "unsupported arch"; exit 1;; esac
ASSET="rtk-${A}-unknown-linux-musl.tar.gz"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
URL="https://github.com/rtk-ai/rtk/releases/download/${VER}"
curl -fsSL "$URL/$ASSET" -o "$TMP/$ASSET"
curl -fsSL "$URL/checksums.txt" -o "$TMP/checksums.txt"
(cd "$TMP" && awk -v a="$ASSET" '$2 == a || $2 == "*"a { print; found=1; exit } END { exit !found }' checksums.txt | sha256sum -c -)
tar xzf "$TMP/$ASSET" -C "$TMP"
mkdir -p "$(dirname "$BIN")"; install -m755 "$TMP/rtk" "$BIN"
"$BIN" --version
