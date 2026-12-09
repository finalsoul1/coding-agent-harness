#!/bin/bash
# usage: notify.sh <title> <body>
set -u

if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
  echo 'usage: notify.sh <title> <body>' >&2
  exit 2
fi
title=$1 body=$2

if [ "$(uname)" = Darwin ]; then
  # Paseo 앱은 턴 종료 · 권한 요청 때 누르면 에이전트가 열리는 알림을 직접 띄운다.
  # osascript 알림은 클릭 대상을 정할 수 없어 같은 내용이 두 번 오기만 하므로 Paseo 에이전트에서는 띄우지 않는다.
  if [ -n "${PASEO_AGENT_ID:-}" ]; then
    echo 'mac: skipped (Paseo app notifies)'
  elif osascript -e 'on run argv
display notification (item 2 of argv) with title (item 1 of argv) sound name "default"
end run' "$title" "$body"; then
    echo 'mac: shown'
  else
    echo 'mac: failed'
  fi
fi

paseo_home=${PASEO_HOME:-$HOME/.paseo}
tokens_file=$paseo_home/push-tokens.json
if [ -z "${PASEO_AGENT_ID:-}" ]; then
  echo 'phone: skipped (not a Paseo agent)'
  exit 0
fi
if [ ! -r "$tokens_file" ] || [ ! -r "$paseo_home/server-id" ]; then
  echo "phone: failed (missing $tokens_file or server-id)"
  exit 1
fi

# Paseo daemon 은 Mac 에 3분 안의 입력(마우스 포함)이 있으면 폰 푸시를 생략한다.
# 그래서 daemon 이 등록해 둔 Expo 토큰으로 직접 보낸다. push-tokens.json 은 공개 API 가 아니다.
payload=$(python3 - "$tokens_file" "$paseo_home/server-id" "$title" "$body" <<'PY'
import json, os, sys, time
from datetime import datetime

tokens_file, server_id_file, title, body = sys.argv[1:5]
now = time.time()
tokens = []
for entry in json.load(open(tokens_file)).get("subscriptions", []):
    expires = datetime.fromisoformat(entry["expiresAt"].replace("Z", "+00:00")).timestamp()
    prefs = entry.get("preferences")
    if expires > now and (prefs is None or prefs.get("enabled", True)):
        tokens.append(entry["token"])
data = {
    "serverId": open(server_id_file).read().strip(),
    "workspaceId": os.environ.get("PASEO_WORKSPACE_ID"),
    "agentId": os.environ["PASEO_AGENT_ID"],
    "reason": "permission",
}
print(json.dumps([
    {"to": t, "title": title, "body": body, "data": data, "sound": "default", "priority": "high"}
    for t in tokens
]))
PY
) || { echo 'phone: failed (token file format)'; exit 1; }

if [ "$payload" = '[]' ]; then
  echo 'phone: skipped (no active push token)'
  exit 0
fi

response=$(printf '%s' "$payload" | curl -sS --max-time 15 \
  -H 'Content-Type: application/json' -H 'Accept: application/json' \
  --data-binary @- https://exp.host/--/api/v2/push/send) || { echo 'phone: failed (network)'; exit 1; }

printf '%s' "$response" | python3 -c '
import json, sys
raw = sys.stdin.read()
try:
    result = json.loads(raw)
except ValueError:
    print("phone: failed (non-JSON response: " + raw[:200] + ")")
    sys.exit(1)
tickets = result.get("data") or []
if isinstance(tickets, dict):
    tickets = [tickets]
bad = [t.get("message", "") for t in tickets if t.get("status") != "ok"]
bad += [e.get("message", "") for e in result.get("errors") or []]
if bad or not tickets:
    print("phone: failed (" + "; ".join(bad) + ")")
    sys.exit(1)
print("phone: sent to %d device(s)" % len(tickets))
'
