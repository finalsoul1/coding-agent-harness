#!/bin/bash
# usage:
#   devpw.sh sim <udid> [--keypad] [--keychain <kind>]
#   devpw.sh adb <serial> [--unlock | --keypad] [--keychain <kind>]
#   devpw.sh set [sim|adb <kind>]
# 입력값이 화면·명령 인자·대화 기록에 남지 않도록 read -s 나 Keychain 에서 변수로만 받고 stdin 으로만 넘긴다.
set -u

service=devpw
kinds='simple-pin otp account-pw device-lock'

usage() {
  cat >&2 <<'EOF'
usage: devpw.sh sim <udid> [--keypad] [--keychain <kind>]
       devpw.sh adb <serial> [--unlock | --keypad] [--keychain <kind>]
       devpw.sh set [sim|adb <kind>]
kind: simple-pin(간편인증번호) | otp | account-pw(계좌 비밀번호) | device-lock(기기 잠금 비밀번호)
EOF
  exit 2
}

valid_kind() {
  case " $kinds " in *" $1 "*) return 0 ;; esac
  echo "unknown kind: $1" >&2
  return 1
}

label() {
  case $1 in sim) printf '시뮬레이터' ;; adb) printf '안드로이드(adb)' ;; esac
  case $2 in
    simple-pin) printf ' 간편인증번호(앱 로그인 PIN)' ;;
    otp) printf ' OTP 번호' ;;
    account-pw) printf ' 계좌 비밀번호(주문·이체 때 입력)' ;;
    device-lock) printf ' 기기 잠금 비밀번호' ;;
  esac
}

# security 의 -w 를 마지막에 두면 값을 프롬프트로 받아서 명령 인자에 남지 않는다.
set_one() {
  echo "$(label "$1" "$2") 값을 입력하세요. 글자는 보이지 않고, 확인을 위해 두 번 묻습니다."
  security add-generic-password -U -s "$service" -a "$1/$2" -w && echo "저장 완료: $(label "$1" "$2")"
}

if [ "${1:-}" = set ]; then
  if [ $# -eq 1 ]; then
    for t in sim adb; do
      for k in $kinds; do
        read -r -p "$(label "$t" "$k") 을 저장할까요? [y/N] " yn
        [ "$yn" = y ] && set_one "$t" "$k"
      done
    done
    exit 0
  fi
  [ $# -eq 3 ] || usage
  case $2 in sim|adb) ;; *) usage ;; esac
  valid_kind "$3" || exit 2
  set_one "$2" "$3"
  exit
fi

[ $# -ge 2 ] || usage
target=$1 id=$2 unlock=0 keypad=0 kind=
shift 2
while [ $# -gt 0 ]; do
  case $1 in
    --unlock) [ "$target" = adb ] || usage; unlock=1; shift ;;
    --keypad) keypad=1; shift ;;
    --keychain) [ $# -ge 2 ] || usage; kind=$2; shift 2 ;;
    *) usage ;;
  esac
done
[ -z "$kind" ] || valid_kind "$kind" || exit 2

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

if [ -n "$kind" ]; then
  pw=$(security find-generic-password -s "$service" -a "$target/$kind" -w 2>/dev/null) || {
    echo "Keychain 에 $target/$kind 가 없음. 'devpw.sh set $target $kind' 로 먼저 저장" >&2
    exit 1
  }
else
  read -rs -p '비밀번호: ' pw
  echo
fi
[ -n "$pw" ] || { echo 'empty input' >&2; exit 1; }

case $target in
  sim)
    export DEVELOPER_DIR=${DEVELOPER_DIR:-$(xcode-select -p)}
    if [ $keypad = 1 ]; then
      printf '%s' "$pw" | python3 "$(dirname "$0")/keypad_tap.py" sim "$axe" "$id" || exit 1
    else
      printf '%s' "$pw" | "$axe" type --stdin --udid "$id" || exit 1
    fi
    ;;
  adb)
    if [ $keypad = 1 ]; then
      printf '%s' "$pw" | python3 "$(dirname "$0")/keypad_tap.py" adb "$id" || exit 1
      echo "입력 완료 (${#pw}자)"
      exit 0
    fi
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
