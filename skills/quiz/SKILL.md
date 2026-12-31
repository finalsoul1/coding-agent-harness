---
name: quiz
description: Use when the user wants to be quizzed to check their understanding of something already analyzed or explained - code, a diff, a doc, or a concept. Triggers include "퀴즈 내줘", "이해했는지 테스트해줘", "방금 내용으로 문제 내줘", "quiz me". Also invoked by explain-diff as its final verification step.
---

# Quiz

active recall로 이해도를 검증한다. 이미 분석/설명된 내용을 대상으로 문제를 내고, 답을 기다린 뒤에만 정답을 공개한다.

## 1. 출제 대상 확정

- 기본: 대화에서 방금 분석하거나 설명한 내용.
- 사용자가 새 대상(파일/PR/개념)을 지목했고 아직 분석 전이면, 공정하게 출제할 만큼만 가볍게 훑는다. diff/PR/브랜치를 깊게 이해하는 것이 목적이면 explain-diff가 더 적합하다.

## 2. 문제 형식 (이대로 낸다)

핵심 트레이드오프와 로직을 묻는 **중난도 5지선다 5문제**. 단순 사실 암기가 아니라 "왜 이렇게 했는가"를 묻는다.

## 3. 세 단계로 진행한다

1. 5문제와 각 5개 보기만 제시한다. 보기는 A~E가 아니라 1~5 숫자로 매긴다.
2. **멈추고 사용자의 답을 기다린다.** 이 시점에 정답이나 힌트를 노출하지 않는다.
3. 사용자가 답한 뒤에만 정답을 공개하고, 보기별로 왜 맞고 틀린지 해설한다.

정답을 문제와 함께 한꺼번에 공개하면 이해도 검증이 무의미해진다.

## 범위 조절

내용 크기에 맞춰 문항 수를 조절한다. 아주 작으면 3문제로 줄이고, 아주 크면 개념적으로 중요한 부분 위주로 낸다. 형식(5지선다, 답 대기 후 공개)은 유지한다.
