#!/usr/bin/env bash
# PostToolUse hook: MR/PR 이 실제로 만들어진 직후, 리뷰 후속 절차를 지시한다.
# mr-review-gate.sh 는 생성 전 한 번만 리뷰하므로, 그 리뷰를 반영하며 새로 쓴 주석과
# 생성 뒤 달리는 리뷰 코멘트는 볼 수 없다. 이 hook 이 그 두 구간을 맡는다.
# 리뷰 코멘트는 생성 시점에 아직 없으므로 Paseo 의 MR 구독으로 도착을 기다린다.
# 사람 리뷰에만 답글을 초안으로 두는 이유는, 사람에게 남기는 글은 관계와 맥락이 걸려 있어
# 사용자가 직접 확인해야 해서다.
# 해설 자료는 매 MR 마다 필요하지 않아 만들지 사용자에게 묻기만 한다. 답이 없을 때 만들면
# 원하지 않은 작업에 시간과 토큰을 쓰게 된다.
# 잡지 못하는 경우: UI 로 만든 MR/PR, hook 이 없는 Codex, Paseo 밖의 세션(구독 불가),
# 리뷰 알림이 오기 전에 대화가 압축돼 이 지시가 요약에서 빠진 경우.

# 링크 설치를 다시 하지 않은 기기에서도 동작하도록, 링크가 없으면 원본 위치에서 찾는다.
. "$HOME/.claude/hooks/mr-detect.sh" 2>/dev/null ||
  . "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/mr-detect.sh" || exit 0
mr_read_input
mr_maybe_create || exit 0
command -v jq >/dev/null 2>&1 || exit 0
mr_detect_create || exit 0
url=$(mr_created_url)
[ -n "$url" ] || exit 0

msg="MR/PR 이 생성됐다: $url
다른 후속 단계보다 아래 1~3 을 먼저 끝낸다.

1. 리뷰 확인:
   - \`<git-dir>/agent-review/<브랜치, / 는 __ 로>\` 기록이 없으면 게이트 리뷰를 거치지 않은 것이다. 이 저장소 안에서 bash \"\$HOME/.claude/hooks/mr-independent-review.sh\" <대상 브랜치> 를 Bash 도구의 run_in_background 로 실행하고, 출력된 지적을 아래 마지막 항목대로 처리한다. 기록은 스크립트가 남긴다.
   - 기록이 있으면 리뷰 서브에이전트를 띄워 base 대비 이 브랜치의 diff 에서 주석만 다시 보게 하고, 서브에이전트는 지적만 보고하게 한다. 게이트 리뷰 뒤 그 지적을 반영하며 주석이 새로 생기거나 바뀌었을 수 있어서다.
   - 주석은 diff 가 추가·변경한 것과 바뀐 코드 주변의 기존 주석을 \"왜만 남긴다\" 규칙으로 보고, 코드를 되풀이하거나 바뀐 코드와 맞지 않거나 역할 설명·핸드오프·TODO 인 것을 지적하게 한다.
   - 타당한 지적만 고쳐 커밋·push 하고, 고치지 않은 지적은 이유와 함께 보고한다.
2. 셀프 코멘트: 리뷰를 반영한 최종 diff 를 보고, diff 만으로 의도를 알기 어려운 줄에 셀프 코멘트를 단다. 내가 만든 MR/PR 이면 사용자에게 묻지 않고 바로 단다.
   - 대상과 방법은 저장소의 MR 작성 스킬(예: \`.claude/skills/gitlab-mr\`)에 기준이 있으면 그 기준을 따른다. 없으면 이동과 수정이 섞인 파일, 먼저 봐야 할 핵심 줄처럼 리뷰할 때만 필요한 설명을 단다. 머지 뒤에도 필요한 이유는 코드 주석으로 남긴다.
   - 코드가 하는 일을 되풀이하는 코멘트는 달지 않는다. 필요한 줄이 없으면 달지 않는다.
   - MR 전체 코멘트가 아니라 diff 줄에 단다. GitLab 은 position 을 JSON 으로 만들어 glab api --input 으로 넘긴다. -f \"position[...]\" 로 넘기면 오류 없이 전체 코멘트로 등록되므로 응답의 type 이 DiffNote 인지 확인한다.
   - 결과는 「셀프 코멘트 N건」 또는 「셀프 코멘트 없음: 이유」로 보고한다.
3. 리뷰 구독: mcp__paseo__subscribe_change_request 로 이 URL 을 구독한다. 도구 목록에 이름만 있으면 ToolSearch 로 불러와 쓴다. ToolSearch 로도 찾을 수 없으면(Paseo 밖) 자동 감시를 못 한다고 사용자에게 한 줄 알린다.
4. 해설 자료: mr-explainer 스킬이 있으면 1~3 을 마친 뒤 이 MR 의 해설 자료와 퀴즈를 만들지 사용자에게 한 번 묻는다. 만들라고 답한 경우에만 mr-explainer 스킬을 실행한다. 필요 없다고 하거나 답하지 않고 다른 요청으로 넘어가면 만들지 않고 다시 묻지 않는다.

구독 알림으로 새 리뷰 코멘트가 오면, 알림 요약 대신 API(glab/gh)로 미해결 토론을 다시 읽고 각각 다음을 한다. 이미 처리한 토론과 위 2 에서 단 셀프 코멘트는 건너뛴다.
- 지적이 타당한지 코드에서 검증한다. superpowers:receiving-code-review 스킬이 있으면 그 기준을 따른다.
- 타당하면 고치고, 커밋 전에 리뷰 서브에이전트에게 고친 diff 의 코드와 주변 주석을 재검토하게 한다. 슬롭 기준은 위 1 과 같다. 지적을 반영한 뒤 커밋하고 push 한다.
- 봇 리뷰(작성자 username 이 GitLab \`GitLabDuo\` 이거나 \`_bot\` 을 포함, GitHub login 이 \`[bot]\` 으로 끝나거나 \`Copilot\`): 해당 토론에 반영 내용이나 반영하지 않은 이유를 답글로 남기고 resolve 한다. 본문은 파일로 넘긴다(-F body=@파일).
- 사람 리뷰: 커밋·push 까지 하고, 답글은 초안만 사용자에게 보여 준다. 사용자가 확인한 뒤에만 답글을 남기고, resolve 는 하지 않는다.
- 처리 결과를 토론별로 짧게 보고한다.
리뷰 코멘트가 아닌 알림(CI 실패, 승인 등)은 사용자에게 알리기만 한다. MR/PR 이 머지되거나 닫히면 구독을 해제한다.
사용자가 명시적으로 건너뛰라고 한 단계만 생략한다."

jq -n --arg c "$msg" '{hookSpecificOutput:{hookEventName:"PostToolUse",additionalContext:$c}}'
exit 0
