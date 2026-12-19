# log — 라이브 타임라인 + 리뷰 ledger

> 작업: `feat/test-first-and-count`(v4.14)를 지금 배포된 `feat/review-with-user` 위에 합쳐 이 Mac에 배포한다.
> 명세: 같은 폴더 `requirement-spec.md`. 선택 질문·답: `decisions.md`(훅이 씀).
> 사건 제목의 시각은 세션에서 어림해 적은 것이라 `decisions.md`의 훅 시각과 어긋난 곳이 있다 — 차례는 적힌 순서가 맞다.

## 타임라인

### 2026-12-20 01:10 — 작업 시작(사용자 지시)
- 결과: 사용자 "하네스 진행하자. 우리쪽에 적용까지하고 테스트 한번 정리하는거 진행해놓고 [다른 프로젝트 작업 — 싣지 않음]부터 보면 된다는거지?" → 순서 = 하네스를 이 Mac에 적용 → 다른 프로젝트(저장소 밖 서버 작업)의 테스트 정리 → 그 프로젝트의 다음 작업.
- 결과: 적용 길을 물음 — 답 "두 브랜치를 합친 배포용 브랜치를 만든다"(원문은 앞 작업 폴더 `docs/plans/2026-12-19/test-first-and-count/decisions.md` — 브랜치 `feat/test-first-and-count`).
- 수치(메인이 직접 확인): 배포본 `~/.claude/hooks/gate-guard.sh`·`state-lib.sh`는 `feat/review-with-user` `32cef1b`와 diff 0. `origin/main` `e9c8275`와는 85줄·176줄 다름. `mac-local`은 `feat/review-with-user`의 조상(그 브랜치가 Mac용 설정을 이미 담는다).
- 수치: `git merge-tree --write-tree feat/test-first-and-count feat/review-with-user` — 충돌 6: `HISTORY.md`, `README.md`, `hooks/gate-guard.sh`, `hooks/state-lib.sh`, `hooks/tests/tests.lock`, `playbooks/task-units.md`. `src/core.md`는 글자 충돌은 없으나 양쪽이 15,404자·15,402자(상한 15,404).
- 결과: 저장소 밖 작업 트리와 브랜치 `integ/test-first-with-review`(기준 `feat/review-with-user` `32cef1b`)를 만듦. 다른 세션의 브랜치와 폴더(하네스 저장소의 기본 작업 트리)는 건드리지 않음.
- 확인 못 한 것: 배포 smoke가 이 Mac에서 통과하는 조건 — `hooks/deploy.sh`의 알려진 실패 목록은 9개인데 `e9c8275`에서 본 실패는 26개였다. 지금 배포본이 어떻게 smoke를 지났는지는 보지 않음. 합친 브랜치에서 전체 시험을 돌려 확인한다.

### 2026-12-20 01:40 — 명세 합의 + 병합 전 기준(잘못 잰 것)
- 결과: 사용자 "1번 진행 2번 오토로 진행하자" → `set-state spec-approved`, `mode auto`. 앞 작업의 마감 확인 둘(진행 중 결정, 먼저 쓴 시험 같이 읽기)에는 답이 없었다 — 배포 전에 다시 묻는다.
- 수치: `feat/review-with-user` 쪽 전체 `run.sh`(호환 경로만, `TMPDIR` 그대로) — 811 통과 / 27 실패 / 1 건너뜀. 아래 선검증에 따라 이 값은 기준으로 쓰지 않는다(`TMPDIR`가 `/var` 심링크).
- 결과: 이 폴더 `decisions.md`에 그 프로젝트의 질문·답이 적힘 — 훅이 지금 작업에 적는다. 그 프로젝트의 작업 폴더 log에 옮겨 적는다(이 저장소의 `decisions.md`에서는 뺌).

### 2026-12-20 02:15 — 설계 선검증 보고(Opus, 읽기 전용 · 215,172 토큰) → 명세를 고침
- 결과: 명세대로 하면 틀리는 곳 둘 — ① 실제 공통 조상은 `56eb1be`이고 병합이 Mac용 설정(`compat/macos/`, `hooks/deploy.sh`의 알려진 실패 블록 13줄, `playbooks/issue-archive.md`의 대상, core의 낱말)을 충돌 없이 지운다 → 그대로 배포하면 smoke에서 떨어져 복원 ② "26개 실패"는 `TMPDIR` 실경로 없이 잰 값 — 17개는 `TMPDIR`의 `/var`가 심링크(실경로가 다름)라서.
- 수치(메인이 직접 확인): `git merge-base HEAD feat/test-first-and-count` = `56eb1be` · `git diff --stat HEAD <merge-tree 결과> -- compat hooks/deploy.sh playbooks/issue-archive.md` = 13파일 −292줄.
- 결과: 명세 반영 — I6을 "알려진 실패 아홉과 같다"로, I7(Mac용 설정 diff 0)을 더함, 목록 I3 줄에 대조군, D05에 v4.15.
- 결과: 그 밖의 판정 — 충돌 다섯은 글자 위치만 겹침(풀이 있음), `task-units.md` 한 줄은 뜻이 부딪힘(review 모드에서 먼저 쓴 테스트를 언제 같이 읽나 — 사용자에게 묻는다). A1 맞음(`review_gate`는 `RQ_NOTICED`·stdout을 쓰지 않는다). 새 테스트는 `test-list.sh`의 기존 도우미로 쓸 수 있고 사본에서 고장 내기 둘로 갈림길을 가름. core 자동 병합 15,449자(45자 넘침) — 옮길 후보 A(§1의 리팩토링 한 줄 −64, §8 표와 `refactoring.md`에 이미 있음)·B·C. 배포 명령은 호환 경로와 실경로 `TMPDIR`를 함께 준다.
- 결과: 메인이 고른 것 — core는 후보 A(진행 중 결정).
- 확인 못 한 것: 진짜 `run.sh`(lock 포함) 전체 실행과 `--lock` 재생성, 실제 배포 smoke(선검증은 사본에서 시험 파일을 따로 돌림 — 866개 가운데 실패 9, 이름이 알려진 목록과 같음).

### 2026-12-20 04:20 — 병합 워커(Opus · 167,787 토큰) 회수
- 결과: 병합 커밋 `095a6fc`(부모 `cd1f02a`·`18348ba`). 충돌 여섯 풀이, Mac용 설정 되돌림, 테스트 목록 쪽 v4.15, core에서 §1 리팩토링 줄을 뺌, `refactoring.md:3`에 review, `--lock` 재생성(36 files, 866 tests). review 분기의 `test_list_gate` 호출과 새 테스트 둘은 다음 단계.
- 수치(메인 재실행): 전체 `run.sh`(호환 경로 + 실경로 `TMPDIR`, HEAD `f860664`) 856 통과 / 9 실패 / 1 건너뜀, 무결성 경고 없음. 실패 이름 = `test_dc_06_no_python3_cannot_count_notice test_dr_ad_23 test_dr_ad_24 test_dr_ad_24b test_dr_ad_26 test_dr_rr_17 test_sd_13 test_wn_13b test_wn_14b`(알려진 아홉과 같음).
- 수치(메인이 직접 확인): `git diff 32cef1b HEAD -- compat docs/plans/2026-12-15 hooks/deploy.sh playbooks/issue-archive.md` 0바이트 · core 15,385자 · `32cef1b` 대비 바뀐 파일 26개(훅 4, 플레이북 8, 템플릿 2, core, 나머지 docs) — 범위 밖 파일 없음 · 호출 자리 `gate-guard.sh:769-771`(auto), `:780-782`(review — 목록 검사 없음), `:796-802`(lazy).
- 워커 보고(메인 미확인): I4 대조표(양쪽이 더한 줄 가운데 빠진 것은 모두 의도한 변경), 줄 수 `task-units.md` 80·`review-triage.md` 80·`testing.md` 77·`review.md` 109·`refactoring.md` 56. 워커 1회차 시험은 훅이 `decisions.md`에 덧붙여 무결성 경고가 났고 2회차가 위와 같은 수.
- 남은 곳: `gate-guard.sh:565-566`의 `test_list_gate` 주석과 README "테스트 목록 칸" 절이 review를 말하지 않음 — 다음 단계에서 함께 고친다.
- 결과: `decisions.md`를 커밋(`f860664`). 그 사이 그 프로젝트의 작업 폴더를 만들어 지금 작업이 바뀌었다가 `task-switch`로 이 작업에 돌아옴.

### 2026-12-20 08:40 — 새 테스트 둘 먼저(Opus · 109,989 토큰) → 필요성 리뷰(Opus 읽기 전용 · 120,623) → 구현(Opus · 111,237) 회수
- 결과: 테스트 커밋 `35eaca2`(h11·h12, `hooks/tests/cases/test-list.sh` +56). 수치(메인 재실행): 그 시점 27 통과 / 2 실패 — `h11-review-exit2`, `h12-both-word`.
- 결과: 필요성 리뷰 지적 넷 — ① review 모드에서 "요구 대조가 목록보다 먼저"를 지키는 테스트가 없다(리뷰어가 사본에서 `test_list_gate`를 `req_check_gate` 앞에 둔 구현이 `test-list.sh` 29/29·`review-mode.sh` 58/58 통과함을 재현) ② review 모드의 워커 쓰기를 보는 assert가 없다(재현) ③ h11의 auto 블록 중복(미실행) ④ h12 (나)의 대기 낱말·T01 assert는 `review-mode.sh` 몫(해 없음).
- 결과: 메인의 가름 — ① 더함(h13, 갈림길 테스트) ② h12 (가)의 쓰는 이를 워커로 ③ 그대로 ④ 그대로 + 주석 한 줄.
- 결과: 구현 커밋 `fdb5c91`(h13 + h12 조임) · `094a996`(`gate-guard.sh:781` review 분기에 `test_list_gate`, `:540`·`:566-567` 주석, `HISTORY.md:47`, `tests.lock` 36 files 869 tests). README는 테스트 목록 서술에 모드 구분이 없어 고치지 않음.
- 수치(메인 재실행, HEAD `094a996`): `test-list.sh` 30 통과 / 0 실패 · `review-mode.sh` 58 통과 / 0 실패 · `35eaca2..HEAD` 바뀐 파일 넷(`HISTORY.md`, `hooks/gate-guard.sh`, `hooks/tests/cases/test-list.sh`, `hooks/tests/tests.lock`) · 작업 트리 깨끗.
- 워커 보고(메인 재실행은 다음 사건): 전체 `run.sh` 859 통과 / 9 실패 / 1 건너뜀, 실패 이름 = 알려진 아홉, I7 diff 0.
- 확인 못 한 것(워커): review 분기에서만 워커를 건너뛰는 고장은 따로 재현하지 않음 · h13의 T00 줄이 함께 읽기 대기 목록에 드는지.

### 2026-12-20 09:40 — 듀얼 리뷰 루프 1·2(Opus 둘 · 읽기 전용), 지적 반영(Opus · 109,716 토큰), 읽기 시험
- 수치(메인 재실행, HEAD `422fd29` — 훅은 `094a996`과 같음): 전체 `run.sh` 859 통과 / 9 실패 / 1 건너뜀, 무결성 경고 없음, 실패 이름 = 알려진 아홉. 약 10분 30초(리뷰어 둘이 함께 돌던 상태).
- 결과: 루프 1 — 리뷰어 A(훅 동작 · 154,883 토큰) 지적 셋, 리뷰어 B(문서·배포 · 201,778 토큰) 지적 다섯. 막아야 할 결함 없음(병합 손실·순서 오류·fail-open 없음 — A가 사본 probe 아홉으로 확인). 판정은 아래 ledger.
- 결과: 반영 커밋 `7d7b398`(README:210·212·284, `HISTORY.md:47`, `gate-guard.sh:24`·`state-lib.sh:916` 주석 — 실행 줄 변화 0). 수치(메인 재실행): `test-list.sh` 30/0 · `review-mode.sh` 58/0 · `req-check-gate.sh` 50/0 · `bash -n` 통과 · `git diff 422fd29 7d7b398 -- hooks`의 주석 아닌 줄 0.
- 워커 보고(메인 미재실행): 반영 뒤 전체 `run.sh` 859 / 9 / 1, 실패 이름 같음, 580초(23:41:05~23:50:45) — smoke 상한 900초 안.
- 결과: 읽기 시험(명세 5절 — core에서 줄을 옮김): 새 Opus 워커 둘(64,685 · 66,313 토큰), 사례 (가) review (나) auto에서 리팩토링 착수. 줄을 뺀 판·빼기 전 판 모두 §8 표로 `refactoring.md`에 닿아 고정 순서 ①~⑤를 따름(기대와 같음). 오염: 워커 맥락에 배포본 core(그 줄이 아직 있음)가 들어온다 — 인용은 지정 파일에서만 나왔으나 없앨 수 없음.
- 결과: 루프 2(같은 리뷰어 둘이 `422fd29..7d7b398`만) — 새 결함 없음. B의 L2-1(긴급인 review 작업에서는 "목록의 메시지만"이 맞지 않는다)은 A-1과 같은 경로 — README:210의 괄호 문장을 메인이 한 줄 고침. 새 실결함이 없어 리뷰를 닫는다.
- 결과: 명세를 고침 — D07에 배포 명령 전체(B-5·A-2), 5절의 "병합 전 기준 둘·합집합"을 I6에 맞춤.
- 수치: 배포 미리보기(`deploy.sh --dry-run`) — 다른 파일 17(훅 4: `gate-guard.sh`·`state-lib.sh`·`tests/cases/test-list.sh`(새 파일)·`tests/tests.lock`, `core.md`, `HISTORY.md`, 플레이북 9, 템플릿 2), 배포본에만 있는 파일 0.

### 2026-12-20 00:25 — 사용자 답 셋 + 배포(T02)
- 결과: 사용자 답(원문 `decisions.md`) — 배포 "지금 배포한다" · review 방식에서 먼저 쓴 테스트 = "task를 닫을 때의 함께 읽기에서 같이 본다" · 앞 작업의 마감 확인 둘 = "배포 뒤에 같이 본다".
- 결과: 배포 직전 재확인 — 브랜치 `integ/test-first-with-review`, HEAD `c6a741b`, 작업 트리 깨끗.
- 수치: `PATH=… TMPDIR=… bash hooks/deploy.sh` rc 0 — "smoke 검증 통과", "배포 완료 (diff 0 검증)", 백업은 배포본 옆의 백업 디렉터리. 00:14:46~00:24:32(586초).
- 수치(메인이 직접 확인): 배포본과 통합 브랜치가 같음 — `hooks/gate-guard.sh`·`hooks/state-lib.sh`·`hooks/tests/cases/test-list.sh`·`playbooks/testing.md`·`HISTORY.md`·`core.md`(`cmp`). 배포본 `gate-guard.sh:770`에 `test_list_gate`.
- 남은 것: review 방식의 테스트 읽기 시점을 규칙 문서에 반영(이번 배포에 없음 — 다음 배포에 묶음) · 새 세션에서 빈 목록 명세로 차단을 한 번 보기 · 앞 작업의 결정 11건과 시험 27개 같이 보기 · NEXT·측정 행·완료 요약.

### 2026-12-20 00:50 — review 방식의 테스트 읽기 시점을 규칙 문서에(Opus · 90,549 토큰) + 재점검
- 결과: 커밋 `c298c51` — `playbooks/testing.md:40`(정본), `task-units.md:40-41`, `review-with-user.md:29`, `templates/log.md:43`, `HISTORY.md:47`. README·core는 모드별 서술이 없어 고치지 않음.
- 수치(메인이 직접 확인): 5파일 +6/−6 · `task-units.md` 80·`testing.md` 77·`review-with-user.md` 63줄 · core 15,385자 · `hooks`·`tools`에 표 머리 글자("승인 시각")를 읽는 곳 0.
- 워커 보고(메인 미재실행): 전체 `run.sh` 859 / 9 / 1, 실패 이름 = 알려진 아홉, 597초 · 읽기 시험(새 Opus 워커, 고친 네 파일만) 사례 셋 — review는 승인 없이 구현 → task를 닫을 때 함께 읽기에서 테스트와 구현을 함께 → 마감 때 다시 읽지 않음, auto·lazy는 고치기 전과 같은 답.
- 결과: 재점검(리뷰어 B, `9b827cc..c298c51`) — 새 결함 없음(규칙 18·19가 가리킨 내용과 같음, 표 머리 줄을 훅·시험·도구가 읽지 않음). 다듬기 하나(`HISTORY.md:47`의 "— 통합 때")는 메인이 한 구절 고침.
- 후보(워커): lazy에서 사용자가 테스트를 받아들이지 않을 때의 절차가 문서에 없다 · "같이 읽기"와 "함께 읽기"를 갈라 정의한 곳이 없다.
- 남은 것: 이 커밋은 배포 전 — 앞 작업의 결정 11건·시험 규칙 확인에서 바뀌는 것과 묶어 다시 배포(미리보기 → 사용자 확인).

## 진행 중 결정 (합의 뒤 기록하고 진행한 것 — 마감 때 사용자 확인, `playbooks/task-units.md` §4)

| 시각 | task | 결정 | 왜 묻지 않았나 | 뒤 task가 기대나 |
|------|------|------|----------------|------------------|
| 02:15 | T01 | core 45자 넘침은 §1의 "리팩토링 작업 착수 시 `refactoring.md`의 고정 순서를 따른다 …" 한 줄을 core에서 빼서 맞춘다(−64자). `refactoring.md:3`의 "auto/lazy와 직교"에 review를 더한다 | 그 줄의 내용은 §8 표의 트리거 줄과 `refactoring.md`에 이미 있다(옮기는 것이지 지우는 것이 아니다 — core §0.2). 방어선이 아니다 | T02 |
| 08:40 | T01 | 합의한 테스트 목록에 없던 테스트 하나(h13 "review 모드에서 요구 대조·빈 목록·함께 읽기 대기가 함께 걸리면 요구 대조의 메시지만")를 더하고 h12의 쓰는 이를 워커로 바꿈 | 합의한 불변식 I3의 갈림길을 지키는 테스트다 — 구현자는 갈림길 테스트를 더할 수 있고 목록을 바꾸는 것이 아니다(`testing.md` 1). 필요성 리뷰가 틀린 구현의 통과를 재현했다 | T02 |

## 요구 대조 (log에 표 하나 — task는 첫 칸으로 가른다 · core §4)

<!-- req-check:v1 -->
| task | 원문 위치 | 요구 | 만든 곳 / 넘긴 곳 | 상태 |
|---|---|---|---|---|
| T01 | spec ②I1 | 두 브랜치의 훅 동작이 모두 남는다(함께 읽기 쪽 시험과 테스트 목록 시험 27개가 각자의 브랜치에서와 같은 결과) | `095a6fc`(병합) · 전체 시험 859/9/1(메인 재실행 `422fd29`) · `test-list.sh` 30/0 · `review-mode.sh` 58/0 | 닫음 |
| T01 | spec ②I2 | `MODE=review`에서도 테스트 목록이 비었으면 L1 쓰기를 막는다 — auto와 같은 메시지 | `hooks/gate-guard.sh:781` (`094a996`) · 테스트 `test_tl_h11`(`35eaca2`) | 닫음 |
| T01 | spec ②I3 | 요구 대조 → 테스트 목록 → 함께 읽기 게이트 순서, 메시지는 하나 | `hooks/gate-guard.sh:780-783` (`094a996`) · 테스트 `test_tl_h12`(`35eaca2`)·`test_tl_h13`(`fdb5c91`)·`test_tl_c02` | 닫음 |
| T01 | spec ②I4 | 양쪽이 고친 문서에 두 변경이 함께 있다(대조표) | `095a6fc` · 워커 대조표 + 리뷰어 B의 네 방향 word-diff(빠진 뜻 없음) · README:210 (`7d7b398`) | 닫음 |
| T01 | spec ②I5 | core 15,404자 이하 · 조건부 문서 줄 수 상한 | `src/core.md` 15,385자(메인이 잼) · `task-units.md` 80·`review-triage.md` 80·`testing.md` 77·`review.md` 109 | 닫음 |
| T01 | spec ②I6 | 전체 시험의 실패 이름 = 알려진 아홉, 새 실패 0(호환 경로 + 실경로 TMPDIR) | 전체 `run.sh` 메인 재실행 둘(`f860664`, `422fd29`) — 실패 이름 = 알려진 아홉 | 닫음 |
| T01 | spec ②I7 | Mac용 설정이 `32cef1b`와 diff 0 | `095a6fc` · `git diff 32cef1b HEAD -- compat docs/plans/2026-12-15 hooks/deploy.sh playbooks/issue-archive.md` 0바이트(메인) · core `work-notes` 낱말 | 닫음 |
| T01 | spec D05 | 버전 줄 둘 다 남김 — 테스트 목록 쪽 v4.15, 본문의 번호와 core 글자 수 서술을 함께 고침 | `HISTORY.md:46-47` · README 이력 두 줄·`### 테스트 목록 칸 (v4.15)` · `gate-guard.sh:30`·`:564` · `state-lib.sh:914` · `test-list.sh:1` (`095a6fc`, `7d7b398`) | 닫음 |
| T01 | spec D06 | `tests.lock`을 새 테스트를 더한 뒤 `--lock`으로 다시 만든다 | `hooks/tests/tests.lock` 36 files 869 tests (`094a996`) | 닫음 |
| T01 | spec ② 목록 | 새 테스트 둘을 먼저 쓰고 실패를 본다 | `35eaca2`(먼저 씀 — 27 통과 / 2 실패를 메인이 재실행) → 구현 `094a996` | 닫음 |

## 고장 내기

| 불변식 | 테스트 | 고장 낸 곳(file:line · 바꾼 내용) | 실패 메시지 첫 줄 | 되돌린 뒤 통과 |
|--------|--------|-----------------------------------|-------------------|----------------|
| I2 | h11 · h12 | `hooks/gate-guard.sh:781` `test_list_gate` 줄 삭제(워커) | `FAIL test_tl_h11_… (h11-review-exit2)` / `FAIL test_tl_h12_… (h12-both-word)` | 30/30 |
| I3 | h12 | `:781` 줄을 `review_gate` 뒤로(워커) | `FAIL test_tl_h12_… (h12-both-word)` | 30/30 |
| I3 | h13 | `:781` 줄을 `req_check_gate` 앞으로(워커 · **메인이 사본에서 다시 돌림**: 29 통과 / 1 실패) | `FAIL test_tl_h13_… (h13-all-req-check)` | 30/30 |
| I3(워커 쓰기) | h12 | `test_list_gate` 안 `:575` 뒤에 워커면 건너뛰는 줄(워커) | `FAIL test_tl_h12_… (h12-both-word)` — h05·h07도 실패 | 30/30 |

## 리뷰 ledger

| id | task | first_seen_loop | source | 근거(file:line) | repro | impact | need | disposition | status | fixed_in_loop |
|----|------|-----------------|--------|-----------------|-------|--------|------|-------------|--------|---------------|
| A-1 | T01 | 1 | 리뷰어 A | `hooks/gate-guard.sh:589-597` → `:782` | 재현(사본 probe: review + DEBT=1 + 빈 목록 + 대기 → exit 2, stdout 알림 JSON, stderr 두 메시지) | 낮음(쓰기는 막힘 — 긴급 뒤 review로 바꾼 상태에서만) | 목표 밖 | 후보 | 열림 | — |
| A-2 | T01 | 1 | 리뷰어 A | `hooks/deploy.sh:150-155` | 미재현(실배포 안 함) | 배포가 smoke에서 떨어져 복원 | 필요 | 지금 고친다(명세 D07에 명령 전체) | 닫음 | 1 |
| A-3 | T01 | 1 | 리뷰어 A | `hooks/deploy.sh:151` `timeout 900` | 전체 시험 580초(워커)·약 630초(메인) | 넘으면 smoke 실패·복원 | 필요 | 기각(여유 확인) | 닫음 | — |
| B-1 | T01 | 1 | 리뷰어 B | `README.md:209`·`:284`, `gate-guard.sh:24` | 읽는 이: review 대기 + 빈 목록에서 두 번째 차단을 예상 못 함 | 낮음 | 필요(I3을 README에) | 지금 고친다 | 닫음 | 1 |
| B-2 | T01 | 1 | 리뷰어 B | `HISTORY.md:47` "27개" | `grep -c '^test_'` = 30 | 낮음(기록 숫자) | 필요(D05) | 지금 고친다 | 닫음 | 1 |
| B-3 | T01 | 1 | 리뷰어 B | `docs/plans/NEXT.md:57` | core 15,385자 | 낮음 | 마감 | 지금 고친다 — NEXT '알아야 할 위험' 줄(15,385자) — main에 올릴 때 고침 | 닫음 | — |
| B-4 | T01 | 1 | 리뷰어 B | 명세 5절 "읽기 시험 1회" | log에 기록 없음 | 절차 | 필요 | 지금 고친다(읽기 시험 돌림) | 닫음 | 1 |
| B-5 | T01 | 1 | 리뷰어 B | 명세 D07 | `/bin/realpath -m` 실패(직접 확인) | A-2와 같음 | 필요 | 지금 고친다 | 닫음 | 1 |
| L2-1 | T01 | 2 | 리뷰어 B | `README.md:210` | 미실행 — 코드로 판단(A-1의 probe가 같은 경로를 재현) | 낮음 | 필요(문장이 긴급에서 틀림) | 지금 고친다(메인 한 줄) | 닫음 | 2 |

### 후보

| id | task | 지적 | 멈춘 질문과 근거 | 우선순위(S/A/B) | 목표에 필요 | NEXT |
|----|------|------|------------------|-----------------|-------------|------|
| A-1 | T01 | review 방식 + 긴급(DEBT=1)에서 목록·요구 대조의 "막지 않는다" 알림과 함께 읽기 게이트의 차단이 한 응답에 섞인다 | 병합 전부터 요구 대조에 있던 경로이고 명세 I2·I3은 DEBT=0만 정한다 — 이 작업의 목표(두 브랜치 합쳐 배포)에 필요하지 않다 | B | 아니오 | 예 |

## 생략한 검증 (긴급 경로 빚 — DEBT=1인 동안 정본)

- [ ]

## 완료 요약 (마감 시)
