#!/usr/bin/env bash
# PreToolUse hook: MR/PR 을 만들기 전에 리뷰 서브에이전트를 한 번 거치게 한다.
# 통과 기록은 커밋이 아니라 브랜치 단위다. 커밋 단위면 리뷰 지적을 고쳐 커밋할 때마다
# 기록이 무효가 돼 리뷰가 끝없이 반복된다.
# 기록은 git-dir 안에 두어 작업 트리를 더럽히지 않고, 워크트리를 지우면 같이 사라진다.
# 개발 중 매번이 아니라 MR 직전에 거는 이유는 diff 가 다 모여 리뷰 범위가 분명하고,
# 동료나 사용량 한도가 있는 AI 리뷰가 보기 전에 고칠 수 있어서다.
# 주석 검토도 편집마다 하지 않고 여기서 한다. 편집 단위로는 Bash 편집, 줄 끝 주석,
# 코드가 바뀌어 낡은 기존 주석을 볼 수 없어 MR 단계에서 다시 지적이 나왔다.
# 저장소마다 다른 MR 작성 스킬은 팀 공유 파일이라 고치지 않고, 이 훅으로 공통 적용한다.
# 잡지 못하는 경우: UI 로 만든 MR/PR, 생성 뒤 추가 push, hook 이 없는 Codex,
# 상대경로 cd 를 여러 번 이은 명령(마지막 cd 만 읽어 위치를 놓치면 검사 없이 통과한다).

command -v jq >/dev/null 2>&1 || exit 0

input=$(cat)
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
cwd=${cwd:-$PWD}
branch=

case "$tool" in
  mcp__gitlab__create_merge_request)
    branch=$(printf '%s' "$input" | jq -r '.tool_input.source_branch // empty') ;;
  mcp__github__create_pull_request)
    branch=$(printf '%s' "$input" | jq -r '.tool_input.head // empty') ;;
  Bash)
    cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // ""')
    if ! printf '%s' "$cmd" | grep -Eq '(glab[[:space:]]+mr|gh[[:space:]]+pr)[[:space:]]+create'; then
      printf '%s' "$cmd" | grep -Eq '(glab[[:space:]]+api|curl)[[:space:]].*merge_requests([?"'"'"'[:space:]]|$)|gh[[:space:]]+api[[:space:]].*/pulls([?"'"'"'[:space:]]|$)' || exit 0
      method=$(printf '%s' "$cmd" | sed -nE 's/.*(-X|--method|--request)[[:space:]=]*["'"'"']?([A-Za-z]+).*/\2/p' | tr '[:lower:]' '[:upper:]')
      if [ -z "$method" ]; then
        printf '%s' "$cmd" | grep -Eq '[[:space:]](-f|-F|--field|--raw-field|--input|-d|--data[a-z-]*|--form|--json)([[:space:]=]|$)' && method=POST
      fi
      [ "$method" = POST ] || exit 0
      branch=$(printf '%s' "$cmd" | sed -nE 's/.*source_branch[="'"'"':[:space:]]+([^"'"'"'[:space:],}&]+).*/\1/p')
    fi
    printf '%s' "$cmd" | grep -Eq '(^|[[:space:]])--?h(elp)?([[:space:]]|$)' && exit 0
    # payload 의 cwd 는 명령 실행 전 위치라 "cd <워크트리> && glab mr create" 를 놓친다.
    pre=$(printf '%s' "$cmd" | sed -E 's/(glab|gh|curl)[[:space:]].*//')
    d=$(printf '%s' "$pre" | sed -nE 's/^(.*[;&|[:space:]])?cd[[:space:]]+("[^"]+"|'"'"'[^'"'"']+'"'"'|[^[:space:];&|]+).*/\2/p' | tr -d "\"'")
    case "$d" in
      '') ;;
      '~'*) cwd="$HOME${d#\~}" ;;
      /*) cwd=$d ;;
      *) cwd="$cwd/$d" ;;
    esac
    ;;
  *) exit 0 ;;
esac

gitdir=$(git -C "$cwd" rev-parse --absolute-git-dir 2>/dev/null) || exit 0
branch=${branch:-$(git -C "$cwd" branch --show-current 2>/dev/null)}
[ -n "$branch" ] || exit 0

marker="$gitdir/agent-review/$(printf '%s' "$branch" | sed 's#/#__#g')"
[ -f "$marker" ] && exit 0

root=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)
skill="$root/.claude/skills/code-review/SKILL.md"
if [ -f "$skill" ]; then
  criteria="리뷰 기준은 저장소 스킬($skill)을 따르게 한다."
else
  criteria="리뷰 기준은 정확성 버그, 보안, 기존 동작 회귀, 저장소 규칙(CLAUDE.md/AGENTS.md) 위반이다."
fi
slop="$HOME/.claude/skills/slop-review/SKILL.md"
[ -f "$slop" ] && criteria="$criteria 슬롭 기준은 $slop 를 읽고 따르게 한다."

printf -v msg '%s 브랜치는 아직 MR/PR 전 리뷰를 거치지 않았다. 생성 전에 다음을 한다.\n1. Agent 도구로 리뷰 서브에이전트를 띄워 base 브랜치 대비 이 브랜치의 diff 를 리뷰하게 한다. %s diff 밖 사이드이펙트도 보게 한다. 변경한 export·props·타입·상수·전역 스타일·설정의 사용처를 grep 으로 찾아 diff 밖 동작이 바뀌는지 확인하고, 확인한 사용처 목록을 보고에 포함하게 한다. 주석도 함께 보게 한다. diff 가 추가·변경한 주석과 바뀐 코드 주변의 기존 주석을 확장자·위치(줄 끝 주석 포함)와 관계없이 "왜만 남긴다" 규칙으로 보고, 코드를 반복하거나 바뀐 코드와 맞지 않거나 역할 설명·핸드오프·TODO 인 주석을 지적한다. 서브에이전트는 코드를 고치지 않고 지적만 보고한다.\n2. 지적을 검토해 타당한 것만 고친다. 고치지 않은 지적은 이유와 함께 사용자에게 보고한다.\n3. mkdir -p "%s" && touch "%s" 로 통과를 기록하고 MR/PR 생성을 다시 호출한다.\n사용자가 리뷰를 건너뛰라고 명시한 경우에만 1~2 를 생략한다.' \
  "$branch" "$criteria" "$(dirname "$marker")" "$marker"

jq -n --arg r "$msg" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
exit 0
