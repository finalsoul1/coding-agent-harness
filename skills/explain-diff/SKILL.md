---
name: explain-diff
description: Use when the user wants an in-depth explanation of a code change - a diff, branch, or PR - to understand not just what changed but why and how it fits the existing codebase. Triggers include "이 diff/PR/브랜치 설명해줘", "이 변경 원리랑 맥락 알려줘", "코드 변경 깊게 설명", or wanting to check their own understanding of a change.
---

# Explain Diff

코드 변경을 단순 요약하지 않고, 이전 맥락 -> 동기 -> 흐름 순으로 깊게 설명한 뒤 이해도를 검증한다.

## 1. 변경 범위부터 확정한다

- PR/브랜치: 타깃(보통 `origin/develop`)과의 merge-base 기준 **three-dot**으로 본다.
  `git diff origin/develop...HEAD`
  two-dot(`..`)이나 stale 로컬 base로 비교하지 않는다. 워크트리가 develop이 아닌 직전 브랜치에서 갈라질 수 있다.
- 미커밋 작업: `git diff` / `git diff --staged`.
- diff만으로는 부족하다. 바뀐 파일 전체와 인접 호출부/피호출부를 읽어 맥락을 확보한다.

## 2. 아래 순서로 가이드를 생성한다

1. **Background**: 변경 이전의 아키텍처와 이 변경이 푸는 문제.
2. **Intuition**: 핵심 동기와 개념을 작은 구체 예시 + ASCII/텍스트 다이어그램으로. 터미널 렌더용이므로 mermaid는 쓰지 않는다.
3. **Code Walkthrough**: 파일 트리 순이 아니라 개념 흐름 순으로. 여러 파일에 흩어진 관련 hunk를 묶어서 설명한다.

## 3. 이해도 검증 (quiz 스킬)

가이드를 마친 뒤 `quiz` 스킬을 호출해, 방금 설명한 변경으로 active recall 퀴즈를 낸다.

## 범위 조절

변경 크기에 맞춰 깊이를 조절한다. 사소하거나 기계적인 diff는 전체 가이드 없이 인라인으로 설명한다. 매우 큰 PR은 개념적으로 중요한 부분 위주로 다루고, 생략한 부분을 명시한다.
