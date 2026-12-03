#!/usr/bin/env bash
# scripts/changed.sh 시험(#266): 문서만 → docs, 코드 섞임·시험이 읽는 문서·빈 목록 → full.
set -u
cd "$(dirname "$0")/.."
fails=0
expect() { # expect <이름> <기대> <줄...>
  local name=$1 want=$2; shift 2
  local got; got=$(printf '%s\n' "$@" | bash scripts/changed.sh)
  if [ "$got" = "$want" ]; then echo "  ok   $name"; else echo "  FAIL $name: $got, want $want"; fails=$((fails + 1)); fi
}
expect "맨 위 md" docs README.md GLOSSARY.md
expect "하위 md·docs" docs agent/README.md docs/e2e.md docs/adr/0001-software-factory.md
expect "문서+코드" full README.md backend/accounts/models.py
expect "코드만" full web/src/App.tsx
expect "시험이 읽는 deploy.md" full docs/ops/deploy.md
expect "다른 docs/ops 문서는 문서" docs docs/ops/other.md
expect "공장 kit md" full .github/factory/decompose.md
expect "workflow" full .github/workflows/ci.yml README.md
expect "시나리오 md" full scenarios/ec2-unreachable/README.md
expect "문제 샘플" full problems-sample/x/README.md
expect "docs 아래 비문서(이미지)도 docs" docs docs/diagram.png
expect "빈 목록" full
[ "$fails" -eq 0 ] && echo "changed_test: 통과" || { echo "changed_test: $fails 실패"; exit 1; }
