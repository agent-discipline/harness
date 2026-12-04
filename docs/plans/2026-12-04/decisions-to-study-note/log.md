# log — 의사결정 문서를 study-note로 옮기고 하네스에서 빼기

> 작업 폴더의 두 번째 파일(명세서와 한 쌍). 메인이 단일 writer. 같은 폴더의 `decisions.md`는 훅이 선택 질문과 답을 덧붙이는 파일이라 손으로 쓰지 않는다.
> 발생 시점에 append — 사후 재구성 금지.

## 타임라인

| 시각 | 사건 | 결과/결정 |
|------|------|----------|
| 12-04 17:49 | 요구사항 수신 — 사용자(12-04, 앞 작업 `docs/plans/2026-11-22/service-communication-http-default/` log 17:44 행): "셋 다 그대로 확정하고 진행하자 그리고 설계 판단 기준도 굳이 하네스에서 빼자. … 기존 인터뷰 형태로 회귀하고 스터디 노트에 작성하는게 맞다고 보거든 스터디 노트형식으로 전부 옮기자." 이어서 "task 01 닫고 이관 작업 명세 열자", "스터디 노트에 전부 이전하기로 한거 아니야?" | 메인이 읽은 것(읽기만): 하네스에서 의사결정 문서를 가리키는 곳 — `src/core.md:75`(덜 만드는 순서 ⑤의 전환 기준)·`:136`(조건부 문서 표), `templates/requirement-spec.md:35`(등급 표)·`:73-77`(새 의존성·새 기술을 더할 때의 선택)·`:88`(서킷 브레이커), `playbooks/build-less.md:10-11,28`, `playbooks/design-taste.md:35`, `README.md:170`, 폴더 `playbooks/decisions/`(병합 전 브랜치 `docs/communication-reliability`에는 여섯 파일 — ROUTING, service-communication, messaging, client-communication, communication-reliability, shared-code. 지금 브랜치 `docs/communication-decisions`에는 넷). study-note: 루트 README(인출 기반 — 주제마다 `1-question`·`2-summary`·`3-answer`), `cs/README.md`의 작성 규칙이 cs 주제의 정본, `lab/`(실험 프로젝트 포트폴리오), `issue/`(CS 패턴 카드). 이 log를 만들 때 `connection-pool-lab`의 테스트 워커가 마지막 테스트 실행 중이었음(게이트가 초기화됨 — 그 워커가 테스트 파일을 더 고쳐야 하면 이 명세가 합의될 때까지 막힌다) |
| 12-04 18:06 | 인터뷰 1회(질문 도구 4건 — `decisions.md`) | 넣는 꼴 = 사용자의 말: "결국 의사결정 폴더 하나에 그냥 트리구조로 의사결정 구조로 하되 각 CS주제를 링크해서 별도 트리 폴더랑 각 주제들은 세 파일로 만들고 각실험을 진행하며 해당 cs지식을 해당 데이터 바탕으로 작성하자 이게 1번이 맞아?" — 메인의 읽기: 권한 안(주제는 세 파일 + 지도)과 같은 방향이고, 지도가 한 장이 아니라 의사결정 폴더의 트리다(메인이 그렇다고 답함) · 빼는 범위 = 전부 뺀다 · 원본과 차례 = "그냥 메인에 푸시해서 합치고 히스토리 남기게 그리고 그 후 전부 제거해서 main에 푸시해서 하네스 처리하고 그다음 배포로 우리 하네스에 뺴서 적용하면 되지." — 병합하지 않은 브랜치를 먼저 `main`에 합쳐 이력을 남기고, 그 뒤 지우는 변경을 `main`에 올리고 배포 · 순서 = task 01을 닫고 이관 먼저. 이어서 사용자: "이전 작업부터 해야되지않아?" → `connection-pool-lab` task 01의 회수 검증부터 돌리는 중 | 메인이 본 것(study-note, 읽기만): cs는 커리큘럼 20영역이고 주제 폴더는 `NN-slug/`에 세 파일 + `metadata.md`, 검사기(`check_notes.py`)가 꼴을 본다. **이미 있는 주제**: `cs/database/21-connection-pooling`·`22-database-side-timeouts`·`09-index-design`·`32-replication-leader-follower`·`33-partitioning-and-sharding`·`30-caching-with-databases` 등 — 실험이 닿는 주제가 대부분 이미 초안으로 있다(새로 쓰기보다 실험의 데이터로 고쳐 쓰는 일이 된다). `lab/`은 실험마다 README 하나("cs/ 추출 후보"에 링크). 남은 물음(다음 인터뷰): 의사결정 트리 폴더의 자리(cs 밖의 새 최상위 폴더인가), 하네스 쪽 강도와 리뷰, 올리기 범위 |
| 12-04 18:06 | 사용자: "의사결정 폴더는 cs 밖 최상위 폴더로 두자" | study-note의 최상위에 의사결정 폴더를 새로 둔다(이름은 명세에서). cs의 검사기와 커리큘럼 표는 그 폴더를 보지 않는다 |
| 12-04 18:17 | 세션이 끊겼다 다시 이어짐(사용자: "다시 진행해보자 끊겼네"). 끊기며 묻던 인터뷰 2회(질문 도구 3건)를 다시 물음 — `decisions.md` | 이번 범위 = 트리 + 실험 정리, cs 주제 고쳐 쓰기는 다음 · 하네스 강도 = 높음 그대로 · 올리기 = 둘 다 PR 병합까지, 배포 전에만 확인. 메인이 본 것: 하네스 `origin/main`이 `200b56f`(PR #18 — 다른 작업)로 앞서 있고 `docs/communication-reliability`(`5e8cb18`)는 그 조상이 아님 → 합칠 때 `src/core.md`·템플릿·훅 테스트에서 부딪힐 수 있음(명세 8절 가정 1). `docs/communication-decisions`(지금 이 폴더의 브랜치, `fb4b336`)는 `docs/communication-reliability`의 조상 |
| 12-04 18:17 | 명세 합의(질문 도구) — "이대로 진행, auto" | 게이트 기록(`set-state` spec-approved, mode auto). task 넷: 01 병합 → 02 study-note의 `decisions/` 트리 → 03 `lab/`의 통신 실험 README → 04 하네스에서 빼기와 배포. 설계 선검증: 동작 불변식 없음(지우는 변경 — 새로 생기는 동작이 없다). `connection-pool-lab` task 01의 회수 검증이 도는 중 — 그것을 닫은 뒤 task 01을 시작 |
| 12-04 19:15 | `connection-pool-lab` task 01을 닫고 병합함(그 저장소 PR #1, `7c7275d` — 기록은 그 저장소 `docs/plans/2026-12-04/pool-experiment/`). 사용자: "검증 끝나면 task 01 닫고 병합부터 진행하자" → **task 01(병합) 시작** | 요구를 아래 표에 옮김. 강도 높음이지만 이 task는 내용을 새로 쓰지 않는 git 병합이라 메인이 직접 함(발행 조작 — core §5) |
| 12-04 19:15 | 가정 1의 확인 — 임시 worktree(`<스크래치>/merge-try`, `origin/main` `200b56f`)에서 `docs/communication-reliability`(`5e8cb18`)를 합쳐 봄 | 부딪힌 곳은 `HISTORY.md` 한 곳: v4.9 행을 양쪽이 고침. 두 행을 글자 단위로 견주니 브랜치 쪽이 `main` 쪽에 통신 task 05의 서술 두 조각을 더한 것(지운 글자 0) → v4.9 행은 브랜치 쪽, v4.10 행(요구 대조 — `main`에만 있음)은 `main` 쪽을 남김. 저절로 합쳐진 것: `README.md`, `templates/requirement-spec.md`, `playbooks/decisions/` 다섯. 합친 나무에서 `bash hooks/tests/run.sh` → **569 passed, 0 failed, 0 skipped**. `src/core.md` 15,370자(상한 15,404). `playbooks/decisions/shared-code.md`와 core의 전환 기준은 이미 `main`에 있었음(하네스 다듬기가 앞서 병합됨) |
| 12-04 19:15 | 병합 커밋 `b4fd161`(브랜치 `merge/communication-reliability`, 부모 둘)을 만들고, 커밋되지 않은 채 있던 작업 기록을 넣음: 앞 작업 `docs/plans/2026-11-22/service-communication-http-default/`(명세·log·`decisions.md`·`research/`)와 이 작업 폴더 | 올리기 전에 기록의 개인 경로를 `main`의 관례(`9dbe45b`)대로 줄임 — 홈 경로를 `~/`로, 세션 임시 폴더를 `<스크래치>`·`<세션 임시 폴더>`로(다섯 파일 + `research/…/apply.py`). **예외 하나**: 훅이 쓰는 앞 작업의 `decisions.md` 422행(사용자의 답 안에 든 홈 경로 한 곳)도 같은 식으로 줄임 — 공개 저장소에 올라가는 것이라 손대지 않는다는 규칙보다 노출을 줄이는 쪽을 택함(글의 뜻은 그대로). 스테이징한 추가 행에 홈 경로·메일·토큰 0건 |

## 진행 중 결정 (합의 뒤 기록하고 진행한 것 — 마감 때 사용자 확인, `playbooks/task-units.md` §4)

| 시각 | task | 결정 | 왜 묻지 않았나 | 뒤 task가 기대나 |
|------|------|------|----------------|------------------|

## 요구 대조 (log에 표 하나 — task는 첫 칸으로 가른다 · core §4)

<!-- req-check:v1 -->
| task | 원문 위치 | 요구 | 만든 곳 / 넘긴 곳 | 상태 |
|---|---|---|---|---|
| T01 | 명세 2절 | 병합하지 않은 브랜치를 먼저 `main`에 합쳐 이력을 남긴다(PR의 병합 커밋으로) | | 열림 |
| T01 | 명세 2절 | `main`에 그 사이 들어온 변경의 동작과 훅 테스트가 그대로 통과한다 | | 열림 |
| T01 | 명세 2절 | `src/core.md`가 글자 수 상한을 넘지 않는다 | | 열림 |
| T01 | 명세 9절 task 01 | 커밋되지 않은 작업 기록이 `main`에 들어간다(공개하면 안 되는 것 없이) | | 열림 |
| T01 | 명세 9절 기본으로 정한 것 | 병합하지 않은 다른 브랜치가 `main`에 이미 들었는지 확인만 한다 | | 열림 |

## 고장 내기

| 불변식 | 테스트 | 고장 낸 곳(file:line · 바꾼 내용) | 실패 메시지 첫 줄 | 되돌린 뒤 통과 |
|--------|--------|-----------------------------------|-------------------|----------------|

## 리뷰 ledger

| id | task | first_seen_loop | source | 근거(file:line) | repro | impact | need | disposition | status | fixed_in_loop |
|----|------|-----------------|--------|-----------------|-------|--------|------|-------------|--------|---------------|

### 후보

| id | task | 지적 | 멈춘 질문과 근거 | 우선순위(S/A/B) | 목표에 필요 | NEXT |
|----|------|------|------------------|-----------------|-------------|------|

## 생략한 검증

## 완료 요약 (마감 시)
