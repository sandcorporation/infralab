# infralab

## Agent skills

### Issue tracker

Issues live in GitHub Issues for `sandcorporation/infralab` (via the `gh` CLI). See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` at the repo root plus `docs/adr/`. See `docs/agents/domain.md`.

### Software factory

`spec` 라벨 → Decompose → Odin → Implementer → Verify 가 GitHub Actions(`.github/workflows/factory-*.yml`, 스크립트 `.github/factory/`)에서 돈다. 인수 시험 규칙·켜는 순서·모델 배정은 `docs/adr/0001-software-factory.md`.

### 브라우저 e2e

화면·터미널·에이전트 흐름은 「사람 확인」이 아니라 `web/e2e/*.spec.ts`(Playwright)로 고정한다. `scripts/ci.sh e2e` 가 개발 스택을 띄워 돌고 내린다(127.0.0.1:7777 이 비어 있어야 한다). 옮긴 항목·남긴 항목은 `docs/e2e.md`.

### 시험

새 시험은 test-speed-budget 스킬 「시험 짜는 법」을 따른다: 단위는 DB·네트워크·sleep 없이, DB 는 꼭 필요한 시험만, 공용 데이터는 한 번만 만든다, e2e 는 핵심 흐름만.

### 병합

PR 병합은 `scripts/pr-merge.sh <PR>` 로 한다 — 필수 검사(ci.yml backend·web·agent·exam-proxy-route·e2e·factory) 등록·초록을 기다린 뒤 squash 병합한다. 초록 전 병합은 main ruleset(필수 검사, 예외 없음)이 GitHub 에서 거절한다(#172). 공장도 App 토큰으로 이 스크립트를 써서 병합한다.

## git

이슈·명세·브랜치·커밋·PR 규칙은 project-bootstrap references/6-git-conventions.md 를 따른다.

예외:
- 병합은 `gh pr merge` 대신 `scripts/pr-merge.sh <PR>`(위 「병합」).
- 공장 브랜치는 `factory/spec-<S>`(spec PR)·`agent/issue-<N>`(Implementer PR).
- `exp/` 갈래는 실험용이라 병합하지 않는다(ci.yml 이 PR 을 거절).
- staging 병합 PR 의 `Closes` 는 이슈를 닫지 않으니 staging → main PR 본문에 `Closes` 를 모은다.
