# 설계 — 작업마다 게이트 상태를 따로 기억하기 (task 01, 개정 3.1 — 1단계)

- 작성: 2026-12-18 · 개정 2: 2026-12-18 · 개정 3: 2026-12-18 · 개정 3.1: 2026-12-18 · 명세: 같은 폴더 `requirement-spec.md`(R1~R12, "단계" 절) · 기준 SHA: `7163932`(브랜치 mac-local)
- 읽는 사람: 구현(lazy — 메인이 한 변경씩)과 테스트 워커(구현 diff를 보지 않는다). 이 문서만으로 일할 수 있게 쓴다.
- 줄 번호는 위 SHA의 파일 기준이다. "확인함"은 실파일·임시 디렉터리에서 직접 본 것, "모의"는 판정 식만 떼어 돌려 본 것, "[구현 검증]"은 구현 때 확인할 것이다.
- 2단계(워커를 띄운 작업에 묶기)의 출발 자료: 같은 폴더 `design-stage2-worker-binding.md`(미착수).

## 개정 3.1 — 무엇이 바뀌었나 (독립 리뷰 지적 반영 — log "독립 리뷰 지적" 절)

- 지적 1: 워커 차단·승인 창에 "글자 그대로 읽을 수 없으면 막거나 묻는다" 조건을 더했다 — 워커는 `set-state`와 `$`·백틱·`xargs`·`eval`이 한 명령에 있으면 막고, 메인은 `task-switch`가 있거나 `set-state.sh` 바로 뒤 낱말에 메타 문자가 있을 때 묻는다(4.4절, 모의 63건). 정규화의 줄 잇기 지우기가 macOS `/bin/bash` 3.2에서 돌지 않던 것도 고쳤다(확인함).
- 지적 2: 이해 게이트 대기 중이면 대상이 등록됐든 안 됐든 전환을 거부한다(2.4·3.3절).
- 지적 3: 구현 차례를 바꿨다 — 전환 명령(U7)보다 승인 창·워커 차단·덧붙이기 차단·clear가 먼저(11절).
- 지적 4: 워커가 코드를 쓰는 동안 다른 주제는 지금 작업의 log에 메모만(9.2절). 명세 R7과의 차이를 10.2절에 적었다.
- 지적 5: `tasks`는 reset-pending 인계를 건너뛴다(3.5·4.3절).
- 지적 6: 옮겨지지 않은 질문·답이 있을 때 전환·지우기를 거부하던 것(F7 최소 변경)을 뺐다 — 알림 한 줄만(3.3·3.4·6 (i)·10.4절).
- 지적 8·9: 시험 넷을 더하고(7.1·7.5·7.7절), F8 등록이 요구 대조 사이드카에 더하는 것이 R6에 맞음을 밝혔다(3.3절). 지적 7은 기각 — A9·워커 쓰기 알림은 남긴다.
- 결정 거리 셋은 메인이 정했다: `task-close` 승인 창 없음 · 워커 쓰기 알림 넣음 · F7 거부 뺌(10.1절).
- 훅 변경 어림 **400~460줄**(8절 — 파일별 어림의 합).

## 개정 3 — 무엇이 바뀌었나

- **두 단계로 나눴다(사용자 결정 14:52).** 이 문서는 1단계만: 작업별 상태 · 등록 · 전환(승인 창) · 지우기(`task-close`) · `tasks` 조회 · 워커의 상태 기록 명령 차단 · 재주입 표시 · 규칙 문서와 기록 양식.
- **2단계로 옮긴 것**(`design-stage2-worker-binding.md`): `AGENT` 줄, SubagentStart 훅(`worker-task-bind.sh`), gate-guard의 워커별 판정, `state_agent_bind`·`state_agent_task`·`state_task_mark_pending`, Agent 도구 분기, 훅 등록 변경, 훅 입력 사실 확인(개정 2의 1.5절), 재검증 지적 A1·A3·A4·A5·A8과 그 시험 빈틈, 사용자 결정 둘(대리 워커 알림·규칙 / 하위 워커는 막지 않음).
- 1단계에서 워커의 L1 쓰기는 **지금처럼 메인의 지금 작업으로 판정**한다(R4 그대로). 이것이 남기는 틈과 싼 알림 장치를 6절 (c)에 적었다.
- A2: 워커 차단을 건너뛰기 목록에서 **정규화한 명령 문자열의 정규식 하나**로 바꿨다(4.4절, 모의 26건).
- A6: 새 쓰기 함수는 1행이 `SCHEMA=5`가 아니면 쓰지 않고 실패한다. gate-guard의 reset-pending 인계를 상태 검증 **뒤**로 옮겨 set-state·task-mode-guard와 차례를 맞췄다(3.2절).
- A7: 상태 파일 Bash 쓰기 차단의 예외(`gate-guard.sh:224`)를 "set-state.sh를 실행하는 조각"으로 좁혔다(4.4절, 모의 7건). 6절 (b)에 덧붙이기 위조를 적었다.
- A9: `task-switch`의 등록 분기는 `*/docs/plans/*/` 아래 폴더만 받는다.
- A10: 재주입 `[작업]` 줄 위치를 하나로(빚 줄 뒤, 미독 줄 앞 — `reinject-mode.sh:69`와 `:71` 사이), 함수 수(state-lib 새 함수 일곱), `tasks`가 내는 것(지금 작업 + 보관 줄)을 명세와 맞췄다.
- 줄인 것: 작업별 `.decisions-<키>` 사이드카를 뺐다. 대신 `task-switch`·`task-close`가 옮겨지지 않은 질문·답이 남아 있으면 거부한다(F7 최소 변경 — 3.3절).
- 시험 계획에서 워커 묶기를 빼고 A2·A6·A7·A9 시험을 더했다. 원자성 시험의 기대식을 집합 비교로 고쳤다.
- 훅 변경 어림 **350~430줄**(개정 2의 500~600에서 워커 묶기·작업별 사이드카·배포 경고를 뺌). core.md **15,356자**(남는 칸 48자 — 다시 잼, 9.1절).

## 0. 결론 먼저

- 상태 파일 하나에 **지금 작업의 값은 지금처럼 맨 위 키로** 두고, **다른 작업은 `PARKED=` 줄**로 둔다. 작업을 바꾸면 한 번의 잠금 안에서 맨 위와 보관 줄을 맞바꾼다.
- 모든 판정(gate-guard SPEC·MODE·PENDING_GATE, 재독, decisions, 워커 알림, 요구 대조)은 맨 위 키를 읽으므로 판정 코드는 바뀌지 않는다. 워커의 쓰기도 맨 위 키로 판정된다(1단계 한계 — 6절 (c)).
- 새로 넓어지는 우회는 6절 (a) 하나다(메인이 합의된 작업으로 스스로 바꾸기). 전환 명령에 승인 창을 걸어 "합의를 되살리려면 사용자가 본다"는 지금의 성질을 되돌린다.
- 1단계는 훅 등록 파일(`~/.claude/settings.json`)을 바꾸지 않는다. 새 동작은 모두 이미 등록된 PreToolUse(Bash·Edit|Write|MultiEdit)·PostToolUse(Edit|Write|MultiEdit)·UserPromptSubmit·SessionStart 훅 안에서 돈다(4.9절).

## 1. 지금 동작 (근거 = 파일:줄)

### 1.1 상태 파일 꼴

- 위치 `<project>/.claude/lazymode/<session_id>`, 줄마다 `KEY=value`, 1행 `SCHEMA=4` — `hooks/state-lib.sh:7-8`, `:16`.
- 키: `MODE`(UNSET·auto·lazy) · `SPEC` · `PENDING_GATE` · `DEBT` · `TASK_PATH`. 읽기는 `grep -E "^KEY="` 첫 줄 — `state-lib.sh:196-198`.
- 쓰기 `state_set`: `$STATE.lock`에 `flock -x -w 2`, 대상 키를 뺀 나머지 줄을 보존하고 대상 키를 끝에 붙여 임시 파일 → `mv` — `state-lib.sh:233-272`.
  - SCHEMA 줄은 **기존 파일의 것을 그대로** 옮긴다(`:254-259`). 그래서 `state_set`은 옛 SCHEMA=4 파일을 새 꼴로 바꾸지 않는다(확인함).
  - 값은 그대로 `printf '%s=%s\n'`(`:268`) — 개행 검사가 없다(F5).
- 검증 `state_ensure_valid`: ①타입 이상 ②1행이 `SCHEMA=4`가 아님 ③MODE enum 밖 ④SPEC·PENDING_GATE·DEBT가 정확히 1회가 아니거나 0/1 밖 ⑤알려진 키 중복 → `<path>.corrupt-<epoch>`로 옮기고 UNSET 새 파일 — `state-lib.sh:283-339`. **모르는 키는 손상으로 보지 않는다.**
- 새 파일 시드: `SCHEMA·MODE=UNSET·SPEC=0·PENDING_GATE=0·DEBT=0`, TASK_PATH 없음 — `state-lib.sh:202-208`.

### 1.2 리셋

- task-mode-guard는 PostToolUse Write만(`task-mode-guard.sh:37-38`), 워커(agent_id 있음)는 무시(`:42-43`), 경로가 `*/docs/plans/*/requirement-spec.md` 또는 `.../log.md`일 때만(`:47-51`). 상태 파일이 없으면 아무것도 안 한다(`:61`).
- 작업 폴더 = 파일의 부모, `realpath -m`으로 canonical(`:65-67`). 요구 대조 사이드카 기록(`:72-82`) → 상태 검증(`:85-90`) → 저장된 `TASK_PATH`와 같으면 리셋 안 함(`:93-96`), 다르면 `MODE=UNSET SPEC=0 PENDING_GATE=0 TASK_PATH=<새 폴더>`(`:100-102`). DEBT는 건드리지 않는다.
- 리셋·검증 실패면 `$STATE.reset-pending`에 새 폴더 경로를 적는다(`:85-90`, `:105-109`).
- 인계: gate-guard는 **상태 검증 앞**에서(`gate-guard.sh:328-343`, 검증은 `:346-353`), set-state는 **상태 검증 뒤**에서(`set-state.sh:91-92` 검증, `:96-103` 인계) 표지의 **첫 줄만**(`head -1`) 읽어 리셋을 대신 끝낸다(F4). 두 곳의 차례가 다르다(A6의 근거).
- 안내문은 stderr에 쓰고 exit 0이다(`task-mode-guard.sh:114-121`). PostToolUse의 exit 0 stderr는 모델에게 보이지 않는다(공식 문서 — `design-stage2-worker-binding.md` 2절) — 지금 이 안내는 사람(로그)만 본다.
- 그래서 **앞 작업 폴더로 Write하면 "새 작업"으로 보여 그 폴더가 다시 UNSET이 된다**(`hooks/tests/cases/misc-guards.sh:28` `test_tm_03`). Edit은 이 훅이 돌지 않아 상태가 그대로다.
- `source=clear`는 `MODE UNSET SPEC 0 PENDING_GATE 0`(DEBT·TASK_PATH 유지) — `session-mode-guard.sh:98-104`.

### 1.3 TASK_PATH를 읽는 곳 (전부)

| 곳 | 줄 | 쓰임 |
|---|---|---|
| `set-state.sh` | 114-115 | emergency는 `TASK_PATH/log.md`가 있어야 |
| `set-state.sh` | 128 | 기록 뒤 키 출력 |
| `gate-guard.sh` reread_gate | 366 | 압축 뒤 미독 판정 대상(메인만 — `:365`) |
| `gate-guard.sh` req_check_gate | 390 | 요구 대조로 읽을 log(메인·워커 공통) |
| `gate-guard.sh` worker_notice | 460, 498 | 알림을 "작업 폴더마다 한 번"(메인만 — `:456-457`) |
| `reinject-mode.sh` | 74, 85 | 미독 알림 · 요구 대조 알림 |
| `reread-track.sh` | 59-65 | 이 폴더의 spec·log·decisions Read만 기록(메인만 — `:52`) |
| `capture-decision.sh` | 115-118 | `TASK_PATH/decisions.md`에 덧붙임, 없으면 사이드카(서브에이전트 호출도 기록 — `:11`) |
| `session-mode-guard.sh` | 127-130 | 압축 직후 "이 폴더를 Read" 안내 |
| `session-mode-guard.sh` | 142-148 | startup 때 다른 세션 상태의 TASK_PATH로 남은 변경 알림 |

- `detect-layer.sh`·`git-guard.sh`·`codex-scan.sh`는 TASK_PATH를 읽지 않는다.

### 1.4 워커 판정과 워커 구분

- gate-guard의 SPEC·MODE·PENDING 판정 구간(`gate-guard.sh:536-589`)에는 agent 구분이 없다. 워커의 L1 쓰기도 **메인의 맨 위 값**으로 판정된다. 1단계는 이것을 바꾸지 않는다.
- 워커 구분은 이미 세 곳이 `agent_id`로 한다: `task-mode-guard.sh:42-43`, `gate-guard.sh:365`, `:456`.
- 워커의 **Bash** PreToolUse 입력에도 `agent_id`가 실리고 메인의 입력에는 없다(개정 2에서 직접 덤프로 확인 — `design-stage2-worker-binding.md` 2절). R11의 워커 상태 기록 명령 차단은 이 사실에 기댄다.

### 1.5 Bash 분기 (gate-guard)

- `gate-guard.sh:212-239`. 차례: 상태 파일 Bash 쓰기 차단(`:223-228`) → 상태 검증(`:229-232`) → lazy 소프트 리마인더(`:233-237`) → exit 0.
- 쓰기 차단의 조건 셋(`:223-225`): 명령에 `.claude/lazymode`가 있고 · 명령에 `set-state.sh` 글자가 **없고**(`:224` — 예외) · 쓰기 꼴(`sed -i`·`tee|mv|cp|rm|truncate`·`>`)이 `.claude/lazymode`로 이어지면 exit 2.
- 예외 때문에 명령 끝에 `# set-state.sh`만 붙이면 상태 파일 덧붙이기가 지금도 통과한다(재검증 워커 실측 — A7).
- 승인 창(ask) 꼴의 선례: `gate-guard.sh:311-314`(고정 지시 파일).

### 1.6 사이드카 (상태 디렉토리 안, 상태 파일과 별개)

| 사이드카 | 쓰는 곳 | 읽는 곳 | 내용 |
|---|---|---|---|
| `<sid>.reset-pending` | task-mode-guard 86, 105 | gate-guard 328, set-state 96 | 새 폴더 경로 한 줄 |
| `<sid>.compact` | session-mode-guard 79-87 | state-lib 362-366 | 압축 시각 |
| `<sid>.reread` | reread-track 67-80 | state-lib 373-384 | `시각\t경로` |
| `<sid>.reread-seen` | reread-track 41-50 | session-mode-guard 75 | 이 세션에서 Read 훅이 돈 표시 |
| `<sid>.worker-notice` | gate-guard 453-533 | 같음 | 이미 알린 TASK_PATH 줄 |
| `<sid>.decisions` | capture-decision 90-105 | 같음 112-183 | TASK_PATH가 없거나 decisions.md에 못 쓸 때 쌓는 질문·답 |
| `<sid>.req-check-paths` | task-mode-guard 72-82 | state-lib 477-494 | 메인이 Write한 작업 폴더 줄(누적) |

## 2. 새 상태 꼴 (SCHEMA=5)

### 2.1 파일 예시

```text
SCHEMA=5
MODE=auto
SPEC=1
PENDING_GATE=0
DEBT=0
TASK_PATH=/repo/docs/plans/2026-12-18/b
PARKED=1 lazy 1 /repo/docs/plans/2026-12-18/a
PARKED=0 UNSET 0 /repo/docs/plans/2026-12-18/c with space
```

- 맨 위 다섯 키 + `TASK_PATH` = **지금 작업**(뜻은 지금과 같다). R2의 "지금 다루는 작업" 포인터는 `TASK_PATH`다. 줄이 없거나 비면 지금 작업이 없다(L1 막힘 — SPEC=0이므로).
- `PARKED=<SPEC> <MODE> <PENDING_GATE> <작업 폴더>` = 보관한 작업 하나. 앞 세 칸이 값, 넷째 칸부터 줄 끝까지가 경로(공백·`=`·탭을 그대로 담는다).
- `DEBT`는 한 줄뿐이고 세션 공통이다(R1).
- 읽기는 grep + bash 매개변수 확장이나 awk(`ENVIRON`으로 경로 비교). `source`·`eval` 금지는 그대로. (확인함 — 개정 1에서 `PARKED` 꼴을 임시 파일로 갈랐다.)

### 2.2 검증 규칙 (`state_ensure_valid`에 더하는 것)

- 1행이 `SCHEMA=5`가 아니면 손상 — `STATE_SCHEMA=5` 한 줄로 바뀐다. 옛 `SCHEMA=4` 파일은 격리 → UNSET → 다시 묻는다(R6, 자동 변환 없음).
- 파일 어디든 CR(`\r`)이 있으면 손상.
- `PARKED` 줄마다 `^PARKED=[01] (UNSET|auto|lazy) [01] /.+$`. 경로끼리 중복이면 손상. 경로가 `TASK_PATH`와 같으면 손상.
- 지금 검사(SPEC·PENDING_GATE·DEBT 정확히 1회, 알려진 키 중복)는 그대로. `PARKED`는 중복 키 목록에 넣지 않는다(여러 줄이 정상).
- 손상이면 파일 전체를 격리한다 — 보관한 작업도 함께 사라진다(fail-closed).
- `TASK_PATH` 자체의 꼴은 검사하지 않는다 — 지금 테스트가 빈 값 `TASK_PATH=`를 쓴다(`hooks/tests/cases/worker-notice.sh:294`). 대신 보관할 때 절대 경로가 아니면 보관하지 않고 버린다(합의를 잃는 쪽 — 안전).

### 2.3 잠금·원자성 · `state_set` 수정(F5) · 옛 꼴 거부(A6)

- 모든 쓰기(`state_set`·새 함수·검증)는 지금과 같은 `$STATE.lock` 하나에 `flock -x -w 2`, 임시 파일은 같은 디렉토리 `.state.XXXXXX`, `mv -f`로 교체.
- `state_set`은 대상 키가 아닌 줄을 보존하므로(`state-lib.sh:262`) `PARKED` 줄이 그대로 남는다. `set_pending`·spec-approved·mode·gate-pass·emergency·debt-clear가 보관 줄을 지우지 않는다(7.3절 시험).
- **F5**: `state_set`은 키나 값에 `\n`·`\r`이 있으면 아무것도 쓰지 않고 rc 2(인자 꼴 오류 — 지금 홀수 인자 rc 2 `:237`와 같은 값). 검사는 잠금 전. 지금 호출부는 모두 고정 값이나 canonical 경로를 넘기므로 정상 경로에는 영향이 없다. 이 검사가 없으면 `TASK_PATH` 값에 `\nPARKED=1 auto 0 /x`를 실어 검증을 통과하는 보관 줄을 만들 수 있다(선검증 워커 재현).
- **A6 — 새 쓰기 함수는 옛 꼴을 바꾸지 않는다**: `state_task_register`·`state_task_switch`·`state_task_close`·`state_task_reset_all`은 잠금을 쥔 뒤 파일 1행이 정확히 `SCHEMA=5`인지 먼저 보고, 아니면(파일 없음 포함) **쓰지 않고 rc 6**. 파일은 바이트 그대로 남는다.
  - 이유: 새 함수는 파일을 다시 짤 때 SCHEMA 줄을 새로 적는다. 검사가 없으면 옛 SCHEMA=4 파일의 합의(SPEC=1)가 SCHEMA=5 파일의 맨 위 값이나 보관 줄로 조용히 넘어온다 — R6 위반.
  - `state_set`은 고치지 않는다 — 기존 SCHEMA 줄을 옮기므로(1.1절) 옛 파일은 옛 꼴 그대로 남고 다음 검증에서 격리된다.
  - 호출부는 늘 검증(`state_ensure_valid`) 뒤에 새 함수를 부른다(3.2절). rc 6은 "검증과 쓰기 사이에 누가 파일을 바꿨다"는 뜻이라 rc 1(실패)과 같이 다룬다.

### 2.4 새 lib 함수 (state-lib.sh — 일곱)

- `state_canon_dir <dir> <base>` — task-mode-guard의 `canon`(`task-mode-guard.sh:66-67`)을 옮긴 것. 상대 경로는 `<base>` 기준. set-state와 task-mode-guard가 같은 함수를 쓴다.
- `state_task_register <state> <folder>` → rc 0 새로 등록 · 10 이미 지금 작업 · 11 보관된 작업(무변경) · 4 폴더 꼴 거부 · 6 SCHEMA≠5 · 1 잠금·쓰기 실패.
  - 폴더가 절대 경로가 아니거나 `\n`·`\r`을 담으면 rc 4(줄 주입 차단, 잠금 전).
  - 잠금 안에서: SCHEMA 검사(rc 6) → `TASK_PATH`와 같으면 10 → 보관 줄 경로와 같으면 11.
  - 아니면 새 파일 = `SCHEMA=5` + (MODE·SPEC·PENDING_GATE·TASK_PATH 줄을 뺀 나머지 — DEBT·PARKED·모르는 키) + (지금 TASK_PATH가 비지 않은 절대 경로이고 세 값이 enum 안이면 `PARKED=<SPEC> <MODE> <PENDING> <TASK_PATH>`) + `MODE=UNSET` `SPEC=0` `PENDING_GATE=0` `TASK_PATH=<folder>`.
- `state_task_switch <state> <folder>` → rc 0 바꿈 · 10 이미 지금 작업 · 2 등록 안 됨 · 3 지금 작업의 PENDING_GATE=1 · 6 SCHEMA≠5 · 1 실패.
  - 잠금 안에서: SCHEMA 검사 → 대상이 `TASK_PATH`면 10 → **지금 `PENDING_GATE=1`이면 3** → 대상 경로의 보관 줄이 없으면 2. PENDING 검사가 rc 2보다 앞이라, set-state의 등록 분기(rc 2에서만 감 — 3.3절)도 게이트 대기 중에는 돌지 않는다(지적 2).
  - 새 파일 = `SCHEMA=5` + (MODE·SPEC·PENDING_GATE·TASK_PATH·대상 보관 줄을 뺀 나머지) + (지금 작업을 보관 줄로 — register와 같은 조건) + 대상 줄의 세 값으로 `MODE` `SPEC` `PENDING_GATE` + `TASK_PATH=<folder>`.
  - **대상의 값은 그 보관 줄에서만 온다.** 인자로 값을 받지 않는다(R5).
- `state_task_close <state> <folder>` → rc 0 지움 · 2 등록 안 됨 · 3 대상의 PENDING_GATE=1 · 6 SCHEMA≠5 · 1 실패.
  - 대상이 보관된 작업이면 그 `PARKED` 줄을 지운다. 대상이 지금 작업이면 `TASK_PATH` 줄을 지우고 MODE·SPEC·PENDING_GATE를 UNSET/0/0으로.
- `state_task_reset_all <state>` — `source=clear`용: MODE·SPEC·PENDING_GATE를 UNSET/0/0, `PARKED` 줄 전부 삭제, DEBT·TASK_PATH 유지. 한 잠금 1회. rc 0 · 6 · 1.
- `state_task_list <state>` — stdout 줄마다 `<SPEC> <MODE> <PENDING> <경로>`(보관 줄만, 파일 차례). 잠금 없이 읽는다(`state_get`과 같은 규약 — 원자 `mv`라 반쯤 쓴 파일은 보이지 않는다).
- `state_task_label <경로>` — `*/docs/plans/YYYY-MM-DD/<이름>`이면 `YYYY-MM-DD/<이름>`, 아니면 basename. 재주입·안내 표시 전용(명령 인자로는 받지 않는다 — 9.5절).
- 다시 짜는 네 함수는 같은 뼈대(ensure_dir rc 분기 `:243-248` → 잠금 서브셸 → SCHEMA 검사 → 임시 파일 → mv)를 쓴다. 뼈대를 내부 도우미 하나로 묶을지는 구현 때 정한다(함수 수에 세지 않는다). 경로 비교는 awk `ENVIRON`(`-v`는 역슬래시를 해석한다 — 관례 `:375`).
- **구현 주의 — 경로 칸 바이트 보존**: 보관 줄의 경로(넷째 칸부터 줄 끝)를 `read -r s m p path`로 가르면 끝 공백·탭이 잘린다(IFS 공백 다듬기). 매개변수 확장(`${line#PARKED=* * * }`)이나 awk `substr`로 떼고, 다시 적을 때도 `printf '%s'`로 그대로 쓴다. 7.1절 경로 왕복 시험이 이것을 본다.
- 워커 차단·승인 창·쓰기 차단 예외의 정규화와 정규식은 gate-guard 안의 도우미 둘(`bash_cmd_normalize`, 4.4절의 "쪼갠 이름 낱말" 검사)과 상수 몇 개로 둔다(쓰는 곳이 gate-guard뿐 — 4.4절).

## 3. 명령과 전이

### 3.1 새 작업 폴더에 spec·log를 Write할 때 (task-mode-guard, 메인만)

| 경우 | 지금 | 바뀐 뒤 |
|---|---|---|
| 폴더 = TASK_PATH | 무변경 | 무변경(rc 10) |
| 폴더 = 보관된 작업 | 리셋(앞 작업 합의 잃음) | **무변경**(rc 11) + 안내 "등록된 작업 — 돌아가려면 task-switch" |
| 처음 보는 폴더 | 리셋, 앞 작업 합의 잃음 | 등록 + 지금 작업(UNSET·SPEC=0), 앞 작업은 보관(rc 0) |
| 폴더 경로에 개행·CR | 리셋 줄에 개행이 섞여 다음 검증에서 격리 | 등록 거부(rc 4) → 지금 작업 리셋 |
| 워커(agent_id) | 무변경 | 무변경 |

- 차례는 지금과 같다: 요구 대조 사이드카(`:72-82`) → 상태 검증(`:85-90` — 실패면 표지) → `state_task_register`.
- rc 4: `state_set MODE UNSET SPEC 0 PENDING_GATE 0`으로 지금 작업의 합의를 지운다(TASK_PATH·보관 그대로). 실패하면 **빈 표지**(`: > $STATE.reset-pending`)를 남긴다 — 인계하는 쪽이 같은 리셋을 한다(F4). 빈 표지마저 못 쓰면 경고만(비차단 훅 한계 — 지금과 같다).
- rc 1·6: 지금처럼 `reset-pending` 표지에 폴더를 적는다(`printf '%s\n'` — rc 4가 아니므로 한 줄이다).
- 보관된 작업 폴더에 Write = 무변경(사용자 결정). 자동 전환을 하면 Edit(훅 없음)과 Write의 결과가 갈리고, 승인 창을 비켜 가는 길이 된다.

### 3.2 reset-pending 인계 (gate-guard · set-state) — F4 · A6

- **차례(A6)**: 두 곳 모두 **상태 검증 → 인계**. set-state는 이미 이 차례다(`set-state.sh:91-92` → `:96-103`). gate-guard는 인계(`:328-343`)를 검증(`:346-353`) 뒤로 옮긴다.
  - 이유: 인계가 새 함수 `state_task_register`를 부르는데, 검증 앞이면 옛 SCHEMA=4 파일에서 rc 6을 받아 영영 막힌다(인계 실패 = Pre 차단). 검증 뒤면 옛 파일은 먼저 격리돼 UNSET SCHEMA=5 파일이 되고, 인계가 그 위에 표지의 폴더를 등록한다.
  - 격리 직후의 인계는 안전하다: 격리된 새 파일은 UNSET이고, 등록은 합의를 만들지 않는다.
  - 검증 실패(잠금) 때 표지가 남아 있으면 gate-guard의 차단 문구에 "reset-pending 인계 대기"를 붙인다 — 지금 `test_gt_60b`(`hooks/tests/cases/gate-guard.sh:606`)가 문구에서 `reset-pending`을 본다.
- 표지를 **전체로** 읽는다(`head -1` 대신). 한 줄이고, 그 줄이 비지 않은 절대 경로이며 CR이 없으면 → `state_task_register <state> <그 경로>`. rc 0·10·11이면 표지를 지운다.
- 그 밖(빈 표지 · 여러 줄 · 상대 경로 · CR) → `state_set MODE UNSET SPEC 0 PENDING_GATE 0`(지금 작업 리셋, TASK_PATH 그대로, 보관 없음). 성공하면 표지를 지운다.
- 실패(rc 1·4·6, state_set 실패)면 지금처럼 gate-guard Pre는 차단(`gate-guard.sh:336-339`), set-state는 exit 1(`set-state.sh:100-101`).
- 이유(F4): 개행이 든 경로와 잠금 실패가 겹치면 표지가 여러 줄이 되는데, 첫 줄만 읽으면 앞 조각을 "새 폴더"로 등록해 지금 작업의 합의가 보관 줄로 살아남는다. 여러 줄이면 지금 작업을 리셋하는 쪽이 지금 훅과 같은 안전 쪽이다.

### 3.3 돌아가는 명령: `set-state.sh task-switch <폴더> [state]`

- 인자는 폴더 경로 하나(절대, 또는 `$PWD` 기준 상대). `state_canon_dir <인자> "$PWD"`로 canonical 경로를 만든다. 짧은 이름은 받지 않는다(9.5절).
- 대상이 등록되지 않았을 때(F8 · A9):
  - canonical 경로가 `*/docs/plans/?*` 꼴이고(task-mode-guard의 진입점 꼴 `*/docs/plans/*/log.md`의 부모와 같은 범위 — A9), 디렉토리가 있고, 그 안에 `log.md` 또는 `requirement-spec.md`가 있으면 → `state_task_register`로 **UNSET·SPEC=0으로 등록하고 지금 작업으로** 만든다(앞 작업은 보관). 요구 대조 사이드카에도 더한다(`state_reqcheck_remember`). 합의는 만들지 않는다 — 다음 L1 쓰기는 SPEC=0으로 막힌다.
  - 요구 대조 사이드카에 폴더를 더하는 것은 task-mode-guard의 등록(`task-mode-guard.sh:72-82`)과 같은 동작이다. 표 형식·판정은 바뀌지 않는다(R6 — 지적 9).
  - 이 분기는 `state_task_switch`가 rc 2를 낼 때만 간다. rc 3(게이트 대기)이 rc 2보다 먼저 판정되므로 게이트 대기 중에는 등록도 하지 않는다(2.4절). switch와 register는 다른 잠금이라 그 사이에 PENDING이 서는 경합은 남는다 — 6절 (e)의 "전환은 다른 도구 호출과 나란히 부르지 않는다"로 다룬다.
  - 이유: 다른 세션에서 만든 폴더나 clear 뒤의 폴더로 돌아가려면 지금은 log를 통째로 Write로 덮어써야 한다(Edit에는 훅이 돌지 않는다). 기록을 다시 쓰지 않는다는 규칙(R8)과 부딪친다.
- 실패(모두 상태 무변경):
  - 인자 없음 → exit 2(usage).
  - 경로에 개행·CR → exit 2.
  - 등록 안 됐고 `docs/plans/` 아래가 아님(A9) · 디렉토리 없음(지워진 폴더 포함) · log.md·requirement-spec.md 없음 → exit 2 + 등록된 작업 목록(전체 경로·값). 보관 줄은 지우지 않는다.
  - 지금 작업의 `PENDING_GATE=1` → exit 2 "이해 게이트를 먼저 통과(gate-pass)"(사용자 결정). **대상이 등록됐든 안 됐든** 같다(지적 2 — 2.4절 판정 차례).
  - 상태 검증 실패·격리 직후 → 지금 규칙(`set-state.sh:91-92` — exit 1/2).
  - 잠금·쓰기 실패·rc 6 → exit 1.
- 이미 지금 작업이면 exit 0 + "이미 지금 작업".
- 성공 출력: `[set-state] 지금 작업: <전체 경로> (SPEC=… MODE=… PENDING_GATE=…)` + 보관한 작업 수.
- **옮겨지지 않은 질문·답(지적 6 — 거부하지 않고 알림만)**: 성공했고 세션 사이드카 `<sid>.decisions`가 비어 있지 않으면 성공 출력에 한 줄을 더한다 — "세션 사이드카에 옮겨지지 않은 질문·답이 있다 — 다음 기록 때 바뀐 지금 작업의 decisions.md로 옮겨진다". `<sid>`는 상태 파일 이름, 사이드카는 같은 디렉토리. exit 코드는 바뀌지 않는다(개정 3의 거부는 뺐다 — 10.4절).
- 순서: 상태 파일 찾기(`:46-87`) → 검증(`:91-92`) → reset-pending 인계(3.2절) → 인자 풀기 → `state_task_switch`(rc 3이면 거부, rc 2면 위 등록 분기) → 성공이면 사이드카 알림.
- **승인 창(사용자 결정)**: gate-guard Bash 분기가 메인의 `task-switch` 호출에 `ask`를 낸다(4.4절). 등록 분기도 같은 명령이라 같이 묻는다. 워커의 호출은 막는다(4.4절).

### 3.4 끝난 작업 지우기: `set-state.sh task-close <폴더> [state]` (R12)

- 인자는 폴더 경로 하나(3.3절과 같은 풀이). 등록된 작업만 지운다.
- 하는 일: `state_task_close` — 그 작업의 합의(보관 줄 또는 맨 위 값)를 지운다. 폴더·문서는 건드리지 않는다.
- 지금 작업을 지우면: `TASK_PATH` 줄이 없어지고 MODE·SPEC·PENDING_GATE가 UNSET/0/0 → **지금 작업이 없는 상태**(L1 막힘). 재주입은 `[작업] 지금: 없음 · 다른 작업 N: …`. 다시 일하려면 `task-switch`로 다른 작업에 가거나 새 폴더를 등록한다.
- 실패(상태 무변경):
  - 인자 없음 → exit 2. 등록 안 된 폴더 → exit 2 + 등록된 작업 목록. 경로에 개행·CR → exit 2.
  - 대상의 `PENDING_GATE=1` → exit 2 "이해 게이트를 먼저 통과" — 설명하지 않은 diff를 둔 채 합의를 지우지 않는다.
  - 상태 검증 실패·격리 직후·잠금 실패·rc 6 → 3.3절과 같다.
- 출력: `[set-state] 지운 작업: <전체 경로> · 지금 작업: <경로 또는 없음>`. 성공했고 `<sid>.decisions`가 비어 있지 않으면 3.3절과 같은 알림 한 줄을 더한다(지금 작업을 지웠으면 "다음 지금 작업의 decisions.md로"). 거부하지 않는다(지적 6).
- 지운 뒤 같은 폴더를 다시 다루려면 그 폴더에 Write하거나 `task-switch`로 다시 등록한다 — UNSET에서 다시 합의(사용자 답: "다시 추가하거나 별도 테스크로").
- DEBT는 바꾸지 않는다(세션 공통 — 긴급 작업을 지워도 빚은 매 턴 보인다).
- 요구 대조 사이드카(`<sid>.req-check-paths`)에서는 빼지 않는다 — 요구 대조 동작은 바꾸지 않는다(R6). 지운 작업의 표에 닫음 빈 칸이 있으면 계속 막힌다(그 log를 고치면 풀린다 — log는 L0).
- **승인 창 — 걸지 않는다(메인 결정 — 10.1절)**. 지우기는 합의를 없애기만 하고 만들지 않아 게이트를 약하게 하는 길이 없다. 걸기로 바꾸면 4.4절 승인 창 조건에 `task-close`를 더하는 한 줄이다.
- 워커는 부를 수 없다(4.4절 정규식에 들어 있다).

### 3.5 읽기 전용 목록: `set-state.sh tasks [state]`

- 출력: 지금 작업(전체 경로·값, 없으면 "없음") + 보관한 작업(전체 경로·값, 파일 차례). 상태를 바꾸지 않는다(검증의 격리는 다른 명령과 같다). 워커 묶음은 없다(2단계).
- **reset-pending 인계를 건너뛴다(지적 5)**: 다른 명령은 공통 앞부분에서 인계를 하지만(3.2절), 조회가 상태를 바꾸면 안 되므로 `tasks`는 인계하지 않는다. 표지가 남아 있으면 출력 끝에 "reset-pending 인계 대기(다음 기록·L1 쓰기 때 처리)" 한 줄. 상태 파일·표지는 바이트 그대로.
- 이유: 재주입은 짧은 이름만 보이고, 전환·지우기 인자는 전체 경로다.
- 승인 창 없음, 워커도 부를 수 있다(4.4절 정규식에 없다).

### 3.6 기존 명령이 적용되는 곳

| 명령 | 적용 | 바뀌는 것 |
|---|---|---|
| `spec-approved` | 지금 작업(맨 위 SPEC) | 지금 작업 없음(TASK_PATH 비었음)이면 거부 exit 2 |
| `mode` | 지금 작업 | 없음(SPEC=1 선행조건 그대로 `:109`) |
| `gate-pass` | 지금 작업 | 없음 |
| `emergency` | 지금 작업의 MODE·SPEC + 세션 DEBT | 없음(`TASK_PATH/log.md` 선행조건이 이미 지금 작업 없음을 거부 `:114-115`) |
| `debt-clear` | 세션 DEBT | 없음 |

- `spec-approved`의 거부를 더하는 이유: `task-close`로 지금 작업이 없어진 뒤 `spec-approved`를 치면 어느 작업에도 속하지 않은 SPEC=1이 맨 위에 생긴다(다음 등록 때 버려지지만 뜻 없는 합의다). 한 줄 검사다.
- 보관된 작업의 값을 바꾸는 명령은 없다. 바꾸려면 먼저 돌아간다.

### 3.7 source=clear · 압축

- `clear`: `state_task_reset_all` — 지금 작업 UNSET, 보관 줄 전부 삭제, DEBT·TASK_PATH 유지, `reset-pending` 정리(`session-mode-guard.sh:103` 그대로). 사용자 결정.
- `compact`: 상태는 바뀌지 않는다. 재독은 6절 (h).
- `startup`·`resume`: 지금과 같다(같은 session_id면 보관 줄도 이어받는다).

## 4. 훅별 변경 목록

### 4.1 state-lib.sh

- `:16` `STATE_SCHEMA=5`. 머리 주석(`:1`, `:7-8`)에 `PARKED` 줄.
- `state_set`에 F5 검사(2.3절).
- `state_ensure_valid`(`:299-325` 안)에 2.2절 검증을 더한다 — 의사 코드:

```text
if corrupt == 0:
  CR 이 파일에 있으면 -> corrupt
  tp = TASK_PATH 값
  for line in grep '^PARKED=' p:
    line !~ ^PARKED=[01] (UNSET|auto|lazy) [01] /  -> corrupt
    path = 넷째 칸부터 ; path == tp 또는 이미 본 path -> corrupt
```

- 2.4절의 새 함수 일곱. `state_reread_targets`(`:346-352`)는 그대로.

### 4.2 task-mode-guard.sh

- `:66-67` `canon` → `state_canon_dir`.
- `:92-112`를 바꾼다:

```text
rc = state_task_register STATE CFP
case rc:
  0  -> rm reset-pending ; 안내(새 작업 등록 · 앞 작업 보관 · 보관 수)
  10 -> exit 0                       # 같은 폴더 재진입(지금 :94-96)
  11 -> 안내("등록된 작업 — 돌아가려면 task-switch") ; exit 0
  4  -> state_set MODE UNSET SPEC 0 PENDING_GATE 0 ; 실패면 빈 표지 ; 안내(경로 거부·지금 작업 리셋)
  *  -> reset-pending 표지(지금 :105-109 그대로)   # 1·6
```

- **안내는 모델에게 보이게 낸다.** stdout에 `{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"<안내>"}}` 한 덩어리(jq로 만든다 — 꼴은 `gate-guard.sh:464-465`). JSON 생성이 실패하면 stdout 없이 stderr 경고 한 줄(통과). 지금 stderr 안내(`:114-119`)는 지운다 — 같은 글을 두 곳에 두지 않는다.
  - rc 0 안내: "새 작업으로 등록 — 지금 작업 `<짧은 이름>` SPEC=0·MODE=UNSET. 앞 작업(`<짧은 이름>`)의 합의는 보관(돌아가기: set-state.sh task-switch <폴더> — 승인 창). DEBT 유지. 돌고 있는 워커의 코드 쓰기는 이제 이 작업으로 판정된다. 정상 경로: 명세 합의 → spec-approved → auto/lazy → mode. 긴급: 사용자 확인 → emergency." (`spec-approved`·`emergency`·`auto`·`lazy` 낱말은 `test_tm_06`이 본다.)
  - rc 0이고 `<sid>.decisions`가 비어 있지 않으면 한 문장을 더한다: "세션 사이드카에 옮겨지지 않은 질문·답이 있다 — 다음 기록 때 이 작업의 decisions.md로 옮겨진다(앞 작업의 것일 수 있다)." (Write 등록 경로는 막을 수 없다 — 6절 (i).)
  - rc 11 안내: "이 폴더는 보관된 작업이다 — 상태 무변경. 이 작업으로 돌아가려면 set-state.sh task-switch <폴더>. 지금 작업은 그대로 `<짧은 이름>`."
  - rc 4 안내: "작업 폴더 경로에 개행·CR — 등록하지 않고 지금 작업의 합의를 지웠다."
- 머리 주석(`:2-16`) 갱신.

### 4.3 set-state.sh

- 명령 표(`:10-15`)와 usage(`:22-24`)에 `task-switch <폴더>` · `task-close <폴더>` · `tasks`.
- `:31-38` 인자 풀기: `task-switch`·`task-close`는 첫 인자가 폴더, 둘째가 상태 파일. `tasks`는 첫 인자가 상태 파일.
- `:96-103` 인계를 3.2절대로(차례는 이미 검증 뒤). `tasks`는 이 인계를 건너뛴다(3.5절 — 지적 5).
- `:106-117` 선행조건에 `spec-approved`의 "지금 작업 없음 거부"(3.6절).
- `:119-125`에 `task-switch`·`task-close`·`tasks` 분기(3.3~3.5절 — A9 꼴 검사, 성공 뒤 사이드카 알림 한 줄 포함. 사이드카 때문에 거부하지는 않는다).
- `:128` 키 출력: 지금 키 + `PARKED` 수 한 줄.

### 4.4 gate-guard.sh

Bash 분기(`:212-239`) — 새 차례:

```text
1. B_CMD 읽기 (:213 그대로)
2. 상태 파일 Bash 쓰기 차단 (:223-228) — 예외를 좁힌다(A7)
3. 워커 차단 (R11 · A2)             — agent_id 있을 때
4. 전환 승인 창 (F2)                 — agent_id 없을 때
5. 상태 검증 (:229-232 그대로)
6. lazy 소프트 리마인더 (:233-237 그대로 — 맨 위 MODE)
```

- 2~4가 상태 검증 앞이다: 잠금 실패가 세 검사를 비켜 가지 못하게 한다(지금 `:214-215`의 원칙).

정규화(`bash_cmd_normalize` — 2·3·4 공통):

- 명령 문자열에서 ①역슬래시+개행(줄 잇기)을 지우고 ②`"`·`'`·`\`를 모두 지운다. bash 매개변수 확장만으로 한다 — 외부 sed의 BSD/GNU 차이를 피한다(모의 때 BSD sed의 `N`이 마지막 줄에서 출력 없이 끝나 판정이 모두 틀렸다 — 확인함).
- **줄 잇기 패턴은 변수에 담아 쓴다**: `nl=$'\\\n'; c="${c//"$nl"/}"`. 개정 3의 `"${c//$'\\\n'/}"`는 큰따옴표 안의 `$'…'`가 풀리지 않는 macOS `/bin/bash` 3.2.57(훅이 도는 셸)에서 아무것도 지우지 않는다 — 줄 잇기 꼴이 통과했다(확인함 — 개정 3.1 모의). 훅 등록 줄의 `bash`가 이 셸이다(`~/.claude/settings.json:44`).

정규화한 명령 N에서 쓰는 판정 조각(워커·메인 공통 — 상수와 도우미):

| 이름 | 뜻 | 식 |
|---|---|---|
| OLD | set-state.sh 바로 뒤가 기록 하위 명령 글자 그대로 | `set-state\.sh[[:space:]]+(spec-approved\|emergency\|debt-clear\|gate-pass\|task-switch\|task-close\|mode[[:space:]]+(auto\|lazy))` |
| HAS | `set-state` 글자가 있음 | `set-state` |
| META | 실행 때 글자가 바뀌는 꼴 | `[$` + 백틱 + `]` 또는 낱말 `xargs`·`eval`(`(^\|[^[:alnum:]_])(xargs\|eval)([^[:alnum:]_]\|$)`) |
| VERBMETA | set-state.sh 바로 뒤 낱말에 메타·glob·중괄호 | `set-state\.sh[[:space:]]+[^[:space:];\|&]*[][$` + 백틱 + `{}*?]` |
| SPLIT | 이름을 실행 때 만드는 낱말 — 공백으로 가른 낱말 가운데 `$`나 백틱이 있고, `set-`나 `-stat`를 담고, `set-state`는 담지 않는 것 | 도우미(낱말마다 grep 셋) |

- 표 안의 `\|`는 표 칸 때문에 이스케이프한 `|`다. "백틱"은 글자 `` ` ``. 모든 식은 `grep -E`로 N에 건다(N은 개행이 남을 수 있으니 `printf '%s' "$N" | grep -qE` — 줄마다 본다).
- SPLIT은 리뷰어의 `bash hooks/set-stat$'\x65'.sh task-switch /p`(정규화하면 `set-stat$x65.sh` — `set-state` 글자가 없다)를 잡으려고 둔다. `set-state`를 담은 낱말을 빼는 것은 메인의 `"$HOME/.claude/hooks/set-state.sh"`(`$`와 `set-state`가 한 낱말)를 묻지 않으려는 것이다.
- VERBMETA의 `{`·`*`·`?`·`[`: `set-state.sh task-{switch,x}`는 중괄호 확장으로 첫 인자가 `task-switch`가 된다(정규화 뒤 `task-switch` 글자가 없다). glob도 같은 종류다. 개정 3.1 모의에서 찾았다 — 지적 1과 같은 원칙(글자 그대로 읽을 수 없으면)이라 함께 닫는다.

**워커 차단(R11 · A2 · 지적 1)**:

- 조건: 입력 `agent_id`가 비지 않았고, N에서 **OLD 또는 VERBMETA 또는 (HAS 그리고 META) 또는 SPLIT**이면 exit 2. HAS·META는 명령 **전체**에서 본다(아래 "조각 단위와 견줌").
- 문구: "[gate-guard] 상태 기록은 메인만 — 워커는 set-state.sh 기록 명령(spec-approved·mode·emergency·debt-clear·gate-pass·task-switch·task-close)을 부르지 않는다. 조회는 `set-state.sh tasks`(변수 없이). set-state 글자와 `$`·백틱·xargs·eval이 한 명령에 있으면 무엇을 부르는지 글자로 알 수 없어 막는다 — 읽기·검색이 목적이면 경로를 글자 그대로 쓰고 변수를 빼거나, 명령을 둘로 나누거나, 패턴을 `set-stat[e]`처럼 쓴다."
- 건너뛰기 목록(앞 낱말이 `env`·`bash`…인지 보기)을 쓰지 않는다: 그 목록은 `/bin/bash …`·`env bash …`·`{ …; }`·`if … then …`로 비켜 간다(재검증 워커 모의 — A2). 정규식은 실행 꼴을 보지 않고 "set-state.sh 바로 뒤의 기록 하위 명령"만 본다.
- 막는 예(모의 — 판정 식만 떼어 돌림, 13건 모두 BLOCK):
  - `bash ~/.claude/hooks/set-state.sh spec-approved`
  - `/bin/bash ~/.claude/hooks/set-state.sh gate-pass`
  - `env bash hooks/set-state.sh mode lazy x`
  - `{ bash hooks/set-state.sh gate-pass; }`
  - `if true; then bash hooks/set-state.sh gate-pass; fi`
  - `nice -n 5 bash hooks/set-state.sh debt-clear`
  - `! bash hooks/set-state.sh emergency`
  - `bash hooks/set-state.sh "task-switch" /p` · `bash hooks/set-state.sh task\-switch /p` · `bash hooks/set-state.sh \`+개행+`task-close /p`
  - `bash -c 'bash set-state.sh mode auto'` · `bash $'set-state.sh' gate-pass` · `mode`와 `auto` 사이가 탭인 꼴
- 위 13건은 개정 3.1 식에서도 모두 BLOCK이다(모의 — 줄 잇기 꼴은 위 정규화 수정 뒤).
- **지적 1의 9건**(리뷰어 모의를 옮김 — 개정 3 식에서는 모두 PASS, 개정 3.1 식에서 모두 BLOCK): `bash hooks/set-state.sh $'\x74ask-switch' /p` · `bash hooks/set-state.sh $'\x67ate-pass'`(지금 set-state에서 실제로 기록됨 — 리뷰어 실측) · `bash hooks/set-stat$'\x65'.sh task-switch /p`(SPLIT) · `echo gate-pass | xargs bash hooks/set-state.sh` · `bash hooks/set-state.sh $(echo gate-pass)` · ``bash hooks/set-state.sh `echo spec-approved` `` · `bash hooks/set-state.sh spec-approve${x:-d}` · `bash hooks/set-state.sh task-swi$(printf tch) /p` · `bash hooks/set-state.sh mode $'\x61uto'`.
- 더 본 꼴(모두 BLOCK): `c=set-state.sh; bash hooks/$c gate-pass`(개정 3에서는 남는 한계였다) · `printf '%s\n' hooks/set-state.sh | xargs -I{} bash {} gate-pass` · `bash hooks/set-state.sh gate-{pass,x}` · `eval 'bash hooks/set-state.sh gate'-pass` · `c=gate-pass; bash hooks/set-state.sh $c`.
- **막지 않는 반대 사례**(모의, 모두 PASS): `git diff hooks/set-state.sh` · `git diff hooks/set-state.sh | head` · `cat hooks/set-state.sh` · `grep -n mode hooks/set-state.sh` · `bash -n hooks/set-state.sh` · `sed -n 1,40p hooks/set-state.sh` · `bash hooks/set-state.sh tasks`(조회) · `bash hooks/set-state.sh mode`(값 없음 — set-state가 거부) · `bash hooks/tests/run.sh` · `PATH="$HOME/.claude/harness-compat/bin:$PATH" bash hooks/tests/run.sh`(set-state 글자 없음 — 테스트가 안에서 부르는 것은 훅이 보지 않는다) · `grep -n 'set-stat[e]' docs/x.md`.
- **넘치게 막는 것**(모의 BLOCK — 받아들임, 문구에 비켜 쓰는 법):
  - 그 글자 그대로를 검색·출력 — `grep "set-state.sh gate-pass" docs/x.md`(개정 3과 같다).
  - **set-state 글자와 변수가 한 명령에** — 구현·리뷰 워커가 자주 칠 꼴이다: `f=hooks/set-state.sh; cat $f` · `grep -n "\$STATE" hooks/set-state.sh` · `git diff $BASE -- hooks/set-state.sh` · `TMPDIR=$(…) PATH=$HOME/…:$PATH bash hooks/tests/run.sh 2>&1 | grep -E 'set-state|FAIL'`. 비켜 쓰기: 경로·SHA를 글자 그대로 적는다(`git diff 7163932 -- hooks/set-state.sh`), 변수를 쓰는 명령과 set-state를 읽는 명령을 두 번의 Bash로 나눈다, 검색 패턴에서 `$`를 빼거나(`grep -n STATE hooks/set-state.sh`) 이름을 `set-stat[e]`로 쓴다. 이 저장소의 구현 워커 브리핑에 이 한 줄을 넣는다(11절).
  - 워커가 샌드박스 상태 파일로 `bash hooks/set-state.sh mode auto /tmp/x/state`를 손으로 치는 것 — 상태 파일 인자로 세션 상태인지 가를 수 없다. 워커의 확인은 `hooks/tests/` 시험으로 한다.
- **조각 단위와 견줌(지적 1 — 고른 쪽: 명령 전체)**: HAS·META를 `;`·`|`·`&`·개행으로 나눈 같은 조각 안에서만 보면 위 넘치게 막는 것 가운데 `f=hooks/set-state.sh; cat $f`와 `… run.sh 2>&1 | grep -E 'set-state|FAIL'` 둘이 풀린다. 대신 `c=set-state.sh; bash hooks/$c gate-pass`(이름은 앞 조각, `$`는 뒤 조각)와 `printf '%s\n' hooks/set-state.sh | xargs -I{} bash {} gate-pass`(이름은 파이프 앞, xargs는 파이프 뒤)가 샌다(모의). 리뷰어의 9건은 조각 단위로도 모두 막히지만, 같은 종류의 위 두 꼴이 새므로 명령 전체를 고른다 — 넘치게 막는 몫은 두 번의 Bash로 나누면 풀린다.
- 남는 한계(모의 PASS — 못 막음): `set-state` 글자도 `set-`·`-stat` 조각도 없이 이름을 만드는 꼴(`$'\x73\x65\x74…'`로 이름 전체를 적기, `c=$(ls hooks/set-st*); bash $c gate-pass`) · glob(`bash hooks/set-stat?.sh gate-pass`) · 다른 이름으로 복사(`cp hooks/set-state.sh /tmp/s.sh; bash /tmp/s.sh gate-pass`) · stdin으로 먹이기(`cat hooks/set-state.sh | bash -s gate-pass`) · `source`·스크립트 파일 경유. 지금 상태 파일 Bash 차단과 같은 종류의 한계다(`:217-219`). 워커 차단은 실수·편의 우회를 막는 backstop이고, "상태 기록은 메인만"은 절차 규칙으로도 적는다(9.2절).

**상태 파일 Bash 쓰기 차단의 예외 좁히기(A7)**:

- 지금: 명령 어디든 `set-state.sh` 글자가 있으면 쓰기 꼴 검사를 통째로 건너뛴다(`:224`). 명령 끝에 `# set-state.sh`만 붙이면 `echo … >> .claude/lazymode/<sid>`가 통과한다.
- 바뀐 뒤: 명령을 `;`·`|`·`&`·개행으로 조각낸다. **조각마다** 지금의 쓰기 꼴 정규식(`:225` 그대로 — 원래 명령 글자로)을 보고, 걸린 조각이 아래 "set-state 실행 조각"이 아니면 exit 2. 문구는 지금 그대로(`:226`).
- set-state 실행 조각 = 정규화한 조각이 처음부터 끝까지 이 꼴:

```text
^[[:space:]]*(([^[:space:]]*/)?(bash|sh|zsh)[[:space:]]+)?[^[:space:]<>]*set-state\.sh([[:space:]]+[^[:space:]<>]+)*[[:space:]]*$
```

  - 첫 낱말이 셸(경로 붙어도 됨)이거나 set-state.sh 경로 자체이고, `<`·`>`(리디렉션)이 없어야 한다.
- 워커 차단 정규식과 방향이 반대다: 차단은 **넓게**(어디든 걸리면 막음), 예외는 **좁게**(조각 전체가 실행 꼴일 때만 건너뜀). 예외를 넓히면 차단을 비켜 가는 길이 되기 때문이다.
- 모의(7건): `echo "PARKED=1 auto 0 /x" >> .claude/lazymode/s # set-state.sh` → BLOCK · `tee -a .claude/lazymode/s set-state.sh mode auto` → BLOCK(첫 낱말 tee) · `bash set-state.sh mode auto .claude/lazymode/s > .claude/lazymode/s` → BLOCK(리디렉션) · `sed -i s/a/b/ .claude/lazymode/s` → BLOCK · `bash ~/.claude/hooks/set-state.sh gate-pass .claude/lazymode/s` → PASS · `grep MODE .claude/lazymode/s 2>/dev/null` → PASS · `rm -f /tmp/x; grep MODE .claude/lazymode/s` → PASS.
- 정당한 set-state 호출은 원래 쓰기 꼴에 걸리지 않는다(예외가 실제로 쓰이는 일은 드물다). 예외를 아예 지우는 안도 같은 결과를 낸다 — 10.3절.
- 기존 시험 영향: `test_gt_56b`(sed -i 차단)·`test_gt_56d`(set-state 경유 통과 + 읽기 통과)·`test_gt_56e`(세미콜론 앞 무관한 rm + 읽기 통과)·`test_gt_56f`(잠금 중에도 차단)은 모두 같은 결과여야 한다(`hooks/tests/cases/gate-guard.sh:556-583`) — 조각 단위로 바꿔도 쓰기 꼴 정규식 자체가 `[^|;&]*`로 조각을 넘지 않으므로 판정이 같다. 새 시험은 7.5절.

**전환 승인 창(사용자 결정, F2)**:

- 조건: `agent_id`가 없고 N에서 **(HAS 그리고 `task-switch`가 어디든) 또는 VERBMETA 또는 SPLIT 또는 (HAS 그리고 낱말 `xargs`·`eval`)**이면 `permissionDecision:"ask"` JSON + exit 0. 꼴 = `:311-314`.
- 이유 문구: "[gate-guard] 지금 작업을 바꾸는 명령이거나, set-state 하위 명령을 글자 그대로 읽을 수 없는 명령 — 바꾼 뒤 메인과 돌고 있는 워커의 L1 쓰기는 그 작업의 합의로 판정된다. 명령: <정규화 전 명령 앞 200자>".
- 넘치게 묻는 쪽이다: `echo task-switch; cat set-state.sh`·`grep -n task-switch hooks/set-state.sh`도 묻는다(U7 구현 중 메인이 칠 수 있다 — 패턴을 `task-switc[h]`로 쓰면 비켜 간다). 받아들인다.
- 이유: 정확한 정규식 꼴(`set-state\.sh[[:space:]]+task-switch`)은 `set-state.sh "task-switch"`·`set-state.sh task\-switch`·`set-state.sh \`+개행+`task-switch`로 비켜 간다(선검증 워커 재현). 정규화 뒤 두 낱말의 존재를 본다. 메타 꼴은 지적 1.
- **메인 쪽을 좁힌 까닭 — "HAS 그리고 META"로 묻지 않는다**: 메인이 실제로 치는 set-state 호출은 거의 늘 `$`를 담는다. 훅 안내가 권하는 꼴은 `bash ~/.claude/hooks/set-state.sh spec-approved .claude/lazymode/<sid>`(`gate-guard.sh:541`·`:544`·`:556`·`:583`, `session-mode-guard.sh:117`·`:119` — 안내문 안의 `$SESSION_ID`는 훅이 풀어 글자로 준다)지만, 이 Mac은 기본 PATH에 flock이 없어(`compat/macos/README.md:20-22`) 메인이 `export PATH="$HOME/.claude/harness-compat/bin:$PATH"; S=.claude/lazymode/<sid>; bash ~/.claude/hooks/set-state.sh spec-approved $S; echo rc=$?` 꼴로 친다(최근 세션 기록에서 본 실제 꼴 다섯 — 모두 `$` 있음). "HAS 그리고 META"면 기록마다 승인 창이 뜬다. 그래서 메인은 **하위 명령 자리(set-state.sh 바로 뒤 낱말)**에 메타가 있을 때(VERBMETA)와 이름을 쪼갠 낱말(SPLIT), 그리고 xargs·eval만 묻는다. 하위 명령이 글자 그대로면 set-state는 그 하위 명령만 돈다(`set-state.sh:28-38` — 첫 인자로 갈림) — 뒤 인자의 메타는 전환을 만들 수 없다.
- 모의(메인 — 판정 식만 떼어 돌림, `/bin/bash` 3.2):
  - 묻는다(ASK): 리뷰어 9건 가운데 8건 · `task-switch`의 정당한 꼴 · `"task-switch"`·`task\-switch`·`'task'-switch`·줄 잇기 꼴 · `bash …set-state.sh task-switch /x 2>&1`(지적 8 — 차단이 아니라 묻기) · `task-{switch,x}` · `c=gate-pass; bash hooks/set-state.sh $c` · `printf … | xargs -I{} bash {} gate-pass`.
  - 묻지 않는다: 리뷰어 9건 가운데 `bash hooks/set-state.sh mode $'\x61uto'` 하나 — 하위 명령 `mode`가 글자 그대로라 전환이 될 수 없다(메인의 `mode auto`는 원래 묻지 않는다). 메인의 실제 꼴 다섯(`bash ~/.claude/hooks/set-state.sh spec-approved .claude/lazymode/abc` · `PATH="$HOME/.claude/harness-compat/bin:$PATH" bash "$HOME/.claude/hooks/set-state.sh" gate-pass …` · `S=…; bash …set-state.sh spec-approved $S; echo rc=$?; bash …set-state.sh mode auto $S; cat $S` · `export PATH=…; SF=…; bash …set-state.sh spec-approved $SF` · `F=…; bash …set-state.sh spec-approved $F 2>&1 | tail -1`) · `tasks` · `task-close <폴더>` · 읽기 꼴 전부(`cat`·`git diff … | head`·`f=hooks/set-state.sh; cat $f`·`grep -n "\$STATE" …`).
  - 메인에서 못 묻는 것(남는 한계): 이름도 변수로 만들고 하위 명령도 변수로 만드는 꼴(`c=set-state.sh; d=task-sw; bash hooks/$c ${d}itch /x` — `set-state.sh;` 바로 뒤가 낱말이 아니고 `task-switch` 글자도 없다). 6절 (a).

Edit/Write L1 분기:

- reset-pending 인계(`:328-343`)를 상태 검증(`:346-353`) **뒤**로 옮기고 3.2절대로 바꾼다. 검증 실패 문구에 표지가 있을 때 "reset-pending 인계 대기"를 붙인다.
- 판정(`:355-589`)은 바꾸지 않는다 — 맨 위 MODE·SPEC·PENDING_GATE. 워커도 같다(1단계).
- (넣음 — 10.1절 11) **워커 쓰기 알림**: PreToolUse·`agent_id` 있음·판정 통과(auto 분기 `:566-571`의 `worker_notice` 자리와 lazy Pre 통과 `:587` 자리)·보관 줄이 하나 이상일 때, stdout에 `additionalContext` JSON "[작업] 이 쓰기는 지금 작업 `<짧은 이름>`의 합의로 판정됐다(다른 작업 N개 보관 중). 네가 맡은 작업이 이것이 아니면 쓰지 말고 메인에게 보고한다." 막지 않는다. 실패는 조용히 통과(worker_notice와 같은 실패 정책 — `:441-447`). worker_notice는 워커에서 곧장 돌아오므로(`:456-457`) stdout이 겹치지 않는다.
- 머리 주석(`:6-29`)에 Bash 분기의 새 검사 셋.

### 4.5 (2단계로 옮김)

- 새 훅 `worker-task-bind.sh`(SubagentStart)는 1단계에 없다 — `design-stage2-worker-binding.md` 3.3절.

### 4.6 reinject-mode.sh

- 빚 줄(`:67-69`) 뒤, 미독 줄(`:71`) 앞에 `[작업]` 한 줄(5절). 위치는 이 하나다.
- `TASK_PATH`가 비고 보관 줄도 없으면 내지 않는다(UNSET·DEBT=0의 0바이트 출력 — `test_rm_09`(`misc-guards.sh:185`) — 유지).
- 모드 줄(`:54-64`)은 바꾸지 않는다(`test_rm_07`이 바이트로 본다).

### 4.7 session-mode-guard.sh

- `:98-104` clear: `state_set MODE UNSET SPEC 0 PENDING_GATE 0` → `state_task_reset_all`.
- `:126-131` 압축 안내는 지금 작업만(그대로). `:137-151` 직전 세션 알림도 그대로. prune(`:67-68`)은 그대로(새 사이드카 없음).

### 4.8 capture-decision.sh — 바꾸지 않는다

- 작업별 사이드카는 뺐다(10.4절). 엉뚱한 작업으로 옮겨지는 길은 막지 않고 알린다: 전환·지우기는 set-state 성공 출력에 한 줄(3.3·3.4절), Write 등록은 등록 안내에 한 문장(4.2절) — 6절 (i).

### 4.9 훅 등록과 배포

- **1단계는 훅 등록 파일을 바꾸지 않는다**(확인함 — `~/.claude/settings.json:30-70`):
  - 승인 창·워커 차단·쓰기 차단 예외 = PreToolUse 매처 `Bash`의 gate-guard(`:44`)에서 돈다.
  - 워커 쓰기 알림·reset-pending 인계 = PreToolUse·PostToolUse `Edit|Write|MultiEdit`의 gate-guard(`:53`, `:64`).
  - 등록 = PostToolUse `Edit|Write|MultiEdit`의 task-mode-guard(`:68`).
  - 재주입·clear는 이미 등록된 UserPromptSubmit·SessionStart 훅.
  - 새 이벤트(SubagentStart)·새 매처(Agent)는 2단계 몫이다.
- 배포 순서(사용자 결정 — 다 만든 뒤): 진행 중인 L1 작업이 없을 때 → `hooks/deploy.sh --dry-run`(manifest 차이 확인) → `hooks/deploy.sh` → 새 세션 smoke(작업 A 등록·합의 → B 등록 → `task-switch A`(승인 창) → A에서 L1 쓰기 통과).
- **배포 직후 모든 세션 상태가 격리된다**: 살아 있는 세션의 상태가 모두 `SCHEMA=4`라 다음 훅 실행의 검증(reinject `reinject-mode.sh:43` 등)에서 `.corrupt-*`로 옮겨지고 UNSET이 된다. 모든 세션이 명세 합의부터 다시 묻는다(R6 — 의도한 동작). 이 작업 세션도 포함된다 — 배포 뒤 이 작업의 log를 다시 Write하지 않고 `task-switch`로 등록해(F8 분기) 사용자 확인 뒤 `spec-approved`·`mode`를 다시 기록한다.
- 되돌리기: `deploy.sh`가 남긴 직전 백업을 복원한다(core §6 D9 — smoke 실패 직후면 승인 없이 즉시, 사후 보고). 복원 뒤에는 배포 사이에 생긴 `SCHEMA=5` 상태가 옛 훅의 검증(`SCHEMA=4` 요구)에서 다시 격리된다 — 한 번 더 모든 세션이 다시 묻는다. 데이터는 `.corrupt-*`로 남아 사라지지 않는다.

### 4.10 사이드카 판정

| 사이드카 | 판정 | 이유 |
|---|---|---|
| `.reset-pending` | 세션 공통(읽는 법만 F4) | 실패한 등록 하나를 넘기는 표지. 두 번 겹치면 앞 폴더 표지를 덮어쓴다 — 합의가 생기지 않는 쪽 |
| `.compact` | 세션 공통 | 압축은 세션 사건 |
| `.reread` | 세션 공통 | 경로마다 시각 — 판정은 지금 작업의 경로로 |
| `.reread-seen` | 세션 공통 | 훅이 돈 표시 |
| `.worker-notice` | 세션 공통 | TASK_PATH 값마다 한 줄 — 작업별로 센다 |
| `.decisions` | 세션 공통(그대로) | 전환·지우기·등록 때 남은 블록이 있으면 알림만(3.3절·4.2절) |
| `.req-check-paths` | 세션 공통 | 이미 폴더를 누적한다(R6 — 바꾸지 않는다) |

## 5. 재주입 문구

- 한 줄, `[작업]`으로 시작:

```text
[작업] 지금: 2026-12-18/record-keeping(미합의) · 다른 작업 2: 2026-12-17/pr-review(auto), 2026-12-18/api-map(lazy·게이트 대기) — 전환: set-state.sh task-switch <폴더> · 목록: set-state.sh tasks
```

- 상태 꼬리표: `SPEC=0` → `미합의` · `SPEC=1, MODE=UNSET` → `모드 미선택` · `auto` · `lazy` · lazy이고 PENDING=1 → `lazy·게이트 대기`.
- 다른 작업은 파일 차례로 다섯까지, 넘으면 ` 외 N`(`reinject-mode.sh:95-109` 관례).
- 다른 작업이 없으면 `[작업] 지금: <이름>(<꼬리표>)`만. `TASK_PATH`가 비었는데 보관 줄이 있으면 `[작업] 지금: 없음 · 다른 작업 N: …`.
- 짧은 이름은 표시용이다. 같은 이름이 둘이면 둘 다 보이고, 전체 경로는 `tasks`로 본다.
- 위 예시는 약 140자. 다른 작업 다섯이면 약 270자.
- 위치: 빚 줄 뒤, 미독·요구 대조 줄 앞(4.6절).

## 6. 우회·실패 분석

경로마다 "지금 / 바뀐 뒤 / 막는 장치"를 적는다. 막을 수 없는 것은 절차 규칙으로 남긴다고 명시한다.

### (a) 합의된 작업을 가리킨 채 다른 작업의 파일을 쓰기

- 지금: 훅은 코드 파일이 어느 작업의 것인지 모른다. 마지막으로 등록한 작업이 합의돼 있으면 어떤 L1 파일도 통과한다(core §1 "재합의" 한계).
- 바뀐 뒤 — **넓어지는 길 하나**: B를 등록해 막힌 뒤 `task-switch A`(합의됨)로 바꾸고 B의 코드를 쓴다. 지금은 B를 등록한 순간 A의 합의가 사라져 사용자 없이는 되살릴 수 없었다.
- 좁아지는 쪽: 새 폴더를 만들어도 앞 합의를 잃지 않으므로, 합의를 지키려고 폴더를 만들지 않을 까닭이 사라진다(배경 사고의 동기).
- 막는 장치:
  - 전환 승인 창(4.4절): 전환마다 사용자가 승인 창에서 본다. 정규화로 따옴표·역슬래시·줄 잇기 우회를, 메타 조건으로 ANSI-C 이스케이프·명령 치환·매개변수 확장·xargs·eval·중괄호 꼴을 닫았다(지적 1).
  - 재주입 `[작업] 지금:` 줄이 매 턴 지금 작업을 보인다.
- 남는 한계(절차 규칙): 파일 경로로 작업을 판정하지 않는다(명세 "기본으로 정한 것"). 이름과 하위 명령을 둘 다 변수로 만드는 호출(`c=set-state.sh; d=task-sw; bash hooks/$c ${d}itch /x`)·glob·복사·stdin 경유는 ask를 비켜 간다(4.4절 — 메타 문자가 하위 명령 자리에 있거나 이름을 쪼갠 낱말이 있으면 묻는다). `spec-approved`를 사용자 답 없이 칠 수 있는 지금의 한계(`set-state.sh:6-8`)는 그대로.

### (b) 전환 명령으로 합의 없는 작업에 합의가 생기는가

- 생기지 않는다. `state_task_switch`는 대상의 세 값을 그 작업의 보관 줄에서만 가져온다. 등록 분기(F8)는 UNSET·SPEC=0으로만 등록한다.
- 보관 줄이 생기는 길은 둘뿐이다: `state_task_register`와 `state_task_switch`가 **지금 작업의 맨 위 값**을 옮겨 적는 것.
- 옛 꼴에서 넘어오는 길: 새 쓰기 함수는 SCHEMA≠5면 쓰지 않는다(A6). 호출부는 검증 뒤에 부른다(3.2절).
- 꾸며 넣는 길:
  - Edit·Write로 상태 파일 쓰기 → 하드 거부(`gate-guard.sh:293-302`).
  - **덧붙이기 위조(A7)**: `echo 'PARKED=1 auto 0 /x' >> .claude/lazymode/<sid> # set-state.sh` — 꾸민 보관 줄은 검증을 통과하고, 이어서 `task-switch /x`를 치면 사용자 합의 없이 SPEC=1 작업이 생긴다. 지금은 예외(`:224`) 때문에 통과한다(재검증 워커 실측). 바뀐 뒤: 예외를 조각 단위·실행 꼴로 좁혀 막는다(4.4절, 모의 BLOCK). 그래도 위조 뒤의 `task-switch`는 승인 창을 거친다 — 사용자가 보는 두 번째 벽.
  - 다른 Bash 쓰기(`dd`·`perl -pi`·`python`·변수 간접 리디렉션) → 못 본다(지금 한계와 같다 — `:217-219`). 같은 길로 지금도 `SPEC=1`을 직접 꾸밀 수 있으므로 넓어지지 않는다.
  - 경로에 개행을 넣어 `PARKED=1 auto 0 /x` 줄 끼워 넣기 → 세 겹: register·switch가 개행·CR 폴더 거부(rc 4) · `state_set`이 개행 값 거부(F5) · 검증이 CR을 손상으로. 테스트로 고정(7.2절).
- 남는 길: 메인이 엉뚱한 작업을 가리킨 채 `spec-approved`를 치면 합의가 그 작업에 붙는다. 출력에 TASK_PATH가 나오고 재주입이 지금 작업을 보이지만 막지는 못한다(절차 규칙).

### (c) 워커 — 1단계에 남는 한계(F1)

- **워커의 L1 쓰기는 메인의 지금 작업으로 판정된다**(1.4절 — 1단계는 판정을 바꾸지 않는다). 워커를 작업에 묶는 것은 2단계다.
- (i) 워커가 A를 쓰는 동안 메인이 **새 작업 B를 등록**하면 B는 UNSET이라 A 워커의 다음 L1 쓰기가 막힌다(exit 2 — 워커가 막힘을 보고한다). **지금 훅과 같다 — 회귀 아님.** 다른 점 하나: 지금은 A의 합의가 사라지지만, 1단계 뒤에는 A가 보관돼 메인이 `task-switch A`(승인 창)로 돌아가면 A 워커가 A의 합의로 이어 쓴다 — 좋아진 쪽.
- (ii) 메인이 **이미 합의된 B로 전환**(또는 B를 등록한 뒤 B 합의)한 상태에서 A 워커가 쓰면, B의 합의로 통과하고 B가 lazy면 A의 diff가 B의 이해 게이트를 세운다. A가 lazy이고 B가 auto면 A 워커의 diff가 A의 이해 게이트를 타지 않는다.
  - 지금도 같은 장면이 있다: B 등록 → (A 워커 막힘) → 사용자가 B 합의 → 그 뒤 A 워커 쓰기는 B의 합의로 통과·B 게이트. 판정이 "마지막 합의된 지금 작업"을 보는 것은 같다.
  - **나빠지는 것**: 지금은 B 등록 순간부터 사용자가 B를 합의할 때까지 A 워커가 **반드시 한 번 막혀** 보고가 올라온다(신호). 1단계 뒤에는 B가 **이미 합의된 보관 작업**이면 전환 즉시 막힘 없이 B의 합의로 통과한다 — 막힘이라는 신호가 사라진다. 전환은 승인 창을 거치므로 사용자는 전환 자체는 보지만, 그 순간 돌고 있는 워커가 있는지는 승인 창이 알려 주지 않는다.
  - 크기: 합의 없는 작업에 합의가 생기지는 않는다(R5 유지). 틀어지는 것은 "어느 작업의 합의·게이트로 셈하나"(lazy 게이트가 엉뚱한 작업에 서거나 빠짐, 요구 대조가 엉뚱한 log를 봄)다.
- **1단계의 싼 장치**:
  - 승인 창 문구에 "돌고 있는 워커의 L1 쓰기도 바뀐 작업으로 판정된다"를 넣는다(4.4절 — 글만).
  - 등록 안내(task-mode-guard rc 0)에 같은 문장(4.2절 — 글만).
  - **워커 쓰기 알림**(넣음 — 10.1절 11): 워커의 L1 쓰기가 통과할 때 보관 줄이 하나 이상이면 워커 맥락에 "이 쓰기는 지금 작업 <이름>으로 판정됐다 — 네 작업이 아니면 멈추고 보고"를 낸다(4.4절, 약 20줄, 막지 않음). 매 턴 재주입은 메인의 맥락이라 워커의 쓰기 시점을 알려면 새 사이드카가 필요해 뺐다.
  - 규칙(9.2절): "워커가 코드를 쓰는 동안에는 새 작업 등록·전환을 하지 않는다."
- **워커의 Write로 등록·전환**: task-mode-guard는 agent_id가 있으면 아무것도 안 한다(`task-mode-guard.sh:42-43`) — 그대로.
- **워커의 set-state**: 기록 하위 명령은 막는다(4.4절 A2). `tasks` 조회는 허용.

### (d) 옛 폴더 log를 Write로 덮어쓸 때

- 등록된 작업의 log·spec Write → 상태 무변경. 그 작업이 UNSET으로 돌아가지 않고 지금 작업도 바뀌지 않는다.
- 등록되지 않은 옛 폴더 → 새 작업으로 등록(UNSET) — 합의가 생기지 않는 쪽. 통째로 덮어쓰지 않고 돌아가려면 `task-switch <폴더>`(F8).
- 내용을 덮어써 기록이 사라지는 것은 훅이 보지 않는다 — 절차 규칙(R8, `templates/log.md:5`).

### (e) 리셋 실패 · flock 실패 · 부분 기록 · 경합

- 등록 실패(잠금·쓰기·rc 6) → `reset-pending` 표지. 다음 L1 쓰기 때 gate-guard가 검증 뒤 인계, 실패면 차단. set-state도 먼저 인계, 실패면 기록 거부.
- 표지 기록마저 실패 → 경고만(비차단 훅의 한계 — 지금과 같다). 이때 앞 작업의 합의가 맨 위에 남아 다음 L1 쓰기가 통과할 수 있다 — 지금과 같은 크기.
- 검증 실패(잠금) → Pre 차단 — 그대로.
- 부분 기록: 모든 쓰기는 임시 파일 → `mv` 한 번. 같은 잠금 안에서 읽고 쓴다.
- **메인 lazy의 같은 턴 경합(F7)**: 메인이 Write(Pre는 A 기준 통과)와 `task-switch B`를 한 턴에 나란히 부르고 전환이 Post보다 먼저 끝나면, Post의 `set_pending`은 Post 시점의 지금 작업(B)에 게이트를 세운다. A는 설명하지 않은 diff를 둔 채 보관된다. "게이트 대기 중 전환 거부"는 **차례로** 부를 때만 막는다.
  - 막는 장치: 전환은 승인 창을 거친다 — 사용자가 승인하기 전까지 전환이 끝나지 않으므로 Write의 Post가 먼저 끝날 가능성이 크다[구현 검증]. 규칙: 전환은 다른 도구 호출과 나란히 부르지 않는다(9.2절).
  - 더 막으려면: Pre가 `tool_use_id`마다 판정한 작업을 사이드카에 적고 Post가 읽는 길(PreToolUse·PostToolUse 모두 `tool_use_id`가 있다). 뺐다 — 10.4절.
- 보관 줄이 손상되면 파일 전체 격리 → 모든 작업 UNSET(fail-closed). set-state는 격리 직후 기록을 거부한다(`set-state.sh:92`).

### (f) 같은 폴더의 canonical 경로 차이

- task-mode-guard와 set-state가 같은 `state_canon_dir`(`realpath -m`, 실패 시 python `realpath`)를 쓴다. 상대 경로는 훅에서는 입력 `cwd`, set-state에서는 `$PWD` 기준.
- 심볼릭 링크: 실재하는 부분은 풀린다(확인함 — 개정 1). 끝 `/`·`..`: `realpath -m`이 정리한다.
- 대소문자: 이 Mac에서 `realpath -m`은 대소문자를 맞추지 않는다(확인함 — 개정 1). 다른 대소문자로 Write하면 새 작업(UNSET)으로 등록된다 — 합의가 생기지 않는 쪽. README 한계에 적는다.
- 개행·CR: 거부(위 (b)).

### (g) 긴급(emergency)과 DEBT가 작업을 넘어갈 때

- DEBT는 세션에 하나. 등록·전환·지우기·clear 어느 것도 DEBT를 바꾸지 않는다.
- emergency는 지금 작업의 MODE=auto·SPEC=1과 세션 DEBT=1을 쓴다. 다른 작업으로 바꿔도 빚 줄은 매 턴 나온다(`reinject-mode.sh:67-69`).
- DEBT=1이면 요구 대조는 알리기만 하고(`gate-guard.sh:407`) 워커 알림은 나오지 않는다(`:459`). 지금도 작업을 넘어 적용된다 — 넓어지지 않는다.
- 전환으로 등록된 아무 작업에서 emergency를 칠 수 있지만 전환 자체가 승인 창을 거친다.

### (h) 압축 뒤 재독

- `.compact`는 세션 시각 하나, `.reread`는 경로마다 시각. 판정은 **지금 작업**의 세 파일(메인만).
- 압축 뒤 B로 바꾸면 B의 파일이 대상이 되고, B를 압축 뒤에 읽지 않았으면 L1 쓰기가 막힌다. 다른 작업 몫의 미독은 그 작업으로 돌아가는 순간 판정된다.
- reread-track은 지금 작업의 Read만 기록한다(바꾸지 않는다 — 9.5절). 전환하기 전에 B를 읽어 두면 세지 않아 전환 뒤 한 번 더 읽어야 한다. 안전하고, 압축 안내와 같은 흐름이라 받아들인다.
- 워커는 재독 대상이 아니다(지금과 같다 — `reread-track.sh:7`).

### (i) 질문·답 사이드카가 엉뚱한 작업으로 옮겨지는 길(F7)

- 지금 동작: decisions.md에 못 쓸 때 블록이 `<sid>.decisions`에 쌓이고, 다음 기록 때 **그때의 TASK_PATH**로 옮겨진다(`capture-decision.sh:113-151`).
- 전환·지우기 경로(1단계에서 새로 생김) → **알리기만 한다**(지적 6): `task-switch`·`task-close`가 성공하고 사이드카가 비어 있지 않으면 성공 출력에 한 줄(3.3·3.4절). 메인은 그 줄을 보고 옮겨질 블록을 앞 작업의 decisions.md로 손으로 옮길 수 있다(decisions.md는 L0).
- Write 등록 경로(지금도 있음 — 새 폴더 Write가 TASK_PATH를 바꾼다) → 막지 못한다(PostToolUse는 막을 수 없다). 등록 안내에 한 문장으로 알린다(4.2절).
- 넓어지는 것: 전환·지우기라는 길 하나가 더 생기지만 Write 등록 경로와 같은 크기(합의·판정에는 닿지 않고 질문·답 기록의 위치만)이고, 두 길 모두 알림을 받는다. 개정 3의 거부는 Write 경로를 막지 못한 채 decisions.md 쓰기 문제가 풀리지 않으면 전환·지우기를 가두었다 — 효과보다 비용이 컸다(리뷰 지적 6).
- 작업이 없을 때 쌓인 블록은 다음 지금 작업으로 옮겨진다(작업이 없을 때의 질문은 다음 작업의 것으로 본다 — 지금과 같다).

### 그 밖에 본 것

- gate-guard의 lazy Post 안내(`gate-guard.sh:577`)도 exit 0 stderr라 모델에게 보이지 않는다. 다음 Pre가 exit 2로 막아 알게 되므로 게이트는 새지 않는다. 이번 범위 밖 — NEXT 후보.
- 상태 파일 여럿일 때 set-state의 자동 선택(`set-state.sh:46-56`)은 그대로.

## 7. 테스트 계획

- 테스트 워커는 구현 diff를 보지 않는다. 아래는 이 문서의 계약에서 나온 시나리오다. 새 테스트마다 지키는 줄을 한 번 고장 내 실패를 본다(명세 5절).
- 공통 준비: `write_state`(`hooks/tests/lib.sh:72-74`)는 `SCHEMA=5`로. 도우미 `write_parked <SPEC> <MODE> <PENDING> <경로>`(lib.sh에 추가). 워커 입력은 기존 `json_file`·`json_bash`에 `agent_id`를 더한 꼴[구현 검증 — 도우미 이름]. 상태 바이트 비교는 `cmp`.
- 경로가 있어야 하는 시험은 **샌드박스 안에 실제 디렉토리와 log.md를 만든다** — 없는 경로라서 실패하는 시험은 지키는 줄과 무관하게 통과한다(F6 그린 위장).

### 7.1 작업 오가기 (misc-guards.sh)

- R1·R3: A log Write → spec-approved → mode auto → B log Write → `task-switch A` → 맨 위 `SPEC=1 MODE=auto TASK_PATH=A`, `PARKED=0 UNSET 0 B` 한 줄, gate-guard L1 Pre exit 0.
- R2: 위에서 B Write 직후 `PARKED=1 auto 0 A`(값 그대로), 맨 위 UNSET/0, DEBT 그대로.
- R2 보관된 폴더 Write 무변경: 보관된 A의 log Write → 상태 파일 바이트 동일 + stdout JSON의 additionalContext에 `task-switch`.
- R5 합의 없는 작업은 막힘: 합의된 A에서 `task-switch B`(미합의) → L1 Pre exit 2 + SPEC=0 메시지.
- R5 전환이 합의를 만들지 않음: 없는 디렉토리 / log·spec 없는 디렉토리 / 인자 없음 → exit 2, 상태 바이트 동일.
- F8 등록 분기: 등록 안 된 실재 폴더 `$REPO/docs/plans/d/x`(log.md 있음)로 `task-switch` → exit 0, 맨 위 `TASK_PATH=<그 폴더> SPEC=0 MODE=UNSET`, 앞 작업 보관, 요구 대조 사이드카에 그 폴더 한 줄, L1 Pre exit 2.
- **A9**: 등록 안 된 실재 폴더가 `docs/plans/` 밖(`$REPO/notes/x`, log.md 있음) → exit 2, 상태 바이트 동일. `$REPO/docs/plans` 자체(log.md 있음) → exit 2. 고장 내기: 꼴 검사를 지우면 첫 경우가 exit 0이 되어 실패.
- 게이트 대기 중 전환 거부: lazy·PENDING=1에서 등록된 작업으로 `task-switch` → exit 2, 바이트 동일.
- **사이드카 알림(지적 6)**: 지금 작업 A가 있고 `<sid>.decisions`에 블록 하나 → `task-switch B` → exit 0, 맨 위 `TASK_PATH=B`, stdout에 "옮겨지지 않은 질문·답" 줄, 사이드카 바이트 그대로. 사이드카가 비면 그 줄이 없다. 지금 작업 `task-close`도 같다(exit 0 + 알림). 고장 내기: 알림 조건을 지우면 첫 경우의 줄 assert가 실패.
- **게이트 대기 중 등록 분기도 거부(지적 2)**: lazy·PENDING=1에서 등록 안 된 실재 폴더 `$REPO/docs/plans/d/z`(log.md 있음)로 `task-switch` → exit 2, 상태 바이트 동일, 요구 대조 사이드카에 z 없음. 고장 내기: PENDING 검사를 rc 2 뒤로 되돌리면 exit 0(등록)이 되어 실패.
- **clear 뒤 되돌아가기(지적 8)**: A(log.md 있음) 합의(auto) → B 등록 → `source=clear`(보관 줄 모두 지움) → `task-switch A` → exit 0, 맨 위 `TASK_PATH=A SPEC=0 MODE=UNSET`(F8 등록 분기 — 합의가 되살아나지 않음), L1 Pre exit 2.
- **게이트 대기 작업으로 되돌아가기(지적 8)**: A lazy·PENDING=1 → 새 폴더 B log Write(등록 — Write 경로는 PENDING을 보지 않는다) → 맨 위 B(PENDING=0), `PARKED=1 lazy 1 A` → `task-switch A` → exit 0, 맨 위 `PENDING_GATE=1`, L1 Pre exit 2(게이트 대기 문구).
- **경로 왕복(지적 8)**: 폴더 이름이 끝 공백(`a `)·탭이 든(`b<TAB>c`)·`=`가 든(`k=v`)·한글(`기록 정리`) 넷을 각각 실재 디렉토리(log.md 포함)로 만들어 Write로 등록 → 다른 폴더 등록(보관) → `task-switch <그 폴더>` → 맨 위 `TASK_PATH=` 값이 처음 등록 때와 바이트 동일(`grep '^TASK_PATH=' | cmp`). 고장 내기: 경로 칸을 `read -r s m p path`로 가르게 바꾸면 끝 공백 꼴이 실패(2.4절 구현 주의).
- 경로 차이: 링크 경로로 A Write → 보관 줄 늘지 않음 / 상대 경로 `task-switch` 성공.
- 등록 안내가 모델에게 보임: 새 폴더 Write → `run_hook_stdout`(`lib.sh:47`)으로 stdout JSON의 `hookSpecificOutput.additionalContext`에 `spec-approved`·`emergency`·`auto`·`lazy`. stderr에는 안내가 없다.

### 7.2 줄 주입 · 값 검사 · 옛 꼴 (misc-guards.sh · state-schema.sh)

- 줄 주입: 샌드박스에 실제 디렉토리 `$REPO/docs/plans/y`(log.md 포함)를 만든 뒤, 폴더 이름 `x\nPARKED=1 auto 0 $REPO/docs/plans/y`로 log Write → `^PARKED=1 auto 0 .*/y$` 줄 없음, 맨 위 SPEC=0. 이어서 `task-switch $REPO/docs/plans/y` → exit 0이되 **SPEC=0으로 등록**(F8 분기) — 주입 검사를 지우면 보관 줄 `SPEC=1`이 살아 `task-switch` 뒤 SPEC=1이 되어 실패한다.
- F5: `state_set <state> TASK_PATH "$(printf '/a\nPARKED=1 auto 0 /b')"` → rc 2, 상태 바이트 동일. CR 값도 같다. 키에 개행도 같다.
- F4 표지: 표지에 두 줄(`/a`, `PARKED…`) → gate-guard L1 Pre → 맨 위 SPEC=0·MODE=UNSET, TASK_PATH 그대로, 보관 줄 늘지 않음, 표지 없음. 빈 표지도 같다. 한 줄 절대 경로 표지 → 그 폴더 등록 + 앞 작업 보관(set-state 쪽 `test_st_10` 꼴로도).
- 검증: 보관 줄 MODE 밖 값 / 상대 경로 / 경로 중복 / 경로 = TASK_PATH / 칸 수 부족 / 파일 안 CR → 각각 격리(state-schema.sh).
- R6 옛 스키마: 값이 모두 유효한 `SCHEMA=4` 파일 → gate-guard L1 Pre exit 2 + `.corrupt-*` + 새 파일 `SCHEMA=5`.
- **A6 새 쓰기 함수**: `SCHEMA=4`(나머지 유효, SPEC=1·MODE=auto·TASK_PATH=A) 파일에 `state_task_register <state> B` / `state_task_switch` / `state_task_close` / `state_task_reset_all`을 직접 부름 → 각각 rc 6, 파일 바이트 동일(`cmp`), `.corrupt-*` 없음(함수는 격리하지 않는다). 고장 내기: SCHEMA 검사를 지우면 register 뒤 파일이 `SCHEMA=5` + `PARKED=1 auto 0 A`가 되어 실패.
- **A6 차례**: `SCHEMA=4` 파일 + 한 줄 절대 경로 표지(`$REPO/docs/plans/n`) → gate-guard L1 Pre → exit 2(UNSET), `.corrupt-*` 하나, 새 파일 `SCHEMA=5`·`TASK_PATH=<n>`·SPEC=0·보관 줄 없음, 표지 없음. 고장 내기: 인계를 검증 앞으로 되돌리면 rc 6으로 인계 실패 → 표지가 남아 실패.

### 7.3 보관 줄 보존 (state-schema.sh · misc-guards.sh)

- 보관 줄 둘을 둔 상태에서 `spec-approved`·`mode auto`·`gate-pass`·`emergency`·`debt-clear`·gate-guard lazy Post(set_pending 자리)를 차례로 → 매번 PARKED 줄이 바이트 그대로.
- **원자성**(`test_ss_11` 꼴): 먼저 차례로 폴더 집합 P를 등록해 둔다. 그다음 병렬로 (가) 새 폴더 집합 R(P와 겹치지 않음)의 `state_task_register` (나) P의 부분집합 C(지금 작업이 든 경우와 안 든 경우 두 변형)의 `state_task_close` (다) `state_set DEBT 0/1` 여러 번을 섞어 돌린다.
  - 기대: SCHEMA 1행 · 알려진 키 단일 · 격리 없음 · **등록된 경로 집합**(비지 않은 `TASK_PATH` 하나 + `PARKED` 경로들, 정렬) = `(P − C) ∪ R`(정렬) · 경로 중복 없음 · 보관 줄 값이 모두 enum 안.
  - C에 지금 작업이 들어 있었고 그 close가 R의 register보다 늦게 끝나면 `TASK_PATH`가 없을 수 있다 — 집합 비교라 그 경우도 같은 식으로 본다. close와 register는 서로 다른 폴더만 다루므로 결과 집합은 차례와 무관하다.

### 7.4 (2단계로 옮김)

- 워커 묶음 시험은 `design-stage2-worker-binding.md` 5절.
- 1단계의 워커 시험은 7.5절(Bash 차단)과 아래 하나:
  - 워커 판정이 지금과 같음: A 합의(auto) → 워커(agent_id `w1`) L1 Write Pre → exit 0. B 등록(UNSET) → w1 L1 Write Pre → exit 2(SPEC=0). 이것이 1단계의 정해진 동작임을 고정한다(2단계에서 이 시험을 뒤집는다).
  - 워커 쓰기 알림: 보관 줄 하나 + w1 L1 Pre 통과 → stdout JSON additionalContext에 지금 작업 이름. 보관 줄 없음 → stdout 없음. 메인 → 이 알림 없음.

### 7.5 Bash 분기 (gate-guard.sh)

- 승인 창(F2): 메인 Bash `bash ~/.claude/hooks/set-state.sh task-switch /x` · `set-state.sh "task-switch" /x` · `set-state.sh task\-switch /x` · `set-state.sh \`+개행+`task-switch /x` · `set-state.sh 'task'-switch /x` → 모두 stdout `"permissionDecision":"ask"`, exit 0. 다른 set-state 명령(`spec-approved`·`tasks`·`task-close`)은 ask 없음(task-close에 ask를 걸지 않는다 — 10.1절).
- **메인의 `2>&1` 꼴(지적 8)**: `bash ~/.claude/hooks/set-state.sh task-switch /x 2>&1`와 상태 파일 인자를 붙인 `… task-switch /x .claude/lazymode/$SID 2>&1` → 둘 다 exit 0 + ask(exit 2 아님 — 4.4절 차례 2의 상태 파일 쓰기 차단에 걸리지 않는다: `2>&1`의 `>` 뒤가 `&`라 쓰기 꼴 정규식이 서지 않고, 조각을 `&`로 나눠도 같다 — 모의).
- **메인 메타 꼴(지적 1)**: 4.4절 메인 모의의 ASK 꼴(리뷰어 9건 가운데 8건, `task-{switch,x}`, `c=gate-pass; … $c`, `printf … | xargs -I{} bash {} gate-pass`) → ask. 메인의 실제 꼴 다섯(4.4절 — `PATH="$HOME/…"`·`$S`·`echo rc=$?` 포함)과 `mode $'\x61uto'` → ask 없음, exit 0. 고장 내기: 메인 조건을 "HAS 그리고 META"로 넓히면 실제 꼴 다섯이 ask가 되어 실패 / VERBMETA를 빼면 `$'\x74ask-switch'` 꼴이 ask 없음이 되어 실패.
- 승인 창이 상태 검증 앞: 잠금을 쥔 채 `task-switch` → 여전히 ask.
- **워커 차단(A2 · 지적 1)**: agent_id 있는 Bash — 4.4절 "막는 예" 13건 + 지적 1의 9건 + "더 본 꼴" 5건 → exit 2 + 차단 문구. "막지 않는 반대 사례" 12건 → exit 0이고 stderr에 차단 문구 없음. "넘치게 막는 것"의 변수 꼴 넷 → exit 2(정해진 동작으로 고정 — 조각 단위로 바꾸면 그중 둘이 통과해 실패한다). 잠금을 쥔 채 막는 예 하나 → 여전히 exit 2. 고장 내기: 정규화를 빼면 따옴표·역슬래시·줄 잇기 꼴이 exit 0 / "HAS 그리고 META"를 빼면 `$(echo gate-pass)` 꼴이 exit 0 / SPLIT을 빼면 `set-stat$'\x65'.sh` 꼴이 exit 0 / 줄 잇기 패턴을 `"${c//$'\\\n'/}"`로 되돌리면 `/bin/bash` 3.2에서 줄 잇기 꼴이 exit 0이 되어 실패(시험은 훅과 같은 `bash`로 돈다).
- 메인의 같은 기록 명령(`spec-approved` 등)은 통과(exit 0, ask 없음).
- **A7**: `echo 'PARKED=1 auto 0 /x' >> .claude/lazymode/$SID # set-state.sh` → exit 2(지금 훅은 exit 0 — 이 시험이 지금 훅에서 실패해야 한다). `tee -a .claude/lazymode/$SID set-state.sh mode auto` → exit 2. `bash set-state.sh mode auto .claude/lazymode/$SID > .claude/lazymode/$SID` → exit 2. 기존 `test_gt_56b`·`56d`·`56e`·`56f` 그대로 통과. 고장 내기: 예외를 옛 꼴(`set-state\.sh` 글자 존재)로 되돌리면 첫 경우가 exit 0이 되어 실패.

### 7.6 작업 지우기 · 목록 (misc-guards.sh)

- 보관된 A `task-close` → A 보관 줄 없음, 맨 위 그대로.
- 지금 작업 `task-close` → TASK_PATH 줄 없음, 맨 위 UNSET/0/0, 보관 줄 그대로, L1 Pre exit 2. 이어서 `spec-approved` → exit 2(지금 작업 없음). 재주입 `[작업] 지금: 없음`.
- 거부: 등록 안 된 폴더 / 인자 없음 / 대상 PENDING=1 → exit 2, 바이트 동일.
- 지운 폴더 다시 Write → UNSET 등록.
- `tasks` → 지금·보관 작업의 전체 경로와 값이 나오고 상태 바이트 동일. 워커 agent_id로 부르는 Bash(`bash hooks/set-state.sh tasks`)는 gate-guard 통과.
- **`tasks`는 인계하지 않음(지적 5)**: 한 줄 절대 경로 표지(`$REPO/docs/plans/n`, 실재)가 있는 상태에서 `tasks` → exit 0, 상태 파일과 표지가 둘 다 바이트 동일(`cmp`), 출력에 "reset-pending 인계 대기". 같은 준비에서 `spec-approved`는 인계한다(표지 없어짐 — 대조군). 고장 내기: `tasks`도 공통 인계를 타게 하면 상태 바이트가 바뀌어 실패.

### 7.7 decisions · 재독 · 알림 · 재주입

- R4 decisions: A·B 등록 → `task-switch A` → AskUserQuestion 기록이 `A/decisions.md`에, B엔 없음(decision-reread.sh).
- 재독(h): 압축 뒤 A 세 파일 Read → `task-switch B` → L1 Pre exit 2(B 미독) → B 세 파일 Read → exit 0.
- 워커 알림(구현 주체): A에서 알림 1회 → B에서 1회 → A로 돌아가 다시 안 뜸(worker-notice.sh).
- 재주입: 보관 줄 둘(하나 lazy·PENDING=1) → `[작업] 지금:` 줄에 지금 이름·꼬리표, `다른 작업 2`, 두 이름, `게이트 대기` / 여섯이면 ` 외 1` / TASK_PATH·보관 없음 → 0바이트(`test_rm_09` 유지) / TASK_PATH 없음·보관 있음 → `지금: 없음` / DEBT=1이면 빚 줄 다음 줄이 `[작업]`(위치 고정).
- DEBT: emergency(A) → B 등록 → `task-switch A` → `task-close A` 각 단계에서 DEBT=1, reinject 빚 줄.
- clear: 보관 줄 둘 + DEBT=1 → `source=clear` → 보관 0, 맨 위 UNSET, DEBT=1(state-schema.sh `test_ss_10`(`:132`) 옆).

### 7.8 깨질 기존 테스트

- **스키마 숫자만 바뀌는 것**(4 → 5):
  - `lib.sh:73` `write_state` — 여기 하나로 대부분이 따라온다.
  - `assert_state SCHEMA 4`: `state-schema.sh`(`:9`, `:124`, `:141`, `:157`), `gate-guard.sh:48`, `misc-guards.sh:13`, `decision-reread.sh:1237`, `worker-notice.sh:674`.
  - 상태 파일을 손으로 쓰는 곳: `state-schema.sh:89`, `decision-reread.sh:571, 1299, 1836, 1959`, `req-check-gate.sh:86`, `req-check-writer.sh:25`, `sidecar-docsroot.sh:37, 114`, `worker-notice.sh:30`, `cwd-resolution.sh:186`.
- **그린 위장 주의**: `state-schema.sh`의 `test_ss_12`(`:165`)·`test_ss_15`(`:210`)·`test_ss_16`(`:218`)·`test_ss_19`(`:56`)·`test_ss_20`(`:226`)은 `SCHEMA=4`를 "유효한 스키마"로 쓰고 다른 손상을 본다. 5가 되면 스키마 때문에 격리돼 그대로 통과한다 — 반드시 `SCHEMA=5`로 고쳐 원래 손상을 보게 한다.
- **종전 훅과 바이트로 견주는 것**: `decision-reread.sh`(`dr_legacy_init` `:87-100`), `req-check-gate.sh`(`:16`), `req-check-writer.sh`(`:12`), `worker-notice.sh`(`:14`). 옛 사본의 `STATE_SCHEMA=4`를 sandbox 사본에서 5로 바꾼다(앞선 예 = `decision-reread.sh:94-100`, 바꿀 줄이 정확히 한 번 있는지 확인).
  - reinject 출력을 견주는 곳 가운데 TASK_PATH가 있는 것은 `[작업]` 줄이 더해진다: `decision-reread.sh` `test_dr_ri_01`·`02`(`:1006-1030`), `req-check-gate.sh` `test_rg_c11`(`:753`)과 C 절. `^\[작업\] ` 줄을 뺀 뒤 견주고, 그 줄은 따로 assert.
  - `worker-notice.sh`의 `wn_compare_with_legacy reset-pending`(`:525`): 인계 차례(검증 뒤)가 바뀌어도 유효한 상태에서는 결과가 같아야 한다[구현 검증].
- **뜻이 바뀌는 것**: `misc-guards.sh` `test_tm_03`(`:28`)에 "앞 작업 보관" assert를 더한다. `test_st_10`(`:282`)은 인계 뒤 `PARKED=1 auto 0 <oldt>` 줄 assert. `test_tm_06`(`:81`)은 stderr가 아니라 stdout JSON을 본다(`assert_stdout_match` — `lib.sh:97`) — stderr를 그대로 보면 안내가 모델에게 안 보여도 통과하는 그린 위장이 된다.
- **문구에 기대는 것**: `test_gt_60b`(`gate-guard.sh:606` — 잠금 중 표지 → 차단 문구에 `reset-pending`): 인계가 검증 뒤로 가면 검증 실패 문구가 먼저 나온다 → 3.2절대로 그 문구에 "reset-pending 인계 대기"를 붙여 그대로 통과시킨다. `test_sd_30`(`sidecar-docsroot.sh:372` — gitignore 불일치 + 빈 표지 → 원인 문구): 검증 실패 문구에도 `STATE_ENSURE_REASON`이 붙으므로 통과할 것[구현 검증].
- **1단계에서 깨지지 않는 것(확인함)**: `test_wn_06`(`worker-notice.sh:317`)과 `test_dr_bl_04`(`decision-reread.sh:887`)는 워커(agent_id) 쓰기가 SPEC=1·auto 상태에서 통과함을 본다. 1단계는 워커 판정을 바꾸지 않으므로(맨 위 값) 그대로 통과한다. 2단계에서 깨진다(`design-stage2-worker-binding.md` 4절).
- 테스트 워커는 위 목록을 출발점으로 삼고, 구현 뒤 전체 실행으로 실제 목록을 확정한다.
- 기준 실행(확인함 — 개정 1, 2026-12-18 11:27~11:33, SHA `7163932`, `PATH`에 harness-compat, TMPDIR 실경로): 실패 9건, 건너뜀 1건(`test_wn_17`). 실패 = `test_dr_ad_23`·`test_dr_ad_24`·`test_dr_ad_24b`·`test_dr_ad_26`·`test_dr_rr_17`·`test_dc_06_no_python3_cannot_count_notice`·`test_sd_13`·`test_wn_13b`·`test_wn_14b`. 명세의 "알려진 실패 9건"과 수가 맞는다.

## 8. 더 작은 안과의 비교 · 변경 줄 어림

- (가) 작업별 표: 맨 위 `MODE`·`SPEC`·`PENDING_GATE`를 없애고 `CURRENT=<경로>` + 작업마다 한 줄. 모든 리더가 "지금 작업의 줄"을 찾아 읽는다.
- (나) 저장·복원(이 문서 — 사용자 확정): 맨 위 키는 지금 작업 그대로, 다른 작업은 `PARKED` 줄.
- (다) 훅을 고치지 않음: 사용자가 이미 "훅을 고친다"고 정했다.

| | (가) 작업별 표 | (나) 저장·복원 1단계 | (다) 그대로 |
|---|---|---|---|
| 훅 변경 줄(어림) | 600~700 | 400~460 | 0 |
| 바뀌는 훅 | 8개 전부 | 6개(state-lib·gate-guard·set-state·task-mode-guard·reinject·session-mode-guard) | 없음 |
| 판정 코드 | 바뀜 | 안 바뀜 | 안 바뀜 |
| 테스트 변경 | 수백 곳, 종전 비교 성립 불가 | 숫자 4→5 약 30곳 + 종전 비교 사본 4곳 + 새 시험 약 50개 | 없음 |

- (나) 1단계 파일별 어림(줄 수는 [구현 검증]):
  - state-lib 약 160~180: 새 함수 일곱(register·switch·close 각 30~35 · reset_all 15 · canon_dir·list·label 각 5~8) · 검증(PARKED·CR) 약 20 · F5 약 4 · A6 SCHEMA 검사(네 함수 공통 뼈대 안) 약 5 · 머리 주석.
  - gate-guard 약 85~105: 정규화 도우미 약 8 · 판정 조각(상수·SPLIT 도우미 — 지적 1) 약 10 · 워커 차단 약 8 · 승인 창 약 12 · A7 조각 단위 예외 약 15 · 인계 이동과 F4 약 20 · 워커 쓰기 알림 약 20 · 주석.
  - set-state 약 90~105: task-switch(A9·F8·PENDING·사이드카 알림) 약 40 · task-close 약 22 · tasks(인계 건너뜀 포함) 약 17 · 인계 F4 약 10 · spec-approved 거부·usage·출력 약 10.
  - task-mode-guard 약 35~40: 등록 분기 · additionalContext JSON · canon 이동.
  - reinject 약 30. session-mode-guard 약 3.
  - capture-decision·reread-track·deploy.sh·settings: 0.
- 개정 2의 500~600에서 뺀 몫: 워커 묶음 약 170(새 훅·lib 함수 셋·워커 판정·Agent 분기·deploy 경고) · 작업별 decisions 약 35. 더한 몫: A6 · A7 · A9 · 워커 쓰기 알림 약 60(개정 3).
- 개정 3.1: F7 거부를 빼고 알림으로(set-state 약 −8) · 지적 1 메타 조건(gate-guard 약 +14) · `tasks` 인계 건너뜀(약 +2). 개정 3의 "350~430"은 파일별 어림의 합(약 388~453)보다 낮게 적혀 있었다 — 이번에 합으로 맞췄다: 160~180 + 85~105 + 90~105 + 35~40 + 30 + 3 = **약 403~463**.
- (나)의 위험: 맞바꾸기 함수에 정확성이 몰린다(값을 잘못 옮기면 합의가 엉뚱한 작업에 붙는다). 7.1절·7.3절 병렬 시험이 이것을 겨눈다.

## 9. 규칙 문서 쪽 변경 요지 (task 03)

### 9.1 core.md (`src/core.md`)

- 지금 글자 수 **15,216자**(README 세는 법 — `README.md:33`: `python3 -c 'import sys;print(len(open(sys.argv[1],encoding="utf-8").read()))' src/core.md`, 2026-12-18 14:55 다시 잼). 상한 15,404자.
- 아래를 바꾸면 **15,356자(+140, 남는 칸 48자)** — 바꾼 글을 임시 사본에 대입해 같은 방법으로 쟀다(확인함).
  - §1 제목 `SCHEMA=4` → `SCHEMA=5`.
  - §1 흐름 그림 두 줄: `리셋 → UNSET` → `등록 → UNSET`, `리셋 발동` → `등록 발동`.
  - §1 키 줄: `` `TASK_PATH` `` → `` `TASK_PATH`(지금 작업) · `PARKED`(보관) ``.
  - §1 "리셋" 줄 → "**등록**: 새 작업 폴더의 requirement-spec.md **또는 log.md** 생성 = 그 폴더가 지금 작업(SPEC=0·MODE=UNSET부터), 앞 작업은 보관, **DEBT는 세션 공통**. 전환 `task-switch`(승인 창 — 합의를 만들지 않는다) · 끝난 작업 `task-close`. 기준 = `writing/work-records.md`."
  - §1 "재합의" 한계: "새 작업 폴더 문서를 만들지 않고 직전 SPEC=1을 타면" → "새 작업 폴더 문서를 만들지 않거나 합의된 다른 작업으로 바꿔 그 SPEC=1을 타면".
  - §7: "(`시각|사건|결과` — 사후 재구성 금지)" → "(사건마다 제목 한 줄+불릿 — 사후 재구성 금지)".
- 워커 규칙("워커 쓰기도 지금 작업으로 판정 — 워커가 쓰는 동안 등록·전환 금지")을 core에도 두면 **15,395자(남는 칸 9자)** — core §0.2의 "세부는 조건부 문서로"에 따라 work-records에 두고 core에는 가리키는 줄(`기준 = writing/work-records.md`)만 둔다.
- 0.3의 방어선(재합의 한계 문장, fail-open 금지)은 지우지 않는다(R9).

### 9.2 작업 경계 규칙(R7) — `playbooks/writing/work-records.md` "위치" 절

- `task-units.md`는 80줄 상한에 닿아 있어 `writing/`(줄 상한 예외)의 work-records에 둔다.
- 더할 규칙(번호는 이어서):
  - 산출물(다른 PR·저장소·페이지·문서)이 다르면 새 작업이고, 그 작업의 폴더에 log.md를 먼저 Write한다.
  - 같은 결과물을 다듬는 요청은 같은 폴더에 적는다. 짧은 질문·조회는 폴더를 만들지 않는다.
  - 워커가 한 작업을 도는 동안 다른 주제를 다루면 그 주제의 폴더로 바꿔 적는다 — **1단계에서는 워커가 코드를 쓰지 않을 때(조사·리뷰 워커)만**. 돌아갈 때는 `set-state.sh task-switch <폴더>`(승인 창 — 합의는 살아 있다). 다른 작업의 log에 얹지 않는다. (2단계에서 워커를 작업에 묶으면 "워커가 코드를 쓰지 않을 때만"을 지운다.)
  - **워커가 코드를 쓰는 동안에는 새 작업 등록·전환을 하지 않는다.** 워커의 코드 쓰기는 그 순간의 지금 작업으로 판정된다 — 바꾸면 워커가 막히거나 다른 작업의 합의·이해 게이트로 셈된다. 그동안 다른 주제가 나오면 **새 폴더의 log.md·requirement-spec.md를 만들지 않는다**(만들면 곧 등록이다 — 3.1절). 지금 작업의 log에 "다른 주제 메모"로 한 줄 적어 두었다가, 워커가 끝난 뒤 그 주제의 폴더를 만든다. (2단계에서 이 줄을 고친다.)
  - 전환은 다른 도구 호출과 나란히 부르지 않는다(6절 (e)).
  - 상태 기록 명령(set-state.sh의 기록 하위 명령)은 메인만 부른다. 워커가 부르면 훅이 막는다(set-state 글자와 `$`·백틱·xargs·eval이 한 명령에 있어도 막는다 — 읽기 목적이면 명령을 나눈다) — glob·복사·stdin 경유는 훅이 못 보므로 절차로도 지킨다.
  - **끝난 작업은 지운다**: 작업을 마감하면 `set-state.sh task-close <폴더>`. 지운 작업을 고칠 일이 생기면 다시 등록해 합의부터 하거나 고치는 일을 별도 작업으로 연다(사용자 답). 이해 게이트 대기 중에는 지우지 못한다.
- `task-units.md` §1 첫머리에 "작업 안의 task를 가르는 기준"임을 밝히는 반 줄을 기존 줄에 붙인다(줄 수 그대로).
- NEXT에 2단계(워커를 작업에 묶기 — `design-stage2-worker-binding.md`)를 올린다(명세 "단계" 절).

### 9.3 새 log 양식(R8) — `templates/log.md` "타임라인" 절, `work-records.md` 규칙 11·예외

- `templates/log.md:9-14`의 표를 아래 꼴로 바꾼다(제목 줄 `### 시각 — 무슨 일`, 그 아래 불릿 하나에 한 가지):

```markdown
### 2026-12-18 11:35 — explorer 조사 회수
- 결과: 한 세션의 작업 폴더는 TASK_PATH 하나
- 수치: 130,965 토큰
- 확인 못 한 것: 타임라인 표를 읽는 훅이 있는지 — 메인 미확인
- 남은 일: 메인이 두 곳 교차 확인
```

- 불릿 머리말은 `결과`·`수치`·`확인 못 한 것`·`남은 일` 가운데 해당하는 것만. 제목 줄은 한 줄, 짧게. 덧붙이기만 하고 뒤에서 고치지 않는다.
- 요구 대조·리뷰 ledger·진행 중 결정·고장 내기·후보 표는 값 비교라 표로 둔다. 칸에 문단을 넣지 않고 긴 근거는 표 아래 불릿으로.
- 요구 대조 절(`templates/log.md:22-30`)과 그 표지·머리 줄은 글자 하나 바꾸지 않는다(R6·금지영역).
- `work-records.md` 규칙 11과 예외 줄(`:68`)을 새 꼴로.
- 훅은 타임라인을 읽지 않는다(요구 대조 표만 — `state-lib.sh:410-469`).

### 9.4 README · HISTORY

- README `repo 구조`의 state-lib·set-state·task-mode-guard·reinject·gate-guard 줄(`README.md:178-184` 근처)에 SCHEMA=5, `PARKED`, `task-switch`·`task-close`·`tasks`, `[작업]` 줄, 워커의 상태 기록 명령 차단. 새 훅은 없다.
- README 한계: 워커의 코드 쓰기는 지금 작업으로 판정(2단계 전까지) / 다른 작업으로 바꾸면 그 작업의 세 파일도 압축 뒤 Read / 대소문자 다른 경로는 다른 작업 / 직전 세션 알림은 지금 작업만 / glob·복사·stdin 경유 호출과 `set-state` 이름을 조각 없이 통째로 만드는 호출은 승인 창·워커 차단을 비켜 간다(메인 승인 창은 이름과 하위 명령을 둘 다 변수로 만드는 꼴도) / 워커는 set-state 글자와 `$`·백틱·xargs·eval이 한 명령에 있으면 읽기 명령도 막힌다(명령을 나누면 풀림) / 전환·지우기·새 폴더 Write 등록 때 옮겨지지 않은 질문·답이 바뀐 지금 작업으로 간다(알림만).
- HISTORY에 버전 한 줄(버전 이름은 구현 때).
- R10: 위 어느 문서에도 회사·프로젝트·사람 이름을 넣지 않는다. 예시 폴더 이름도 일반 낱말로.

### 9.5 F8 — 뺄 수 있는 것을 하나씩 판정

- `state_task_detach` — **뺀다.** 쓰이던 곳은 개행·CR 경로(rc 4) 하나였다. 지금 작업의 합의를 지우는 기존 `state_set` 한 번으로 같은 안전(L1 막힘)을 얻는다. 잃는 것: 그 병적인 경우에 지금 작업의 합의가 보관되지 않고 사라진다. 다시 더할 조건: 개행 경로 때문에 합의를 잃은 사례가 나오면.
- reread-track 확장(보관된 작업의 Read도 기록) — **뺀다.** 없으면 전환 전에 읽은 것을 세지 않아 한 번 더 읽는다. 다시 더할 조건: 재독이 번거롭다는 신호가 나오면.
- 짧은 이름 인자 — **뺀다.** 승인 창에 보이는 인자가 전체 경로여야 사용자가 무엇을 승인하는지 정확히 본다. 다시 더할 조건: 전체 경로 입력이 실제로 불편하다는 신호가 나오면.
- 남기는 것: F8의 등록 분기(A9 꼴 검사 포함) — 기록을 다시 쓰지 않고 돌아가는 유일한 길이다.

## 10. 사용자 결정

### 10.1 확정 (2026-12-18)

1. 상태 꼴 = (나) 저장·복원 — 지금 작업은 맨 위 키, 나머지는 `PARKED` 줄.
2. 보관된 폴더에 Write = 무변경(전환은 명령으로만).
3. clear = 보관한 작업도 모두 지움.
4. 이해 게이트 대기 중 전환 = 거부.
5. 배포 = 다 만든 뒤.
6. 전환 명령에 승인 창(ask).
7. 워커의 상태 기록 명령 = 훅이 거부(워커 호출 구분이 가능함을 확인 — 1.4절).
8. 끝난 작업을 목록에서 지우는 명령(R12) — `task-close`.
9. **두 단계로 나눔**(14:52) — 워커를 작업에 묶는 것은 2단계. 1단계에서 워커의 L1 쓰기는 메인의 지금 작업으로 판정.
10. 설계 검증의 두 번째 리뷰 = codex 대신 앞선 지적을 모르는 독립 워커 리뷰 1회(14:52).
11. **메인이 정함(개정 3.1, 15:11 독립 리뷰 판정 뒤 — 개정 3의 결정 거리 셋)**: `task-close`에 승인 창 **없음**(3.4절 — 합의를 없애기만 한다) · 워커 쓰기 알림 **넣음**(6절 (c), U14 — 사용자에게 넣는다고 알린 1단계 보완책) · 옮겨지지 않은 질문·답 때문에 전환·지우기를 거부하는 것(F7 거부) **뺌 — 알림만**(6절 (i), 리뷰 지적 6 채택).
- 2단계에 적용할 결정 둘(대리 워커 알림·규칙 / 하위 워커는 막지 않음)은 `design-stage2-worker-binding.md` 0절.

### 10.2 명세 R7과의 차이 — 사용자에게 알릴 것 (지적 4)

- 명세 R7은 "워커가 한 작업을 돌리는 동안 다른 주제를 다루면 그 주제의 폴더로 바꿔 적는다"이다. 1단계에서는 이 문장이 **워커가 코드를 쓰지 않을 때(조사·리뷰 워커)만** 성립한다(9.2절).
- 이유: 1단계는 워커의 코드 쓰기를 메인의 지금 작업으로 판정한다(6절 (c)). 다른 주제의 폴더에 log.md를 Write하면 그 순간 그 폴더가 지금 작업으로 등록돼(3.1절) 코드를 쓰던 워커가 막히거나(새 작업은 SPEC=0) 다른 작업의 합의·게이트로 셈된다. "기록만 그 폴더에"는 할 수 없다 — log.md Write가 곧 등록이다(개정 3 9.2절의 문구가 이 점에서 틀렸다).
- 1단계의 대신 규칙: 코드를 쓰는 워커가 도는 동안 나온 다른 주제는 지금 작업의 log에 "다른 주제 메모"로 한 줄 → 워커가 끝난 뒤 그 주제의 폴더를 만든다.
- 2단계(워커를 작업에 묶기)에서 R7 문장이 그대로 성립하게 된다 — 그때 9.2절의 좁힘을 지운다.

### 10.3 기본으로 정한 것 (묻지 않음 — 바꾸기 쉬움)

- `task-close`는 이해 게이트 대기 중인 작업을 지우지 않는다. 요구 대조 사이드카에서는 빼지 않는다.
- `tasks` 조회 명령을 더한다(지금 작업 + 보관 줄).
- `spec-approved`는 지금 작업이 없으면 거부.
- 재주입 다른 작업 다섯까지. `[작업]` 줄 위치 = 빚 줄 뒤, 미독 줄 앞.
- 새 쓰기 함수의 SCHEMA≠5 = rc 6(rc 1과 같이 다룸). gate-guard 인계를 검증 뒤로.
- 워커 차단은 정규화 문자열 **전체**에서 판정(OLD·VERBMETA·HAS+META·SPLIT — 4.4절). 넘치게 막는 쪽이다 — 그 글자를 검색하거나 set-state를 변수와 함께 읽는 워커 명령도 막힌다. 조각 단위는 이름·메타가 다른 조각에 있는 꼴이 새서 고르지 않았다.
- 메인 승인 창은 `task-switch`·하위 명령 자리의 메타·쪼갠 이름·xargs·eval만 본다 — "set-state와 `$`"로 넓히면 메인의 기록마다 승인 창이 뜬다(4.4절).
- A7은 예외를 조각 단위·실행 꼴로 좁힌다. 예외를 아예 지우는 안도 같은 결과다(정당한 set-state 호출은 쓰기 꼴에 걸리지 않는다) — 구현 때 더 짧은 쪽을 골라도 된다. 고르면 log "진행 중 결정"에 적는다.
- core.md에는 가리키는 줄만, 워커 규칙은 work-records에(9.1절).

### 10.4 뺀 것과 다시 더할 조건

- **작업별 `.decisions-<키>` 사이드카** — 다시 더할 조건: 전환·지우기·Write 등록 경로로 질문·답이 엉뚱한 작업에 옮겨진 사례가 알림이 있었는데도 나오면. (2단계에서 워커의 질문을 묶인 작업에 쓸 때 함께 다시 본다.)
- **옮겨지지 않은 질문·답이 있으면 `task-switch`·`task-close`를 거부(개정 3의 F7 최소 변경)** — 뺐다(지적 6): Write 등록 경로는 여전히 옮겨지고, decisions.md 쓰기 문제가 풀리지 않으면 전환·지우기가 갇힌다. 지금은 성공 출력에 알림 한 줄. 다시 더할 조건: 알림을 보고도 질문·답이 엉뚱한 작업의 decisions.md에 들어간 사례가 나오면(그때는 거부보다 작업별 사이드카를 먼저 본다).
- 워커를 작업에 묶기 일체 — 2단계(`design-stage2-worker-binding.md`).
- 매 턴 재주입에 "워커가 쓰는 중" 표시 — 워커의 쓰기 시점을 메인 쪽에 남길 사이드카가 필요하다. 다시 더할 조건: 워커 쓰기 알림만으로 틈이 드러나지 않은 사례가 나오면(2단계의 대리 워커 매 턴 알림과 함께 볼 것).
- `task-reset`(등록된 작업을 UNSET으로 되돌리기) — 재합의가 필요한 일이 실제로 생기면(지금은 `task-close` 뒤 다시 등록으로 같은 효과).
- Pre→Post `tool_use_id` 사이드카(메인 lazy의 같은 턴 경합 막기) — 그 경합으로 엉뚱한 작업에 게이트가 선 사례가 나오면(6절 (e)).
- `spec-approved`가 지금 작업의 `requirement-spec.md` 존재를 요구 — 엉뚱한 작업에 합의를 기록한 사례가 나오면.
- 직전 세션 알림이 보관된 작업 폴더도 보기 — 그 폴더의 남은 변경을 놓친 사례가 나오면.
- `state_task_detach`·reread-track 확장·짧은 이름 — 9.5절.
- gate-guard lazy Post 안내를 additionalContext로 — 이번 범위 밖, NEXT 후보(6절 "그 밖에 본 것").

### 10.5 [구현 검증] 모음

- **승인 창이 사용자의 권한 모드에서 실제로 뜨는지**(task 04 실제 사용 확인 항목) — 자동 승인 계열 모드에서 `ask`가 어떻게 처리되는지 배포 뒤 이 세션류 흐름에서 한 번 본다. 뜨지 않으면 사용자에게 알리고 6절 (a)의 막는 장치가 재주입 줄뿐임을 README 한계에 적는다.
- 메인 lazy 같은 턴 경합에서 승인 창이 전환을 늦추는지(6절 (e)).
- 기존 시험 영향: `wn_compare_with_legacy reset-pending`, `test_sd_30`, reinject 종전 비교 시험의 실제 목록 — 전체 실행으로 확정.
- 워커 쓰기 알림이 실제 세션의 워커 맥락에 보이는지 — PreToolUse additionalContext는 메인에서 실증됐고(`gate-guard.sh:438-440`) 워커 호출에서는 아직 안 봤다.
- 훅 변경 줄 수.

## 11. 구현 순서 (lazy — 한 변경씩 사용자에게 보이며 진행)

- 단위마다: 바꾸는 파일·함수 → 시험(먼저 실패를 본 뒤 고침 — 고장 내기 포함) → `hooks/tests/run.sh` 해당 파일 → before/after 스니펫과 이해 게이트. 앞 단위의 시험이 다음 단위에서도 계속 통과해야 한다.
- 시험 설계는 구현 diff를 보지 않는 별도 워커(명세 5절) — 단위마다 이 문서의 해당 7절 항목을 넘긴다.

- 시험 워커·구현 워커 브리핑에 한 줄: "U9 뒤에는 워커가 set-state 글자와 `$`·백틱·xargs·eval을 한 Bash에 쓰면 막힌다 — 명령을 나눈다"(4.4절 넘치게 막는 것).

**차례(개정 3.1 — 지적 3)**: U1 → U2 → U3 → U4 → U6 → U13 → U8 → U9 → U10 → U5 → U7 → U11 → U12 → U14 → U15. 번호는 개정 3 그대로 두고 차례만 바꿨다.

- 왜 이 차례인가: 전환 명령(U7)이 들어오는 순간 "합의된 다른 작업으로 바꾸기"라는 새 길(6절 (a))이 열린다. 그 길을 지키는 장치 — 승인 창(U8), 워커의 기록 명령 차단(U9), 덧붙이기로 보관 줄을 꾸미는 길 막기(U10), clear가 보관 줄까지 지우기(U13) — 가 U7보다 먼저 들어와 있어야 단위 사이의 중간 상태에서도 게이트가 약해지지 않는다(배포는 다 만든 뒤지만 — 10.1절 5 — 단위마다 커밋되는 저장소 상태가 그 자체로 안전해야 한다). 개정 3 차례는 U7이 U8~U10·U13보다 앞이었다(리뷰 지적 3). 등록(U5)도 보관 줄을 만들기 시작하므로 clear(U13)와 덧붙이기 차단(U10) 뒤에 둔다.

| 차례 | # | 단위 | 바꾸는 곳 | 어림 줄 | 그 단위의 시험 | 기대는 것 |
|---|---|---|---|---|---|---|
| 1 | U1 | `state_set` 개행·CR 거부(F5) | state-lib `state_set` | 4 | 7.2 F5 | 없음 |
| 2 | U2 | SCHEMA=5와 PARKED·CR 검증 | state-lib `:16`·`state_ensure_valid`, 테스트 4→5 일괄 | 25 + 시험 약 30곳 | 7.2 검증·R6, 7.8 숫자·그린 위장 | U1 |
| 3 | U3 | `state_canon_dir` 옮기기 | state-lib 새 함수, task-mode-guard `:66-67` | 10 | 기존 `test_tm_*` 그대로 통과(동작 무변경) | 없음 |
| 4 | U4 | `state_task_register` + A6 검사 | state-lib | 40 | 함수 단위: rc 0·10·11·4·6, 7.2 A6(register) | U2 |
| 5 | U6 | reset-pending 인계(F4 · 차례 A6) | gate-guard `:328-357`, set-state `:96-103` | 30 | 7.2 F4·A6 차례, `test_gt_60*`·`test_st_10`·`test_sd_30` | U4 (U5 없이 선다 — 아래) |
| 6 | U13 | clear → `state_task_reset_all` | state-lib, session-mode-guard `:98-104` | 18 | 7.7 clear(보관 줄은 `write_parked`로 손으로 둔다) | U4(뼈대) |
| 7 | U8 | Bash 정규화 + 판정 조각 + 전환 승인 창(메인 메타 조건 포함) | gate-guard Bash 분기 | 26 | 7.5 승인 창·`2>&1`·메인 메타 꼴 | 없음(명령 글자만 본다 — 아래) |
| 8 | U9 | 워커 상태 기록 명령 차단(A2 · 지적 1) | gate-guard Bash 분기 | 16 | 7.5 워커 차단 | U8(정규화·판정 조각) |
| 9 | U10 | 쓰기 차단 예외 좁히기(A7) | gate-guard `:223-228` | 15 | 7.5 A7 + `test_gt_56*` | U8(정규화) |
| 10 | U5 | task-mode-guard 등록 분기 + 안내 JSON | task-mode-guard `:92-121` | 35 | 7.1 R2·보관 폴더 무변경·안내, 7.2 줄 주입(앞 절반), `test_tm_03`·`06` | U3·U4 |
| 11 | U7 | `state_task_switch` + `task-switch` 명령 | state-lib, set-state | 75 | 7.1 R1·R3·R5·F8·A9·게이트 대기(등록 분기 포함)·사이드카 알림·clear 뒤 되돌아가기·게이트 대기 작업으로 되돌아가기·경로 왕복, 7.2 줄 주입(뒤 절반) | U4·U5·U8·U13 |
| 12 | U11 | `state_task_close` + `task-close`, `spec-approved` 거부 | state-lib, set-state | 47 | 7.6 지우기·거부 | U7 |
| 13 | U12 | `state_task_list`·`label` + `tasks`(인계 건너뜀) + 재주입 `[작업]` | state-lib, set-state, reinject | 57 | 7.6 `tasks`·인계 건너뜀, 7.7 재주입, 7.8 reinject 종전 비교 | U7 |
| 14 | U14 | 워커 쓰기 알림(10.1절 11) | gate-guard auto·lazy 통과 자리 | 20 | 7.4 워커 쓰기 알림 | U2 |
| 15 | U15 | 마무리: 보관 줄 보존·원자성·전체 실행 | 시험만 | 0 | 7.3 전부, 7.7 R4·재독·DEBT, 전체 실행(새 실패 0) | 모두 |

- **"기대는 것"을 새 차례에서 다시 본 것**:
  - U6(차례 5)이 U5보다 앞이다: U6은 인계를 `state_task_register`(U4)로 바꾸는 것이라 U5 없이 선다. 그 사이(차례 5~9) task-mode-guard는 아직 옛 동작이다 — 성공하면 `state_set`으로 리셋(앞 작업 합의는 보관하지 않고 버림), 실패하면 표지에 폴더를 적는다(`task-mode-guard.sh:100-109`). 그 표지를 U6 인계가 등록으로 처리하면 앞 작업이 보관 줄로 남는다 — 성공 경로와 실패 경로의 결과가 잠시 다르다. 게이트는 약해지지 않는다: 보관 줄을 맨 위로 되살리는 명령(U7)이 아직 없고, 보관 줄은 L1 판정에 쓰이지 않는다. U6 시험은 표지를 손으로 만들어 넣으므로(7.2 F4·A6 차례) task-mode-guard의 동작과 무관하게 선다. 개행 경로(rc 4 빈 표지)는 U5가 만들지만, U6의 "빈 표지·여러 줄 → 지금 작업 리셋"은 옛 task-mode-guard가 남기는 여러 줄 표지(U1 뒤에는 `state_set`이 개행 값을 거부해 `:105`의 `printf '%s\n' "$CFP"` 표지로 간다)에도 같게 돈다.
  - U8~U10(차례 7~9)은 `task-switch`·`task-close`라는 아직 없는 명령 이름을 다룬다: gate-guard는 Bash 명령 **문자열**만 보고 set-state를 실행하지 않으므로, 시험은 Bash 입력 JSON을 gate-guard에 먹여 exit 코드·stdout(ask)·stderr만 본다 — 명령이 없어도 선다. 워커 차단의 반대 사례 `bash hooks/set-state.sh tasks`도 문자열 판정이라 `tasks`(U12) 전에 선다.
  - U13(차례 6)은 U5·U7 전이라 보관 줄을 만드는 정상 경로가 없다 — 시험은 `write_parked`로 보관 줄을 손으로 둔다(7절 공통 준비).
  - U7(차례 11)의 시험 가운데 "clear 뒤 되돌아가기"는 U13, 등록 경로는 U5, 승인 창 시험은 U8에 기댄다 — 모두 앞에 있다.
  - U14는 보관 줄만 있으면 되므로(손으로 둠) 어디에 두어도 선다. 개정 3 차례대로 끝 가까이에 둔다.

- U1이 첫 단위다 — 다른 단위와 무관하고 확정된 것(로그 12:55 "첫 변경 후보")이며, 이것 없이는 U4 이후의 줄 주입 방어 한 겹이 빈다.
- U2는 테스트 파일을 가장 많이 건드린다(숫자 4→5). 숫자 바꾸기와 그린 위장 다섯 건 고치기를 같은 단위에서 끝낸다 — 나눠 두면 그 사이에 그린 위장 시험이 스키마 때문에 통과한다.
- U8~U10은 같은 Bash 분기를 차례로 고친다. U8에서 정규화 도우미와 판정 조각(4.4절 표)을 만들고 U9·U10이 쓴다.
- U15 뒤에 task 03(규칙 문서 — 9절)과 읽기 시험, 듀얼 리뷰 루프, task 04(dry-run → 배포 → 새 세션 smoke → 실제 사용 확인)로 간다(명세 5절).
