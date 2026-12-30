# MR/PR 생성 감지를 mr-review-gate.sh 와 mr-post-create.sh 가 함께 쓰도록 한 곳에 둔다.
# 사본을 따로 두었을 때 한쪽만 고쳐져, 실제로 쓰는 glab api POST 를 놓친 훅이 생겼다.
# 두 훅은 모든 Bash 호출마다 실행되므로, MR 과 무관한 입력은 jq 등 외부 프로세스를
# 띄우기 전에 bash 내장 비교로 끝낸다. 프로세스를 여러 번 띄우던 때 10초 timeout 에
# 걸려 게이트가 검사 없이 통과한 기록이 있다.

# read 는 파이프에서 1바이트씩 읽어 큰 tool_response 에서 cat 보다 훨씬 느리다.
mr_read_input() {
  MR_INPUT=$(cat)
}

# 원본 JSON 에 맞추므로 명령 안의 탭·줄바꿈은 \t·\n 으로 이스케이프돼 있다.
mr_maybe_create() {
  local sep='([[:space:]]|\\[tnr])+'
  [[ $MR_INPUT =~ create_merge_request|create_pull_request|merge_requests|/pulls|(glab|gh)${sep}(mr|pr)${sep}create ]]
}

mr_detect_create() {
  MR_TOOL=$(printf '%s' "$MR_INPUT" | jq -r '.tool_name // empty')
  MR_CMD=
  case "$MR_TOOL" in
    mcp__gitlab__create_merge_request|mcp__github__create_pull_request) return 0 ;;
    Bash) ;;
    *) return 1 ;;
  esac
  MR_CMD=$(printf '%s' "$MR_INPUT" | jq -r '.tool_input.command // ""')
  if ! printf '%s' "$MR_CMD" | grep -Eq '(glab[[:space:]]+mr|gh[[:space:]]+pr)[[:space:]]+create'; then
    printf '%s' "$MR_CMD" | grep -Eq '(glab[[:space:]]+api|curl)[[:space:]].*merge_requests([?"'"'"'[:space:]]|$)|gh[[:space:]]+api[[:space:]].*/pulls([?"'"'"'[:space:]]|$)' || return 1
    local method
    method=$(printf '%s' "$MR_CMD" | sed -nE 's/.*(-X|--method|--request)[[:space:]=]*["'"'"']?([A-Za-z]+).*/\2/p' | tr '[:lower:]' '[:upper:]')
    if [ -z "$method" ]; then
      printf '%s' "$MR_CMD" | grep -Eq '[[:space:]](-f|-F|--field|--raw-field|--input|-d|--data[a-z-]*|--form|--json)([[:space:]=]|$)' && method=POST
    fi
    [ "$method" = POST ] || return 1
  fi
  printf '%s' "$MR_CMD" | grep -Eq '(^|[[:space:]])--?h(elp)?([[:space:]]|$)' && return 1
  return 0
}

# 생성 실패 응답에는 URL 이 없으므로 빈 문자열을 출력한다.
# JSON 응답은 description 이 web_url 보다 앞에 오므로, 본문 속 다른 MR 링크를 잡지 않게
# web_url/html_url 키를 먼저 찾는다.
mr_created_url() {
  local resp pat url
  resp=$(printf '%s' "$MR_INPUT" | jq -r '.tool_response // empty | if type == "string" then . else tojson end')
  pat='https://[^"[:space:]\\]+(/-/merge_requests|/pull)/[0-9]+'
  url=$(printf '%s' "$resp" | grep -oE "(web_url|html_url)\\\\?\"[[:space:]]*:[[:space:]]*\\\\?\"$pat" | grep -oE "$pat" | head -1)
  printf '%s' "${url:-$(printf '%s' "$resp" | grep -oE "$pat" | head -1)}"
}
