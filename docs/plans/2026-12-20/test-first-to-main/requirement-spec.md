# 요구사항 명세서 — 테스트 먼저 쓰기(v4.15)를 기본 세팅으로 main에 올림

> 작성일: 2026-12-20 · 작업 폴더: `docs/plans/2026-12-20/test-first-to-main/` · 브랜치 `feat/test-list-and-test-first`(기준 `origin/main` `e25bda0`)

---

## 0. 요구사항 원문 (인터뷰 기록)

- 원문(2026-12-20): "테스트 하네스 작업도 메인에 하는데 스터디 노트는 머지할때 그대로 유지하는게 맞고 맥 관련 파일들은 다빼고 메인에 머지 부탁해. 리뷰쪽도 머지 됬을꺼야."
- 기본으로 정한 것(합의 때 한꺼번에 보인다):
  - D01 `origin/main` `e25bda0` 위의 새 브랜치에 로컬 통합 브랜치 `integ/test-first-with-review`(`ed7da1b`)를 합친다(PR #24 때 통한 방법). → 진행 중 결정(log): 병합 이력에 다른 프로젝트의 내용이 남아 있어, 끝 상태만 뜻 단위 커밋으로 쌓는다. 통합 브랜치는 이미 리뷰와 배포 smoke를 지났다.
  - D02 Mac용 설정은 `main`의 것 그대로 둔다: `compat/`(없음), `hooks/deploy.sh`, `playbooks/issue-archive.md`(대상 study-note), `src/core.md`의 아카이브 대상 낱말(study-note), `docs/plans/2026-12-15/macos-port/`(없음). 그 밖에 `main`과 통합 브랜치가 다른 곳은 테스트 먼저 쓰기·통합이 바꾼 것만 남긴다.
  - D03 작업 기록은 PR #24처럼 함께 올린다: `docs/plans/2026-12-19/test-first-and-count/`, `docs/plans/2026-12-19/deploy-integration/`, `docs/plans/NEXT.md`, `docs/measurement-log.md`. 저장소가 공개이므로 로컬 절대 경로는 저장소 상대 경로나 설명으로 바꾸고, 회사 프로젝트의 내용(질문·답, 이름, 경로)은 모두 빼고, 그 프로젝트를 가리켜야 하는 곳은 이름 없는 말("다른 프로젝트")로 바꾼다(사용자 답 2026-12-20: "회사 내용은 다 뺴는게 맞고 그냥 스터디 노트 디플로이 프로젝트로 내용 바꾸자." → 리뷰 뒤 다시 물어 "이름 없는 말로 바꾼다" — 이 저장소의 기록에 실제 study-note 배포 사이트가 나와 틀린 서술이 되기 때문. 뺀 수를 그 자리에 적는다).
  - D04 `src/core.md`는 15,404자 이하. 낱말을 study-note로 두면 글자 수가 달라지므로 다시 잰다.
  - D05 PR은 `main` 대상, 본문에 자동 생성 표식 없음. push는 `junhyeong9812` 계정으로(활성 계정은 바꾸지 않는다). 병합은 PR의 병합 커밋으로.
  - D06 이 Mac의 배포본(`~/.claude`)은 이 작업에서 바꾸지 않는다. 로컬 통합 브랜치와 `mac-local`도 그대로 둔다.

---

## 1. 목표·대상 (필수)

테스트 목록 훅과 테스트 먼저 쓰기 규칙(v4.15, review 방식에서의 목록 검사와 테스트 읽기 시점 포함)을 Mac용 설정 없이 `agent-discipline/harness`의 `main`에 병합한다.

## 2. 경계·불변식 (필수)

- M1 올리는 브랜치에서 `compat/`, `hooks/deploy.sh`, `playbooks/issue-archive.md`, `docs/plans/2026-12-15/`가 `origin/main`과 diff 0이고, `src/core.md`·규칙 문서에 work-notes·harness-compat·macOS 전용 낱말이 `origin/main`보다 늘지 않는다.
- M2 훅과 규칙 문서의 내용은 통합 브랜치와 같다: `git diff integ/test-first-with-review <브랜치> -- hooks playbooks templates src README.md HISTORY.md`에 나오는 차이는 M1의 Mac용 되돌림과 그에 따른 core 글자 수 서술뿐이다.
- M3 `main`에만 있던 변경(PR #24가 기본 세팅으로 바꾼 곳)을 잃지 않는다: `git diff origin/main <브랜치>`의 지운 줄이 테스트 먼저 쓰기·통합이 뜻한 변경뿐이다.
- M4 전체 훅 시험(`PATH`에 호환 경로, `TMPDIR` 실경로)의 실패 이름이 이 Mac의 알려진 아홉과 같다. `hooks/tests/tests.lock`은 `--lock`으로 다시 만든다.
- M5 올리는 기록에 로컬 절대 경로(사용자 홈·임시 디렉터리로 시작하는 경로) 0곳, 다른 프로젝트의 이름·내용 0곳(`origin/main`에 이미 있던 것은 그대로).
- M6 `src/core.md` 15,404자 이하, 조건부 문서 줄 수 상한 그대로.
- 가로지르는 계약: `hooks/gate-guard.sh`의 판정 순서 · `hooks/tests/tests.lock` · `templates/requirement-spec.md`의 표지 줄 · `hooks/deploy.sh`의 manifest와 smoke.
- 불변식 → 지키는 테스트:

<!-- test-list:v1 -->
| 불변식 | 지키는 테스트(이름 = 규칙 문장) | 층 |
|---|---|---|
| M2·M4 | (기존) `hooks/tests/cases/test-list.sh`의 30개 — 통합 브랜치에서 먼저 쓰고 리뷰를 지난 것 | 파서·훅·연결 |
| M3·M4 | (기존) 전체 시험(`bash hooks/tests/run.sh`) 869개 | 전체 |

새 동작이 없어 새 테스트는 쓰지 않는다 — 이미 리뷰와 배포를 지난 내용을 기준 브랜치만 바꿔 올린다.

## 3. 기준소스 (필수)

- 내용: `integ/test-first-with-review` `ed7da1b`(리뷰 두 루프, 이 Mac 배포 smoke 통과). 기본 세팅: `origin/main` `e25bda0`. 둘이 부딪히면 Mac용 설정은 `main`, 그 밖은 통합 브랜치.

## 4. 금지영역 (필수)

- `main` 직접 push, 강제 push, 브랜치·워크트리 삭제.
- `~/.claude` 배포본, 로컬 `integ/test-first-with-review`·`feat/test-first-and-count`·`feat/review-with-user`·`mac-local`, 다른 세션의 워크트리(읽기만).
- `gh auth switch`, 토큰 출력·기록. 커밋·PR 본문에 자동 생성 표식.
- 새 훅·새 규칙·새 의존성(내용을 바꾸지 않는다).

## 5. 검증 방법 (필수)

- M1·M2·M3·M5: 위에 적은 `git diff`·grep을 메인이 직접 돌려 결과를 log에 적는다.
- M4: 전체 `run.sh`를 워커와 메인이 한 번씩. `test-list.sh`·`review-mode.sh`·`req-check-gate.sh` 따로.
- M6: 글자 수·줄 수.
- 리뷰: 내용은 통합 작업에서 듀얼 리뷰 두 루프를 지났다. 이 작업에서 새로 생기는 것(기준 브랜치 바꾸기, Mac용 되돌림, 기록의 경로·이름 바꾸기)에 듀얼 1패스(Opus 둘) + 재점검.
- PR의 CI(있으면) 통과를 본 뒤 병합.

## 6. stakes (필수)

- 판정: 높음 — 쓰기를 막는 훅과 정책 문서를 공개 `main`에 올린다. 다만 내용은 이미 검증을 지났고 이 작업이 바꾸는 것은 기준 브랜치와 Mac용 설정·기록의 표기다.

---

## 7. 자율성

- [x] auto
- [ ] lazy
- [ ] review

**커밋과 push의 허가 범위**

- [x] push, PR 생성, `main` 병합까지
- [ ] 매번 묻기

## 8. load-bearing 가정

- A1 `origin/main` 위에서 통합 브랜치를 합치면 Mac용 파일이 더해지는 쪽으로 들어온다(`main`의 되돌림이 저절로 남지 않을 수 있다) — 합친 뒤 M1의 diff로 바로 확인하고, 다르면 `main`의 것으로 되돌린다.

## 9. task 분해

### task 01 — 기준 브랜치를 바꿔 합치고 기본 세팅으로 맞춤

- **결과**: 브랜치가 M1~M6을 지킨다.
- **끝났을 때의 모습**: 병합 커밋, Mac용 되돌림, 다시 만든 `tests.lock`, 경로·이름을 바꾼 기록.
- **다음 task에 주는 영향**: task 02가 이 브랜치를 올린다.
- **분기**: 없음.
- **검증**: 5절 전부.
- **강도**: 높음

### task 02 — push, PR, 병합, 마감

- **결과**: `main`에 병합됐다.
- **끝났을 때의 모습**: PR, 병합 커밋, NEXT·측정 행·완료 요약.
- **다음 task에 주는 영향**: 없음.
- **분기**: 없음.
- **검증**: 병합 뒤 `origin/main`에서 M1·M4 표본 확인.
- **강도**: 낮음(실행은 메인이 직접)

### 분기의 답

| 분기 | 답 | 받은 시각 |
|------|----|-----------|
| 없음 | — | — |

---

## 승인 상태

- [x] 필수 6칸 전부 기입
- [x] 사용자 합의 → SPEC=1 (2026-12-20 — 허가 범위 "push, PR 생성, main 병합까지", 결정 11건 "그대로 올린다")
- [x] 자율성 선택 → MODE 기록 (auto)
