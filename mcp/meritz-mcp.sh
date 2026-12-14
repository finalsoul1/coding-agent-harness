#!/usr/bin/env sh
set -eu

BIN="${MERITZ_MCP_BIN:-$HOME/.local/bin/meritz-mcp}"
if [ ! -x "$BIN" ]; then
  echo "meritz-mcp 실행 파일이 없습니다: $BIN" >&2
  echo "https://github.com/meritz-securities/open-api-mcp/releases/latest 에서 내려받아 설치하세요." >&2
  exit 1
fi

SERVICE="${MERITZ_KEYCHAIN_SERVICE:-autotrader}"
if [ -z "${MERITZ_APP_KEY:-}" ]; then
  MERITZ_APP_KEY="$(/usr/bin/security find-generic-password -s "$SERVICE" -a meritz-app-key -w)"
fi
if [ -z "${MERITZ_APP_SECRET:-}" ]; then
  MERITZ_APP_SECRET="$(/usr/bin/security find-generic-password -s "$SERVICE" -a meritz-app-secret -w)"
fi

export MERITZ_APP_KEY MERITZ_APP_SECRET
export MERITZ_READ_ONLY="${MERITZ_READ_ONLY:-1}"

exec "$BIN" "$@"
