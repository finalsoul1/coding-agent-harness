---
name: web-design-guidelines
description: 이미 작성된 UI 코드를 Vercel의 Web Interface Guidelines 기준으로 점검할 때 사용한다. 접근성, focus 표시, 폼, 터치 영역, 다크 모드, 애니메이션 등이 점검 대상이다. "UI 점검해줘", "접근성 확인해줘", "focus·터치 영역 괜찮아?", "웹 가이드라인 기준으로 봐줘" 같은 요청에 쓰며, 개인 프로젝트와 업무 저장소를 가리지 않는다. 화면을 새로 설계하는 일(frontend-design, gestalt-ui-design), 구현이 시안과 일치하는지 보는 QA(ds-design-qa 등), 코드 구조 리뷰(slop-review, frontend-fundamentals)에는 사용하지 않는다.
metadata:
  author: vercel
  version: "1.1.0"
  argument-hint: <file-or-pattern>
---

# Web Interface Guidelines

Review files for compliance with Web Interface Guidelines.

## How It Works

1. Read the bundled guidelines at [references/command.md](references/command.md)
2. Read the specified files (or prompt user for files/pattern)
3. Check against all rules in the guidelines
4. Output findings in the terse `file:line` format

## Guidelines Source

The rules are bundled with this skill in the [references/command.md](references/command.md) file. Read that file before each review. Do not fetch rules from the network.

The snapshot is pinned to a specific upstream commit:

Source: https://github.com/vercel-labs/web-interface-guidelines/blob/434b7f91364665f2f733b310ec54809bf8f37937/command.md

SHA-256: `d246b026f4f29b5823a9cc857f9edf3d2507002e055e32040cadeaf3b38e0234`

The file contains all the rules and output format instructions.
Where it says `$ARGUMENTS`, use the files or pattern the user asked to review.

## Updating the Guidelines

To update the snapshot to a newer upstream version:

1. Get the latest commit SHA: `gh api repos/vercel-labs/web-interface-guidelines/commits/main --jq .sha`
2. Download it: `curl -fsSL https://raw.githubusercontent.com/vercel-labs/web-interface-guidelines/<SHA>/command.md -o references/command.md`
3. Review the changes, then update the Source URL and SHA-256 above (`shasum -a 256 references/command.md`)
4. Regenerate `skills/web-design-guidelines.zip` so it matches the updated folder

## Usage

When a user provides a file or pattern argument:
1. Read [references/command.md](references/command.md)
2. Read the specified files
3. Apply all rules from the guidelines
4. Output findings using the format specified in the guidelines

If no files specified, ask the user which files to review.
