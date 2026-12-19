#!/bin/bash
# session-mode-guard.sh — 세션 상태 초기화/복구 (구현 모드 컨테이너). SessionStart 이벤트.
# stdin JSON: {session_id, cwd, source, ...}
#
# 정책 (core.md §1 C3):
#   - 상태 파일: <project>/.claude/lazymode/<session_id> — SCHEMA=5 flat KEY=value(state-lib.sh 소유).
#   - **init-if-absent**: 파일 있으면 손상 검사 후 보존(resume → SPEC/MODE/PENDING/DEBT 복구), 없으면 UNSET 생성.
#   - 손상(타입이상·미지/구 SCHEMA·구 모드값 pair/refactor/fast 등) → quarantine + UNSET 재생성(자동 변환 금지).
#   - source=clear → 강제 리셋(새 작업; id 유지 여부와 무관하게 새로 묻는다) — 보관한 작업(PARKED)도 모두 지운다.
#   - 시작 때 게이트 질문을 하지 않는다 — 탐색·토론·학습(L0) 자유. 차단은 gate-guard가 L1 진입 시(SPEC→MODE).
#   - stale 세션 파일은 30일 경과분 prune(session_id 재사용 시 옛 모드 부활 방지).
#   - session_id 는 파일명 sanitize([A-Za-z0-9-] 만). 빈 id면 inert.
#
# 종료 코드: 0 (SessionStart는 차단 없음; stdout이 세션 컨텍스트로 주입됨)

set -eu

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=state-lib.sh
. "$SCRIPT_DIR/state-lib.sh" 2>/dev/null || {
  echo "[session-mode-guard] state-lib.sh 로드 실패 — 상태 초기화 생략. 배포 무결성을 확인하세요." >&2
  exit 0
}
# 고정 지시(v4.5 I6): 모든 source·모든 종료 경로에서 출력 **끝**에 넣는다(압축 직후에도 다시 들어가게).
#   파일이 없거나 유효 줄이 없으면 아무것도 출력하지 않는다 — 종전 출력과 바이트 동일.
trap 'state_standing_print' EXIT

HOOK_INPUT=$(cat)

# stdin JSON 파싱 가드 (비차단 훅 — malformed/빈 입력에서 set -e 하 jq 대입 실패로 죽지 않게. 경고 1줄 + exit 0).
if [ -z "$HOOK_INPUT" ] || ! printf '%s' "$HOOK_INPUT" | jq -e 'type == "object"' >/dev/null 2>&1; then
  echo "[session-mode-guard] 경고: stdin JSON 파싱 실패(빈 입력 포함) — 상태 초기화 생략(통과)." >&2
  exit 0
fi

CWD=$(echo "$HOOK_INPUT" | jq -r '.cwd // empty')
if [ -z "$CWD" ] || [ ! -d "$CWD" ]; then
  CWD="$PWD"
fi
SESSION_ID=$(state_sanitize_sid "$(echo "$HOOK_INPUT" | jq -r '(.session_id // "") | if type == "string" and test("^[A-Za-z0-9-]+\\z") then . else "" end' 2>/dev/null || true)")
SOURCE=$(echo "$HOOK_INPUT" | jq -r '.source // empty')

[ -z "$SESSION_ID" ] && exit 0   # 세션 식별 불가 → inert (gate-guard도 fail-open)

# 상태 디렉토리 = 조상 앵커 → git 워크트리 루트 → cwd (state_resolve_dir 단일 결정자 — 2026-08-28:
#   종전엔 이 훅만 "$CWD/.claude/lazymode" 를 직접 써서 하위 디렉토리 cwd 마다 상태가 흩어졌다).
STATE_DIR="$(state_resolve_dir "$CWD" "$SESSION_ID")"
STATE="$STATE_DIR/$SESSION_ID"
# 상태 디렉토리 보장 rc 분기(A-01b/A-02): rc 1(디렉토리 확보 실패·심링크)·rc 2(사용자 조치 필요)는
#   아무 파일도 쓰지 않고 inert, rc 3(환경 실패 — 읽기전용 등)은 경고만 하고 종전대로 진행한다.
_ED_RC=0; state_ensure_dir "$STATE_DIR" || _ED_RC=$?
case "$_ED_RC" in
  0) ;;
  3) echo "[session-mode-guard] 경고: 상태 디렉토리 보호 미보장${STATE_ENSURE_REASON:+ (원인: $STATE_ENSURE_REASON)} — 상태파일이 git status 에 노출될 수 있습니다(계속)." >&2 ;;
  *) echo "[session-mode-guard] 경고: 상태 디렉토리 보장 실패${STATE_ENSURE_REASON:+ (원인: $STATE_ENSURE_REASON)} — 상태 초기화 생략(통과)." >&2
     exit 0 ;;
esac

# stale prune: 30일 경과 세션 파일 제거 (session_id 재사용 시 옛 모드 부활 방지).
# 활성 세션 파일은 매 edit의 sed로 mtime이 갱신돼 살아남는다.
# **`*.lock` 제외**: lock 파일을 unlink 하면 활성 writer가 잡은 inode와 새 open 이 다른 inode가 돼
# 상호배제가 깨진다(split-lock). lock 은 prune 대상이 아니다.
# **`.gitignore` 제외**: 자기무시 marker 는 mtime 이 갱신되지 않아 30일 뒤 prune 되면 상태·사이드카가
# 다시 git 에 노출된다(state_ensure_dir 는 부재 시에만 재생성하므로 복구가 다음 mkdir 까지 지연).
# **v4.5 제외**: 모든 세션의 `*.decisions`(옮겨지지 않은 결정 기록) · **현재 세션**의 `.compact`·`.reread`·
# `.reread-seen`(압축 뒤 재독 판정 근거·reread-track 세션 표시). 다른 세션의 이 셋은 종전 규칙대로 지운다.
find "$STATE_DIR" -maxdepth 1 -type f ! -name '*.lock' ! -name '.gitignore' ! -name '*.decisions' \
  ! -name "$SESSION_ID.compact" ! -name "$SESSION_ID.reread" ! -name "$SESSION_ID.reread-seen" -mtime +30 -delete 2>/dev/null || true

# 압축 시각 기록(v4.5 I3) — source=compact 만. 한 줄 epoch 초, temp+mv(-T: 자리를 디렉토리가 차지하면 그 안으로
#   옮기지 않고 실패). 실패는 경고만(SessionStart 비차단). 다른 source 는 .compact·.reread 를 건드리지 않는다.
#   **이 세션에서 reread-track 이 한 번이라도 돈 표시(<sid>.reread-seen)가 있을 때만** 쓴다 — Read 등록 없이 배포된
#   상태에서 .compact 만 생기면 .reread 가 영영 안 써져 L1 쓰기가 영구 차단된다(배포 순서 위험). 안내 줄도 같은 조건.
REREAD_ACTIVE=0
[ -f "$STATE_DIR/$SESSION_ID.reread-seen" ] && REREAD_ACTIVE=1
if [ "$SOURCE" = "compact" ] && [ "$REREAD_ACTIVE" = 0 ]; then
  echo "[session-mode-guard] 경고: reread-track 세션 표시($STATE_DIR/$SESSION_ID.reread-seen) 없음 — Read 등록 전이거나 이 세션의 첫 Read 전으로 보고 압축 시각을 기록하지 않습니다(재독 강제 없음)." >&2
fi
if [ "$SOURCE" = "compact" ] && [ "$REREAD_ACTIVE" = 1 ]; then
  _CTMP=$(mktemp "$STATE_DIR/.compact.XXXXXX" 2>/dev/null) || _CTMP=""
  if [ -n "$_CTMP" ] && date +%s > "$_CTMP" 2>/dev/null && mv -fT -- "$_CTMP" "$STATE_DIR/$SESSION_ID.compact" 2>/dev/null; then
    :
  else
    [ -n "$_CTMP" ] && rm -f -- "$_CTMP" 2>/dev/null
    echo "[session-mode-guard] 경고: 압축 시각 기록 실패($STATE_DIR/$SESSION_ID.compact) — 압축 뒤 재독 강제가 걸리지 않습니다." >&2
  fi
fi

# 손상 검사(존재 시 quarantine+UNSET 재생성) + 부재-시드. init-if-absent 는 state_ensure_valid 안에서 처리.
# rc 1 = 판정 불가(flock/재생성) → SessionStart(비차단): 경고 1줄 + 통과(C2). 초기화·모드 주입 생략.
if ! state_ensure_valid "$STATE"; then
  echo "[session-mode-guard] 경고: 상태 검증 실패(flock/재생성) — 상태 초기화 생략. .claude/lazymode/$SESSION_ID 확인." >&2
  exit 0
fi
# source=clear 면 유효 상태도 강제 리셋(새 작업) — 단 **DEBT 는 보존**(긴급 빚은 크로스-태스크·크로스-clear 의무,
# 구현 리뷰 codex#4·Opus#2). state_init(전체 시드)이 아니라 부분 리셋: MODE·SPEC·PENDING 을 UNSET/0/0, 보관한 작업(PARKED)
# 줄 전부 삭제, DEBT·TASK_PATH 유지(state_task_reset_all — 원자 1회). 실패(SCHEMA≠5 포함)를 set -e 로 죽이지 않는다 —
# 비차단 계약대로 경고 1줄 + exit 0.
if [ "$SOURCE" = "clear" ]; then
  if ! state_task_reset_all "$STATE"; then
    echo "[session-mode-guard] 경고: clear 리셋 실패 — 이전 상태가 남을 수 있습니다. .claude/lazymode/$SESSION_ID 확인." >&2
    exit 0
  fi
  rm -f "$STATE.reset-pending" 2>/dev/null || true   # clear 리셋이 marker 의 목적을 이미 달성 — 잔존 정리
fi

# 진단: resume/clear의 session_id 거동 실측용 1줄(검증 후 제거 가능).
echo "$(date -u +%FT%TZ 2>/dev/null || true) source=${SOURCE:-?} id=$SESSION_ID" >> "$STATE_DIR/.session-log" 2>/dev/null || true

CURRENT=$(state_get "$STATE" MODE)

# Claude에게 주입할 지시 — 지금은 묻지 말고, 정의됨 진입(L1) 시점에 묻게
cat <<MSG
[게이트] 활성. 현재 상태: MODE=${CURRENT:-UNSET}. 세션 상태파일: .claude/lazymode/$SESSION_ID
★ 지금(세션 시작) 게이트 질문을 하지 마세요. 탐색·토론·리서치·분석(L0)은 자유 — docs/** 기록 포함.
**실행물을 만들거나 바꾸려는 순간(L1)** 게이트가 발동합니다 (core v4 §1):
  ① 새 작업 폴더에 log.md 생성(Write 도구로) → 전수 인터뷰 → requirement-spec.md(필수 6칸 — 빈 칸 금지) 작성 → 사용자 합의
     → bash ~/.claude/hooks/set-state.sh spec-approved .claude/lazymode/$SESSION_ID
  ② 자율성 3택 질문 — auto(합의 후 자율 실행, 기본 권장) / lazy(매 diff 이해 게이트 — 학습·OSS) / review(task 마다 함께 읽기)
     → bash ~/.claude/hooks/set-state.sh mode <선택> .claude/lazymode/$SESSION_ID
  긴급 수정(유일 예외): 새 작업 폴더에 log.md 생성 → 사용자 긴급 확인(+불가역 데이터 턱)
     → set-state.sh emergency (스모크 즉시, 생략분은 log.md '생략한 검증' 빚 — 해소 전 완료 선언 금지)
gate-guard 가 SPEC=0 또는 MODE=UNSET 인 L1 쓰기를 차단해 이 순서를 강제합니다.
MSG

# 압축 직후 재독 안내(v4.5) — 종전 출력 바로 뒤, 고정 지시(EXIT trap)보다 앞. 작업 폴더 없는 세션은 출력 없음.
if [ "$SOURCE" = "compact" ] && [ "$REREAD_ACTIVE" = 1 ]; then
  TASK_PATH=$(state_get "$STATE" TASK_PATH)
  if [ -n "$TASK_PATH" ]; then
    echo "[게이트] 맥락이 압축됐습니다. 작업 폴더: $TASK_PATH — requirement-spec.md · log.md · decisions.md를 Read 한 뒤 진행하세요."
  fi
fi

# 남은 기록 알림(v4.6 I4·I5) — startup 만. 같은 상태 디렉토리에서 현재 세션이 아닌 상태파일(이름이 세션 id 꼴 —
#   [A-Za-z0-9-]+, 정규 파일, 심링크 제외) 중 mtime 이 가장 최근인 하나의 TASK_PATH 에 커밋되지 않은 변경이 있으면
#   한 줄로 알린다(종전 출력 뒤, 고정 지시 앞). 알리기만 한다 — 파일·git 상태를 바꾸지 않는다.
#   직전 세션 없음·TASK_PATH 없음/디렉토리 아님·git 저장소 아님·git 실패·시간 초과(2초)는 전부 조용히 알림 없음.
if [ "$SOURCE" = "startup" ]; then
  _PREV=$(find "$STATE_DIR" -mindepth 1 -maxdepth 1 -type f -regextype posix-extended -regex '.*/[A-Za-z0-9-]+' \
            ! -name "$SESSION_ID" -printf '%T@\t%f\n' 2>/dev/null | sort -t "$(printf '\t')" -k1,1nr 2>/dev/null \
            | head -n 1 | cut -f2) || _PREV=""
  if [ -n "$_PREV" ]; then
    _PREV_TP=$(state_get "$STATE_DIR/$_PREV" TASK_PATH)
    if [ -n "$_PREV_TP" ] && [ -d "$_PREV_TP" ]; then
      _PREV_ST=""
      _PREV_ST=$(timeout 2 env -u GIT_DIR -u GIT_WORK_TREE git --no-optional-locks -C "$_PREV_TP" status --porcelain -- . 2>/dev/null) || _PREV_ST=""
      if [ -n "$_PREV_ST" ]; then
        echo "[게이트] 직전 세션의 작업 폴더에 커밋되지 않은 변경이 있습니다: $_PREV_TP — 사용자에게 이어갈지 물으세요(이어가기 / 기록만 커밋 / 되돌리기)."
      fi
    fi
  fi
fi

exit 0
