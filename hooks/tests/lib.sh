#!/bin/bash
# hooks/tests/lib.sh — 훅 테스트 sandbox·assert 헬퍼
# 경계: 케이스 파일은 신뢰 코드(이 repo에서 작성·리뷰됨) — 프로세스 격리(bwrap)는 두지 않는다.
# 격리: HOME·XDG·git config를 sandbox로 오버라이드해 실제 ~/.claude·전역 git 설정과 절연한다.
# 환경 전제: git ≥2.28(init -b) · 비root 실행(권한 기반 실패 주입 케이스가 root에선 무의미).
set -u

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOKS_DIR="$(dirname "$TESTS_DIR")"

# 케이스 실행 전 호출 — 매 테스트 새 sandbox
sandbox_init() {
  SANDBOX=$(mktemp -d "${TMPDIR:-/tmp}/hooktest.XXXXXX")
  HOME_DIR="$SANDBOX/home"
  XDG_DIR="$SANDBOX/xdg"
  REPO="$SANDBOX/repo"
  mkdir -p "$HOME_DIR" "$XDG_DIR" "$REPO"
  SID="ts$$r$RANDOM"
  STATE_DIR="$REPO/.claude/lazymode"
  STATE="$STATE_DIR/$SID"
  SIDECAR="$STATE_DIR/$SID.prompt"
  mkdir -p "$STATE_DIR"
  export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR"
  git -C "$REPO" init -q -b main
  gitq() { git -C "$REPO" -c user.email=t@test -c user.name=t "$@"; }
  echo base > "$REPO/README.md"
  gitq add README.md >/dev/null 2>&1
  gitq commit -qm init >/dev/null 2>&1
  # 정리: 쓰기불가 상태로 중도 사망해도 잔재가 없도록 u+w 선행, 테스트가 만든 /tmp 마커도 제거 (P1-05)
  trap 'chmod -R u+rwX "$SANDBOX" 2>/dev/null; rm -rf "$SANDBOX"' EXIT
}

# 훅 실행: run_hook <hook파일명> <stdin-json>  → HOOK_EXIT / HOOK_STDERR
run_hook() {
  local hook=$1 json=$2
  set +e
  HOOK_STDERR=$(printf '%s' "$json" | env HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 \
    GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "$HOOKS_DIR/$hook" 2>&1 >/dev/null)
  HOOK_EXIT=$?
  set -e
}

# 훅 stdout 캡처 변형: run_hook_stdout <hook> <stdin-json> → HOOK_EXIT / HOOK_STDOUT
# reinject-mode·session-mode-guard 등 컨텍스트를 stdout으로 주입하는 훅의 출력 검사용
# (run_hook 은 stdout을 /dev/null 로 버려 이들 메시지를 못 잡는다).
run_hook_stdout() { # <hook파일명> <stdin-json>
  local hook=$1 json=$2
  set +e
  HOOK_STDOUT=$(printf '%s' "$json" | env HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 \
    GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "$HOOKS_DIR/$hook" 2>/dev/null)
  HOOK_EXIT=$?
  set -e
}

# JSON 빌더
json_file() { # <event> <tool> <file_path>
  jq -cn --arg e "$1" --arg t "$2" --arg f "$3" --arg c "$REPO" --arg s "$SID" \
    '{hook_event_name:$e, tool_name:$t, tool_input:{file_path:$f}, cwd:$c, session_id:$s}'
}
json_bash() { # <command>
  jq -cn --arg cmd "$1" --arg c "$REPO" --arg s "$SID" \
    '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$cmd}, cwd:$c, session_id:$s}'
}
json_prompt() { # <prompt>
  jq -cn --arg p "$1" --arg c "$REPO" --arg s "$SID" \
    '{hook_event_name:"UserPromptSubmit", prompt:$p, cwd:$c, session_id:$s}'
}

# 상태·사이드카 셋업 (SCHEMA=5 — 1행 고정. SPEC 기본 1: 기존 "모드만 세팅" 케이스의 게이트 의미 보존)
#   SCHEMA=5 = 설계 docs/plans/2026-12-18/record-keeping/design.md 2절(U2 — 작업마다 게이트 상태 · PARKED 줄).
write_state() { # MODE [PENDING] [DEBT] [SPEC]
  { echo "SCHEMA=5"; echo "MODE=$1"; echo "SPEC=${4:-1}"; echo "PENDING_GATE=${2:-0}"; echo "DEBT=${3:-0}"; } > "$STATE"
}
# 보관한 작업 한 줄을 상태 파일 끝에 덧붙인다(설계 2.1절 꼴 `PARKED=<SPEC> <MODE> <PENDING_GATE> <작업 폴더>`).
#   경로(넷째 칸부터 줄 끝)는 글자 그대로 — 공백 · 탭 · `=` 를 다듬지 않는다. 값 검사는 하지 않는다(손상 꼴도 만들 수 있게).
write_parked() { # <SPEC> <MODE> <PENDING> <경로>
  printf 'PARKED=%s %s %s %s\n' "$1" "$2" "$3" "$4" >> "$STATE"
}
# 상태 라이브러리를 이 셸에 불러 함수 단위로 시험할 때 쓴다 — source 실패 · 함수 없음에서 **반드시 실패**한다.
#   왜: macOS /bin/bash 3.2 는 set -e 아래 source 한 파일의 문법 오류에서 셸을 끝내는데, sandbox_init 의 EXIT trap 이
#   있으면 종료 코드가 trap 의 마지막 명령(rm) 값 0 이 된다 — 러너는 그 시험을 "통과"로 센다(2026-12-18 U1 관측의 원인 —
#   `source` 뒤 `|| fail` 은 돌 기회가 없다). 그래서 source 전에 별도 프로세스의 `bash -n` 으로 문법을 먼저 보고,
#   source 뒤에는 쓰려는 함수가 정의됐는지 본다(문법이 맞아도 함수 이름이 바뀌면 rc 127 이 rc 비교를 우연히 통과할 수 있다).
source_state_lib() { # [함수 이름 ...]
  local f
  bash -n "$HOOKS_DIR/state-lib.sh" 2>/dev/null || fail state-lib-syntax
  source "$HOOKS_DIR/state-lib.sh" || fail state-lib-source
  for f in "$@"; do
    declare -F "$f" >/dev/null 2>&1 || { echo "  [dbg] state-lib 에 함수 없음: $f"; fail "state-lib-missing-$f"; }
  done
}
# 종전 훅 사본(fixtures/legacy*/state-lib.sh 를 sandbox 로 복사한 것)의 스키마 숫자를 지금 스키마로 맞춘다(U2 — 4 → 5).
#   종전 비교 시험은 "스키마 숫자 말고는 같은 동작"을 보므로 sandbox 사본에서만 바꾼다(fixture 파일은 그대로).
#   바꿀 줄 `STATE_SCHEMA=4` 이 정확히 한 번 있어야 하고, 바꾼 뒤 `STATE_SCHEMA=5` 가 정확히 한 번 있어야 한다.
legacy_schema_bump() { # <sandbox 안 state-lib.sh 사본>
  local n
  n=$(grep -cx 'STATE_SCHEMA=4' "$1" || true)
  [ "$n" = "1" ] || { echo "  [dbg] STATE_SCHEMA=4 lines=$n in $1"; fail legacy-schema-line-not-found; }
  awk '$0 == "STATE_SCHEMA=4" { print "STATE_SCHEMA=5"; next } { print }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
  n=$(grep -cx 'STATE_SCHEMA=5' "$1" || true)
  [ "$n" = "1" ] || fail legacy-schema-line-not-patched
}
# 종전 훅 사본에 "의도한 문구 바꿈"을 건다(sandbox 사본에서만 — fixture 파일은 그대로). 줄 하나를 글 하나(개행으로 여러 줄도)로 바꾼다.
#   바꿀 옛 줄이 정확히 한 번 있어야 하고, 바꾼 뒤 새 글의 줄 하나하나가 정확히 한 번 있어야 한다.
legacy_line_swap() { # <sandbox 사본> <옛 줄> <새 글>
  local f="$1" old="$2" new="$3" n line
  n=$(grep -cxF -- "$old" "$f" || true)
  [ "$n" = "1" ] || { echo "  [dbg] 옛 줄 lines=$n in $f: $old"; fail legacy-wording-line-not-found; }
  _O="$old" _N="$new" awk '$0 == ENVIRON["_O"] { print ENVIRON["_N"]; next } { print }' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
  while IFS= read -r line; do
    n=$(grep -cxF -- "$line" "$f" || true)
    [ "$n" = "1" ] || { echo "  [dbg] 새 줄 lines=$n in $f: $line"; fail legacy-wording-line-not-patched; }
  done <<< "$new"
}
# review 방식(설계 docs/plans/2026-12-19/review-with-user/design.md 9절)이 auto · lazy 출력에서 의도해서 바꾼 안내 문구 —
#   방식 고르기 2택 → 3택 · 명령 목록 · 유효 모드 목록. 그 디렉토리에 있는 gate-guard.sh · session-mode-guard.sh 에 건다
#   (종전 비교 시험은 이 바꿈 말고는 바이트까지 같은 출력을 본다).
legacy_review_wording() { # <sandbox 안 종전 사본 디렉토리>
  local d="$1"
  if [ -f "$d/gate-guard.sh" ]; then
    legacy_line_swap "$d/gate-guard.sh" \
      '  → ③ 자율성 2택(auto/lazy)을 물어 기록 → ④ 이 도구 호출 재시도.' \
      '  → ③ 자율성 3택(auto/lazy/review)을 물어 기록 → ④ 이 도구 호출 재시도.'
    legacy_line_swap "$d/gate-guard.sh" \
      '[gate-guard] 자율성 미선택(MODE=UNSET). 사용자에게 2택을 물어(AskUserQuestion 권장) 아래 명령으로 기록 후 재시도:' \
      '[gate-guard] 자율성 미선택(MODE=UNSET). 사용자에게 3택을 물어(AskUserQuestion 권장) 아래 명령으로 기록 후 재시도:'
    legacy_line_swap "$d/gate-guard.sh" \
      '      bash ~/.claude/hooks/set-state.sh mode <auto|lazy> .claude/lazymode/$SESSION_ID' \
      '      bash ~/.claude/hooks/set-state.sh mode <auto|lazy|review> .claude/lazymode/$SESSION_ID'
    legacy_line_swap "$d/gate-guard.sh" \
      '  • lazy — 매 diff 사용자 이해 게이트(주관식→판정 워커) — 학습·OSS 기여용. (implementation-lazymode.md)' \
      '  • lazy — 매 diff 사용자 이해 게이트(주관식→판정 워커) — 학습·OSS 기여용. (implementation-lazymode.md)
  • review — auto 처럼 자율 실행하되 task 를 닫을 때마다 그 변경을 사용자와 함께 읽고 통과해야 다음 L1 — PR 리뷰와 같은 페이지 + 대화. (review-with-user.md)'
    legacy_line_swap "$d/gate-guard.sh" \
      "      echo \"[gate-guard] 상태파일은 훅 소유(state-lib) — Claude 직접 편집(Edit/Write) 금지. 상태 기록은 사용자 답변 후 'bash ~/.claude/hooks/set-state.sh <명령> .claude/lazymode/\$SESSION_ID' 가 유일한 경로입니다(spec-approved | mode <auto|lazy> | emergency | debt-clear | gate-pass).\" >&2" \
      "      echo \"[gate-guard] 상태파일은 훅 소유(state-lib) — Claude 직접 편집(Edit/Write) 금지. 상태 기록은 사용자 답변 후 'bash ~/.claude/hooks/set-state.sh <명령> .claude/lazymode/\$SESSION_ID' 가 유일한 경로입니다(spec-approved | mode <auto|lazy|review> | emergency | debt-clear | gate-pass | review-pass <task>).\" >&2"
    legacy_line_swap "$d/gate-guard.sh" \
      "  echo \"[gate-guard] 예상 밖 MODE='\$MODE' (.claude/lazymode/\$SESSION_ID 확인). auto | lazy 중 하나를 set-state.sh 로 기록한 뒤 다시 시도하세요.\" >&2" \
      "  echo \"[gate-guard] 예상 밖 MODE='\$MODE' (.claude/lazymode/\$SESSION_ID 확인). auto | lazy | review 중 하나를 set-state.sh 로 기록한 뒤 다시 시도하세요.\" >&2"
  fi
  if [ -f "$d/session-mode-guard.sh" ]; then
    legacy_line_swap "$d/session-mode-guard.sh" \
      '  ② 자율성 2택 질문 — auto(합의 후 자율 실행, 기본 권장) / lazy(매 diff 이해 게이트 — 학습·OSS)' \
      '  ② 자율성 3택 질문 — auto(합의 후 자율 실행, 기본 권장) / lazy(매 diff 이해 게이트 — 학습·OSS) / review(task 마다 함께 읽기)'
  fi
}
write_sidecar() { # <turn> <ts> <body>
  printf '#turn=%s\n#ts=%s\n%s' "$1" "$2" "$3" > "$SIDECAR"
}
write_pending() { # <turn> <op> <cmd> — op별 파일 (phase-02 loop2: 복합 명령 교차 소모 방지)
  printf 'turn=%s\ncmd=%s\n' "$1" "$3" > "$STATE_DIR/$SID.pending-$2"
}

# 건너뜀 — 환경 때문에 그 사례를 시험할 수 없을 때(예: root 의 권한 실패 주입). 통과로 세지 않는다:
#   러너가 SKIP_TEST 표식을 보고 따로 세어 요약에 낸다(2026-11-22 리뷰 루프 2 T6 — 건너뜀 ≠ 통과).
skip_test() { echo "SKIP_TEST ${CURRENT_TEST:-unknown} $1"; exit 0; }   # <사유 — 공백 없는 낱말>

# assert — 실패 시 FAIL_ASSERT <test> <assert-id> 출력 후 종료
fail() { echo "FAIL_ASSERT ${CURRENT_TEST:-unknown} $1"; exit 1; }
assert_exit() { # <want> <assert-id>
  [ "$HOOK_EXIT" = "$1" ] || { echo "  [dbg] exit=$HOOK_EXIT stderr=$(printf '%s' "$HOOK_STDERR" | head -c 240)"; fail "$2"; }
}
assert_stderr_match() { # <ERE> <assert-id>
  printf '%s' "$HOOK_STDERR" | grep -qE "$1" || { echo "  [dbg] stderr=$(printf '%s' "$HOOK_STDERR" | head -c 240)"; fail "$2"; }
}
assert_stderr_no_match() { # <ERE> <assert-id>
  if printf '%s' "$HOOK_STDERR" | grep -qE "$1"; then echo "  [dbg] stderr=$(printf '%s' "$HOOK_STDERR" | head -c 240)"; fail "$2"; fi
}
assert_stdout_match() { # <ERE> <assert-id>
  printf '%s' "$HOOK_STDOUT" | grep -qE "$1" || { echo "  [dbg] stdout=$(printf '%s' "$HOOK_STDOUT" | head -c 240)"; fail "$2"; }
}
assert_stdout_no_match() { # <ERE> <assert-id>
  if printf '%s' "$HOOK_STDOUT" | grep -qE "$1"; then echo "  [dbg] stdout=$(printf '%s' "$HOOK_STDOUT" | head -c 240)"; fail "$2"; fi
}
assert_state() { # <key> <want> <assert-id>
  local got; got=$(grep -E "^$1=" "$STATE" 2>/dev/null | head -1 | cut -d= -f2- || true)
  [ "$got" = "$2" ] || { echo "  [dbg] $1='$got' want='$2'"; fail "$3"; }
}
assert_single_line() { # <key> <assert-id>
  local n; n=$(grep -cE "^$1=" "$STATE" 2>/dev/null || true)
  [ "$n" = "1" ] || { echo "  [dbg] $1 lines=$n"; fail "$2"; }
}
assert_file_contains() { # <file> <fixed-string> <assert-id>
  grep -qF -- "$2" "$1" 2>/dev/null || fail "$3"
}
assert_file_not_contains() { # <file> <fixed-string> <assert-id>
  if grep -qF -- "$2" "$1" 2>/dev/null; then fail "$3"; fi
}
