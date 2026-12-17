# AI 운영 규칙

이 문서는 AI 에이전트가 `coding-agent-harness`를 변경할 때 지켜야 하는 단일 운영 계약입니다.

## 공통 규칙

1. 작업 전에 저장소 절대 경로, 현재 브랜치, upstream, `git status`를 확인한다.
2. 변경 전에 대상 경로의 존재 여부, 파일 종류, 심볼릭 링크 대상을 확인한다.
3. 사용자가 요청하지 않은 파일을 변경하지 않는다.
4. 사용자 파일, 백업, 저장소 원본을 자동으로 삭제하지 않는다.
5. 충돌이나 안전하지 않은 Git 상태가 있으면 먼저 질문하고 답을 기다린다.
6. 완료 후 대상 상태를 다시 읽고 성공과 남은 주의사항을 보고한다.

## 설치 대상 발견

설치 대상을 별도 목록에 중복해서 기록하지 않고 저장소 구조에서 계산한다.

```text
~/.claude/CLAUDE.md -> <repo>/instructions/global.md
~/.codex/AGENTS.md  -> <repo>/instructions/global.md

~/.claude/skills/<name> -> <repo>/skills/<name>
~/.agents/skills/<name> -> <repo>/skills/<name>
~/.claude/skills/<name> -> <repo>/modules/<module>/skills/<name>
~/.agents/skills/<name> -> <repo>/modules/<module>/skills/<name>

~/.claude/hooks/<file>  -> <repo>/hooks/<file>
~/.claude/settings.json 의 hooks <- <repo>/hooks/claude-settings.json (병합)

~/.claude/output-styles/<file> -> <repo>/output-styles/<file>

Claude Code 사용자 범위 MCP 등록 <- <repo>/mcp/servers.json 의 servers.<name>
Codex MCP 등록(~/.codex/config.toml) <- <repo>/mcp/servers.json 의 servers.<name>
Antigravity MCP 등록(~/.gemini/config/mcp_config.json) <- <repo>/mcp/servers.json 의 servers.<name>
```

Skill은 `<repo>/skills/` 바로 아래의 디렉터리 중 다음 조건을 모두 만족할 때 발견한다.

- 이름이 `[a-z0-9][a-z0-9-]*` 형식이다.
- 디렉터리 자체가 심볼릭 링크가 아니다.
- 읽을 수 있는 일반 파일 `SKILL.md`가 있다.

숨김 디렉터리, 중첩된 하위 Skill, `vendor/`는 설치 대상으로 취급하지 않는다. 발견한 Skill은 이름순으로 처리한다.

`<repo>/modules/` 아래의 각 submodule에서는 `skills/` 바로 아래의 디렉터리를 같은 조건으로 발견한다. 이 저장소의 `skills/`와 submodule, 또는 submodule끼리 같은 이름의 Skill이 있으면 충돌로 보고 어느 쪽도 연결하지 않은 채 사용자에게 묻는다.

Hook은 `<repo>/hooks/` 바로 아래의 항목 중 다음 조건을 모두 만족할 때 발견한다.

- 이름이 `[a-z0-9][a-z0-9-]*\.(sh|py)` 형식이다.
- 심볼릭 링크가 아닌 읽을 수 있는 일반 파일이다.

`claude-settings.json`은 hook 파일이 아니라 등록 내용이다. 여기 없는 hook(예: `submodule-init.sh`)은 링크만 하고 등록하지 않는다.

Output style은 `<repo>/output-styles/` 바로 아래의 항목 중 다음 조건을 모두 만족할 때 발견한다.

- 이름이 `[a-z0-9][a-z0-9-]*\.md` 형식이다.
- 심볼릭 링크가 아닌 읽을 수 있는 일반 파일이다.

MCP 서버는 `<repo>/mcp/servers.json`의 `servers` 아래 항목 하나가 서버 하나다. 이름은 `[a-z0-9][a-z0-9-]*` 형식이다. `clients` 배열이 있으면 지정된 클라이언트(`claude`, `codex`, `antigravity`)에만 등록하고, 생략하면 `claude`와 `codex`에 등록한다. 토큰, 헤더, API 키 같은 비밀값은 이 파일과 클라이언트 설정 파일 어디에도 넣지 않는다. `optional: true`인 서버는 설치와 pull 때 자동으로 등록하지 않고, 사용자가 이름을 지정해 요청했을 때만 등록한다. 최초 설치 때는 add-on과 함께 목록에 보여주고 등록할지 묻는다.

- 원격 HTTP 서버: `url`에 `https://` 주소만 둔다. 인증은 각 서버의 OAuth 로그인으로 하며, 로그인 결과는 클라이언트가 각자 보관한다.
- 로컬 stdio 서버: `command`에 `<repo>/mcp/` 아래 실행 스크립트의 저장소 상대 경로를 두고, 비비밀 환경변수만 `env`에 둔다. 비밀값은 래퍼 스크립트가 실행 시 macOS Keychain에서 읽는다. 필요한 외부 바이너리(`binary`)와 Keychain 항목(`keychain`)을 함께 기록한다.

## 설치

`git submodule status`에서 초기화되지 않은 submodule(`-` 접두사)이 있으면 먼저 `git submodule update --init`으로 받는다. 그다음 전역 지침과 발견한 모든 Skill의 source가 유효한지 확인하고, 모든 target의 상태를 변경 없이 검사한다.

두 전역 지침 경로 중 이 저장소의 `instructions/` 아래를 가리키는 링크가 하나도 없으면 최초 설치로 판단한다. 최초 설치이고 `ADDONS.md`에 항목이 있으면 기본 설치를 변경하기 전에 각 add-on의 이름, 한 줄 설명과 공식 source를 보여주고 함께 설치할 항목을 묻는다.

선택된 add-on은 공식 source의 현재 설치 문서를 확인해 처리한다. 공식 문서가 요구하는 변경, 권한이나 충돌을 먼저 확인하고 안전한 선택이 불가능하면 사용자에게 묻는다. 선택하지 않은 add-on은 변경하지 않으며 설치법과 원본 파일을 이 저장소에 복사하지 않는다. 반복 설치, pull, 제거에서는 add-on을 다시 제안하거나 자동으로 변경하지 않는다.

각 대상은 개별적으로 다음과 같이 처리한다.

- 대상이 없으면 상위 디렉터리를 만들고 심볼릭 링크를 생성한다.
- 대상이 이미 같은 원본을 가리키면 변경하지 않는다.
- 대상이 이 저장소가 소유한 이전 원본을 가리키는 링크면 현재 원본으로 갱신할 수 있다.
- 그 밖의 일반 파일, 디렉터리, 깨진 링크, 다른 원본을 가리키는 링크는 충돌이다.
- 하나라도 충돌이면 안전한 항목을 포함한 모든 변경을 보류하고 먼저 사용자에게 묻는다.

Hook 파일 링크도 같은 규칙으로 처리한다. `~/.claude/hooks/`는 디렉터리째 링크하지 않는다. 이 저장소가 소유하지 않는 사용자 hook이 같은 디렉터리에 있을 수 있다.

Output style 파일 링크도 같은 규칙으로 처리하고, 같은 이유로 `~/.claude/output-styles/`를 디렉터리째 링크하지 않는다. `settings.json`의 `outputStyle` 값은 사용자 설정이므로 바꾸지 않는다. Claude Code는 style 파일을 시작할 때 읽으므로 새 링크는 다시 시작한 뒤에 반영된다고 알린다.

Hook 등록은 링크가 모두 끝난 뒤에 한다. 등록 전에 `jq`와 `python3`가 PATH에 있는지 확인하고, 없으면 등록을 보류하고 사용자에게 알린다. 실행 파일이 없으면 hook이 도구를 호출할 때마다 오류를 낸다.

1. `~/.claude/settings.json`을 디스크에서 다시 읽는다. 다른 프로그램이 세션 중에 이 파일을 고칠 수 있다. 파일이 없으면 사용자 동의를 받아 `claude-settings.json` 내용으로 새로 만들고 5번으로 간다.
2. `claude-settings.json`의 각 항목이 이미 같은 이벤트·matcher·command로 들어 있으면 건너뛴다.
3. 추가할 항목 목록을 보여주고 사용자 동의를 받는다.
4. 기존 배열 뒤에 추가하고 다른 키와 항목은 그대로 둔다. JSON이 깨지면 settings 전체가 무시되므로 쓰기 전에 문법을 확인한다.
5. 다시 읽어 항목이 한 번씩만 있는지 확인한다.

MCP 등록은 hook 등록 다음에 한다. `optional`이 아닌 서버와 사용자가 요청한 `optional` 서버마다 대상 클라이언트(`clients`, 생략 시 `claude`와 `codex`)를 각각 확인한다. 로컬 `command` 서버는 `<repo>/<command>` 절대 경로를 실행 대상으로 쓰고, `binary.path`의 실행 파일이 없으면 설치 안내를 알린다.

1. Claude Code: `claude mcp get <name>`으로 사용자 범위 등록을 읽는다. 원격 서버는 `claude mcp add --transport http --scope user <name> <url>`, 로컬 서버는 `claude mcp add --scope user <name> [-e KEY=VAL ...] -- <repo>/<command>`로 등록한다. 같은 설정으로 이미 있으면 변경하지 않는다.
2. Codex: `~/.codex/config.toml`의 `[mcp_servers.<name>]`을 읽는다. 원격 서버는 `codex mcp add <name> --url <url>`, 로컬 서버는 `codex mcp add <name> [--env KEY=VAL ...] -- <repo>/<command>`로 등록한다. 같은 설정으로 이미 있으면 변경하지 않는다.
3. Antigravity: `~/.gemini/config/mcp_config.json`의 `mcpServers.<name>`을 읽는다. 원격 서버는 `{ "url": "<url>" }`, 로컬 서버는 `{ "command": "<repo>/<command>", "env": { ... } }`로 병합한다. JSON 문법을 확인한 뒤 저장하고 다른 서버 항목은 건드리지 않는다.
4. 같은 이름이 다른 `url`, 다른 `command`, 정적 헤더나 다른 `env`로 등록돼 있으면 충돌이다. 현재 설정을 보여주고 유지, 교체, 중단 중에서 묻는다. 교체를 고르면 기존 항목을 지우고 새로 등록한다.
5. 등록 후 대상 클라이언트에서 다시 읽어 설정이 맞는지 확인한다.
6. 처음 등록한 원격 서버는 사용자에게 로그인 방법을 알린다(Claude Code `/mcp` Authenticate, Codex `codex mcp login <name>`). 로컬 Keychain 서버는 필요한 `binary.path`와 `keychain` 항목이 준비됐는지 안내한다. 에이전트가 사용자 대신 로그인하거나 Keychain 비밀값을 읽지 않는다.

설치 후 전역 지침, 모든 Skill, hook, output style 링크의 실제 대상과 원본을 읽을 수 있는지 확인한다. 같은 설치를 반복했을 때 변경이 없어야 한다.

다음 조건을 모두 만족하는 링크만 이 저장소가 소유한 것으로 판단한다.

- 전역 지침 경로의 링크가 `<repo>/instructions/` 아래를 가리킨다.
- Skill target 경로의 링크가 정확히 `<repo>/skills/<name>` 또는 `<repo>/modules/<module>/skills/<name>`을 가리킨다.
- Hook target 경로의 링크가 정확히 `<repo>/hooks/<file>`을 가리킨다.
- Output style target 경로의 링크가 정확히 `<repo>/output-styles/<file>`을 가리킨다.
- `settings.json`의 hook 항목은 command가 `$HOME/.claude/hooks/<file>`이고 그 경로가 이 저장소 소유 링크일 때만 소유로 본다.
- MCP 등록은 이름이 `mcp/servers.json`에 있고, 원격 서버는 `url`이 그 값과 정확히 같으며 로컬 `command`가 없을 때, 로컬 서버는 `command`가 정확히 `<repo>/<command>`일 때만 소유로 본다.

문자열 경로만 비슷하거나 다른 저장소를 가리키는 링크는 소유하지 않은 것으로 처리한다.

## Push

Push는 사용자가 명시적으로 요청했을 때만 수행한다.

1. 현재 브랜치, upstream, 로컬 변경, staged diff를 확인한다.
2. 요청 범위에 속하는 파일만 명시적으로 stage한다.
3. 관련 검증을 실행하고 diff를 다시 확인한다.
4. 간결한 커밋을 만들고 현재 브랜치의 upstream으로 push한다.
5. push 후 로컬과 원격 커밋이 일치하는지 확인한다.

다음 동작은 자동으로 하지 않는다.

- 관련 없는 변경을 함께 commit
- `git add -A`로 범위가 확인되지 않은 파일을 일괄 stage
- force push
- 원격 거부를 해결하기 위한 자동 rebase, reset 또는 임의 merge
- 사용자의 요청 없는 기본 브랜치 직접 push

원격 변경 때문에 push가 거부되면 중단하고 pull 규칙에 따라 선택을 요청한다.

## Pull

1. 현재 브랜치와 upstream을 확인한다.
2. tracked, untracked, staged 변경을 모두 확인한다.
3. 작업 트리가 깨끗할 때만 `git pull --ff-only`를 실행한다.
4. 완료 후 새 커밋과 작업 트리 상태를 확인한다. `.gitmodules`에 이미 있는 submodule은 `git submodule update --init`으로 pull한 커밋이 가리키는 버전에 맞춘다.
5. pull 전후의 발견 결과를 비교해 추가된 Skill, hook, output style을 연결하고, 저장소가 소유한 변경된 링크를 갱신한다.
6. 삭제된 Skill, hook, output style의 target이 삭제 전 source를 가리키는 소유 링크일 때만 해당 링크를 제거한다.
7. `claude-settings.json`이 바뀌었으면 설치의 hook 등록 절차를 다시 밟는다. 삭제된 항목은 소유 항목일 때만 사용자 동의를 받아 제거한다.
8. `mcp/servers.json`이 바뀌었으면 추가된 서버 중 `optional`이 아닌 서버를 등록하고, 추가된 `optional` 서버는 이름과 설명만 알린다. `url`이 바뀐 서버는 pull 전 값과 같은 소유 등록일 때만 새 `url`로 바꾼다. 삭제된 서버는 pull 전 값과 같은 소유 등록일 때만 사용자 동의를 받아 제거한다. 새로 등록한 서버는 로그인 방법을 알린다.
9. 모든 설치 경로와 MCP 등록을 다시 확인한다.

다음 상태에서는 pull 전에 사용자에게 묻는다.

- 로컬 변경 또는 untracked 파일이 있다.
- upstream이 없거나 예상한 원격 브랜치와 다르다.
- fast-forward가 불가능하다.
- 새 submodule, Git LFS 또는 추가 인증 등 새로운 작업이 필요하다.
- submodule 안에 로컬 변경이나 push하지 않은 커밋이 있다. `git submodule update`가 그 작업을 덮거나 브랜치에서 떼어 놓는다.

자동으로 stash, reset, rebase, 충돌 해결을 수행하지 않는다.

## 제거

제거 전에 전역 지침과 발견한 모든 Skill target의 파일 종류와 링크 대상을 확인한다.

- 현재 저장소의 `instructions/` 아래를 가리키는 심볼릭 링크만 제거한다.
- 각 Skill target에서 정확히 현재 저장소의 `skills/<name>` 또는 `modules/<module>/skills/<name>`을 가리키는 심볼릭 링크만 제거한다.
- `settings.json`에서 이 저장소 소유 hook 항목을 먼저 제거하고, 그다음 `hooks/<file>`을 가리키는 링크를 제거한다. 순서를 바꾸면 등록만 남은 hook이 없는 파일을 실행하며 매번 오류를 낸다.
- `mcp/servers.json`의 서버 중 소유 등록만 대상 클라이언트(`claude mcp remove <name> -s user`, `codex mcp remove <name>`, `~/.gemini/config/mcp_config.json`의 `mcpServers.<name>` 삭제)에서 제거한다. 클라이언트가 보관한 로그인 토큰이나 외부 바이너리, Keychain 항목은 함께 정리되지 않으므로 남을 수 있다고 알린다.
- 각 output style target에서 정확히 현재 저장소의 `output-styles/<file>`을 가리키는 심볼릭 링크만 제거한다. 제거한 style의 이름이 `outputStyle`에 설정돼 있으면 Claude Code가 Default style로 돌아가므로 사용자에게 알린다.
- 일반 파일, 디렉터리, 다른 저장소의 링크, 백업은 제거하지 않는다.
- 링크 대상 원본과 저장소는 제거하지 않는다.
- 상위 디렉터리는 비어 있어도 제거하지 않는다.
- 제거 후 두 경로를 다시 확인하고 남은 파일을 보고한다.

판단이 불확실하면 소유하지 않은 것으로 간주하고 보존한다.

## 충돌과 백업

충돌이 있으면 다음 정보를 먼저 보여준다.

- 충돌 경로
- 파일 종류
- 심볼릭 링크라면 현재 대상
- 수행하려던 변경

그다음 사용자에게 다음 선택을 요청한다.

1. 중단: 아무것도 변경하지 않는다.
2. 유지: 충돌 대상을 그대로 두고 나머지 설치만 진행한다.
3. 백업 후 교체: 충돌 대상을 백업하고 새 링크를 만든다.

백업 후 교체는 사용자가 명시적으로 선택한 경우에만 수행한다.

- 백업은 원본과 같은 디렉터리에 만든다.
- 기본 이름은 `<name>.harness-backup.YYYYMMDDHHMMSS`이다.
- 같은 이름이 있으면 `.1`, `.2`처럼 사용하지 않은 번호를 붙인다.
- 파일과 심볼릭 링크는 원래 형태를 보존하도록 이동한다.
- 여러 충돌은 각각 별도 백업한다.
- 백업 성공을 확인한 후에만 새 링크를 만든다.
- 중간 실패 시 추가 변경을 멈추고 완료된 작업과 실패 지점을 보고한다.
- 백업은 pull, 설치, 제거 과정에서 자동 삭제하거나 자동 복원하지 않는다.

## 완료 보고

작업 결과에는 최소한 다음 내용을 포함한다.

- 수행한 작업과 변경된 경로
- 생성한 백업의 전체 경로
- 전역 지침, Skill, hook, output style 링크의 현재 대상
- 추가하거나 제거한 hook 등록 항목
- 추가, 변경, 제거한 MCP 등록과 로그인이 필요한 서버
- 발견, 설치, 제거, 건너뛴 Skill 이름
- 최초 설치라면 제시한 add-on과 사용자 선택, 수행 결과
- 현재 Git 브랜치와 작업 트리 상태
- 충돌, 건너뛴 항목, 사용자가 이어서 결정할 사항
