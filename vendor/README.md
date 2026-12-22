# Vendor sources

이 디렉터리는 Skill이 참조하는 외부 원본을 재현 가능한 revision으로 보관한다. 설치 대상이 아니며 `OPERATIONS.md`의 convention 기반 발견은 최상위 `skills/`만 처리한다.

`vercel-react-best-practices`는 Vercel의 `vercel-labs/agent-skills` 중 `skills/react-best-practices`에서 가져왔다. upstream `SKILL.md`가 MIT license를 선언한다. 정확한 source, path, revision은 `lock.json`에 기록한다.

보관한 파일은 revision과 비교할 수 있도록 원문을 수정하지 않는다. 이 때문에 upstream의 Markdown hard break를 포함한 공백은 `.gitattributes`에서 vendor 경로의 whitespace 검사를 제외해 보존한다.

`superpowers/`는 `obra/superpowers` v7.0.2의 `systematic-debugging`과 `writing-skills` 원문과 MIT `LICENSE`다. `skills/systematic-debugging`과 `skills/writing-skills`는 이 원문을 한국어로 줄여 다시 쓴 판이라 원문과 줄 단위로 대응하지 않는다. upstream을 갱신할 때는 원문끼리 비교해 바뀐 판단만 고친 판에 반영한다.

생성된 전체 문서인 upstream `AGENTS.md`는 개별 `rules/`와 내용이 중복되어 포함하지 않는다. 갱신할 때는 현재 변경사항을 덮어쓰지 말고 새 revision의 diff와 license를 먼저 확인한 뒤 사용자 승인을 받는다.

`frontend-design/`은 Anthropic `anthropics/skills`의 `skills/frontend-design` 원문과 Apache-2.0 `LICENSE.txt`다. `web-design-guidelines/`는 `vercel-labs/agent-skills`의 `skills/web-design-guidelines` 원문이다. `agent-skills` 저장소에는 LICENSE 파일이 없고 README에서 MIT를 선언한다. 그래서 동봉한 `references/command.md`의 원 저장소 `vercel-labs/web-interface-guidelines`의 MIT `LICENSE`를 `web-design-guidelines/LICENSE`에 두고, 설치되는 `skills/web-design-guidelines/`에도 같은 파일을 둔다.

`skills/frontend-design`과 `skills/web-design-guidelines`는 원문에서 frontmatter `description`만 한국어 트리거로 바꾼 판이다. `skills/frontend-design/SKILL.md`에는 Apache-2.0 제4조 (b)항이 요구하는 변경 고지로 frontmatter 주석 한 줄을 더했다. upstream을 갱신할 때는 새 원문으로 `vendor/frontend-design`·`vendor/web-design-guidelines`와 `skills/frontend-design`·`skills/web-design-guidelines`를 덮어쓰고, `description`과 변경 고지 주석만 다시 적용한 뒤 `lock.json`의 revision을 바꾼다. `web-design-guidelines` 본문의 「Updating the Guidelines」 절은 upstream 저장소용 절차라서 이 저장소에서는 따르지 않는다.
