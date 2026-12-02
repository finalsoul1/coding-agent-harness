#!/bin/bash
# usage: devpw.sh sim <udid> | devpw.sh adb <serial> [--unlock]
# 입력값이 화면·명령 인자·대화 기록에 남지 않도록 read -s 로 받고 stdin 으로만 넘긴다.
set -u

usage() {
  echo 'usage: devpw.sh sim <udid> | devpw.sh adb <serial> [--unlock]' >&2
  exit 2
}

[ $# -ge 2 ] && [ $# -le 3 ] || usage
target=$1 id=$2 unlock=0
if [ $# -eq 3 ]; then
  [ "$3" = --unlock ] && [ "$target" = adb ] || usage
  unlock=1
fi

find_axe() {
  if command -v axe >/dev/null 2>&1; then
    command -v axe
    return
  fi
  ls ~/.npm/_npx/*/node_modules/xcodebuildmcp/bundled/axe 2>/dev/null | head -1
}

# 입력받은 뒤에 실패하면 사용자가 다시 입력해야 하므로 도구와 기기를 먼저 확인한다.
case $target in
  sim)
    axe=$(find_axe)
    [ -n "$axe" ] || { echo 'axe not found (AXe CLI 또는 xcodebuildmcp 필요)' >&2; exit 1; }
    ;;
  adb)
    [ "$(adb -s "$id" get-state 2>/dev/null)" = device ] || { echo "adb device not ready: $id" >&2; exit 1; }
    ;;
  *) usage ;;
esac

read -rs -p '비밀번호: ' pw
echo
[ -n "$pw" ] || { echo 'empty input' >&2; exit 1; }

case $target in
  sim)
    export DEVELOPER_DIR=${DEVELOPER_DIR:-$(xcode-select -p)}
    printf '%s' "$pw" | "$axe" type --stdin --udid "$id" || exit 1
    ;;
  adb)
    if [ $unlock = 1 ]; then
      adb -s "$id" shell input keyevent KEYCODE_WAKEUP
      sleep 0.5
      adb -s "$id" shell wm dismiss-keyguard
      sleep 1
    fi
    # 기기 셸이 해석하지 않도록 영숫자 외 문자를 이스케이프한다. input text 는 공백을 %s 로 받는다.
    escaped=$(printf '%s' "$pw" | sed -e 's/[^A-Za-z0-9 ]/\\&/g' -e 's/ /%s/g')
    printf 'input text %s\n' "$escaped" | adb -s "$id" shell || exit 1
    [ $unlock = 1 ] && adb -s "$id" shell input keyevent KEYCODE_ENTER
    ;;
esac

echo "입력 완료 (${#pw}자)"
