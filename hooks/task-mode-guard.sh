#!/bin/bash
# task-mode-guard.sh — 새 작업 폴더(requirement-spec.md·log.md 생성)를 작업으로 등록하고 지금 작업으로 만든다(SPEC·MODE 는 UNSET 부터).
# PostToolUse(matcher: Write) 이벤트에서 실행됨.
# stdin JSON: {tool_name, tool_input:{file_path}, cwd, session_id, ...}
#
# 정책 (core v4 §1 게이트 상태 전이 · 작업마다 게이트 상태 — docs/plans/2026-12-18/record-keeping/design.md 3.1 · 4.2):
#   - 상태: <project>/.claude/lazymode/<session_id> — SCHEMA=5 flat KEY=value(state-lib.sh 소유). 맨 위 키 = 지금 작업, PARKED 줄 = 보관한 작업.
#   - 진입점 파일 = requirement-spec.md(정상 경로) **또는 log.md**(긴급 경로 — 긴급도 log 생성이 선행 의무라
#     이 등록을 반드시 통과한다: 직전 SPEC=1 잔존을 타는 우회 차단). 단위는 **작업 폴더**(docs/plans/<날짜>/<작업명>/).
#     처음 보는 폴더 → 등록: 지금 작업 = 그 폴더(SPEC=0·MODE=UNSET), 앞 지금 작업은 값 그대로 보관 줄로(합의를 잃지 않는다).
#     지금 작업 폴더 재작성 → 무변경 · 보관된 작업 폴더에 Write → **무변경**(돌아가기는 set-state.sh task-switch 로만 — 승인 창).
#     **DEBT 는 바꾸지 않는다**(빚은 크로스-태스크 의무 — core v4 §1).
#   - 안내는 stdout 의 additionalContext JSON(모델에게 보인다). 경고만 stderr.
#   - 실제 차단은 gate-guard 가 SPEC=0/MODE=UNSET 일 때 L1 변경을 막아 수행(teeth).
#   - 주의: 파일을 Write 로 덮어써도 발화한다(생성/덮어쓰기 구분 불가) — 등록된 폴더 비교로 재등록을 억제.
#   - 워커(agent_id 있음)의 Write 는 아무것도 바꾸지 않는다. 메인의 진입점 Write 는 그 작업 폴더를 요구 대조 사이드카
#     <sid>.req-check-paths 에 더한다(state_reqcheck_remember — 같은 폴더 재진입 · 검증 실패 분기 포함, 실패는 경고만).
#
# 종료 코드: 0 (알림만; 하드 차단은 gate-guard)

set -eu

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=state-lib.sh
. "$SCRIPT_DIR/state-lib.sh" 2>/dev/null || {
  echo "[task-mode-guard] state-lib.sh 로드 실패 — 모드 리셋 생략. 배포 무결성을 확인하세요." >&2
  exit 0
}

HOOK_INPUT=$(cat)

# stdin JSON 파싱 가드 (비차단 훅 — malformed/빈 입력에서 set -e 하 jq 대입 실패로 죽지 않게. 경고 1줄 + exit 0).
if [ -z "$HOOK_INPUT" ] || ! printf '%s' "$HOOK_INPUT" | jq -e 'type == "object"' >/dev/null 2>&1; then
  echo "[task-mode-guard] 경고: stdin JSON 파싱 실패(빈 입력 포함) — 모드 리셋 생략(통과)." >&2
  exit 0
fi

TOOL_NAME=$(echo "$HOOK_INPUT" | jq -r '.tool_name // empty')
[ "$TOOL_NAME" = "Write" ] || exit 0
# 워커(서브에이전트)의 Write 는 메인의 게이트를 바꾸지 않는다(실측 2026-11-27 — 워커가 작업 폴더 문서를 Write 하자 메인 세션의
#   SPEC·MODE 가 리셋됐다). 기준은 gate-guard reread_gate·worker_notice 와 같다: agent_id 가 비어 있지 않으면 워커 — 상태·사이드카
#   무변경 · 출력 없음. 없음·""·null = 메인(종전대로). 판별 불가(jq 실패)는 메인으로 본다 — 리셋이 빠지는 쪽이 게이트 우회라 더 나쁘다.
AGENT_ID=$(echo "$HOOK_INPUT" | jq -r '.agent_id // empty' 2>/dev/null || true)
[ -z "$AGENT_ID" ] || exit 0

FILE_PATH=$(echo "$HOOK_INPUT" | jq -r '.tool_input.file_path // empty')
# 새 작업 진입점 파일인가 — requirement-spec.md(정상) 또는 log.md(긴급 선행 의무). 절대·상대 모두.
case "$FILE_PATH" in
  */docs/plans/*/requirement-spec.md|docs/plans/*/requirement-spec.md) ;;
  */docs/plans/*/log.md|docs/plans/*/log.md) ;;
  *) exit 0 ;;
esac

CWD=$(echo "$HOOK_INPUT" | jq -r '.cwd // empty')
if [ -z "$CWD" ] || [ ! -d "$CWD" ]; then
  CWD="$PWD"
fi
SESSION_ID=$(state_sanitize_sid "$(echo "$HOOK_INPUT" | jq -r '(.session_id // "") | if type == "string" and test("^[A-Za-z0-9-]+\\z") then . else "" end' 2>/dev/null || true)")
[ -z "$SESSION_ID" ] && exit 0
STATE="$(state_resolve_dir "$CWD" "$SESSION_ID")/$SESSION_ID"   # 조상 탐색 — cwd 추종 오차단 수정(gate-cwd-resolution)
# 진짜 부재면 리셋할 상태 없음(session-mode-guard가 생성) → exit. 존재하면 손상 검사·정리.
if [ ! -e "$STATE" ] && [ ! -L "$STATE" ]; then exit 0; fi

# 리셋 단위 = 작업 폴더 = 진입점 파일이 있는 폴더. **상태 검증보다 먼저 도출**(loop3 I2-a: 검증 실패
# 분기의 marker 도 새 작업 폴더 내용을 담아야 인계가 TASK_PATH 를 복원한다 — 빈 marker 금지).
WORK_DIR=$(dirname -- "$FILE_PATH")
CFP=$(state_canon_dir "$WORK_DIR" "$CWD")   # 상대 경로는 입력 cwd 기준(state-lib — set-state 와 같은 함수)

# 요구 대조가 읽을 작업 폴더 목록 — 메인이 Write 로 쓴 작업 폴더를 <sid>.req-check-paths 에 한 줄(중복 없음). 상태 검증 **앞**에
#   두어 같은 TASK_PATH 재진입 · 검증 실패(reset-pending) 분기에서도 오른다. 다른 저장소의 폴더도 이 세션의 상태 디렉토리에.
#   실패는 경고 한 줄 + 통과(비차단 훅) — 목록에 빠진 폴더는 TASK_PATH 일 때만 읽힌다.
REQCHECK_SIDECAR="$(dirname -- "$STATE")/$SESSION_ID.req-check-paths"
REQCHECK_RC=0; state_reqcheck_remember "$(dirname -- "$STATE")" "$SESSION_ID" "$CFP" || REQCHECK_RC=$?
case "$REQCHECK_RC" in
  0) ;;
  1) echo "[task-mode-guard] 경고: 요구 대조 사이드카 기록 생략 — 잠금 실패($REQCHECK_SIDECAR.lock). 상태 리셋과 무관(통과)." >&2 ;;
  2) echo "[task-mode-guard] 경고: 요구 대조 사이드카 기록 생략 — $REQCHECK_SIDECAR 가 심링크·정규 파일 아님·읽기 불가이거나 임시 파일 실패. 그대로 둠(통과)." >&2 ;;
  3) echo "[task-mode-guard] 경고: 요구 대조 사이드카 기록 실패 — $REQCHECK_SIDECAR 이름 바꾸기 실패. 기존 줄은 그대로(통과)." >&2 ;;
  4) echo "[task-mode-guard] 경고: 요구 대조 사이드카 기록 생략 — 작업 폴더를 절대 경로 한 줄로 적을 수 없음. $REQCHECK_SIDECAR 무변경(통과)." >&2 ;;
  5) echo "[task-mode-guard] 경고: 요구 대조 사이드카 기록 생략 — 상태 디렉토리 확보 실패(${STATE_ENSURE_REASON:-unknown}). $REQCHECK_SIDECAR 무변경(통과)." >&2 ;;
  *) echo "[task-mode-guard] 경고: 요구 대조 사이드카 기록 — 예상 밖 실패(rc $REQCHECK_RC). 기록 여부 불명($REQCHECK_SIDECAR · 통과)." >&2 ;;
esac

# rc 1 = 판정 불가(flock 등) → PostToolUse 계열: 경고 1줄 + 통과(C2). 리셋은 marker 로 인계.
if ! state_ensure_valid "$STATE"; then
  printf '%s\n' "$CFP" > "$STATE.reset-pending" 2>/dev/null \
    && echo "[task-mode-guard] 경고: 상태 검증 실패 — reset-pending marker(새 작업 폴더 포함) 기록, gate-guard·set-state 가 인계·차단. .claude/lazymode/$SESSION_ID 확인." >&2 \
    || echo "[task-mode-guard] 경고: 상태 검증·marker 기록 모두 실패 — 이전 상태가 유효할 수 있습니다. .claude/lazymode/$SESSION_ID 확인." >&2
  exit 0
fi

# 등록(설계 3.1 · 4.2) — 처음 보는 폴더면 지금 작업(UNSET·SPEC=0)으로, 앞 지금 작업은 값 그대로 보관 줄로(state_task_register).
#   같은 폴더(rc 10)·보관된 작업(rc 11)은 상태 무변경 — 보관된 작업으로 돌아가는 것은 task-switch 명령으로만(자동 전환은 Edit·Write
#   결과를 가르고 승인 창을 비켜 가는 길이 된다). 경로를 줄로 적을 수 없으면(rc 4 — 개행·CR·정규화 실패) 지금 작업의 합의만 지운다.
#   **DEBT 는 바꾸지 않는다**(크로스-태스크 빚). 실패는 삼키지 않는다 — 표지를 남겨 gate-guard·set-state 가 인계·차단한다.
PREV_TASK=$(state_get "$STATE" TASK_PATH)
REG_RC=0; state_task_register "$STATE" "$CFP" || REG_RC=$?
case "$REG_RC" in
  0)
    rm -f "$STATE.reset-pending" 2>/dev/null || true   # 성공 시 잔존 marker 정리
    NOTICE="[게이트] 새 작업으로 등록 — 지금 작업 \`$(state_task_label "$CFP")\` SPEC=0·MODE=UNSET."
    case "$PREV_TASK" in
      /*) NOTICE="$NOTICE 앞 작업(\`$(state_task_label "$PREV_TASK")\`)의 합의는 보관(돌아가기: set-state.sh task-switch <폴더> — 승인 창)." ;;
    esac
    NOTICE="$NOTICE DEBT 유지. 돌고 있는 워커의 코드 쓰기는 이제 이 작업으로 판정된다. 정상 경로: 명세(필수 6칸) 사용자 합의 → set-state.sh spec-approved → 자율성 3택(auto 기본 권장/lazy/review) → set-state.sh mode <선택>. 긴급(log 먼저 만든 경우): 사용자 긴급 확인(+불가역 데이터 턱) → set-state.sh emergency. 상태파일: .claude/lazymode/$SESSION_ID"
    # 옮겨지지 않은 질문·답(설계 6 (i)) — 막을 수 없는 경로라 알리기만 한다.
    [ -s "$STATE.decisions" ] \
      && NOTICE="$NOTICE 세션 사이드카에 옮겨지지 않은 질문·답이 있다 — 다음 기록 때 이 작업의 decisions.md로 옮겨진다(앞 작업의 것일 수 있다)."
    ;;
  10) exit 0 ;;   # 같은 작업 폴더 재진입 — 모드 유지, 재질문 없음
  11)
    NOTICE="[게이트] 이 폴더는 보관된 작업이다 — 상태 무변경. 이 작업으로 돌아가려면 set-state.sh task-switch <폴더>(승인 창). 지금 작업은 그대로 \`$(if [ -n "$PREV_TASK" ]; then state_task_label "$PREV_TASK"; else printf '없음'; fi)\`."
    ;;
  4)
    # 리셋 실패 = 이전 SPEC=1 잔존으로 다음 L1 이 무게이트 통과할 수 있다 — 빈 표지를 남겨 인계하는 쪽이 같은 리셋을 하게 한다(F4).
    if ! state_set "$STATE" MODE UNSET SPEC 0 PENDING_GATE 0; then
      : > "$STATE.reset-pending" 2>/dev/null \
        || echo "[task-mode-guard] 경고: 리셋·marker 기록 모두 실패 — 이전 상태가 유효할 수 있습니다. .claude/lazymode/$SESSION_ID 를 확인하세요." >&2
    fi
    NOTICE="[게이트] 작업 폴더 경로에 개행·CR(또는 정규화 실패) — 등록하지 않고 지금 작업의 합의를 지웠다(SPEC=0·MODE=UNSET). 폴더 이름을 고친 뒤 다시 만든다."
    ;;
  *)
    # 1·6 = 잠금·쓰기 실패 또는 검증 뒤 파일이 바뀜 — durable marker(새 작업 폴더 한 줄)를 남겨 gate-guard 가 인계(재시도 성공 전 차단)하게 한다.
    if printf '%s\n' "$CFP" > "$STATE.reset-pending" 2>/dev/null; then
      echo "[task-mode-guard] 경고: 등록 실패(rc $REG_RC) — reset-pending marker 기록(gate-guard 가 인계·차단). .claude/lazymode/$SESSION_ID 확인." >&2
    else
      echo "[task-mode-guard] 경고: 등록·marker 기록 모두 실패 — 이전 상태가 유효할 수 있습니다. .claude/lazymode/$SESSION_ID 를 확인하세요." >&2
    fi
    exit 0
    ;;
esac

# 안내는 모델에게 보이게 stdout 의 additionalContext JSON 한 덩어리로(PostToolUse 의 exit 0 stderr 는 모델에게 안 보인다).
#   JSON 생성이 실패하면 stdout 없이 경고 한 줄(통과).
NOTICE_JSON=$(jq -cn --arg c "$NOTICE" '{hookSpecificOutput:{hookEventName:"PostToolUse",additionalContext:$c}}' 2>/dev/null) \
  && [ -n "$NOTICE_JSON" ] && printf '%s\n' "$NOTICE_JSON" \
  || echo "[task-mode-guard] 경고: 등록 안내 JSON 생성 실패 — 안내 생략(통과). 상태는 이미 반영됨." >&2

exit 0
