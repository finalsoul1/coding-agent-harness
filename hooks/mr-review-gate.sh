#!/usr/bin/env bash
# PreToolUse hook: MR/PR 을 만들기 전에 독립 리뷰를 한 번 거치게 한다.
# 통과 기록은 커밋이 아니라 브랜치 단위다. 커밋 단위면 리뷰 지적을 고쳐 커밋할 때마다
# 기록이 무효가 돼 리뷰가 끝없이 반복된다.
# 기록은 git-dir 안에 두어 작업 트리를 더럽히지 않고, 워크트리를 지우면 같이 사라진다.
# 리뷰는 mr-independent-review.sh 가 구현 세션과 분리된 프로세스로 실행한다.
# 개발 중 매번이 아니라 MR 직전에 거는 이유는 diff 가 다 모여 리뷰 범위가 분명하고,
# 동료나 사용량 한도가 있는 AI 리뷰가 보기 전에 고칠 수 있어서다.
# 주석 검토도 편집마다 하지 않고 여기서 한다. 편집 단위로는 Bash 편집, 줄 끝 주석,
# 코드가 바뀌어 낡은 기존 주석을 볼 수 없어 MR 단계에서 다시 지적이 나왔다.
# 저장소마다 다른 MR 작성 스킬은 팀 공유 파일이라 고치지 않고, 이 훅으로 공통 적용한다.
# 잡지 못하는 경우: UI 로 만든 MR/PR, 생성 뒤 추가 push, hook 이 없는 Codex,
# 상대경로 cd 를 여러 번 이은 명령(마지막 cd 만 읽어 위치를 놓치면 검사 없이 통과한다).

# 링크 설치를 다시 하지 않은 기기에서도 동작하도록, 링크가 없으면 원본 위치에서 찾는다.
. "$HOME/.claude/hooks/mr-detect.sh" 2>/dev/null ||
  . "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/mr-detect.sh" || exit 0
mr_read_input
mr_maybe_create || exit 0
command -v jq >/dev/null 2>&1 || exit 0
mr_detect_create || exit 0

cwd=$(printf '%s' "$MR_INPUT" | jq -r '.cwd // empty')
cwd=${cwd:-$PWD}
branch=

case "$MR_TOOL" in
  mcp__gitlab__create_merge_request)
    branch=$(printf '%s' "$MR_INPUT" | jq -r '.tool_input.source_branch // empty') ;;
  mcp__github__create_pull_request)
    branch=$(printf '%s' "$MR_INPUT" | jq -r '.tool_input.head // empty') ;;
  Bash)
    printf '%s' "$MR_CMD" | grep -Eq '(glab[[:space:]]+mr|gh[[:space:]]+pr)[[:space:]]+create' ||
      # remove_source_branch=true 를 source_branch 로 읽으면 브랜치가 true 가 된다.
      branch=$(printf '%s\n' "$MR_CMD" | grep -oE '(^|[^_[:alnum:]])source_branch[="'"'"':[:space:]]+[^"'"'"'[:space:],}&]+' | tail -1 | sed -E 's/.*source_branch[="'"'"':[:space:]]+//')
    case "$branch" in *'$'*) branch= ;; esac
    # payload 의 cwd 는 명령 실행 전 위치라 "cd <워크트리> && glab mr create" 를 놓친다.
    pre=$(printf '%s' "$MR_CMD" | sed -E 's/(glab|gh|curl)[[:space:]].*//')
    d=$(printf '%s' "$pre" | sed -nE 's/^(.*[;&|[:space:]])?cd[[:space:]]+("[^"]+"|'"'"'[^'"'"']+'"'"'|[^[:space:];&|]+).*/\2/p' | tr -d "\"'")
    case "$d" in
      '') ;;
      '~'*) cwd="$HOME${d#\~}" ;;
      /*) cwd=$d ;;
      *) cwd="$cwd/$d" ;;
    esac
    ;;
esac

gitdir=$(git -C "$cwd" rev-parse --absolute-git-dir 2>/dev/null) || exit 0
branch=${branch:-$(git -C "$cwd" branch --show-current 2>/dev/null)}
[ -n "$branch" ] || exit 0

marker="$gitdir/agent-review/$(printf '%s' "$branch" | sed 's#/#__#g')"
[ -f "$marker" ] && exit 0

review="$HOME/.claude/hooks/mr-independent-review.sh"
printf -v msg '%s 브랜치는 아직 MR/PR 전 리뷰를 거치지 않았다. 생성 전에 다음을 한다.\n1. 이 저장소(워크트리) 안에서 bash "%s" <대상 브랜치> 를 Bash 도구의 run_in_background 로 실행하고 완료 알림을 기다린다. 리뷰어 2명이 별도 claude -p 프로세스로 돌아 몇 분 걸린다. 리뷰 기준과 프롬프트는 스크립트에 고정돼 있으니, 서브에이전트로 대신 리뷰하거나 변경 설명을 따로 전달하지 않는다. 스크립트가 실패하면 출력과 로그 경로를 사용자에게 보고하고 멈춘다.\n2. 출력된 지적을 코드에서 검증해 타당한 것만 고치고 커밋한다. 고치지 않은 지적은 이유와 함께 사용자에게 보고한다.\n3. MR/PR 생성을 다시 호출한다. 통과 기록은 스크립트가 남긴다.\n사용자가 리뷰를 건너뛰라고 명시한 경우에만 1~2 를 생략하고, 그때는 mkdir -p "%s" && touch "%s" 로 기록한다.' \
  "$branch" "$review" "$(dirname "$marker")" "$marker"

jq -n --arg r "$msg" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
exit 0
