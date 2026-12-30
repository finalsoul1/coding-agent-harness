# coding-agent-harness

Claude Code와 Codex가 같은 개인용 개발 지침을 사용하도록 연결하는 저장소입니다.

별도 CLI나 패키지는 없습니다. AI 에이전트가 [OPERATIONS.md](./OPERATIONS.md)의 규칙에 따라 설치, push, pull, 제거를 수행합니다.

## 구성

```text
coding-agent-harness/
├─ README.md
├─ SPEC.md
├─ OPERATIONS.md
├─ ADDONS.md
├─ instructions/
│  └─ global.md
├─ skills/
│  └─ <skill-name>/
│     ├─ SKILL.md
│     └─ agents/
│        └─ openai.yaml
├─ modules/
│  └─ korean-dev-writing/   (submodule)
│     └─ skills/<skill-name>/
├─ hooks/
│  ├─ claude-settings.json
│  └─ <hook-file>
├─ output-styles/
│  └─ <style-file>.md
├─ mcp/
│  ├─ servers.json
│  └─ <wrapper-script>
├─ evals/
│  └─ skills.json
└─ vendor/
   └─ lock.json
```

`instructions/global.md`가 전역 지침 원본입니다. `skills/` 바로 아래에서 유효한 `SKILL.md`를 가진 디렉터리는 별도 설치 목록 없이 자동으로 발견됩니다. `modules/` 아래 submodule의 `skills/`도 같은 방식으로 발견합니다.

`korean-writing` Skill은 공개 저장소 [korean-dev-writing](https://github.com/finalsoul1/korean-dev-writing)에서 관리하고, 이 저장소에는 `modules/korean-dev-writing` submodule로 포함합니다. Skill을 고치면 그 저장소에 push한 뒤 이 저장소에서 `git submodule update --remote modules/korean-dev-writing`으로 받아 submodule 포인터를 커밋합니다. `ADDONS.md`에는 기본 설치에 포함되지 않는 선택 항목의 이름, 설명과 공식 source만 기록합니다.

`hooks/`에는 Claude Code hook 스크립트와, 그 스크립트를 등록하는 `settings.json` 조각인 `claude-settings.json`이 있습니다. 스크립트는 파일 단위로 링크하고, 조각은 사용자 동의를 받아 `~/.claude/settings.json`에 병합합니다.

`output-styles/`에는 Claude Code output style 파일이 있습니다. hook처럼 파일 단위로 링크하며, 어떤 style을 쓸지는 사용자가 `outputStyle`로 고릅니다([권장 설정](#권장-설정-설치-대상-아님)).

| 에이전트 | 설치 경로 | 링크 대상 |
| --- | --- | --- |
| Claude Code | `~/.claude/CLAUDE.md` | `instructions/global.md` |
| Codex | `~/.codex/AGENTS.md` | `instructions/global.md` |
| Claude Code Skill | `~/.claude/skills/<name>` | `skills/<name>` |
| Codex Skill | `~/.agents/skills/<name>` | `skills/<name>` |
| Claude Code · Codex Skill (submodule) | 위 두 경로 | `modules/<module>/skills/<name>` |
| Claude Code Hook | `~/.claude/hooks/<file>` | `hooks/<file>` |
| Claude Code Hook 등록 | `~/.claude/settings.json`의 `hooks` | `hooks/claude-settings.json` (병합) |
| Claude Code Output style | `~/.claude/output-styles/<file>` | `output-styles/<file>` |
| Claude Code MCP | 사용자 범위 MCP 등록 | `mcp/servers.json` |
| Codex MCP | `~/.codex/config.toml`의 `mcp_servers` | `mcp/servers.json` |
| Antigravity MCP | `~/.gemini/config/mcp_config.json`의 `mcpServers` | `mcp/servers.json` |

Codex에는 대응하는 hook과 output style 기능이 없어 Skill과 전역 지침만 연결됩니다.

## Hook

| 파일 | 이벤트 | 하는 일 |
| --- | --- | --- |
| `korean-writing-guard.py` | PreToolUse · Stop · UserPromptSubmit | 한글이 든 출력(파일, 명령, 쓰기 계열 MCP, 질문, 채팅 답변) 전에 `korean-writing` Skill을 거치게 한다. 마지막 압축 이후 한 번 불렀으면 통과하고, 매 턴 한 줄 알림으로 다시 점검하게 한다. Skill은 `modules/korean-dev-writing` submodule에 있고, 설치되지 않았으면 아무것도 하지 않는다. |
| `memory-index-size.sh` | PostToolUse(Edit\|Write) | `~/.agent-memory/MEMORY.md` 항목이 150개를 넘으면 인덱스 계층화를 안내한다([MEMORY.md](./MEMORY.md)). |
| `worktree-base-refresh.sh` | PreToolUse(Bash · EnterWorktree) | 워크트리를 만들기 직전에 `origin/<base>`를 fetch한다. base는 `CLAUDE_BASE_BRANCH`, `git config claude.baseBranch`, `origin/HEAD` 순으로 정한다. |
| `worktree-location-guard.py` | PreToolUse(Bash) | `git worktree add`의 경로가 메인 checkout의 `.claude/worktrees/` 밖이면 명령을 거절하고 올바른 경로를 알려 준다. 여러 저장소를 담은 부모 디렉터리에서 띄운 세션이 형제 폴더에 워크트리를 만드는 것을 막는다. `WORKTREE_LOCATION_GUARD=off`로 끈다. |
| `mr-review-gate.sh` | PreToolUse(Bash · GitLab/GitHub MR·PR 생성 MCP) | `glab mr create`·`gh pr create`나 MR/PR 생성 MCP 호출 전에 리뷰 서브에이전트를 거치게 한다. 통과 기록은 `<git-dir>/agent-review/<branch>`에 브랜치 단위로 남긴다. 저장소에 `.claude/skills/code-review`가 있으면 그 기준으로 리뷰한다. diff 의 주석도 "왜만 남긴다" 규칙으로 함께 본다. |
| `mr-post-create.sh` | PostToolUse(Bash · GitLab/GitHub MR·PR 생성 MCP) | MR/PR 생성이 성공하면 리뷰 기록이 없을 때는 전체 리뷰를, 있을 때는 주석 재검토를 지시한다. 이어서 diff만으로 의도를 알기 어려운 줄에 셀프 코멘트를 달게 하고, Paseo `subscribe_change_request`로 MR을 구독하게 한다. 새 리뷰 코멘트는 검증한 뒤 고쳐서 커밋·push한다. 봇 리뷰에는 답글을 달고 resolve하고, 사람 리뷰는 답글을 초안으로만 보여 준다. Paseo 밖 세션에서는 구독 단계를 건너뛴다. |
| `submodule-init.sh` | SessionStart (선택) | 새 워크트리에서 비어 있는 서브모듈을 받는다. |

`submodule-init.sh`는 세션을 시작할 때마다 네트워크로 서브모듈을 받으므로 `claude-settings.json`에 넣지 않았습니다. 쓰려면 직접 등록합니다.

```json
{ "hooks": { "SessionStart": [ { "hooks": [ { "type": "command", "command": "bash \"$HOME/.claude/hooks/submodule-init.sh\"", "timeout": 180 } ] } ] } }
```

`korean-writing-guard.py`는 `~/.claude/skills/korean-writing/SKILL.md`가 있을 때만 동작합니다. 플러그인으로 설치했거나 `CLAUDE_CONFIG_DIR`로 설정 위치를 바꿨으면 이 경로에 없으므로 검사하지 않습니다. `korean-writing-guard.py`는 `KOREAN_WRITING_GUARD=off` 환경변수로 잠시 끌 수 있습니다. 한글 검색어를 스크립트에 넘기는 경우처럼 독자가 읽는 글이 아닌 입력은, 한 줄짜리 `node` 명령 끝에 `# korean-writing: search-input` 주석을 붙이면 검사하지 않습니다. 따옴표 밖에 파이프, 리다이렉트, 명령 치환이 있으면 표식이 있어도 검사합니다.

hook은 `jq`와 `python3`가 PATH에 있어야 동작합니다. macOS 15 이상은 `jq`를 기본으로 제공하고, `python3`는 Xcode Command Line Tools나 Homebrew로 설치합니다. 등록한 hook은 새 Claude Code 세션부터 적용됩니다.

## MCP 서버

`mcp/servers.json`에 있는 MCP 서버는 설치와 pull 때 대상 클라이언트(기본 Claude Code·Codex, 항목에 `clients`가 있으면 지정된 클라이언트)에 등록됩니다. `optional: true`인 서버는 자동으로 등록하지 않고, 요청할 때만 등록합니다. 토큰이나 API 키는 저장소에도, 클라이언트 설정 파일에도 들어가지 않습니다.

| 이름 | 종류 | 대상 | 하는 일 | 인증 |
| --- | --- | --- | --- | --- |
| `molit-rtms` | 원격 HTTP | Claude Code · Codex | 국토교통부 실거래가(전월세·매매) 조회 | GitHub OAuth (`finalsoul1`만 허용) |
| `meritz` | 로컬 stdio (선택) | Codex · Antigravity | 메리츠증권 Open API Trading MCP (시세·잔고·주문·환전, `MERITZ_READ_ONLY=0`) | macOS Keychain (`autotrader`: `meritz-app-key`, `meritz-app-secret`) |

- `molit-rtms`: Claude Code는 `/mcp`에서 Authenticate, Codex는 `codex mcp login molit-rtms`를 실행합니다.
- `meritz`: [open-api-mcp 릴리스](https://github.com/meritz-securities/open-api-mcp/releases/latest)에서 OS용 단일 실행 파일을 `~/.local/bin/meritz-mcp`에 두고(`chmod +x`, `xattr -d com.apple.quarantine`), macOS Keychain에 `autotrader` 키를 등록해 두면 `mcp/meritz-mcp.sh` 래퍼가 실행 시 환경변수로 주입합니다.

## AI 에이전트에게 요청하기

저장소 경로가 다르면 요청문의 경로만 바꿉니다.

### 설치

```text
~/Desktop/Projects/coding-agent-harness의 README.md와 OPERATIONS.md를 읽고 설치해줘.
변경 전에 대상 경로를 확인하고, 충돌이 있으면 임의로 처리하지 말고 선택을 물어봐.
백업을 선택하면 문서의 백업 규칙을 따르고, 완료 후 링크와 Git 상태를 확인해줘.
```

최초 설치라면 AI 에이전트가 `ADDONS.md`의 목록과 설명을 보여주고 함께 설치할 항목을 묻습니다. 선택한 add-on의 설치법은 공식 source에서 확인합니다.

### Pull

```text
~/Desktop/Projects/coding-agent-harness를 업데이트해줘.
README.md와 OPERATIONS.md를 읽고 pull 규칙을 따라 진행해.
로컬 변경이나 브랜치 분기가 있으면 임의로 처리하지 말고 선택을 물어봐.
완료 후 설치 상태도 다시 확인해줘.
```

### Push

```text
~/Desktop/Projects/coding-agent-harness의 변경사항을 push해줘.
README.md와 OPERATIONS.md를 읽고 push 규칙을 따라 진행해.
관련 변경만 커밋하고, 원격 변경이나 충돌이 있으면 임의로 해결하지 말고 알려줘.
```

### 제거

```text
~/Desktop/Projects/coding-agent-harness 설치를 제거해줘.
README.md와 OPERATIONS.md를 읽고 제거 규칙을 따라 진행해.
이 저장소가 소유한 링크만 제거하고 사용자 파일과 백업은 보존해줘.
```

## 설치 확인

AI 에이전트는 설치 후 다음 조건을 확인하고 실제 경로를 출력해야 합니다.

- `~/.claude/CLAUDE.md`가 이 저장소의 `instructions/global.md`를 가리킨다.
- `~/.codex/AGENTS.md`가 이 저장소의 `instructions/global.md`를 가리킨다.
- 두 링크의 원본 파일을 읽을 수 있다.
- 발견된 모든 Skill이 Claude Code와 Codex의 Skill 경로에 연결된다.
- 발견된 모든 hook 파일이 `~/.claude/hooks/`에 연결되고, `claude-settings.json`의 항목이 `~/.claude/settings.json`에 들어 있다.
- 발견된 모든 output style 파일이 `~/.claude/output-styles/`에 연결된다.
- `mcp/servers.json`에서 `optional`이 아닌 모든 서버가 대상 클라이언트에 같은 설정으로 등록돼 있다.
- 저장소에 의도하지 않은 로컬 변경이 없다.

직접 확인하려면 다음 명령을 사용할 수 있습니다.

```sh
readlink ~/.claude/CLAUDE.md
readlink ~/.codex/AGENTS.md
find skills -mindepth 2 -maxdepth 2 -name SKILL.md -print
ls -l ~/.claude/hooks
ls -l ~/.claude/output-styles
jq '.hooks | keys' ~/.claude/settings.json
claude mcp list
codex mcp list
git -C ~/Desktop/Projects/coding-agent-harness status --short --branch
```

## 권장 설정 (설치 대상 아님)

이 저장소는 hook 등록 항목을 빼면 에이전트 설정 파일을 소유하지 않습니다. output style도 파일만 설치하고 선택은 하지 않습니다. 아래는 사용자가 직접 적용하는 선택 항목입니다.

| 에이전트 | 설정 | 값 | 이유 |
| --- | --- | --- | --- |
| Claude Code | `~/.claude/settings.json`의 `outputStyle` | `Concise Korean` | `output-styles/concise-korean.md`입니다. 기본 제공 Concise 지침(결론부터, 서론·재요약 없이)을 한국어로 옮기고 한국어 답변 문체 규칙을 더했습니다. `keep-coding-instructions: true`로 Claude Code의 기본 코딩 지침을 유지합니다. |

값은 대소문자를 구분합니다. 이름이 정확히 맞지 않으면 Default style이 적용됩니다. `/config`의 Output style 메뉴로도 고를 수 있지만, 이때 Claude Code는 프로젝트의 `.claude/settings.local.json`에 기록합니다. 전역으로 두려면 `~/.claude/settings.json`에 직접 적습니다. style 파일을 새로 설치하거나 고친 뒤에는 Claude Code를 다시 시작해야 반영됩니다. 자세한 내용은 [Output styles](https://code.claude.com/docs/en/output-styles) 문서를 참고합니다.

Codex에는 대응 기능이 없으므로 분량·문체 규칙은 `instructions/global.md`가 단독으로 담당합니다. 이 설정이 없어도 지침은 그대로 동작합니다.

공통 지침은 이미 열린 대화에 소급 적용되지 않을 수 있습니다. 설치 후 새 Codex 작업 또는 Claude Code 세션에서 확인합니다.

## 범위

Phase 2는 convention 기반 Skill 발견과 `typescript-type-design`, `frontend-testing`, `tanstack-query`, `react-performance`, `pull-request-writing`을 포함합니다. Phase 3은 Claude Code hook 설치를 더합니다. `korean-writing` Skill은 별도 저장소로 옮겨 submodule로 포함합니다. `evals/skills.json`은 자동 실행기가 아니라 Skill 선택 경계를 점검하는 최소 사례 모음입니다. `react-performance`가 참조하는 Vercel 규칙은 `vendor/lock.json`의 revision으로 고정하며 `vendor/` 자체는 설치하지 않습니다. `ADDONS.md`는 최초 설치 때 선택을 돕는 목록이며 add-on 설치법은 공식 source를 따릅니다. 프로젝트 템플릿, 진단 CLI, CI는 현재 범위에 포함하지 않습니다.
