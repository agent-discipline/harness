#!/bin/bash
# set-state.sh <명령> [인자] [state_file] — 게이트 상태 기록 전용 CLI (v4 — 구 set-mode.sh 계승·확장).
#
# 왜 있나: 상태파일은 훅 소유라 Claude 는 Edit/Write 로 못 쓴다(gate-guard 하드거부 — 자가 우회 차단).
#   기록은 **이 스크립트(harness 소유)의 원자 쓰기(state-lib)**로만 가능하다.
# 경계: 이건 **기록 수단**일 뿐 승인 판정이 아니다 — 아래 각 명령은 반드시 **사용자 답변이 선행**해야 한다
#   (절차 규칙 — 훅으로 강제 불가): spec-approved=명세 합의 답변 / mode=자율성 선택 답변 /
#   emergency=긴급 진입 확인 답변(+불가역 데이터 턱) / debt-clear=빚 전항 해소의 사용자 확인.
#
# 명령 (core v4 §1 게이트 상태 전이):
#   mode <auto|lazy>   MODE 기록 (SPEC=1 이후 — 자율성 선택)
#   spec-approved      SPEC=1 (요구사항 명세서 사용자 합의)
#   emergency          MODE=auto·SPEC=1·DEBT=1 원자 1회 (긴급 진입 — log.md 생성 선행 의무)
#   debt-clear         DEBT=0 (log.md '생략한 검증' 전항 해소 + 사용자 확인 후)
#   gate-pass          PENDING_GATE=0 (lazy 이해 게이트 통과 — 판정 워커 pass 후)
#   task-switch <폴더> 등록된 작업으로 돌아가기 — 그 작업의 보관 값이 지금 작업이 된다(합의를 만들지 않는다 · 승인 창은 gate-guard).
#                      등록 안 된 docs/plans/ 아래 실재 폴더(log.md 또는 requirement-spec.md 있음)는 UNSET·SPEC=0 으로 등록.
#   task-close <폴더>  끝난 작업 지우기 — 그 작업의 합의를 지운다(지금 작업이면 지금 작업 없음 = L1 막힘). 폴더·문서는 그대로.
#   tasks              지금 작업 + 보관한 작업 목록(읽기 전용 — reset-pending 인계도 하지 않는다)
set -eu

HERE=$(cd "$(dirname "$0")" 2>/dev/null && pwd) || { echo "[set-state] 스크립트 경로 해소 실패" >&2; exit 1; }
# shellcheck disable=SC1091
. "$HERE/state-lib.sh" 2>/dev/null || { echo "[set-state] state-lib.sh 로드 실패" >&2; exit 1; }

usage() {
  echo "[set-state] 사용법: set-state.sh mode <auto|lazy> [state] | spec-approved [state] | emergency [state] | debt-clear [state] | gate-pass [state] | task-switch <폴더> [state] | task-close <폴더> [state] | tasks [state]" >&2
  exit 2
}

CMD="${1:-}"
shift || true

MODE_IN=""
case "$CMD" in
  mode)
    MODE_IN="${1:-}"; shift || true
    case "$MODE_IN" in auto|lazy) ;; *) echo "[set-state] 유효 모드: auto | lazy (받은 값: '${MODE_IN}')" >&2; exit 2 ;; esac
    ;;
  spec-approved|emergency|debt-clear|gate-pass|tasks) ;;
  task-switch|task-close)
    [ "$#" -ge 1 ] && [ -n "$1" ] || usage
    FOLDER_IN="$1"; shift
    case "$FOLDER_IN" in *$'\n'*|*$'\r'*) echo "[set-state] 폴더 경로에 개행·CR — 거부." >&2; exit 2 ;; esac
    ;;
  *) usage ;;
esac

STATE="${1:-}"

# 상태파일: 인자 우선. 없으면 상태 디렉토리의 단일 session 파일 자동 선택(모호하면 거부).
# **경로 해소는 훅과 같은 resolver**(state_resolve_dir — 조상 앵커 → git 워크트리 루트 → cwd)를 쓴다:
#   상태가 워크트리 루트에 있고 cwd 가 하위일 때, 안내 명령의 상대경로 `.claude/lazymode/<sid>` 가
#   "상태파일 없음"으로 실패해 게이트가 교착되던 것을 막는다(2026-08-28 설계 선검증 A-02).
if [ -z "$STATE" ]; then
  d=$(state_resolve_dir "$PWD" "" 2>/dev/null || true)
  [ -n "$d" ] || d=".claude/lazymode"
  files=$(ls "$d" 2>/dev/null | grep -E '^[A-Za-z0-9_-]+$' || true)   # session_id 파일만(.lock·.corrupt-*·.state.* 제외)
  cnt=$(printf '%s\n' "$files" | grep -c . || true)
  if [ "$cnt" = "1" ]; then
    STATE="$d/$files"
  else
    echo "[set-state] $d 의 상태파일이 ${cnt}개라 모호합니다 — 경로를 명시하세요: set-state.sh $CMD <state_file>" >&2
    exit 2
  fi
else
  # 인자가 **상대경로 + 실존하지 않음** 일 때만 resolver 로 재해소한다(절대경로·실존 파일은 종전 그대로).
  case "$STATE" in
    /*) ;;
    *)
      if [ ! -e "$STATE" ]; then
        sid=$(basename -- "$STATE" 2>/dev/null || true)
        sdir=$(dirname -- "$STATE" 2>/dev/null || true)
        # **디렉토리 부분까지 정확히 일치**할 때만 재해소한다(L1-06): 안내 문구의 상대경로 형태
        #   `.claude/lazymode/<sid>` · `./.claude/lazymode/<sid>` 만 대상 — 그 외 상대경로(오타·다른
        #   디렉토리)는 조용히 다른 파일로 흡수되지 않고 종전 "상태파일 없음" 오류를 그대로 낸다.
        case "$sdir" in
          ".claude/lazymode"|"./.claude/lazymode") ;;
          *) sid="" ;;
        esac
        case "$sid" in
          ''|*[!A-Za-z0-9-]*) ;;   # session_id 형식([A-Za-z0-9-]) 밖 → 해소하지 않음(종전 오류 경로 유지)
          *)
            rd=$(state_resolve_dir "$PWD" "$sid" 2>/dev/null || true)
            if [ -n "$rd" ] && [ -f "$rd/$sid" ]; then
              STATE="$rd/$sid"
              echo "[set-state] 상대경로 재해소: $rd/$sid" >&2
            fi
            ;;
        esac
      fi
      ;;
  esac
fi

[ -f "$STATE" ] || { echo "[set-state] 상태파일 없음: $STATE (cwd=$(pwd))" >&2; exit 2; }

# 손상 상태 위 기록 금지 — 판정 불가 = 거부(C2 원칙②). **격리·재생성이 방금 일어났으면 기록 거부**(post-fix I3):
# 손상 전 합의 상태를 알 수 없으므로 게이트를 처음부터(스펙 합의 재확인) 다시 밟게 한다.
state_ensure_valid "$STATE" || { echo "[set-state] 상태 검증 실패${STATE_ENSURE_REASON:+ (원인: $STATE_ENSURE_REASON)} — 기록 거부(fail-closed)." >&2; exit 1; }
[ "${STATE_QUARANTINED:-0}" = "0" ]   || { echo "[set-state] 상태가 손상돼 격리·재생성됨 — 직전 합의를 신뢰할 수 없어 기록 거부. 게이트를 처음부터(명세 합의 재확인) 진행하세요." >&2; exit 2; }

# reset-pending 인계 (loop3 I2 연계): task-mode-guard 의 리셋이 미완이면 여기서 먼저 리셋을 완수한다 —
# 안 하면 emergency 가 이전 작업의 stale TASK_PATH/log.md 를 근거로 통과한다. 인계 실패 = 기록 거부.
#   규칙은 gate-guard 인계와 같다: 표지를 전체로 읽어 한 줄(끝 개행 하나는 있어도 없어도 됨)·비지 않은 절대 경로·CR 없음이면
#   state_task_register(rc 0·10·11 = 성공 — 10·11 은 상태 무변경), 그 밖(빈 표지·여러 줄·상대 경로·CR)이면 지금 작업만 리셋.
#   tasks 는 건너뛴다 — 조회가 상태를 바꾸면 안 된다(표지가 남아 있으면 출력 끝에 알린다).
if [ "$CMD" != "tasks" ] && [ -e "$STATE.reset-pending" ]; then
  RP_BODY=$(cat -- "$STATE.reset-pending" 2>/dev/null; printf x); RP_BODY="${RP_BODY%x}"   # 끝 개행까지 그대로
  RP_LINE="${RP_BODY%$'\n'}"
  RP_FAIL=0
  case "$RP_LINE" in
    *$'\n'*|*$'\r'*) state_set "$STATE" MODE UNSET SPEC 0 PENDING_GATE 0 || RP_FAIL=1 ;;
    /*) RP_RC=0; state_task_register "$STATE" "$RP_LINE" || RP_RC=$?
        case "$RP_RC" in 0|10|11) ;; *) RP_FAIL=1 ;; esac ;;
    *) state_set "$STATE" MODE UNSET SPEC 0 PENDING_GATE 0 || RP_FAIL=1 ;;
  esac
  [ "$RP_FAIL" = 0 ] \
    || { echo "[set-state] reset-pending 인계 실패 — 기록 거부(fail-closed). .claude/lazymode 상태·lock 확인." >&2; exit 1; }
  rm -f "$STATE.reset-pending" 2>/dev/null || true
fi

# 작업 목록 — 줄마다 `<지금|보관> <꼬리표> <전체 경로>`(지금 작업이 없으면 `지금 없음`). tasks 출력과 거부 때의 "등록된 작업" 목록.
print_tasks() {
  local tp line s m p
  tp=$(state_get "$STATE" TASK_PATH)
  if [ -n "$tp" ]; then
    printf '지금 %s %s\n' "$(state_task_tag "$(state_get "$STATE" SPEC)" "$(state_get "$STATE" MODE)" "$(state_get "$STATE" PENDING_GATE)")" "$tp"
  else
    echo "지금 없음"
  fi
  state_task_list "$STATE" | while IFS= read -r line; do   # 경로 칸은 매개변수 확장으로 뗀다(read 로 가르면 끝 공백·탭이 잘린다)
    s="${line%% *}"; line="${line#* }"; m="${line%% *}"; line="${line#* }"; p="${line%% *}"
    printf '보관 %s %s\n' "$(state_task_tag "$s" "$m" "$p")" "${line#* }"
  done
}
reject_with_tasks() { # <까닭> — exit 2 + 등록된 작업 목록(stderr). 상태는 바꾸지 않았다.
  { echo "[set-state] $1 — 상태 무변경. 등록된 작업:"; print_tasks; } >&2
  exit 2
}
# 성공한 전환·지우기 뒤 — 세션 사이드카에 옮겨지지 않은 질문·답이 있으면 한 줄(거부하지 않는다).
decisions_notice() { # <옮겨질 곳 설명>
  [ -s "$STATE.decisions" ] || return 0
  echo "[set-state] 세션 사이드카에 옮겨지지 않은 질문·답이 있다 — 다음 기록 때 $1의 decisions.md로 옮겨진다($STATE.decisions)."
}

case "$CMD" in
  tasks)
    print_tasks
    [ ! -e "$STATE.reset-pending" ] || echo "reset-pending 인계 대기(다음 기록·L1 쓰기 때 처리)"
    exit 0
    ;;
  task-switch|task-close)
    TARGET=$(state_canon_dir "$FOLDER_IN" "$PWD") && [ -n "$TARGET" ] || { echo "[set-state] 폴더 경로 정규화 실패: $FOLDER_IN" >&2; exit 2; }
    ;;
esac

if [ "$CMD" = "task-switch" ]; then
  SW_RC=0; state_task_switch "$STATE" "$TARGET" || SW_RC=$?
  case "$SW_RC" in
    0) ;;
    10) echo "[set-state] 이미 지금 작업: $TARGET"; exit 0 ;;
    3) echo "[set-state] 지금 작업이 이해 게이트 대기(PENDING_GATE=1) — 먼저 이해 게이트를 통과(gate-pass)한 뒤 전환하세요. 상태 무변경." >&2; exit 2 ;;
    2)
      # 등록 안 된 폴더 — docs/plans/ 아래(그 자체는 아님) 실재 폴더에 log.md 또는 requirement-spec.md 가 있을 때만 UNSET·SPEC=0 으로
      #   등록하고 지금 작업으로(앞 작업은 보관). 합의는 만들지 않는다. rc 3(게이트 대기)이 rc 2 보다 먼저라 게이트 대기 중엔 오지 않는다.
      case "$TARGET" in */docs/plans/?*) ;; *) reject_with_tasks "등록 안 된 폴더이고 docs/plans/ 아래 작업 폴더가 아님: $TARGET" ;; esac
      [ -d "$TARGET" ] || reject_with_tasks "등록 안 된 폴더이고 디렉토리가 없음: $TARGET"
      { [ -f "$TARGET/log.md" ] || [ -f "$TARGET/requirement-spec.md" ]; } \
        || reject_with_tasks "등록 안 된 폴더이고 log.md·requirement-spec.md 가 없음: $TARGET"
      REG_RC=0; state_task_register "$STATE" "$TARGET" || REG_RC=$?
      [ "$REG_RC" = 0 ] || { echo "[set-state] 등록 실패(rc $REG_RC — 잠금·쓰기 또는 그 사이 상태가 바뀜) — 다시 시도하세요." >&2; exit 1; }
      # 요구 대조 사이드카에도 더한다(task-mode-guard 의 등록과 같은 동작) — 실패는 경고만.
      RQ_RC=0; state_reqcheck_remember "$(dirname -- "$STATE")" "$(basename -- "$STATE")" "$TARGET" || RQ_RC=$?
      [ "$RQ_RC" = 0 ] || echo "[set-state] 경고: 요구 대조 사이드카 기록 생략(rc $RQ_RC) — 이 폴더는 지금 작업일 때만 요구 대조가 읽는다." >&2
      echo "[set-state] 등록 안 된 작업 폴더를 새로 등록(UNSET·SPEC=0 — 합의부터)."
      ;;
    *) echo "[set-state] 전환 실패(rc $SW_RC — 잠금·쓰기 또는 상태 꼴) — 상태 무변경." >&2; exit 1 ;;
  esac
  echo "[set-state] 지금 작업: $TARGET (SPEC=$(state_get "$STATE" SPEC) MODE=$(state_get "$STATE" MODE) PENDING_GATE=$(state_get "$STATE" PENDING_GATE)) · 보관한 작업 $(state_task_list "$STATE" | grep -c . || true)"
  decisions_notice "바뀐 지금 작업"
  exit 0
fi

if [ "$CMD" = "task-close" ]; then
  CL_RC=0; state_task_close "$STATE" "$TARGET" || CL_RC=$?
  case "$CL_RC" in
    0) ;;
    2) reject_with_tasks "등록 안 된 폴더: $TARGET" ;;
    3) echo "[set-state] 그 작업이 이해 게이트 대기(PENDING_GATE=1) — 먼저 이해 게이트를 통과(gate-pass)한 뒤 지우세요. 상태 무변경." >&2; exit 2 ;;
    *) echo "[set-state] 지우기 실패(rc $CL_RC — 잠금·쓰기 또는 상태 꼴) — 상태 무변경." >&2; exit 1 ;;
  esac
  CL_TP=$(state_get "$STATE" TASK_PATH)
  echo "[set-state] 지운 작업: $TARGET · 지금 작업: ${CL_TP:-없음}"
  if [ -n "$CL_TP" ]; then decisions_notice "지금 작업"; else decisions_notice "다음 지금 작업"; fi
  exit 0
fi

# 전이 선행조건 (구현 리뷰 codex#3): 기록 수단이라도 스펙의 전이 순서 밖 기록은 거부한다.
case "$CMD" in
  spec-approved)
    # 지금 작업이 없으면(task-close 뒤 등) 어느 작업에도 속하지 않은 합의가 생긴다 — 거부.
    [ -n "$(state_get "$STATE" TASK_PATH)" ] || { echo "[set-state] 지금 작업이 없음(TASK_PATH 없음) — 작업 폴더에 log.md 를 Write 하거나 task-switch 로 작업을 고른 뒤 spec-approved." >&2; exit 2; }
    ;;
  mode)
    # 자율성 선택은 명세 합의(SPEC=1) 이후 — SPEC=0 에서 mode 기록으로 게이트 순서를 흐리지 않는다.
    [ "$(state_get "$STATE" SPEC)" = "1" ]       || { echo "[set-state] mode 는 SPEC=1(명세 합의) 이후에만 기록 가능 — 먼저 spec-approved (긴급은 emergency)." >&2; exit 2; }
    ;;
  emergency)
    # 긴급 전이는 log.md 생성(리셋 발동)이 선행 의무 — TASK_PATH 의 log.md 실존을 요구해 직전 작업
    # 잔존 상태를 타는 우회·문서 없는 긴급 진입을 거부한다.
    EM_TP=$(state_get "$STATE" TASK_PATH)
    { [ -n "$EM_TP" ] && [ -f "$EM_TP/log.md" ]; }       || { echo "[set-state] emergency 는 새 작업 폴더에 log.md 를 먼저 생성해야 합니다(리셋 발동 후 재시도) — 현재 TASK_PATH='${EM_TP:-없음}'." >&2; exit 2; }
    ;;
esac

case "$CMD" in
  mode)          state_set "$STATE" MODE "$MODE_IN" ;;
  spec-approved) state_set "$STATE" SPEC 1 ;;
  emergency)     state_set "$STATE" MODE auto SPEC 1 DEBT 1 ;;   # 단일 flock 원자 1회 — 부분 갱신 창 없음
  debt-clear)    state_set "$STATE" DEBT 0 ;;
  gate-pass)     state_set "$STATE" PENDING_GATE 0 ;;
esac || { echo "[set-state] 기록 실패(flock/쓰기)" >&2; exit 1; }

echo "[set-state] 기록됨($CMD) → $STATE"
grep -E '^(SCHEMA|MODE|SPEC|PENDING_GATE|DEBT|TASK_PATH)=' "$STATE" 2>/dev/null || true
echo "보관한 작업: $(state_task_list "$STATE" | grep -c . || true)"
