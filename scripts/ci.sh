#!/usr/bin/env bash
# PR 검사와 같은 검사를 저장소 루트에서 한 명령으로 돈다.
#   scripts/ci.sh <backend|web|agent|factory|kit|release|e2e|all>
#   (factory 는 kit 도 돈다: 공장 장치 한 벌이 facet 정본과 같은지)
# 필요: backend=uv + 접근 가능한 Postgres(POSTGRES_HOST·PORT 등, 기본 127.0.0.1:55440),
#       web=node+npm, agent=go(agent/·proxy/), factory=bash·jq·git (가짜 gh 로 공장 스크립트 시험),
#       release=bash·git·jq·python3 (production 승격 스크립트 시험, 로컬 bare 저장소, 병합 장치 시험),
#       e2e=docker(compose)·node+npm·curl·python3 (개발 스택을 띄워 Playwright 로 브라우저 시험, 127.0.0.1:7777 이 비어 있어야 한다).
set -euo pipefail
cd "$(dirname "$0")/.."

need() { command -v "$1" >/dev/null 2>&1 || { echo "ci.sh: '$1' 가 필요합니다 ($2)" >&2; exit 127; }; }

backend() {
  need uv "backend 시험"
  (cd backend && uv sync --locked && uv run pytest)
}

web() {
  need npm "web 검사 (node 필요)"
  # 디자인시스템(sandcorp-design) 의존성·색 리터럴 검사(#135)와 그 시험.
  node scripts/check_design.mjs
  bash scripts/check_design_test.sh
  (cd web && npm ci && npm run typecheck && npm run test --if-present && npm run build)
}

# Go 모듈 검사: gofmt·vet·test. agent 와 AI 프록시(proxy/)가 같은 Go 판(agent/go.mod)을 쓴다.
gomod() {
  (
    cd "$1"
    out="$(gofmt -l .)"
    if [ -n "$out" ]; then echo "$1: gofmt 가 필요한 파일:" >&2; echo "$out" >&2; exit 1; fi
    go vet ./...
    go test ./...
  )
}

agent() {
  need go "agent·proxy 검사"
  gomod agent
  gomod proxy
}

factory() {
  need jq "공장 스크립트 시험"
  bash .github/factory/test.sh
  # 알림 다리의 Orca 판(#257): kit 이 Orca 판을 받기 전까지 infralab 전용 자리에서 돈다.
  bash scripts/factory-bridge/bridge_test.sh
  kit
}

# 공장 장치 한 벌(kit, #238 ← facet#437): .github/factory/kit.txt 의 파일이 정본(sandcorporation/facet main 의
# .github/factory, 공개)과 바이트까지 같은지 본다. FACTORY_KIT_CANON 에 정본 디렉터리를 주면 받지 않고 그것과 비교한다.
# FACTORY_KIT_REF 는 받을 facet 의 브랜치·태그·커밋(기본 main; 정본 PR 이 병합되기 전 그 커밋과 맞춰 볼 때).
kit() {
  local canon=${FACTORY_KIT_CANON:-} ref=${FACTORY_KIT_REF:-main} tmp=
  if [ -z "$canon" ]; then
    need git "공장 장치 한 벌 검사"
    tmp=$(mktemp -d)
    git init -q "$tmp/facet"
    git -C "$tmp/facet" remote add origin https://github.com/sandcorporation/facet.git
    git -C "$tmp/facet" sparse-checkout set .github/factory
    git -C "$tmp/facet" fetch -q --depth 1 --filter=blob:none origin "$ref"
    git -C "$tmp/facet" checkout -q FETCH_HEAD
    canon="$tmp/facet/.github/factory"
  fi
  local rc=0
  bash .github/factory/kit-check.sh "$canon" || rc=$?
  [ -z "$tmp" ] || rm -r "$tmp"
  return "$rc"
}

release() {
  bash scripts/promote_test.sh
  bash scripts/check_image_pins_test.sh
  bash scripts/check_workstation_env_test.sh
  bash scripts/retry_test.sh
  # 조율자 질문 묶기(#248): deferred spec 의 Open Questions 를 대장에게 올리지 않는 문.
  bash scripts/oq-bundle_test.sh
  # 병합 장치(#164): CI 초록일 때만 병합하는 스크립트(로컬 작업자·공장 공용, #172).
  bash scripts/pr-merge_test.sh
  # 필수 검사 목록 드리프트(#183): ci.yml 잡 == pr-merge.sh REQUIRED. ruleset 쪽은 release.yml ruleset 잡.
  bash scripts/check_required_test.sh
  bash scripts/check_required.sh
  # PR 검사 계획(#266): 문서만 바뀐 PR 의 무거운 단계 건너뜀 판정.
  bash scripts/changed_test.sh
}

# 브라우저 e2e(#168): 개발 스택(compose.dev.yaml + compose.e2e.yaml)을 따로 프로젝트 이름으로 올리고
# web/e2e/*.spec.ts 를 돈 뒤, 성공·실패와 상관없이 컨테이너·볼륨을 지운다. 「사람 확인」을 대신하는 시험이다.
# all 에는 넣지 않는다 — PR 검사의 e2e 잡(ci.yml)이 따로 돈다. 뒤 인자는 playwright test 로 간다(예: e2e -g 붙여넣기).
E2E_PROJECT=infralab-e2e
e2e_compose() {
  docker compose -p "$E2E_PROJECT" -f docker/compose.dev.yaml -f docker/compose.e2e.yaml --profile agent "$@"
}
e2e_down() {
  e2e_compose down -v --remove-orphans >/dev/null 2>&1 || true
}
e2e() {
  need docker "e2e 스택"
  need npm "e2e (node 필요)"
  need curl "e2e 스택 대기"
  # web 포트는 지금 빈 포트를 고른다(고정 포트는 실행기의 임시 포트와 부딪힌다). db·backend 는 호스트에 열지 않는다.
  if [ -z "${INFRALAB_WEB_PORT:-}" ]; then
    INFRALAB_WEB_PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
  fi
  export INFRALAB_WEB_PORT
  if (exec 3<>/dev/tcp/127.0.0.1/7777) 2>/dev/null; then
    echo "ci.sh e2e: 127.0.0.1:7777 을 다른 프로세스(학생 에이전트?)가 쓴다 — 내리고 다시 돌린다" >&2
    exit 1
  fi
  e2e_down
  trap e2e_down EXIT
  local started=$SECONDS
  # 호스트 npm ci 를 먼저 — web 컨테이너의 node_modules 볼륨이 먼저 붙으면 docker 가 web/node_modules 를 root 로 만들어
  # 호스트 npm ci 가 EACCES 로 깨진다(CI 처음 실행에서 겪었다).
  (cd web && npm ci --no-audit --no-fund && npx playwright install ${CI:+--with-deps} chromium)
  e2e_compose build agent proxy
  # agent 컨테이너도 여기서 한 번만 만든다 — 시험 중 다시 만들면 호스트 veth 가 생겨 브라우저 요청이 끊긴다(#227).
  e2e_compose up -d db backend web workstation proxy agent
  local base="http://127.0.0.1:$INFRALAB_WEB_PORT"
  # web 컨테이너는 npm install 뒤 Vite 를 띄운다 — /api 까지 닿아야(로그인 전 401) 준비된 것이다.
  local code="" i
  for i in $(seq 1 120); do
    code="$(curl -s -o /dev/null -w '%{http_code}' "$base/api/accounts/me" || true)"
    [ "$code" = 401 ] && break
    sleep 2
  done
  if [ "$code" != 401 ]; then
    echo "ci.sh e2e: 스택이 4분 안에 뜨지 않았다(/api/accounts/me → $code)" >&2
    e2e_compose logs --tail 40 backend web >&2 || true
    exit 1
  fi
  echo "ci.sh e2e: 스택 준비 $((SECONDS - started))초"
  (cd web && E2E_BASE_URL="$base" E2E_PROJECT="$E2E_PROJECT" npx playwright test "${@:2}")
}

case "${1:-}" in
  backend) backend ;;
  web) web ;;
  agent) agent ;;
  factory) factory ;;
  kit) kit ;;
  release) release ;;
  e2e) e2e "$@" ;;
  all) backend; web; agent; factory; release ;;
  *) echo "사용법: scripts/ci.sh <backend|web|agent|factory|release|e2e|all>" >&2; exit 2 ;;
esac
