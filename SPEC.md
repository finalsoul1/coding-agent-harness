# coding-agent-harness Specification

Status: Phase 3 v1.3

## 1. 목적

Claude Code와 Codex에서 같은 개인용 개발 지침을 사용한다. 운영은 별도 프로그램이 아니라 AI 에이전트가 읽고 수행할 수 있는 명시적인 규칙으로 관리한다.

## 2. 설계 원칙

- `instructions/global.md`를 전역 지침 원본으로 사용한다.
- `skills/<name>/SKILL.md` 구조를 설치 대상 명세로 사용한다. `modules/<module>/skills/<name>/SKILL.md`(submodule)도 같다.
- `hooks/` 아래 스크립트를 Claude Code hook 설치 대상으로 사용하고, 등록 내용은 `hooks/claude-settings.json` 하나에 둔다.
- `output-styles/` 아래 Markdown 파일을 Claude Code output style 설치 대상으로 사용한다.
- `mcp/servers.json`에 MCP 서버 정의를 두고 대상 클라이언트(Claude Code, Codex, Antigravity)에 등록한다. 원격 서버는 주소만 두고 OAuth로 로그인하며, 로컬 서버는 `mcp/` 아래 래퍼 스크립트와 비비밀 환경변수만 기록하고 비밀값은 실행 시 macOS Keychain에서 읽는다. `optional: true`인 서버는 사용자가 요청할 때만 등록한다.
- 에이전트 설정 파일 중 이 저장소가 쓰는 것은 hook 등록 항목과 `mcp/servers.json`의 MCP 등록뿐이다. 나머지 설정은 사용자 자산이다. 어떤 output style을 쓸지 고르는 `outputStyle` 값도 사용자 설정이다.
- 설치, push, pull, 제거는 `OPERATIONS.md`의 규칙을 따른다.
- 기존 사용자 파일은 사용자 자산으로 취급한다.
- 충돌은 임의로 해결하지 않고 사용자에게 선택을 요청한다.
- 백업은 명시적인 선택이 있을 때만 만들며 자동 삭제하지 않는다.
- Git의 기존 기능을 감싸는 별도 CLI를 만들지 않는다.
- `ADDONS.md`에는 선택형 add-on의 이름, 설명과 공식 source만 기록한다.
- 최초 설치 때 add-on 목록을 보여주고 선택된 항목의 최신 설치법은 공식 source에서 확인한다.
- 결과는 명령 실행 여부가 아니라 확인된 최종 상태로 판단한다.

## 3. 저장소 구조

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
│  └─ <module>/            (submodule)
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

## 4. 설치 대상

| 에이전트 | 사용자 경로 | 원본 |
| --- | --- | --- |
| Claude Code | `~/.claude/CLAUDE.md` | `<repo>/instructions/global.md` |
| Codex | `~/.codex/AGENTS.md` | `<repo>/instructions/global.md` |
| Claude Code Skill | `~/.claude/skills/<name>` | `<repo>/skills/<name>` |
| Codex Skill | `~/.agents/skills/<name>` | `<repo>/skills/<name>` |
| Claude Code · Codex Skill (submodule) | 위 두 경로 | `<repo>/modules/<module>/skills/<name>` |
| Claude Code Hook | `~/.claude/hooks/<file>` | `<repo>/hooks/<file>` |
| Claude Code Hook 등록 | `~/.claude/settings.json`의 `hooks` | `<repo>/hooks/claude-settings.json` (병합) |
| Claude Code MCP | 사용자 범위 MCP 등록 (`claude mcp add --scope user`) | `<repo>/mcp/servers.json` |
| Codex MCP | `~/.codex/config.toml`의 `mcp_servers` (`codex mcp add`) | `<repo>/mcp/servers.json` |
| Antigravity MCP | `~/.gemini/config/mcp_config.json`의 `mcpServers` | `<repo>/mcp/servers.json` |
| Claude Code Output style | `~/.claude/output-styles/<file>` | `<repo>/output-styles/<file>` |

`<repo>`는 AI 에이전트가 현재 저장소의 절대 경로로 확인한다. 사용자 이름이나 고정된 홈 경로를 문서 또는 원본 지침에 기록하지 않는다.

Skill은 `skills/`와 `modules/<module>/skills/`의 바로 아래 디렉터리 중 안전한 이름과 읽을 수 있는 `SKILL.md`를 가진 항목만 자동 발견한다. 다른 저장소에서 관리하는 Skill은 `modules/` 아래 submodule로 포함하고, 버전은 이 저장소의 submodule 포인터로 고정한다. 설치 목록이나 agent별 중복 원본은 만들지 않는다.

Hook은 `hooks/` 바로 아래의 일반 파일 중 `claude-settings.json`을 뺀 항목을 자동 발견한다. 디렉터리 단위가 아니라 파일 단위로 링크한다. `~/.claude/hooks/`에는 이 저장소가 소유하지 않는 사용자 hook이 함께 있을 수 있기 때문이다.

`settings.json`의 hook 항목은 command가 `$HOME/.claude/hooks/<file>`이고 그 경로가 이 저장소의 hook을 가리키는 링크일 때만 이 저장소 소유로 본다. 병합은 사용자 동의를 받은 뒤에만 하고 다른 항목은 건드리지 않는다. Codex에는 대응하는 hook 기능이 없어 설치 대상이 아니다.

Output style은 `output-styles/` 바로 아래의 `.md` 일반 파일을 자동 발견하고, hook과 같은 이유로 파일 단위로 링크한다. 링크만 만들고 `outputStyle` 값은 바꾸지 않는다. Codex에는 대응하는 기능이 없어 설치 대상이 아니다.

Add-on은 설치 대상이 아니라 `ADDONS.md`의 선택 목록으로 관리한다. 이 저장소는 add-on별 설치법이나 원본 파일을 복제하지 않는다.

## 5. 운영 계약

설치, push, pull, 제거, 충돌, 백업의 상세 조건과 중단 기준은 [OPERATIONS.md](./OPERATIONS.md)를 단일 운영 계약으로 사용한다.

AI 에이전트는 다음 순서를 공통으로 따른다.

1. 저장소와 대상 경로의 현재 상태를 읽는다.
2. 예정된 변경과 충돌을 식별한다.
3. 충돌이 없으면 최소 변경만 수행한다.
4. 충돌이 있으면 변경 전에 사용자에게 선택을 요청한다.
5. 완료 후 실제 파일, 링크, Git 상태를 다시 읽어 결과를 보고한다.

## 6. 완료 조건

- 두 전역 지침 경로가 같은 `instructions/global.md`를 가리킨다.
- 발견된 Skill이 Claude Code와 Codex의 Skill 경로에 같은 이름으로 연결된다.
- 발견된 hook 파일이 `~/.claude/hooks/`에 같은 이름으로 연결되고, `claude-settings.json`의 항목이 `~/.claude/settings.json`에 한 번씩만 들어 있다.
- 발견된 output style 파일이 `~/.claude/output-styles/`에 같은 이름으로 연결된다.
- 반복 설치해도 추가 변경이나 백업이 생기지 않는다.
- 다른 파일이나 링크가 있으면 사용자 선택 전에는 변경하지 않는다.
- 백업 이름이 충돌하지 않고 원본 내용이 보존된다.
- pull은 깨끗한 작업 트리에서 fast-forward 방식으로만 수행된다.
- push는 사용자가 요청한 변경만 포함하며 force push를 사용하지 않는다.
- 제거는 현재 저장소가 소유한 링크와 hook 등록 항목만 삭제한다.
- 사용자 파일, 백업, 저장소 원본은 제거되지 않는다.
- 최초 설치에서 add-on 목록과 설명을 보여주고 함께 설치할 항목을 묻는다.
- 선택하지 않은 add-on은 변경하지 않는다.
- add-on 작업은 기존 전역 지침과 Skill 링크를 변경하지 않는다.

## 7. 현재 구현 범위

현재 구현은 다음을 포함한다.

- convention 기반 Skill 발견과 설치 규칙
- `typescript-type-design` Skill
- `frontend-testing` Skill
- `tanstack-query` Skill
- `react-performance` Skill과 Vercel React 규칙 revision 고정
- `pull-request-writing` Skill
- Claude Code hook 파일 링크와 `settings.json` hook 등록 병합 규칙
- Claude Code output style 파일 링크와 `concise-korean.md` style
- `korean-writing-guard.py`, `memory-index-size.sh`, `worktree-base-refresh.sh`, `mr-review-gate.sh`, `mr-post-create.sh` hook과 선택형 `submodule-init.sh`
- 표준 `SKILL.md` frontmatter와 Codex UI metadata 검증
- Skill별 발동·비발동·경계 eval 사례
- 선택형 add-on 목록과 최초 설치 선택 규칙

## 8. 선택형 Add-on

Add-on은 여러 Skill과 에이전트별 설정을 함께 제공할 수 있는 외부 패키지다. `ADDONS.md`에는 사용자가 선택에 필요한 이름, 한 줄 설명과 공식 source만 기록한다.

최초 설치에서는 이 목록을 보여주고 함께 설치할 항목을 묻는다. 선택된 add-on은 공식 source의 현재 설치 문서를 확인해 처리하며 반복 설치, pull, 제거에는 자동으로 포함하지 않는다.

## 9. 현재 제외 범위

- 설치·진단·업데이트·제거 CLI
- 프로젝트 초기화 템플릿
- 일반화된 vendor 갱신 도구
- 자동 eval runner와 토큰 진단
- add-on 원본 vendoring과 설치법 복제
- CI
- 인증정보 관리
