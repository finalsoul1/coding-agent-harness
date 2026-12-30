#!/usr/bin/env bash
# MR/PR 직전 리뷰를 구현 세션과 분리된 claude -p 프로세스로 실행한다. mr-review-gate.sh 가 부른다.
# 서브에이전트로 리뷰하면 구현한 에이전트가 프롬프트를 쓰므로 작성 의도가 섞이고, 리뷰어는
# 그 설명을 기준으로 코드를 읽게 된다. 프롬프트를 여기 고정해 구현 세션이 넘기는 값을
# base 브랜치 하나로 제한한다. 통과 기록도 이 스크립트만 남겨, 다른 방식으로 한 리뷰로는
# 게이트를 통과하지 않게 한다.
# 리뷰어를 정확성과 슬롭·주석 두 명으로 나누는 이유는, 한 리뷰어에게 모든 관점을 맡기면
# 관점마다 덜 깊게 보기 때문이다.
# 사용법: 저장소나 워크트리 안에서 mr-independent-review.sh <대상 브랜치>

set -u

base=${1:-}
[ -n "$base" ] || { echo "사용법: $0 <대상 브랜치>" >&2; exit 2; }
command -v claude >/dev/null 2>&1 || { echo "claude CLI 를 찾을 수 없다" >&2; exit 2; }

root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "git 저장소 안에서 실행해야 한다" >&2; exit 2; }
gitdir=$(git rev-parse --absolute-git-dir)
branch=$(git branch --show-current)
[ -n "$branch" ] || { echo "detached HEAD 에서는 실행할 수 없다" >&2; exit 2; }

if git rev-parse -q --verify "origin/$base" >/dev/null; then
  base_ref="origin/$base"
elif git rev-parse -q --verify "$base" >/dev/null; then
  base_ref=$base
else
  echo "대상 브랜치 $base 를 찾을 수 없다" >&2; exit 2
fi
mb=$(git merge-base "$base_ref" HEAD) || exit 2
[ -n "$(git diff --name-only "$mb" HEAD)" ] || { echo "$base_ref 대비 커밋된 변경이 없다" >&2; exit 2; }
[ -n "$(git status --porcelain)" ] && echo "주의: 커밋하지 않은 변경은 리뷰 범위에 들어가지 않는다." >&2

dir="$gitdir/agent-review"
key=$(printf '%s' "$branch" | sed 's#/#__#g')
mkdir -p "$dir"

review_skill="$root/.claude/skills/code-review/SKILL.md"
if [ -f "$review_skill" ]; then
  correctness="리뷰 기준은 저장소 스킬 $review_skill 을 읽고 따른다."
else
  correctness="리뷰 기준은 정확성 버그, 보안, 기존 동작 회귀, 저장소 규칙(CLAUDE.md/AGENTS.md) 위반이다."
fi
slop_skill="$HOME/.claude/skills/slop-review/SKILL.md"
slop="슬롭은 동작은 하지만 코드와 유지보수 비용만 늘리는 코드(중복 구현, 죽은 코드, 리팩터링 잔재, 불필요한 추상화)다."
[ -f "$slop_skill" ] && slop="슬롭 기준은 $slop_skill 을 읽고 따른다."

ticket=
mp=$(printf '%s' "$branch" | grep -oiE 'mp-[0-9]+' | head -1 | tr '[:lower:]' '[:upper:]')
[ -n "$mp" ] && ticket="- 연결 티켓: $mp. mcp__youtrack__issue_details 로 본문과 완료 기준을 읽고, 변경이 요구를 충족하는지도 본다. 읽을 수 없으면 그 사실을 보고 첫 줄에 적고 코드만으로 리뷰한다."

common="동료가 올리려는 MR 을 리뷰한다. 작성자에게 받은 설명은 없으니 코드와 아래 정보만 근거로 판단한다.
- 저장소: $root
- 브랜치: $branch, 대상: $base_ref
- 리뷰 범위: git diff $mb HEAD (커밋된 변경만)
$ticket
코드는 고치지 않는다. 지적마다 \`파일:줄 | 심각도(높음/중간/낮음) | 문제 | 근거\` 형식으로 한 줄씩 보고한다. 근거에는 확인한 코드나 재현 조건을 적고, 확인하지 못한 추측은 '추측' 이라고 표시한다. 지적이 없으면 '지적 없음' 과 확인한 범위를 적는다."

prompt_correctness="$common

이 리뷰에서는 정확성을 본다. $correctness
diff 밖 사이드이펙트도 본다. 변경한 export·props·타입·상수·전역 스타일·설정의 사용처를 grep 으로 찾아 diff 밖 동작이 바뀌는지 확인하고, 확인한 사용처 목록을 보고 끝에 붙인다.
이 변경이 잘못 동작하는 입력이나 상태(빈 값, 경계값, 실패 응답, 동시 실행, 이전 버전 데이터)가 있는지 찾는다.
슬롭과 주석은 다른 리뷰어가 보므로 이 리뷰에서는 보지 않는다."

prompt_slop="$common

이 리뷰에서는 슬롭과 주석을 본다. $slop
주석은 diff 가 추가·변경한 것과 바뀐 코드 주변의 기존 주석을 확장자·위치(줄 끝 주석 포함)와 관계없이 '왜만 남긴다' 규칙으로 본다. 코드를 되풀이하거나, 바뀐 코드와 맞지 않거나, 역할 설명·핸드오프·TODO 인 주석을 지적한다.
정확성 버그는 다른 리뷰어가 보므로 이 리뷰에서는 보지 않는다."

run_review() {
  # 작업 세션용 Stop 훅(korean-writing-guard)이 리뷰 출력을 막지 않게 끈다.
  printf '%s' "$2" | KOREAN_WRITING_GUARD=off claude -p \
    --permission-mode dontAsk --no-session-persistence \
    --allowedTools "Read" "Grep" "Glob" \
      "Bash(git diff *)" "Bash(git log *)" "Bash(git show *)" "Bash(git grep *)" "Bash(git blame *)" \
      "Bash(rg *)" "Bash(grep *)" "mcp__youtrack__issue_details" \
    >"$dir/$key.$1.md" 2>"$dir/$key.$1.log"
}

echo "리뷰어 2명 실행 중: $branch -> $base_ref" >&2
run_review correctness "$prompt_correctness" & pid_c=$!
run_review slop "$prompt_slop" & pid_s=$!
wait "$pid_c"; rc_c=$?
wait "$pid_s"; rc_s=$?

for name in correctness slop; do
  echo "===== $name ====="
  cat "$dir/$key.$name.md"
  echo
done

if [ "$rc_c" -ne 0 ] || [ "$rc_s" -ne 0 ] || [ ! -s "$dir/$key.correctness.md" ] || [ ! -s "$dir/$key.slop.md" ]; then
  echo "리뷰 실패(correctness=$rc_c, slop=$rc_s). 로그: $dir/$key.*.log" >&2
  exit 1
fi

touch "$dir/$key"
echo "리뷰 완료. 통과 기록: $dir/$key" >&2
