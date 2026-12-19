# 2단계 출발 자료 — 워커를 띄운 작업에 묶기

> **미착수 — 다음 작업의 출발 자료, 이 문서대로 구현하지 않는다(재검증 지적 반영 전).**
> 2단계는 새 작업 폴더에서 명세부터 다시 시작한다. 이 문서는 그 명세·설계의 재료다.

- 출처: `design.md` 개정 2(2026-12-18)의 워커 묶기 절을 개정 3에서 옮겼다. 줄 번호는 기준 SHA `7163932`의 파일 기준이다.
- 1단계(`design.md` 개정 3)가 끝난 뒤의 상태 파일(SCHEMA=5, `PARKED` 줄)을 전제로 한다. 1단계 구현이 이 문서의 전제와 달라졌으면 1단계 쪽이 기준이다.
- 함께 볼 곳: 같은 폴더 `log.md`의 "개정 설계 재검증 지적"(A1~A10)과 "설계 선검증 지적"(F1).

## 0. 2단계에 적용할 사용자 결정 (2026-12-18 14:52)

- **대리 워커(A1)**: 지금 작업이 아닌 작업의 워커가 코드를 쓰면 매 턴 알림에 표시한다. 규칙: "다른 작업의 일에 이미 띄운 워커를 다시 쓰지 않는다."
- **하위 워커(A3)**: 워커가 하위 워커를 띄우는 것은 막지 않는다. 하위 워커는 묶음 없이 시작한다(코드 쓰기만 막힌다).
  - 개정 2의 "띄우는 워커의 작업이 지금 작업일 때만 하위 워커 허용"(아래 4.2절)은 이 결정으로 **버린다**.

## 1. 왜 필요한가 (F1)

- 1단계 뒤에도 gate-guard의 SPEC·MODE·PENDING 판정 구간(`gate-guard.sh:536-589`)에는 agent 구분이 없다. 워커의 L1 쓰기는 **메인의 지금 작업**으로 판정된다.
- lazy Post의 `set_pending`(`:426-431`, `:575-578`)도 agent 구분 없이 맨 위 `PENDING_GATE`를 세운다.
- 그래서 워커가 A를 구현하는 동안 메인이 B를 등록·전환하면, A 워커의 쓰기가 B 기준으로 막히거나(B 미합의) B의 합의로 통과하고, B가 lazy면 A의 diff가 B의 이해 게이트를 세운다(선검증 워커가 지금 훅에서 재현 — log F1).
- 워커 구분은 이미 세 곳이 `agent_id`로 한다: `task-mode-guard.sh:42-43`, `gate-guard.sh:365`, `:456`.

## 2. 훅 입력 사실 확인 (개정 2의 1.5절 그대로)

출처: Claude Code 훅 공식 문서 https://code.claude.com/docs/en/hooks (2026-12-18 조회, 일부 절은 조회 도구의 요약으로 읽었다). 직접 확인: 임시 디렉터리에서 `claude -p`(Claude Code 2.1.352, 모델 haiku)를 임시 `--settings`와 `--setting-sources local`로 띄워 `SubagentStart`·`SubagentStop`·PreToolUse(모든 도구)·PostToolUse(모든 도구)의 입력을 파일로 덤프했다. 실제 세션 상태·배포본은 건드리지 않았다.

- **SubagentStart가 있다.** 문서 이벤트 표: "SubagentStart | When a subagent is spawned". 막을 수는 없고 서브에이전트에 맥락만 넣을 수 있다(`hookSpecificOutput.additionalContext`).
  - 덤프한 입력(확인함): `session_id`·`transcript_path`·`cwd`·`prompt_id`·`agent_id`·`agent_type`·`hook_event_name`. **부모 agent를 가리키는 필드는 없다**(하위 워커의 SubagentStart도 같은 꼴). `tool_use_id`도 없다.
  - `session_id`는 메인과 같다(확인함). 문서에는 명시가 없다.
  - **SubagentStart는 서브에이전트의 첫 도구 호출보다 먼저 끝난다**(확인함, 표본 2건 — 훅에 `sleep 3`을 넣자 첫 PreToolUse가 훅이 끝난 뒤 약 1초에 왔다). 문서에 순서 보장 문장은 없다 → [구현 검증].
- **SubagentStop이 있다**(입력: `agent_id`·`agent_type`·`agent_transcript_path`·`last_assistant_message`·`stop_hook_active`·`background_tasks` 등 — 확인함).
- **서브에이전트 안의 도구 호출 입력에 `agent_id`·`agent_type`이 실린다.** 문서 "Common input fields". 덤프(확인함): 워커의 Bash·Write PreToolUse와 PostToolUse, 하위 워커의 Bash 모두 `agent_id`가 있고, 메인의 호출에는 없다. (1단계의 워커 상태 기록 명령 차단이 이 사실에 기댄다.)
- **PreToolUse 입력에 `tool_use_id`가 있다**(문서·덤프).
- **Agent 도구**: PreToolUse의 `tool_input`은 `prompt`·`description`·`subagent_type`·`model`. 덤프에서 `tool_name`은 `Agent`. PostToolUse의 `tool_response.agentId`에 띄운 워커의 id가 실린다. 포그라운드 워커는 Post가 **워커가 끝난 뒤** 오고, 백그라운드는 띄운 직후 `status:"async_launched"`로 온다(확인함) — 묶음 시점으로는 쓸 수 없다.
- **하위 워커**: 문서에 서브에이전트가 서브에이전트를 띄우는 것에 대한 말이 없다. 덤프에서는 워커가 Agent 도구로 하위 워커를 띄웠고, 그 PreToolUse(Agent) 입력에 띄운 워커의 `agent_id`가 실렸다. 하위 워커의 SubagentStart에는 부모 표시가 없다.
- **PostToolUse 출력**: 문서 "Claude never sees stderr from a hook that exits 0". 모델에게 보이려면 `additionalContext` 또는 exit 2. 선례: `gate-guard.sh:438-440`(worker_notice — 실제 세션 실증).
- **`permissionDecision:"ask"`**: 서브에이전트 호출에서 ask가 어떻게 되는지는 문서에서 찾지 못함 — 워커 호출에는 ask를 쓰지 않는다.
- 덤프 방법: `dump.sh`가 stdin을 `$OUTDIR/<hook_event_name>.jsonl`에 덧붙이고 exit 0. 임시 settings에 네 이벤트를 매처 `""`로 등록. 빈 임시 디렉터리에서 `claude -p "<Agent 도구로 워커를 띄워 Bash·Write·하위 Agent를 하게 하는 지시>" --settings <임시> --setting-sources local --model haiku --allowedTools "Agent Bash Write" --max-budget-usd 1`. 순서 확인은 훅에서 시각을 앞뒤로 남기고 SubagentStart에만 `sleep`.

## 3. 개정 2의 설계 (재검증 지적 반영 전)

### 3.1 상태 꼴 — `AGENT=` 줄

```text
AGENT=a4f14bbcd065ed799 /repo/docs/plans/2026-12-18/a
```

- `AGENT=<agent_id> <작업 폴더>` = 워커 하나가 묶인 작업. 둘째 칸부터 줄 끝까지가 경로.
- 개정 2 검증: 줄마다 `^AGENT=[A-Za-z0-9_-]{1,64} /.+$`, 같은 id 두 줄이면 손상.
  - **A8(채택)**: 묶음 줄 하나가 깨지면 파일 전체 격리 → 모든 작업 합의가 날아간다(과함). → 묶음 줄은 검증에서 빼고 조회에서 꼴 밖 줄을 건너뛴다.
- 저장 위치를 상태 파일 줄로 고른 이유: 작업 지우기·clear가 작업 값과 그 작업의 묶음을 한 잠금·한 `mv`로 함께 지운다. 사이드카면 두 파일을 따로 바꿔야 한다. 위조 보호는 같은 디렉토리라 같다.
- 워커가 끝나도 줄을 지우지 않는다(SubagentStop을 쓰지 않는다). SendMessage로 다시 이어진 워커에 SubagentStart가 다시 도는지 모른다 — [구현 검증].

### 3.2 lib 함수 (개정 2)

- `state_agent_bind <state> <agent_id>` → rc 0 묶음 · 10 이미 묶여 있음 · 5 지금 작업 없음 · 4 id 꼴 거부 · 1 실패. 같은 id의 줄이 있으면 처음 묶음이 이긴다.
- `state_agent_task <state> <agent_id>` → stdout `<SPEC> <MODE> <PENDING> <경로>`, rc 0 찾음 · 2 묶음 없음 · 3 묶인 작업이 등록돼 있지 않음. 잠금 없이 읽는다.
- `state_task_mark_pending <state> <folder>` → 그 폴더가 지금 작업이면 맨 위 `PENDING_GATE=1`, 보관된 작업이면 그 `PARKED` 줄 셋째 칸을 1로. Pre와 Post 사이에 전환이 있어도 그 작업에 게이트가 선다.
- `state_task_close`·`state_task_reset_all`(1단계에 있음)이 같은 잠금 안에서 그 작업의 `AGENT` 줄도 지운다.
- 쓰기 함수는 1단계의 규칙(SCHEMA=5가 아니면 쓰지 않고 실패 — A6)을 따른다.

### 3.3 새 훅: worker-task-bind.sh (SubagentStart)

- 입력에서 `session_id`(sanitize)·`cwd`·`agent_id`. 상태 = `state_resolve_dir "$CWD" "$SESSION_ID"`. 상태 파일이 없으면 아무것도 안 한다.
- `state_ensure_valid` → `state_agent_bind`.
- 출력: stdout `{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"…"}}` — 워커의 맥락에 들어간다.
  - rc 0·10: "[작업] 이 워커는 작업 `<짧은 이름>`(<전체 경로>)에 묶였다. L1 쓰기는 이 작업의 합의로 판정된다. 상태 기록 명령은 메인만."
  - rc 5: "[작업] 지금 작업이 없을 때 띄운 워커다 — L1 쓰기는 막힌다."
  - rc 4·1·검증 실패: stderr 경고 + 출력 없음(묶음 없음 → gate-guard가 막는다, fail-closed).
- 어떤 입력에서도 exit 0.

### 3.4 gate-guard — 워커 판정 (개정 2)

```text
AGENT_ID = 입력 .agent_id (없음·""·null = 메인)
if AGENT_ID 비었음:
  W_TASK = TASK_PATH ; MODE/SPEC/PENDING = 맨 위 값          # 1단계와 같다
else:
  line = state_agent_task STATE AGENT_ID
  rc 2 (묶음 없음)  -> Pre: exit 2 "이 워커의 작업 묶음이 없다" / Post: 경고, exit 0
  rc 3 (작업 없음)  -> Pre: exit 2 "이 워커가 묶인 작업은 지워졌다" / Post: 경고, exit 0
  rc 0 -> SPEC MODE PENDING W_TASK = line 의 네 칸
```

- lazy Post: `set_pending` → `state_task_mark_pending STATE W_TASK`.
- req_check_gate: `W_TASK`를 넘긴다.
- Bash lazy 소프트 리마인더는 워커면 묶인 작업의 MODE로.
- 시험 빈틈(채택): **묶음 없는 워커의 L0 쓰기는 통과**해야 한다 — 그 시험이 개정 2 계획에 없었다.

### 3.5 Agent 도구 분기 (개정 2 — 0절 결정으로 버림)

- 개정 2: 워커가 하위 워커를 띄우면 `state_agent_task`로 띄우는 워커의 작업을 찾아, 그 경로가 지금 `TASK_PATH`일 때만 통과.
- 사용자 결정(하위 워커는 막지 않고 묶음 없이 시작)으로 이 분기와 PreToolUse `Agent|Task` 매처 등록은 필요 없어진다. 대신 하위 워커의 SubagentStart가 묶지 않게 할 방법을 찾아야 한다 — 입력에 부모 표시가 없으므로(2절) "메인이 띄운 워커인지"를 가를 수단이 있는지부터 조사한다(예: Agent PreToolUse에서 agent_id가 있으면 "하위 워커 대기" 표지를 남기고 다음 SubagentStart가 그것을 소비 — 경합 분석 필요).

### 3.6 capture-decision — 워커의 질문

- 개정 2: 워커의 AskUserQuestion은 `state_agent_task`로 묶인 작업을 찾아 그 작업의 decisions.md에. 묶음이 없으면 지금 작업으로(stderr 경고).
- 작업별 `.decisions-<키>` 사이드카(F7)는 1단계에서 뺐다 — 1단계 `design.md` 10.4절의 다시 더할 조건을 본다.

### 3.7 훅 등록과 배포 (개정 2)

- `~/.claude/settings.json`(배포 제외 — `README.md:231`, `hooks/deploy.sh:6`)에 `SubagentStart` 매처 `""` → `worker-task-bind.sh`. (Agent 매처는 3.5절 결정으로 빠질 수 있다.)
- 저장소 `settings.json`(참고본)에도 같은 줄.
- `deploy.sh` smoke에 경고: 배포 대상 settings에 `worker-task-bind.sh`가 없으면 "워커 L1 쓰기가 모두 막힌다".
- 순서: 진행 중인 L1 작업·돌고 있는 워커가 없을 때 → `deploy.sh` → settings 등록 → 새 세션 smoke.

## 4. 재검증 지적 가운데 2단계 몫 (워커 보고 — 판정은 메인)

- **A1 묶인 워커를 대리로 쓰는 길**: A에서 띄운 워커가 A에 묶인 채 남으므로, 메인이 B를 등록한 뒤 그 워커에게 B의 코드를 쓰게 하면 승인 창 없이 A의 합의로 통과한다(추론). 지금은 B 등록 순간 모든 워커가 막힌다. → 사용자 결정(0절): 매 턴 알림 + 규칙.
- **A3 하위 워커 제한이 쓰기 없는 흐름을 막는다**: 리서치 워커가 웹 조회 에이전트를 부르는 것, 다른 작업으로 옮긴 뒤 리뷰 워커의 하위 워커(추론). → 사용자 결정(0절): 막지 않고 묶음 없이 시작.
- **A4 flock이 기본 PATH에 없다**: 이 Mac은 기본 PATH에 flock이 없어, 훅 등록을 호환 PATH 접두(`PATH="$HOME/.claude/harness-compat/bin:$PATH"` — 지금 `~/.claude/settings.json`의 모든 훅 줄이 쓰는 꼴) 없이 하면 묶음이 안 생기고 워커 L1이 모두 막힌다(실측: flock 없음). 배포 smoke가 이를 못 잡는다. → 채택: 등록 줄에 같은 접두, smoke에 실제 SubagentStart 한 번.
- **A5 배포 순서·되돌리기·기존 세션이 훅 등록을 언제 다시 읽는지**가 설계에 없다. → 채택.
- **A8 묶음 줄 하나가 깨지면 전체 격리**(과함). → 채택(3.1절).

### 시험 빈틈 가운데 2단계 몫

- 묶음 없는 워커의 L0 쓰기 통과 시험 없음.
- 2단계에서는 워커 판정이 바뀌므로 기존 시험 `test_wn_06`(`worker-notice.sh:317` — 워커 쓰기가 SPEC=1·auto에서 통과)과 `test_dr_bl_04`(`decision-reread.sh:887` — agent_id 있는 쓰기 통과)가 묶음 줄 없이는 깨진다. 상태에 `AGENT=<id> <TASK_PATH>`를 더해 종전 판정 조건을 만든다. (1단계에서는 깨지지 않는다.)
- 워커 입력으로 종전 훅과 견주는 시험(`req-check-gate.sh`의 워커 꼴 입력 등)도 같은 이유로 묶음 줄이 필요하다 — 전체 실행으로 목록 확정.
- 실제 세션에서 워커 장면(A 워커가 도는 중 B 등록 → A 워커 쓰기) 확인 필요.

## 5. 개정 2의 시험 계획 (워커 묶음 — 0절 결정과 4절 지적 반영 전)

- 묶기: A 지금 작업 → SubagentStart(agent_id `w1`) → `AGENT=w1 A` 한 줄, stdout JSON에 A의 짧은 이름. 같은 id로 다시 → 줄 하나 그대로. 지금 작업 없음 → 줄 없음 + "막힌다" 안내. 꼴 밖 id → 줄 없음.
- F1 장면 1: A 합의(auto), w1을 A에 묶음 → B 등록(UNSET) → w1의 L1 Write Pre → exit 0. 메인의 L1 Write Pre → exit 2.
- F1 장면 2: A 합의(auto) + w1 → B 등록 → B 합의·lazy → w1의 L1 Write Post → 맨 위(B) `PENDING_GATE=0` 그대로. A가 lazy인 변형 → A 보관 줄 셋째 칸 1.
- F1 장면 3: w1이 묶인 A가 lazy·PENDING=1(보관 중) → w1 L1 Pre exit 2. 메인(B auto)은 통과.
- 묶음 없음: `w9` L1 Pre → exit 2. Post → exit 0 + 상태 바이트 동일. L0 쓰기 → exit 0(4절 빈틈).
- 지운 작업: w1이 묶인 A를 `task-close A` → `AGENT=w1` 줄 없음, w1 L1 Pre exit 2. A를 다시 등록·합의해도 w1은 계속 exit 2.
- clear: 묶음 줄 둘 → `source=clear` → 묶음 줄 0.
- 워커 요구 대조: w1이 묶인 A의 log에 닫음 빈 칸 → w1 L1 Pre exit 2.
- 워커 질문: w1이 A에 묶이고 지금 작업이 B → w1의 AskUserQuestion이 A/decisions.md에.
- 고장 내기: 워커 분기를 지우면 장면 1·2 실패 / mark_pending을 맨 위 고정으로 바꾸면 장면 2 실패 / close의 AGENT 지우기를 빼면 "지운 작업" 실패.

## 6. 개정 2의 [구현 검증] 가운데 2단계 몫

- SubagentStart가 서브에이전트의 첫 도구 호출보다 먼저 끝나는지 — 표본을 늘려 다시 본다.
- SendMessage로 다시 이어진 워커에 SubagentStart가 다시 도는지, agent_id가 같은지.
- fork·worktree 격리 워커의 SubagentStart 입력과 cwd. worktree 워커의 cwd가 다른 워크트리면 `state_resolve_dir`가 다른 상태 디렉토리를 고를 수 있다(묶음을 못 찾아 막힘 — 안전 쪽).
- `AGENT` 줄 파싱(공백·`=`가 든 경로).

## 7. 개정 2 어림 (참고)

- 워커 묶음 몫 약 170줄(새 훅 약 50 · gate-guard 워커 판정 · lib 함수 셋 · capture-decision 워커 작업 · deploy smoke 약 10).
