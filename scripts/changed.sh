#!/usr/bin/env bash
# PR 검사 계획(#266): 바뀐 파일 목록(표준 입력, 한 줄에 하나)이 전부 「문서」면 `docs`, 하나라도 아니면 `full` 을 찍는다.
# 「문서」 정의는 여기 한 곳이다 — ci.yml 의 plan 잡이 부른다.
#   git diff --name-only origin/main...HEAD | scripts/changed.sh
# 문서 = 맨 위·하위 *.md, docs/** . 단 시험·검사·빌드가 읽는 것은 문서가 아니다(바뀌면 전체):
#   .github/**               공장 kit(바이트 비교)·프롬프트 md·workflow
#   docs/ops/deploy.md       backend/tests/test_spec_exam_deploy.py 가 읽는다
#   scenarios/** problems-sample/**   시나리오·문제 콘텐츠(description_file 등 md 를 시험·이미지가 읽는다)
# 목록이 비면(바뀐 파일을 못 얻음) 안전하게 full.
set -euo pipefail

is_doc() {
  case "$1" in
    .github/*|docs/ops/deploy.md|scenarios/*|problems-sample/*) return 1 ;;
    *.md|docs/*) return 0 ;;
    *) return 1 ;;
  esac
}

n=0
while IFS= read -r f; do
  [ -n "$f" ] || continue
  n=$((n + 1))
  is_doc "$f" || { echo full; exit 0; }
done
[ "$n" -gt 0 ] && echo docs || echo full
