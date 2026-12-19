# review-mode.sh — 진행 방식 review: state-lib 새 함수 · gate-guard(Edit/Write · Bash) · set-state 명령별 계약 · 여러 훅이 함께 ·
#   지문 골든 · auto · lazy 무변경(종전 비교)
# 계약 정본: docs/plans/2026-12-19/review-with-user/requirement-spec.md(M1~M6 · 5절)
#            + 같은 폴더 design.md 2~4절(판정 차례 · 상태 꼴 · 명령 · 함수 rc) · 8.1절(시험 목록 rv_*) · 9절(종전 비교).
# 설계: blind 테스트 워커(구현 미열람 — 설계 문서에서 출발). 출력 글자 전체를 고정하지 않고 핵심 낱말 · task · 경로 · rc · 상태 줄을 본다.
#   잡은 낱말(구현이 설계 3.4 · 3.5 · 3.6 · 3.7절 문구를 쓰면 모두 들어 있다):
#     gate 대기 `[gate-guard] review` · `함께 읽지 않았다` · `review-pass` / 열림 줄 없음 `열림 줄이 하나도 없다`
#     / log 파일 없음 `log 파일이 없다` · `되돌아가` · `새 작업 폴더에 log.md` / 표지 없음 `요구 대조 표가 없다` · `templates/log.md`
#     / 판정 불가 `판정할 수 없다` · (칸 탭) `탭 · 제어 문자`
#     set-state `review 방식이 아님` · `아직 끝나지 않음`(표에 없는 task 는 `표에 없` 도 받는다) · `함께 읽기 통과 기록(<task>)` · `남은 대기: 없음`
#     · task-switch ①`판정할 수 없다` ②`되돌아가`+`새 작업 폴더에 log.md` / `요구 대조 절` ③`함께 읽기 대기` · task-close ②(log 없음) `clear`
#     · emergency `새 작업 폴더에 log.md 를 Write 한 뒤` · tasks `함께 읽기 대기: T01` · `함께 읽기: 열림 줄 없음` · `함께 읽기 판정 불가: `
#     · `log 파일 없음` · `요구 대조 표지 없음`
#     Bash 워커 차단 `review-pass` / 메인 승인 창 `"ask"` · `함께 읽기 통과 기록`
#     reinject `[게이트] MODE=review` · `review-pass` · `[리뷰] 함께 읽기 대기 — T01` · `[리뷰] 열림 줄 없음` · `[리뷰] 함께 읽기 판정 불가`
#     편집 거부 `mode <auto|lazy|review>` · `review-pass <task>`
# 실패 판별: 지금(review 를 모르는) 훅에서는 MODE=review 상태가 격리된다 — 그래서 막힘(exit 2)만 보지 않고 늘 문구 낱말과
#   "격리되지 않았다(MODE 그대로 · .corrupt 없음)"를 함께 본다. 막지 않아야 하는 장면은 먼저 review 의 효과(막힘)를 보인 뒤 본다.
# 관례: sandbox_init 은 run.sh 러너가 각 테스트 앞에서 호출한다. bash 3.2 에서 돈다(연관 배열 · mapfile 없음).
# "종전" = 기준 커밋 RV_BASE_SHA(설계의 기준 SHA)의 훅 여섯 사본(hooks/tests/fixtures/legacy-0c61bc5/ — `git show <SHA>:hooks/<파일>` 그대로,
#   설계 시점 84e297b 와 hooks 무변경 확인). git 을 쓰지 않는다(배포 사본에서도 돈다). 의도해서 바뀌는 문구(설계 9절 목록)는
#   sandbox 사본에만 설계 3.5 · 3.7절 글자 그대로 바꿔 건다 — 바꿀 옛 글이 정확히 한 번, 바꾼 새 글이 정확히 한 번(rv_legacy_patch).
#   RV_LEGACY_UNPATCHED=1 은 비교 장치 확인용(옛 훅끼리 견줄 때 바꿈을 걸지 않는다 — 새 훅에서는 바꾼 문구가 어긋나 실패하므로 약해지지 않는다).

RV_BASE_SHA=0c61bc59c1c4163d7dfc0c82473879c068a26174
RV_LEGACY_SOURCE="$TESTS_DIR/fixtures/legacy-0c61bc5"
RV_TAB=$'\t'
RV_MARK='<!-- req-check:v1 -->'
RV_HEAD='| task | 원문 위치 | 요구 | 만든 곳 / 넘긴 곳 | 상태 |'
RV_SEP='|---|---|---|---|---|'
RV_L1="src/app.sh"

# ── 표 · 상태 셋업 ───────────────────────────────────────────────────────────────
rv_folder() { # <이름> → stdout: 작업 폴더(canonical) — 폴더를 만든다
  local f; f=$(realpath -m -- "$REPO/docs/plans/2026-12-19/$1"); mkdir -p "$f"; printf '%s' "$f"
}
rv_row() { printf '| %s | %s | %s | %s | %s |' "$1" "$2" "$3" "$4" "$5"; }   # <task> <원문> <요구> <만든 곳> <상태>
rv_log() { # <폴더> [줄...] → 앞 절 + 표지 + 머리 줄 + 구분 줄 + 줄 + 빈 줄 + 뒤 절
  local f=$1; shift
  { printf '%s\n' '# log' '' '## 요구 대조' '' "$RV_MARK" "$RV_HEAD" "$RV_SEP"
    [ "$#" -eq 0 ] || printf '%s\n' "$@"
    printf '%s\n' '' '## 리뷰 ledger' '' '- 없음'; } > "$f/log.md"
}
rv_log_lines() { local f=$1; shift; printf '%s\n' "$@" > "$f/log.md"; }   # <폴더> <줄...> — 글자 그대로
# 자주 쓰는 표 — 대기(T01 모두 닫음 + T02 열림) · 닫힌 것만(T01 모두 닫음) · 줄 없음 · 표지 없음 · 머리 줄 틀림 · task 칸 탭
rv_log_wait()   { rv_log "$1" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1 c1' 닫음)" "$(rv_row T01 '명세 2' '요구 b' 'src/app.sh:2 c1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"; }
rv_log_closed() { rv_log "$1" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1 c1' 닫음)" "$(rv_row T01 '명세 2' '요구 b' 'src/app.sh:2 c1' 닫음)"; }
rv_log_empty()  { rv_log "$1"; }
rv_log_nomark() { rv_log_lines "$1" '# log' '' "$RV_HEAD" "$RV_SEP" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"; }
rv_log_bad()    { rv_log_lines "$1" '# log' '' "$RV_MARK" '| task | 원문 위치 | 요구 | 만든 곳 | 상태 |' "$RV_SEP" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"; }
rv_log_tab()    { rv_log "$1" "$(rv_row "T0${RV_TAB}1" '명세 1' '요구 a' 'src/app.sh:1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"; }
# rv_log_wait · rv_log_closed 의 T01 지문(설계 2.4 · 3.8 재료 규칙을 이 시험이 따로 셈 — cksum)
rv_fp() { # <task> [재료 줄 `<원문>\t<요구>\t<만든 곳>` ...] → `<CRC>-<바이트 수>`
  local t=$1; shift
  { printf '%s\n' "$t"; [ "$#" -eq 0 ] || printf '%s\n' "$@"; } | LC_ALL=C cksum | awk '{ print $1 "-" $2 }'
}
rv_fp_t01() { rv_fp T01 "명세 1${RV_TAB}요구 a${RV_TAB}src/app.sh:1 c1" "명세 2${RV_TAB}요구 b${RV_TAB}src/app.sh:2 c1"; }
# 경우(설계 3.4 ①~⑤): undecidable(①) · nolog · nomark(②) · wait(③) · noopen(④ — T01 통과 · 열림 줄 없음) · pass(⑤ — T01 통과 + T02 열림)
rv_case_log() { # <경우> <폴더>
  case "$1" in
    undecidable) rv_log_bad "$2" ;;
    nolog)       rm -f "$2/log.md" ;;
    nomark)      rv_log_nomark "$2" ;;
    wait|pass)   rv_log_wait "$2" ;;
    noopen)      rv_log_closed "$2" ;;
    *) fail "rv-case-unknown-$1" ;;
  esac
}
rv_case_reviewed() { # <경우> <폴더> — noopen · pass 면 T01 통과 줄을 상태에 덧붙인다
  case "$1" in noopen|pass) rv_reviewed "$(rv_fp_t01)" "$2" ;; esac
}
rv_state() { # <MODE> <SPEC> <PENDING_GATE> <DEBT> <TASK_PATH|-> — 상태 파일 통째로
  { echo "SCHEMA=5"; echo "MODE=$1"; echo "SPEC=$2"; echo "PENDING_GATE=$3"; echo "DEBT=$4"
    if [ "$5" != "-" ]; then echo "TASK_PATH=$5"; fi; } > "$STATE"
}
rv_parked()   { printf 'PARKED=%s %s %s %s\n' "$1" "$2" "$3" "$4" >> "$STATE"; }   # <SPEC> <MODE> <PENDING> <경로>
rv_reviewed() { printf 'REVIEWED=%s %s\n' "$1" "$2" >> "$STATE"; }                 # <지문> <폴더>
rv_clear_state_dir() { find "$STATE_DIR" -mindepth 1 -delete 2>/dev/null || true; }

# ── 실행 ──────────────────────────────────────────────────────────────────────
# RV_HOOKS = 부를 훅 디렉토리(기본 새 훅 — 종전 비교 때만 sandbox 사본).
rv_run() { # <훅 파일 이름> <stdin json> → HOOK_EXIT · HOOK_STDOUT · HOOK_STDERR (+ $SANDBOX/rv.out · rv.err)
  set +e
  printf '%s' "$2" | (cd "$REPO" && env HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    XDG_CONFIG_HOME="$XDG_DIR" bash "${RV_HOOKS:-$HOOKS_DIR}/$1") > "$SANDBOX/rv.out" 2> "$SANDBOX/rv.err"
  HOOK_EXIT=$?
  set -e
  HOOK_STDOUT=$(cat "$SANDBOX/rv.out"); HOOK_STDERR=$(cat "$SANDBOX/rv.err")
}
rv_ss() { # <set-state 인자...> → HOOK_EXIT · HOOK_STDOUT · HOOK_STDERR (cwd = REPO, 상태 경로는 부르는 쪽이 인자로)
  set +e
  (cd "$REPO" && env HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "${RV_HOOKS:-$HOOKS_DIR}/set-state.sh" "$@") > "$SANDBOX/rv.out" 2> "$SANDBOX/rv.err" < /dev/null
  HOOK_EXIT=$?
  set -e
  HOOK_STDOUT=$(cat "$SANDBOX/rv.out"); HOOK_STDERR=$(cat "$SANDBOX/rv.err")
}
rv_json() { # <event> <tool> <file_path> [agent_id — 비면 메인]
  jq -cn --arg e "$1" --arg t "$2" --arg f "$3" --arg a "${4:-}" --arg s "$SID" --arg c "$REPO" '
    {session_id:$s, cwd:$c, hook_event_name:$e, tool_name:$t, tool_input:{file_path:$f, content:"x"}}
    + (if $a == "" then {} else {agent_id:$a, agent_type:"general-purpose"} end)'
}
rv_bash_json() { # <command> [agent_id]
  jq -cn --arg cmd "$1" --arg a "${2:-}" --arg s "$SID" --arg c "$REPO" '
    {session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$cmd}}
    + (if $a == "" then {} else {agent_id:$a, agent_type:"general-purpose"} end)'
}
rv_l1()       { rv_run gate-guard.sh "$(rv_json PreToolUse Write "$REPO/$RV_L1" "${1:-}")"; }     # [agent]
rv_write()    { rv_run gate-guard.sh "$(rv_json PreToolUse Write "$1" "${2:-}")"; }              # <file> [agent]
rv_reinject() { rv_run reinject-mode.sh "$(json_prompt '다음 할 일')"; }
rv_register_write() { rv_run task-mode-guard.sh "$(rv_json PostToolUse Write "$1/log.md")"; }  # <폴더> — 메인이 그 폴더 log.md 를 Write 한 뒤
rv_clear() { rv_run session-mode-guard.sh "$(jq -cn --arg c "$REPO" --arg s "$SID" '{hook_event_name:"SessionStart", session_id:$s, cwd:$c, source:"clear"}')"; }
rv_bash() { rv_run gate-guard.sh "$(rv_bash_json "$1" "${2:-}")"; }                             # <command> [agent]
# state-lib 함수 하나를 따로 셸에서 부른다 → RV_RC · RV_OUT. source 실패 · 함수 없음은 rc 98 · 97 로 갈라 바로 실패.
rv_lib() { # <함수> [인자...]
  set +e
  RV_OUT=$(env HOME="$HOME_DIR" bash -c '. "$1" 2>/dev/null || exit 98; declare -F "$2" >/dev/null 2>&1 || exit 97; f=$2; shift 2; "$f" "$@"' \
    _ "$HOOKS_DIR/state-lib.sh" "$@" 2> "$SANDBOX/rvlib.err")
  RV_RC=$?
  set -e
  [ "$RV_RC" != 98 ] || fail state-lib-source
  [ "$RV_RC" != 97 ] || { echo "  [dbg] state-lib 에 함수 없음: $1"; fail "state-lib-missing-$1"; }
}
rv_ensure_valid() { # → RV_EV = "<rc> <STATE_QUARANTINED>"
  RV_EV=$(env HOME="$HOME_DIR" bash -c '. "$1" 2>/dev/null || exit 98; r=0; state_ensure_valid "$2" || r=$?; printf "%s %s" "$r" "${STATE_QUARANTINED:-x}"' \
    _ "$HOOKS_DIR/state-lib.sh" "$STATE" 2>/dev/null) || true
}
rv_wait() { rv_lib state_review_waiting "$STATE" "$1"; }   # <폴더>

# ── 단언 ────────────────────────────────────────────────────────────────────────
rv_dbg() {
  local o=${HOOK_STDOUT//$'\n'/\~} e=${HOOK_STDERR//$'\n'/\~}
  echo "  [dbg] exit=$HOOK_EXIT stdout=${o:0:240} stderr=${e:0:320}"
}
rv_lib_dbg() { echo "  [dbg] rc=$RV_RC out=$(printf '%s' "$RV_OUT" | tr '\n\t' '~^' | head -c 300) err=$(head -c 200 "$SANDBOX/rvlib.err" 2>/dev/null | tr '\n' '~')"; }
rv_exit()      { [ "$HOOK_EXIT" = "$1" ] || { rv_dbg; fail "$2"; }; }
rv_err_has()   { printf '%s' "$HOOK_STDERR" | grep -qF -- "$1" || { rv_dbg; echo "  [dbg] want-stderr=$1"; fail "$2"; }; }
rv_err_lacks() { if printf '%s' "$HOOK_STDERR" | grep -qF -- "$1"; then rv_dbg; echo "  [dbg] unwanted-stderr=$1"; fail "$2"; fi; }
rv_err_re()    { printf '%s' "$HOOK_STDERR" | grep -qE -- "$1" || { rv_dbg; echo "  [dbg] want-stderr-re=$1"; fail "$2"; }; }
rv_out_has()   { printf '%s' "$HOOK_STDOUT" | grep -qF -- "$1" || { rv_dbg; echo "  [dbg] want-stdout=$1"; fail "$2"; }; }
rv_out_lacks() { if printf '%s' "$HOOK_STDOUT" | grep -qF -- "$1"; then rv_dbg; echo "  [dbg] unwanted-stdout=$1"; fail "$2"; fi; }
rv_out_line()  { printf '%s\n' "$HOOK_STDOUT" | grep -qxF -- "$1" || { rv_dbg; echo "  [dbg] want-stdout-line=$1"; fail "$2"; }; }
rv_rc()        { [ "$RV_RC" = "$1" ] || { rv_lib_dbg; fail "$2"; }; }
rv_libout()    { [ "$RV_OUT" = "$1" ] || { rv_lib_dbg; echo "  [dbg] want-out=$(printf '%s' "$1" | tr '\n\t' '~^')"; fail "$2"; }; }
rv_state_dbg() { echo "  [dbg] state=$(tr '\n' '~' < "$STATE" 2>/dev/null | head -c 400)"; }
rv_line()      { grep -qxF -- "$1" "$STATE" 2>/dev/null || { rv_state_dbg; echo "  [dbg] want-line=$1"; fail "$2"; }; }
rv_no_line()   { if grep -qxF -- "$1" "$STATE" 2>/dev/null; then rv_state_dbg; fail "$2"; fi; }
rv_line_n()    { local n; n=$(grep -cxF -- "$1" "$STATE" 2>/dev/null || true); [ "$n" = "$2" ] || { rv_state_dbg; echo "  [dbg] line-count=$n want=$2"; fail "$3"; }; }
rv_no_key()    { if grep -q "^$1=" "$STATE" 2>/dev/null; then rv_state_dbg; fail "$2"; fi; }
rv_snap()      { cp "$STATE" "$SANDBOX/rv.snap"; }
rv_same_state() { cmp -s "$STATE" "$SANDBOX/rv.snap" || { rv_state_dbg; echo "  [dbg] before=$(tr '\n' '~' < "$SANDBOX/rv.snap" | head -c 300)"; fail "$1"; }; }
rv_corrupt_n() { find "$STATE_DIR" -maxdepth 1 -name "$SID.corrupt-*" 2>/dev/null | wc -l | tr -d ' '; }
rv_not_quarantined() { [ "$(rv_corrupt_n)" = 0 ] || { rv_state_dbg; fail "$1-quarantined"; }; }
rv_mode() { assert_state MODE "$1" "$2"; }
# gate-guard 막힘의 꼴(설계 3.5절 문구의 핵심 낱말). 모두 exit 2 · 격리 없음 · MODE=review 그대로를 함께 본다.
rv_block_common() { rv_exit 2 "$1-exit2"; rv_err_has '[gate-guard] review' "$1-review-word"; rv_not_quarantined "$1"; rv_mode review "$1-mode-kept"; }
rv_assert_wait_block() { # <task> <폴더> <id>
  rv_block_common "$3"
  rv_err_has '함께 읽지 않았다' "$3-wait-word"
  rv_err_has "$1" "$3-task"
  rv_err_has "$2/log.md" "$3-log-path"
  rv_err_has 'review-pass' "$3-howto-pass"
  rv_err_lacks '열림 줄이 하나도 없다' "$3-not-noopen-word"
}
rv_assert_noopen_block() { # <id>
  rv_block_common "$1"
  rv_err_has '열림 줄이 하나도 없다' "$1-noopen-word"
  rv_err_lacks '함께 읽지 않았다' "$1-not-wait-word"
}
rv_assert_nolog_block() { # <폴더> <id>
  rv_block_common "$2"
  rv_err_has 'log 파일이 없다' "$2-nolog-word"
  rv_err_has "$1/log.md" "$2-log-path"
  rv_err_has '되돌아가' "$2-way-back"
  rv_err_has '새 작업 폴더에 log.md' "$2-way-new"
}
rv_assert_nomark_block() { # <id>
  rv_block_common "$1"
  rv_err_has '요구 대조 표가 없다' "$1-nomark-word"
  rv_err_has 'templates/log.md' "$1-template"
}
rv_assert_undecidable_block() { rv_block_common "$1"; rv_err_has '판정할 수 없다' "$1-undecidable-word"; }   # <id>
rv_assert_pass() { rv_exit 0 "$1-exit0"; rv_not_quarantined "$1"; }   # <id> — gate 통과

# 지금 작업 review(SPEC=1) + 경우 하나를 세운다 → 폴더는 RV_A
rv_review_case() { # <경우> [폴더 이름]
  RV_A=$(rv_folder "${2:-a}")
  rv_case_log "$1" "$RV_A"
  rv_state review 1 0 0 "$RV_A"
  rv_case_reviewed "$1" "$RV_A"
}

# ═════════════════════════════════ 상태 · lib (설계 3.1 · 3.2 · 3.8) ═════════════════════════════════

test_rv_01_review_mode_and_parked_review_line_are_not_corrupt() { # [M1 · 3.1] MODE=review · 보관 줄 review 는 유효(격리 없음) — Review · reviews · reviewx 는 격리
  local a; a=$(rv_folder a)
  rv_state review 1 0 0 "$a"
  rv_ensure_valid; [ "$RV_EV" = "0 0" ] || { echo "  [dbg] ev=$RV_EV"; rv_state_dbg; fail rv01-mode-review-valid; }
  rv_line 'MODE=review' rv01-mode-review-kept
  rv_state auto 1 0 0 "$a"; rv_parked 1 review 0 /p/b
  rv_ensure_valid; [ "$RV_EV" = "0 0" ] || { echo "  [dbg] ev=$RV_EV"; fail rv01-parked-review-valid; }
  rv_line 'PARKED=1 review 0 /p/b' rv01-parked-review-kept
  local bad
  for bad in Review reviews; do
    rv_state "$bad" 1 0 0 "$a"
    rv_ensure_valid; [ "$RV_EV" = "0 1" ] || { echo "  [dbg] $bad ev=$RV_EV"; fail "rv01-control-$bad-quarantined"; }
  done
  rv_state auto 1 0 0 "$a"; rv_parked 1 reviewx 0 /p/b
  rv_ensure_valid; [ "$RV_EV" = "0 1" ] || { echo "  [dbg] reviewx ev=$RV_EV"; fail rv01-control-parked-reviewx-quarantined; }
}

test_rv_02_reviewed_line_survives_task_ops_and_goes_with_quarantine() { # [2.3 · 3.2] REVIEWED 줄은 등록 · 전환 · state_set · 지우기 · clear 를 거쳐 남고, 격리 뒤엔 없다(DEBT=1 은 옮겨진다)
  local a b; a=$(rv_folder a); b=$(rv_folder b)
  rv_state review 1 0 0 "$a"; rv_reviewed 123-45 "$a"
  rv_lib state_task_register "$STATE" "$b"; rv_rc 0 rv02-register-rc
  rv_line "REVIEWED=123-45 $a" rv02-after-register
  rv_line "PARKED=1 review 0 $a" rv02-register-parks-review   # M1: 보관 줄에 review
  rv_lib state_task_switch "$STATE" "$a"; rv_rc 0 rv02-switch-rc
  rv_line "REVIEWED=123-45 $a" rv02-after-switch
  rv_mode review rv02-switch-back-mode
  rv_lib state_set "$STATE" DEBT 1; rv_rc 0 rv02-set-rc
  rv_line "REVIEWED=123-45 $a" rv02-after-set
  rv_lib state_task_close "$STATE" "$b"; rv_rc 0 rv02-close-rc
  rv_line "REVIEWED=123-45 $a" rv02-after-close
  rv_lib state_task_reset_all "$STATE"; rv_rc 0 rv02-clear-rc
  rv_line "REVIEWED=123-45 $a" rv02-after-clear
  echo "MODE=auto" >> "$STATE"     # 알려진 키 중복 = 손상
  rv_ensure_valid; [ "$RV_EV" = "0 1" ] || { echo "  [dbg] ev=$RV_EV"; fail rv02-quarantined; }
  rv_no_line "REVIEWED=123-45 $a" rv02-gone-after-quarantine
  rv_line 'DEBT=1' rv02-debt-carried
}

test_rv_03_review_rows_cells_and_undecidable_cases() { # [D-09 · 3.8 state_review_rows] 칸 글자(\| 그대로 · 앞뒤 공백 탭 CR 뗌) · rc 1(칸 안 탭 · 제어 문자) · rc 2 · rc 3
  local a b c want T=$RV_TAB
  a=$(rv_folder a)
  rv_log "$a" \
    "$(rv_row T01 '명세 1' '요구 a' 'hooks/a.sh:3' 닫음)" \
    "|   T01${T} |  명세 2${T}|   요구 \\| b   | ${T}hooks/b.sh:4 abc | 열림 |" \
    "$(rv_row T02 '명세 3' '요구 c' '' 열림)" \
    "$(rv_row T03 '명세 4' '요구 d' 'x.sh:1' 닫음)"$'\r'
  rv_lib state_review_rows "$a/log.md"
  rv_rc 0 rv03-rows-rc0
  want=$(printf '%s\n' "T01${T}닫음${T}명세 1${T}요구 a${T}hooks/a.sh:3" "T01${T}열림${T}명세 2${T}요구 \\| b${T}hooks/b.sh:4 abc" \
    "T02${T}열림${T}명세 3${T}요구 c${T}" "T03${T}닫음${T}명세 4${T}요구 d${T}x.sh:1")
  rv_libout "$want" rv03-rows-cells
  # 표가 파일 끝(끝 개행 없음)에서 끝난다
  b=$(rv_folder b)
  printf '%s\n%s\n%s\n%s\n%s' '# log' "$RV_MARK" "$RV_HEAD" "$RV_SEP" "$(rv_row T09 '명세 9' '요구 z' 'z.sh:9' 닫음)" > "$b/log.md"
  rv_lib state_review_rows "$b/log.md"; rv_rc 0 rv03-eof-rc0
  rv_libout "T09${T}닫음${T}명세 9${T}요구 z${T}z.sh:9" rv03-eof-row
  # 판정 불가(rc 1 · 까닭 한 줄) — 파서는 받는 칸 안 탭(task 칸)도 review 는 막는다
  c=$(rv_folder c)
  rv_log "$c" "$(rv_row "T0${T}1" '명세 1' '요구 a' 'a.sh:1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"
  rv_lib state_reqcheck_scan "$c/log.md"; rv_rc 0 rv03-parser-accepts-task-tab
  rv_lib state_review_rows "$c/log.md"; rv_rc 1 rv03-task-tab-rc1
  [ -n "$RV_OUT" ] || { rv_lib_dbg; fail rv03-task-tab-reason; }
  local name row
  for name in req-tab made-mid-cr src-0x01 made-0x7f; do
    case "$name" in
      req-tab)     row="$(rv_row T01 '명세 1' "요구${T}x" 'a.sh:1' 닫음)" ;;
      made-mid-cr) row="$(rv_row T01 '명세 1' '요구 a' "a.sh:1"$'\r'"x" 닫음)" ;;
      src-0x01)    row="$(rv_row T01 "명세"$'\001'"1" '요구 a' 'a.sh:1' 닫음)" ;;
      made-0x7f)   row="$(rv_row T01 '명세 1' '요구 a' "a.sh:1"$'\177' 닫음)" ;;
    esac
    rv_log "$c" "$row" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"
    rv_lib state_review_rows "$c/log.md"; rv_rc 1 "rv03-$name-rc1"
    [ -n "$RV_OUT" ] || { rv_lib_dbg; fail "rv03-$name-reason"; }
  done
  # NUL — [구현 검증](설계 3.8 · 15절): 막는 쪽(판정 불가)으로 본다
  printf '%s\n%s\n%s\n| T01 | 명세\0x | 요구 a | a.sh:1 | 닫음 |\n| T02 | 명세 3 | 요구 c | | 열림 |\n' "$RV_MARK" "$RV_HEAD" "$RV_SEP" > "$c/log.md"
  rv_lib state_review_rows "$c/log.md"; rv_rc 1 rv03-nul-rc1
  # log 파일 없음 rc 3 · 표지 없음 rc 2
  rm -f "$c/log.md"
  rv_lib state_review_rows "$c/log.md"; rv_rc 3 rv03-nolog-rc3
  rv_log_nomark "$c"
  rv_lib state_review_rows "$c/log.md"; rv_rc 2 rv03-nomark-rc2
}

test_rv_04_review_waiting_rc_contract() { # [D-01 · D-04 · 3.8 state_review_waiting] rc 4 대기 · 0 통과 · 2 표지 없음 · 3 log 없음 · 5 열림 줄 없음 · 1 판정 불가 · 대기가 열림 줄 없음보다 앞선다
  local a T=$RV_TAB fp; a=$(rv_folder a)
  rv_state review 1 0 0 "$a"
  rv_log_wait "$a"
  rv_wait "$a"; rv_rc 4 rv04-wait-rc4; rv_libout T01 rv04-wait-out
  # 대기 task 가 둘이면 처음 나온 차례
  rv_log "$a" "$(rv_row T02 '명세 3' '요구 c' 'b.sh:1' 닫음)" "$(rv_row T01 '명세 1' '요구 a' 'a.sh:1' 닫음)" "$(rv_row T03 '명세 9' '요구 z' '' 열림)"
  rv_wait "$a"; rv_rc 4 rv04-wait2-rc4; rv_libout "$(printf 'T02\nT01')" rv04-wait2-order
  # 통과 줄(같은 지문 · 같은 폴더) → rc 0 · stdout 없음
  rv_log_wait "$a"; fp=$(rv_fp_t01)
  rv_state review 1 0 0 "$a"; rv_reviewed "$fp" "$a"
  rv_wait "$a"; rv_rc 0 rv04-pass-rc0; rv_libout "" rv04-pass-empty
  # 다른 폴더의 같은 지문 · 끝 공백이 붙은 줄은 통과로 세지 않는다(막는 쪽)
  rv_state review 1 0 0 "$a"; rv_reviewed "$fp" "$a/other"; printf 'REVIEWED=%s %s \n' "$fp" "$a" >> "$STATE"
  rv_wait "$a"; rv_rc 4 rv04-other-folder-rc4
  # 표지 없음 rc 2(stdout 없음) · log 없음 rc 3(stdout = log 경로) · 줄 없는 표 rc 5 · 모두 통과한 표 rc 5
  rv_state review 1 0 0 "$a"
  rv_log_nomark "$a"; rv_wait "$a"; rv_rc 2 rv04-nomark-rc2; rv_libout "" rv04-nomark-empty
  rm -f "$a/log.md"; rv_wait "$a"; rv_rc 3 rv04-nolog-rc3; rv_libout "$a/log.md" rv04-nolog-path
  rv_log_empty "$a"; rv_wait "$a"; rv_rc 5 rv04-empty-table-rc5; rv_libout "" rv04-empty-table-empty
  rv_log_closed "$a"; rv_reviewed "$fp" "$a"; rv_wait "$a"; rv_rc 5 rv04-all-passed-rc5; rv_libout "" rv04-all-passed-empty
  # 꼴 틀림 · 심링크 log · 칸 안 탭 → rc 1
  rv_state review 1 0 0 "$a"
  rv_log_bad "$a"; rv_wait "$a"; rv_rc 1 rv04-bad-header-rc1
  [ -n "$RV_OUT" ] || { rv_lib_dbg; fail rv04-bad-header-reason; }
  rv_log_wait "$a"; mv "$a/log.md" "$a/real.md"; ln -s "$a/real.md" "$a/log.md"
  rv_wait "$a"; rv_rc 1 rv04-symlink-rc1
  rm -f "$a/log.md" "$a/real.md"
  rv_log_tab "$a"; rv_wait "$a"; rv_rc 1 rv04-tab-rc1
  # 마지막 task 를 닫은 순간(T01 통과 · T02 닫음 · 열림 없음) → 대기 rc 4(stdout T02)
  rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1 c1' 닫음)" "$(rv_row T01 '명세 2' '요구 b' 'src/app.sh:2 c1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' 'src/b.sh:1' 닫음)"
  rv_state review 1 0 0 "$a"; rv_reviewed "$fp" "$a"
  rv_wait "$a"; rv_rc 4 rv04-last-closed-rc4; rv_libout T02 rv04-last-closed-out
}

test_rv_05_fingerprint_follows_the_task_rows_only() { # [2.4 · 3.8] 지문 = 그 task 줄의 원문 · 요구 · 만든 곳(칸 앞뒤 공백 무시) — 다른 task 줄 · 상태 칸 · 공백은 영향 없음
  local a T=$RV_TAB fp1 fp3; a=$(rv_folder a)
  rv_fp5_log() { # <T01 1행 원문> <요구> <만든 곳> <T02 요구> <T03 만든 곳> [T01 1행 원본 줄 — 주면 그 줄 그대로]
    local r1; r1=${6:-$(rv_row T01 "$1" "$2" "$3" 닫음)}
    rv_log "$a" "$r1" "$(rv_row T01 '명세 2' '요구 b \| c' 'a.sh:2' 닫음)" "$(rv_row T02 '명세 3' "$4" '' 열림)" "$(rv_row T03 '명세 4' '요구 e' "$5" 닫음)"
  }
  fp1=$(rv_fp T01 "명세 1${T}요구 a${T}a.sh:1 abc" "명세 2${T}요구 b \\| c${T}a.sh:2")
  fp3=$(rv_fp T03 "명세 4${T}요구 e${T}b.sh:1")
  rv_state review 1 0 0 "$a"; rv_reviewed "$fp1" "$a"; rv_reviewed "$fp3" "$a"
  rv_fp5_log '명세 1' '요구 a' 'a.sh:1 abc' '요구 d' 'b.sh:1'
  rv_wait "$a"; rv_rc 0 rv05-same-table-passed        # \| 가 두 글자 그대로 재료에 든다(풀면 다른 지문 → rc 4)
  rv_fp5_log '명세 1' '요구 a' 'a.sh:1 abd' '요구 d' 'b.sh:1'
  rv_wait "$a"; rv_rc 4 rv05-made-changed-rc4; rv_libout T01 rv05-made-changed-out
  rv_fp5_log '명세 1x' '요구 a' 'a.sh:1 abc' '요구 d' 'b.sh:1'
  rv_wait "$a"; rv_rc 4 rv05-src-changed-rc4
  rv_fp5_log '명세 1' '요구 ax' 'a.sh:1 abc' '요구 d' 'b.sh:1'
  rv_wait "$a"; rv_rc 4 rv05-req-changed-rc4
  rv_fp5_log '명세 1' '요구 a' 'a.sh:1 abc' '요구 z' 'b.sh:1'
  rv_wait "$a"; rv_rc 0 rv05-other-open-task-row-changed-same
  rv_fp5_log '명세 1' '요구 a' 'a.sh:1 abc' '요구 d' 'b.sh:9'
  rv_wait "$a"; rv_rc 4 rv05-other-closed-task-changed-rc4; rv_libout T03 rv05-only-that-task-waits
  rv_fp5_log x x x '요구 d' 'b.sh:1' "|   T01 |  명세 1${T}| 요구 a |${T}a.sh:1 abc   |  닫음 |"
  rv_wait "$a"; rv_rc 0 rv05-cell-padding-same
  # 같은 표면 같은 값(두 번 불러도) — 함수 출력 그대로
  rv_lib state_review_fingerprint T01 "$(printf '명세 1\t요구 a\ta.sh:1 abc\n명세 2\t요구 b \\| c\ta.sh:2')"
  rv_rc 0 rv05-fp-rc0; rv_libout "$fp1" rv05-fp-value
}

test_rv_06_review_pass_function_contract() { # [3.8 state_review_pass] 기록 rc 0(끝 줄) · 같은 줄 rc 10 · TASK_PATH 다름 rc 2 · 개행/CR rc 4 · SCHEMA≠5 rc 6 — 무변경은 바이트 그대로
  local a sp; a=$(rv_folder a)
  rv_state review 1 0 0 "$a"
  rv_lib state_review_pass "$STATE" "$a" 111-22; rv_rc 0 rv06-record-rc0
  [ "$(tail -n 1 "$STATE")" = "REVIEWED=111-22 $a" ] || { rv_state_dbg; fail rv06-record-last-line; }
  rv_snap
  rv_lib state_review_pass "$STATE" "$a" 111-22; rv_rc 10 rv06-same-rc10
  rv_same_state rv06-same-unchanged; rv_line_n "REVIEWED=111-22 $a" 1 rv06-same-single
  rv_lib state_review_pass "$STATE" "$a/x" 111-22; rv_rc 2 rv06-other-taskpath-rc2; rv_same_state rv06-other-unchanged
  rv_lib state_review_pass "$STATE" "$a" "1"$'\n'"2"; rv_rc 4 rv06-fp-newline-rc4; rv_same_state rv06-fp-newline-unchanged
  rv_lib state_review_pass "$STATE" "$a"$'\r' 111-23; rv_rc 4 rv06-folder-cr-rc4; rv_same_state rv06-folder-cr-unchanged
  # 경로에 공백 — 둘째 칸부터 줄 끝까지
  sp=$(rv_folder 'a b')
  rv_state review 1 0 0 "$sp"
  rv_lib state_review_pass "$STATE" "$sp" 333-44; rv_rc 0 rv06-space-rc0
  rv_line "REVIEWED=333-44 $sp" rv06-space-line
  { echo "SCHEMA=4"; echo "MODE=review"; echo "SPEC=1"; echo "PENDING_GATE=0"; echo "DEBT=0"; echo "TASK_PATH=$a"; } > "$STATE"
  rv_snap
  rv_lib state_review_pass "$STATE" "$a" 111-22; rv_rc 6 rv06-schema-rc6; rv_same_state rv06-schema-unchanged
}

test_rv_07_rows_count_matches_parser_per_task() { # [3.8 · 15절] 파서가 센 task 별 줄 수 = state_review_rows 의 줄 수(칸 글자는 rv_03 · 지문은 rv_09 가 본다)
  local a T=$RV_TAB n
  a=$(rv_folder a)
  for n in 1 2 3; do
    case "$n" in
      1) rv_log_lines "$a" '# log' "$RV_MARK" '' "$RV_HEAD" '|:---|:---:|---:|---|---|' \
           "  $(rv_row T01 a b '' 열림)" "$(rv_row T01 'a \| x' b m 닫음)" "$(rv_row T02 a b — 열림)" "$(rv_row T02 a b m 닫음)" "$(rv_row T02 a b '?' 열림)" '' '끝' ;;
      2) rv_log_lines "$a" "$RV_MARK" "$RV_HEAD" "$RV_SEP" "$(rv_row 'task 1' a b - 열림)"$'\r' "$(rv_row 'task 1' a b c 닫음)   " \
           "$(rv_row T3 a b '' 열림)" "$(rv_row T3 a b '' 열림)" "$(rv_row T3 a b z 닫음)" ;;
      3) rv_log_lines "$a" "  $RV_MARK  " "  $RV_HEAD" "$RV_SEP" "$(rv_row X a b '' 열림)" '다음 글' "$(rv_row Y a b '' 열림)" ;;
    esac
    rv_lib state_reqcheck_scan "$a/log.md"; rv_rc 0 "rv07-$n-parser-rc0"
    local parser rows
    parser=$(printf '%s\n' "$RV_OUT" | awk -F '\t' '$1 == "OPEN" { print $2 "\t" $4 }' | LC_ALL=C sort)
    [ -n "$parser" ] || { rv_lib_dbg; fail "rv07-$n-parser-counts"; }
    rv_lib state_review_rows "$a/log.md"; rv_rc 0 "rv07-$n-rows-rc0"
    rows=$(printf '%s\n' "$RV_OUT" | awk -F '\t' 'NF { c[$1]++ } END { for (t in c) print t "\t" c[t] }' | LC_ALL=C sort)
    [ "$parser" = "$rows" ] || { echo "  [dbg] parser=$(printf '%s' "$parser" | tr '\n\t' '~^') rows=$(printf '%s' "$rows" | tr '\n\t' '~^')"; fail "rv07-$n-same-counts"; }
  done
}

test_rv_08_unreadable_log_is_undecidable_not_pass() { # [M3 fail-closed · 3.8] 읽을 수 없는 log → rows rc 1 · waiting rc 1
  [ "$(id -u)" != 0 ] || skip_test root-reads-anything
  local a; a=$(rv_folder a)
  rv_log_wait "$a"; rv_state review 1 0 0 "$a"
  chmod 000 "$a/log.md"
  rv_lib state_review_rows "$a/log.md"; rv_rc 1 rv08-rows-rc1
  rv_wait "$a"; rv_rc 1 rv08-waiting-rc1
  chmod 644 "$a/log.md"
}

test_rv_09_fingerprint_golden_value() { # [D-09 · 2.4 골든] T01 재료 110바이트 → 2725721981-110 — 골든 통과 줄로 rc 0, 만든 곳 40→41 이면 rc 4
  local a T=$RV_TAB
  # 고정 자료 자체 확인(설계 2.4의 손셈 값)
  [ "$(printf 'T01\nspec 2 V1\tfail if a line is missing \\| no page\ttools/x.py:10 abc1234\ndesign 5.4\trange check\ttools/x.py:40\n' | LC_ALL=C cksum | awk '{print $1 "-" $2}')" = 2725721981-110 ] || fail rv09-fixture-golden
  [ "$(printf 'T01\nspec 2 V1\tfail if a line is missing \\| no page\ttools/x.py:10 abc1234\ndesign 5.4\trange check\ttools/x.py:41\n' | LC_ALL=C cksum | awk '{print $1 "-" $2}')" = 2746194938-110 ] || fail rv09-fixture-41
  [ "$(printf 'T01\nspec 2 V1\tfail if a line is missing | no page\ttools/x.py:10 abc1234\ndesign 5.4\trange check\ttools/x.py:40\n' | LC_ALL=C cksum | awk '{print $1 "-" $2}')" = 2076856832-109 ] || fail rv09-fixture-unescaped
  a=$(rv_folder golden)
  # 설계 2.4 표(둘째 줄 둘째 칸 앞 공백 셋 · 넷째 칸 앞 탭 하나) + 열림 줄 하나(rc 0 이 되려면 열림 줄이 있어야 한다 — 3.8 rc 5)
  rv_log "$a" '| T01 | spec 2 V1 | fail if a line is missing \| no page | tools/x.py:10 abc1234 | 닫음 |' \
    "| T01 |   design 5.4 | range check |${T}tools/x.py:40 | 닫음 |" "$(rv_row T02 'spec 3' next '' 열림)"
  rv_lib state_review_rows "$a/log.md"; rv_rc 0 rv09-rows-rc0
  rv_libout "$(printf '%s\n' "T01${T}닫음${T}spec 2 V1${T}fail if a line is missing \\| no page${T}tools/x.py:10 abc1234" \
    "T01${T}닫음${T}design 5.4${T}range check${T}tools/x.py:40" "T02${T}열림${T}spec 3${T}next${T}")" rv09-rows-cells
  rv_state review 1 0 0 "$a"
  rv_wait "$a"; rv_rc 4 rv09-waiting-rc4; rv_libout T01 rv09-waiting-t01
  rv_lib state_review_fingerprint T01 "$(printf 'spec 2 V1\tfail if a line is missing \\| no page\ttools/x.py:10 abc1234\ndesign 5.4\trange check\ttools/x.py:40')"
  rv_rc 0 rv09-fp-rc0; rv_libout 2725721981-110 rv09-fp-golden
  rv_reviewed 2725721981-110 "$a"
  rv_wait "$a"; rv_rc 0 rv09-golden-line-passes
  rv_log "$a" '| T01 | spec 2 V1 | fail if a line is missing \| no page | tools/x.py:10 abc1234 | 닫음 |' \
    "| T01 |   design 5.4 | range check |${T}tools/x.py:41 | 닫음 |" "$(rv_row T02 'spec 3' next '' 열림)"
  rv_wait "$a"; rv_rc 4 rv09-41-waits; rv_libout T01 rv09-41-t01
}

# ═════════════════════════════════ gate-guard Edit/Write (설계 3.5) ═════════════════════════════════

test_rv_10_closed_task_without_pass_blocks_l1() { # [M3] review + T01 모두 닫음 + 통과 줄 없음 → L1 Write exit 2 · stderr 에 T01 과 log 경로
  rv_review_case wait
  rv_l1
  rv_assert_wait_block T01 "$RV_A" rv10
  rv_err_has '줄을 더하거나 빼거나 차례를 바꿔도 다시 읽는다' rv10-reread-wording
}

test_rv_11_review_pass_unblocks_l1() { # [M3] set-state review-pass T01 → 통과 줄(지문 = 그 task 줄) 기록 · 출력 · 그 뒤 L1 exit 0
  rv_review_case wait
  rv_ss review-pass T01 "$STATE"
  rv_exit 0 rv11-pass-exit0
  rv_out_has '함께 읽기 통과 기록(T01)' rv11-pass-out
  rv_out_has '남은 대기: 없음' rv11-pass-remaining
  rv_line "REVIEWED=$(rv_fp_t01) $RV_A" rv11-reviewed-line
  rv_l1; rv_assert_pass rv11-l1
}

test_rv_12_editing_cells_after_pass_needs_new_pass() { # [2.4] 통과 뒤 T01 만든 곳을 고치면 다시 막힘 → 다시 통과하면 풀림
  rv_review_case pass
  rv_l1; rv_assert_pass rv12-before
  rv_log "$RV_A" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1 c2' 닫음)" "$(rv_row T01 '명세 2' '요구 b' 'src/app.sh:2 c1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"
  rv_l1; rv_assert_wait_block T01 "$RV_A" rv12-after-edit
  rv_ss review-pass T01 "$STATE"; rv_exit 0 rv12-repass-exit0
  rv_l1; rv_assert_pass rv12-after-repass
}

test_rv_13_mixed_open_closed_task_is_not_finished() { # [2.2] T01 닫음 · 열림 섞임 → 아직 끝나지 않음 → exit 0
  local a; a=$(rv_folder a)
  rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1' 닫음)" "$(rv_row T01 '명세 2' '요구 b' '' 열림)"
  rv_state review 1 0 0 "$a"
  rv_l1; rv_assert_pass rv13
  rv_mode review rv13-mode
}

test_rv_14_no_marker_empty_table_and_missing_log_block() { # [2.2 · D-04] 표지 없음 · 줄 없는 표(열림 줄 없음) · log 파일 없음 → 각자의 문구로 exit 2
  rv_review_case nomark;  rv_l1; rv_assert_nomark_block rv14-nomark
  rv_err_lacks '열림 줄이 하나도 없다' rv14-nomark-not-noopen
  local b; b=$(rv_folder b); rv_log_empty "$b"; rv_state review 1 0 0 "$b"
  rv_l1; rv_assert_noopen_block rv14-empty-table
  rv_review_case nolog c; rv_l1; rv_assert_nolog_block "$RV_A" rv14-nolog
}

test_rv_14b_no_open_row_blocks_and_new_open_row_unblocks() { # [D-01] T01 모두 닫음 · 통과 · 다른 줄 없음 → 열림 줄 없음 exit 2 · T02 열림 한 줄 더하면 exit 0
  rv_review_case noopen
  rv_l1; rv_assert_noopen_block rv14b-noopen
  rv_log_wait "$RV_A"
  rv_l1; rv_assert_pass rv14b-after-open-row
}

test_rv_14c_waiting_message_wins_over_no_open_row() { # [2.2 차례] 마지막 task 를 닫은 순간(대기 + 열림 줄 없음) → 대기 문구
  local a; a=$(rv_folder a); rv_log_closed "$a"; rv_state review 1 0 0 "$a"
  rv_l1; rv_assert_wait_block T01 "$a" rv14c
}

test_rv_15_review_blocks_what_reqcheck_lets_through() { # [3.5 판정 불가] 꼴 틀림 + DEBT=1(요구 대조는 알림만) → review exit 2 · 칸 탭(파서는 받음) + DEBT=0 → review exit 2(탭 · 제어 문자)
  local a; a=$(rv_folder a)
  rv_log_bad "$a"; rv_state review 1 0 1 "$a"
  rv_l1; rv_assert_undecidable_block rv15-debt-bad-header
  local b; b=$(rv_folder b)
  rv_log_tab "$b"; rv_state review 1 0 0 "$b"
  rv_l1; rv_assert_undecidable_block rv15-tab
  rv_err_has '탭 · 제어 문자' rv15-tab-reason
  rv_err_lacks '[gate-guard] 요구 대조' rv15-tab-not-reqcheck
}

test_rv_16_worker_l1_is_blocked_too() { # [M3 메인 · 워커] 워커(agent_id)의 L1 Write 도 대기 · 열림 줄 없음에서 exit 2
  rv_review_case wait
  rv_l1 worker-1; rv_assert_wait_block T01 "$RV_A" rv16-wait
  rv_review_case noopen b
  rv_l1 worker-1; rv_assert_noopen_block rv16-noopen
}

test_rv_17_l0_writes_pass_while_waiting() { # [2.6 · 5.5] 대기 중에도 L0(log.md · 작업 폴더 review/T01/data/c1.json) 쓰기는 통과 · 상태 무변경
  rv_review_case wait
  rv_l1; rv_assert_wait_block T01 "$RV_A" rv17-precondition
  rv_snap
  rv_write "$RV_A/log.md"; rv_exit 0 rv17-log-md
  rv_write "$RV_A/review/T01/data/c1.json"; rv_exit 0 rv17-page-data
  rv_same_state rv17-state-unchanged
}

test_rv_18_posttooluse_in_review_sets_nothing() { # [3.3] PostToolUse(review) → exit 0 · 상태 바이트 그대로(PENDING_GATE 0)
  rv_review_case pass
  rv_snap
  rv_run gate-guard.sh "$(rv_json PostToolUse Write "$REPO/$RV_L1")"
  rv_exit 0 rv18-exit0
  rv_same_state rv18-state-unchanged
  rv_line 'PENDING_GATE=0' rv18-pending0
}

test_rv_19_plain_bash_passes_while_waiting() { # [2.7] 대기 중 Bash 명령(쓰기 꼴 아님) → exit 0 · 상태 그대로 · L1 은 여전히 막힘
  rv_review_case wait
  rv_snap
  rv_bash 'ls src'; rv_exit 0 rv19-bash-exit0
  rv_same_state rv19-state-unchanged
  rv_l1; rv_assert_wait_block T01 "$RV_A" rv19-l1-still-blocked
}

test_rv_19a_normal_flow_is_not_wrongly_blocked() { # [2.2a] ① T1 하나: 열림 통과 → 닫음 대기 → 통과 뒤 열림 줄 없음, 마감 문서(L0)는 통과 · ② 넘긴 줄(열림)이 있으면 지나간다(한계)
  local a; a=$(rv_folder a)
  rv_log "$a" "$(rv_row T1 '명세 1' '요구 a' '' 열림)"; rv_state review 1 0 0 "$a"
  rv_l1; rv_assert_pass rv19a-open
  rv_log "$a" "$(rv_row T1 '명세 1' '요구 a' 'src/app.sh:1 c1' 닫음)"
  rv_l1; rv_assert_wait_block T1 "$a" rv19a-closed
  rv_ss review-pass T1 "$STATE"; rv_exit 0 rv19a-pass-exit0
  rv_l1; rv_assert_noopen_block rv19a-after-pass
  mkdir -p "$REPO/docs/plans"
  rv_write "$REPO/docs/plans/NEXT.md"; rv_exit 0 rv19a-next-md
  rv_write "$a/log.md"; rv_exit 0 rv19a-log-summary
  rv_write "$REPO/docs/measurement-log.md"; rv_exit 0 rv19a-measurement-log
  local b; b=$(rv_folder b)
  rv_log "$b" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1 c1' 닫음)" "$(rv_row T03 '명세 9' 'T01 에서 넘김' '' 열림)"
  rv_state review 1 0 0 "$b"; rv_reviewed "$(rv_fp T01 "명세 1${RV_TAB}요구 a${RV_TAB}src/app.sh:1 c1")" "$b"
  rv_l1; rv_assert_pass rv19a-handed-over-open-row
}

test_rv_19b_reopen_to_fix_then_reread() { # [2.2a 마지막 확인] 모두 통과(열림 없음 → 막힘) → T01 한 줄 열림으로 → 통과 → 새 커밋으로 닫음 → 대기 → 통과 → 열림 줄 없음
  local a fp2; a=$(rv_folder a)
  rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1 c1' 닫음)" "$(rv_row T01 '명세 2' '요구 b' 'src/app.sh:2 c1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' 'src/b.sh:1 c2' 닫음)"
  fp2=$(rv_fp T02 "명세 3${RV_TAB}요구 c${RV_TAB}src/b.sh:1 c2")
  rv_state review 1 0 0 "$a"; rv_reviewed "$(rv_fp_t01)" "$a"; rv_reviewed "$fp2" "$a"
  rv_l1; rv_assert_noopen_block rv19b-all-passed
  rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1 c1' 열림)" "$(rv_row T01 '명세 2' '요구 b' 'src/app.sh:2 c1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' 'src/b.sh:1 c2' 닫음)"
  rv_l1; rv_assert_pass rv19b-reopened
  rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1 c3' 닫음)" "$(rv_row T01 '명세 2' '요구 b' 'src/app.sh:2 c1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' 'src/b.sh:1 c2' 닫음)"
  rv_l1; rv_assert_wait_block T01 "$a" rv19b-reclosed
  rv_ss review-pass T01 "$STATE"; rv_exit 0 rv19b-repass
  rv_l1; rv_assert_noopen_block rv19b-after-repass
}

test_rv_19c_review_without_task_path_blocks() { # [3.5] TASK_PATH 가 빈 review 상태 → exit 2(격리 아님)
  rv_state review 1 0 0 -
  rv_l1
  rv_exit 2 rv19c-exit2
  rv_not_quarantined rv19c
  rv_mode review rv19c-mode-kept
}

# ═════════════════════════════════ gate-guard Bash (설계 3.6) ═════════════════════════════════

test_rv_30_worker_cannot_record_review_pass_or_mode_review() { # [M3 워커 거부] 워커의 set-state review-pass · mode review · 리디렉션 낀 review-pass → exit 2 · 조회(tasks)는 통과
  rv_state auto 1 0 0 -
  local c
  for c in 'bash ~/.claude/hooks/set-state.sh review-pass T01' 'bash ~/.claude/hooks/set-state.sh mode review' \
           'bash ~/.claude/hooks/set-state.sh 2>&1 review-pass T01'; do
    rv_bash "$c" worker-1
    rv_exit 2 "rv30-blocked-$c"
    rv_err_has 'review-pass' "rv30-message-lists-review-pass-$c"
  done
  rv_bash 'bash ~/.claude/hooks/set-state.sh tasks' worker-1; rv_exit 0 rv30-worker-tasks-pass
}

rv_ask_reason() { printf '%s' "$HOOK_STDOUT" | jq -r 'select(.hookSpecificOutput.permissionDecision == "ask") | .hookSpecificOutput.permissionDecisionReason' 2>/dev/null || true; }
test_rv_31_main_review_pass_asks_user() { # [M3 · 사용자 답 11:02] 메인의 review-pass → 승인 창(ask) · 사유 "함께 읽기 통과 기록" · task-switch 와 함께면 지금 사유
  rv_state auto 1 0 0 -
  local reason
  rv_bash 'bash ~/.claude/hooks/set-state.sh review-pass T01'
  rv_exit 0 rv31-exit0
  reason=$(rv_ask_reason); [ -n "$reason" ] || { rv_dbg; fail rv31-ask; }
  printf '%s' "$reason" | grep -qF '함께 읽기 통과 기록' || { rv_dbg; fail rv31-reason-review-pass; }
  printf '%s' "$reason" | grep -qF 'set-state.sh review-pass T01' || { rv_dbg; fail rv31-reason-has-command; }
  rv_bash 'bash ~/.claude/hooks/set-state.sh review-pass T01; bash ~/.claude/hooks/set-state.sh task-switch /x'
  reason=$(rv_ask_reason); [ -n "$reason" ] || { rv_dbg; fail rv31-both-ask; }
  printf '%s' "$reason" | grep -qF '지금 작업을 바꾸는 명령' || { rv_dbg; fail rv31-both-keeps-switch-reason; }
}

test_rv_32_controls_without_review_pass_do_not_ask() { # [3.6 대조군] review-pass 는 묻지만, 메인 tasks · 이름 없는 gh pr review · 워커 tasks 는 묻지도 막지도 않는다
  rv_state auto 1 0 0 -
  rv_bash 'bash ~/.claude/hooks/set-state.sh review-pass T01'
  [ -n "$(rv_ask_reason)" ] || { rv_dbg; fail rv32-precondition-review-pass-asks; }
  rv_bash 'bash ~/.claude/hooks/set-state.sh tasks'; rv_exit 0 rv32-main-tasks-exit0; rv_out_lacks '"ask"' rv32-main-tasks-no-ask
  rv_bash 'gh pr review 5 --approve'; rv_exit 0 rv32-gh-exit0; rv_out_lacks '"ask"' rv32-gh-no-ask
  rv_bash 'bash ~/.claude/hooks/set-state.sh tasks' worker-1; rv_exit 0 rv32-worker-tasks-exit0
}

# ═════════════════════════════════ set-state (설계 3.4) ═════════════════════════════════

test_rv_20_review_pass_rejected_outside_review() { # [3.4] review-pass 는 auto · lazy 작업에서 거부(exit 2 · 상태 그대로) — review 면 기록
  local a m; a=$(rv_folder a); rv_log_wait "$a"
  for m in auto lazy; do
    rv_state "$m" 1 0 0 "$a"; rv_snap
    rv_ss review-pass T01 "$STATE"
    rv_exit 2 "rv20-$m-exit2"; rv_err_has 'review 방식이 아님' "rv20-$m-reason"; rv_same_state "rv20-$m-unchanged"
  done
  rv_state review 1 0 0 "$a"
  rv_ss review-pass T01 "$STATE"; rv_exit 0 rv20-review-records
}

test_rv_21_unfinished_or_unknown_task_rejected() { # [3.4] 표에 없는 task · 닫음이 아닌 task → 거부 · 상태 그대로 · 대기 목록(T01)을 보인다
  local a; a=$(rv_folder a)
  rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' 'src/app.sh:1 c1' 닫음)" "$(rv_row T01 '명세 2' '요구 b' 'src/app.sh:2 c1' 닫음)" \
    "$(rv_row T02 '명세 3' '요구 c' 'x.sh:1' 닫음)" "$(rv_row T02 '명세 4' '요구 d' '' 열림)"
  rv_state review 1 0 0 "$a"; rv_snap
  rv_ss review-pass T02 "$STATE"
  rv_exit 2 rv21-open-task-exit2; rv_err_has '아직 끝나지 않음' rv21-open-task-reason; rv_err_has 'T01' rv21-shows-waiting; rv_same_state rv21-open-unchanged
  rv_ss review-pass T09 "$STATE"
  rv_exit 2 rv21-unknown-exit2; rv_err_re '아직 끝나지 않음|표에 없' rv21-unknown-reason; rv_same_state rv21-unknown-unchanged
  rv_ss review-pass T01 "$STATE"; rv_exit 0 rv21-finished-task-records
}

test_rv_22_same_task_twice_is_noop_success() { # [3.4] 같은 task 두 번 → 둘째는 무변경 성공 · 줄 하나
  rv_review_case wait
  rv_ss review-pass T01 "$STATE"; rv_exit 0 rv22-first
  rv_snap
  rv_ss review-pass T01 "$STATE"; rv_exit 0 rv22-second-exit0
  rv_same_state rv22-second-unchanged
  rv_line_n "REVIEWED=$(rv_fp_t01) $RV_A" 1 rv22-single-line
}

test_rv_23_task_argument_with_tab_newline_cr_rejected() { # [3.4] task 인자에 탭 · 개행 · CR → exit 2 · 상태 그대로
  rv_review_case wait; rv_snap
  local arg i=0
  for arg in "T0${RV_TAB}1" "T0"$'\n'"1" "T01"$'\r'; do   # 차례: 탭 · 개행 · CR
    i=$((i + 1))
    rv_ss review-pass "$arg" "$STATE"
    rv_exit 2 "rv23-exit2-arg$i"; rv_same_state "rv23-unchanged-arg$i"
  done
  rv_ss review-pass T01 "$STATE"; rv_exit 0 rv23-plain-arg-records
}

test_rv_24_mode_review_only_after_spec() { # [M1 · 3.4] mode review 는 SPEC=1 뒤에만(SPEC=0 거부 — auto · lazy 와 같다)
  local a; a=$(rv_folder a); rv_log_wait "$a"
  rv_state UNSET 0 0 0 "$a"; rv_snap
  rv_ss mode review "$STATE"; rv_exit 2 rv24-spec0-exit2; rv_same_state rv24-spec0-unchanged
  rv_ss spec-approved "$STATE"; rv_exit 0 rv24-spec-approved
  rv_ss mode review "$STATE"; rv_exit 0 rv24-mode-review-exit0
  rv_mode review rv24-mode-review-recorded
}

test_rv_25_task_argument_matching_is_bytewise_after_trim() { # [D-09 · 3.4] " T01 " → T01 로 기록 · T1 · t01 → 거부 · 표 칸의 앞뒤 공백 탭은 뗀다 · 공백만인 인자 → exit 2
  rv_review_case wait
  rv_ss review-pass " T01 " "$STATE"; rv_exit 0 rv25-padded-arg-exit0
  rv_line "REVIEWED=$(rv_fp_t01) $RV_A" rv25-padded-arg-line
  rv_review_case wait b; rv_snap
  local arg
  for arg in T1 t01; do
    rv_ss review-pass "$arg" "$STATE"; rv_exit 2 "rv25-$arg-exit2"; rv_err_re '표에 없|아직 끝나지 않음' "rv25-$arg-reason"; rv_same_state "rv25-$arg-unchanged"
  done
  rv_ss review-pass "   " "$STATE"; rv_exit 2 rv25-blank-exit2; rv_same_state rv25-blank-unchanged
  local c; c=$(rv_folder c)
  rv_log "$c" "|  T01${RV_TAB}| 명세 1 | 요구 a | src/app.sh:1 c1 | 닫음 |" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"
  rv_state review 1 0 0 "$c"
  rv_ss review-pass T01 "$STATE"; rv_exit 0 rv25-padded-cell-exit0
  rv_line "REVIEWED=$(rv_fp T01 "명세 1${RV_TAB}요구 a${RV_TAB}src/app.sh:1 c1") $c" rv25-padded-cell-line
}

test_rv_26_pass_binds_to_table_text_at_run_time() { # [D-12 — 지금 동작을 적는 시험] 통과는 실행 순간의 표 글자 · 지난 통과 글자로 되돌리면 다시 통과
  local a; a=$(rv_folder a)
  rv_26_log() { rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' "$1" 닫음)" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"; }
  rv_26_log 'a.sh:1'; rv_state review 1 0 0 "$a"
  rv_26_log 'a.sh:2'     # 사용자가 읽은 뒤 승인 창 전에 칸이 바뀜
  rv_ss review-pass T01 "$STATE"; rv_exit 0 rv26-pass-exit0
  rv_line "REVIEWED=$(rv_fp T01 "명세 1${RV_TAB}요구 a${RV_TAB}a.sh:2") $a" rv26-bound-to-changed-text
  rv_l1; rv_assert_pass rv26-gate-pass
  rv_26_log 'a.sh:3'; rv_l1; rv_assert_wait_block T01 "$a" rv26-changed-after-pass
  rv_26_log 'a.sh:2'; rv_l1; rv_assert_pass rv26-reverted-passes-again
}

# 명령 × 경우 계약(D-03 — 3.4절). 거부는 exit 2 · 상태 바이트 그대로.
rv_assert_reject() { rv_exit 2 "$1-exit2"; rv_same_state "$1-unchanged"; rv_not_quarantined "$1"; }   # <id>

test_rv_40_task_switch_contract_by_case() { # [D-03 · M5] task-switch(지금 작업 review): ① ② ③ 거부 · 통과 뒤 성공 · ④ ⑤ 성공 · 보관한 review 대기 작업으로의 전환은 성공
  local b cs
  for cs in undecidable nolog nomark wait noopen pass; do
    rv_clear_state_dir
    rv_review_case "$cs"; b=$(rv_folder b); rv_log_lines "$b" '# log'; rv_parked 1 auto 0 "$b"; rv_snap
    rv_ss task-switch "$b" "$STATE"
    case "$cs" in
      undecidable) rv_assert_reject rv40-1; rv_err_has '판정할 수 없다' rv40-1-reason ;;
      nolog)       rv_assert_reject rv40-2-nolog; rv_err_has '되돌아' rv40-2-nolog-way-back; rv_err_has '새 작업 폴더에 log.md' rv40-2-nolog-way-new ;;
      nomark)      rv_assert_reject rv40-2-nomark; rv_err_has '요구 대조 절' rv40-2-nomark-reason ;;
      wait)        rv_assert_reject rv40-3; rv_err_has '함께 읽기 대기' rv40-3-reason
                   rv_ss review-pass T01 "$STATE"; rv_exit 0 rv40-3-pass
                   rv_ss task-switch "$b" "$STATE"; rv_exit 0 rv40-3-switch-after-pass ;;
      noopen|pass) rv_exit 0 "rv40-$cs-exit0" ;;
    esac
    case "$cs" in
      wait|noopen|pass)
        assert_state TASK_PATH "$b" "rv40-$cs-now-b"; rv_mode auto "rv40-$cs-mode-auto"
        rv_line "PARKED=1 review 0 $RV_A" "rv40-$cs-parked-review" ;;
    esac
  done
  # 대조군: 지금 작업 auto · 보관한 review 작업이 대기여도 그쪽으로의 전환은 성공(돌아간 뒤 gate 가 막는다)
  rv_clear_state_dir
  local a; a=$(rv_folder a); rv_log_wait "$a"; b=$(rv_folder b); rv_log_lines "$b" '# log'
  rv_state auto 1 0 0 "$b"; rv_parked 1 review 0 "$a"
  rv_ss task-switch "$a" "$STATE"; rv_exit 0 rv40-control-switch-to-waiting-review
  rv_mode review rv40-control-mode; assert_state TASK_PATH "$a" rv40-control-now-a
  rv_l1; rv_assert_wait_block T01 "$a" rv40-control-gate-blocks
}

test_rv_41_task_close_contract_by_case() { # [D-03 · M5] task-close: 지금 review ① ② ③ 거부 · ④ ⑤ 성공 · 보관 review ③ · log 없음 거부 · 대기 없는 보관 review · 보관 auto 는 지워진다
  local cs
  for cs in undecidable nolog nomark wait noopen pass; do
    rv_clear_state_dir
    rv_review_case "$cs"; rv_snap
    rv_ss task-close "$RV_A" "$STATE"
    case "$cs" in
      undecidable|nomark) rv_assert_reject "rv41-$cs" ;;
      nolog)  rv_assert_reject rv41-nolog; rv_err_has 'clear' rv41-nolog-way-clear ;;
      wait)   rv_assert_reject rv41-wait; rv_err_has '함께 읽기 대기' rv41-wait-reason ;;
      noopen|pass)
        rv_exit 0 "rv41-$cs-exit0"; rv_no_key TASK_PATH "rv41-$cs-no-taskpath"; rv_mode UNSET "rv41-$cs-unset"
        rv_line "REVIEWED=$(rv_fp_t01) $RV_A" "rv41-$cs-reviewed-kept" ;;
    esac
  done
  # 보관한 review 작업
  local a c d
  for cs in wait nolog open; do
    rv_clear_state_dir
    a=$(rv_folder a); c=$(rv_folder c); rv_log_lines "$c" '# log'
    case "$cs" in
      wait)  rv_log_wait "$a" ;;
      nolog) rm -f "$a/log.md" ;;
      open)  rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' '' 열림)" ;;
    esac
    rv_state auto 1 0 0 "$c"; rv_parked 1 review 0 "$a"; rv_snap
    rv_ss task-close "$a" "$STATE"
    case "$cs" in
      wait)  rv_assert_reject rv41-parked-wait; rv_err_has '함께 읽기 대기' rv41-parked-wait-reason ;;
      nolog) rv_assert_reject rv41-parked-nolog; rv_err_has 'clear' rv41-parked-nolog-way-clear ;;
      open)  rv_exit 0 rv41-parked-open-exit0; rv_no_line "PARKED=1 review 0 $a" rv41-parked-open-removed ;;
    esac
  done
  rv_clear_state_dir
  c=$(rv_folder c); rv_log_lines "$c" '# log'; d="$REPO/docs/plans/2026-12-19/gone"
  rv_state auto 1 0 0 "$c"; rv_parked 1 auto 0 "$d"
  rv_ss task-close "$d" "$STATE"; rv_exit 0 rv41-parked-auto-exit0; rv_no_line "PARKED=1 auto 0 $d" rv41-parked-auto-removed
}

test_rv_42_mode_change_contract_by_case() { # [D-03] 지금 review 에서 mode auto: ① ② ③ 거부(③에서 mode review 재기록도) · ④ ⑤ 허용 · auto 작업의 mode review 는 표가 판정 불가여도 허용
  local cs
  for cs in undecidable nolog nomark wait noopen pass; do
    rv_clear_state_dir
    rv_review_case "$cs"; rv_snap
    rv_ss mode auto "$STATE"
    case "$cs" in
      undecidable|nolog|nomark) rv_assert_reject "rv42-$cs" ;;
      wait) rv_assert_reject rv42-wait
            rv_ss mode review "$STATE"; rv_assert_reject rv42-wait-mode-review ;;
      noopen|pass) rv_exit 0 "rv42-$cs-exit0"; rv_mode auto "rv42-$cs-auto" ;;
    esac
  done
  rv_clear_state_dir
  local a; a=$(rv_folder a); rv_log_bad "$a"; rv_state auto 1 0 0 "$a"
  rv_ss mode review "$STATE"; rv_exit 0 rv42-auto-to-review-exit0; rv_mode review rv42-auto-to-review
}

test_rv_43_emergency_refused_in_review_always() { # [D-02] 지금 작업이 review 면 ①~⑤ 모두 emergency 거부 · 새 작업 폴더 log.md Write 로 등록한 뒤엔 허용(review 보관 줄 그대로)
  local cs
  for cs in wait pass noopen undecidable nolog nomark; do
    rv_clear_state_dir
    rv_review_case "$cs"; rv_snap
    rv_ss emergency "$STATE"
    rv_assert_reject "rv43-$cs"
    rv_err_has '새 작업 폴더에 log.md 를 Write 한 뒤' "rv43-$cs-way"
  done
  rv_clear_state_dir
  rv_review_case wait
  local n; n=$(rv_folder n); rv_log_lines "$n" '# 긴급 log'
  rv_register_write "$n"; rv_exit 0 rv43-register-exit0
  assert_state TASK_PATH "$n" rv43-now-new; rv_line "PARKED=1 review 0 $RV_A" rv43-review-parked
  rv_ss emergency "$STATE"; rv_exit 0 rv43-emergency-exit0
  rv_mode auto rv43-mode-auto; assert_state SPEC 1 rv43-spec1; assert_state DEBT 1 rv43-debt1
  rv_line "PARKED=1 review 0 $RV_A" rv43-review-parked-kept
}

test_rv_51_tasks_shows_review_tag_and_last_line() { # [3.4 tasks] 꼬리표 review · 끝 줄(③ 대기 · ④ 열림 줄 없음 · ① ② 판정 불가 · ⑤ 없음) · auto 는 끝 줄 없음 · 상태 그대로
  local cs
  for cs in wait noopen undecidable nolog nomark pass; do
    rv_clear_state_dir
    rv_review_case "$cs"; rv_snap
    rv_ss tasks "$STATE"
    rv_exit 0 "rv51-$cs-exit0"; rv_same_state "rv51-$cs-unchanged"
    rv_out_line "지금 review $RV_A" "rv51-$cs-tag"
    case "$cs" in
      wait)        rv_out_has '함께 읽기 대기: T01' rv51-wait-line ;;
      noopen)      rv_out_has '함께 읽기: 열림 줄 없음' rv51-noopen-line ;;
      undecidable) rv_out_has '함께 읽기 판정 불가: ' rv51-undecidable-line ;;
      nolog)       rv_out_has '함께 읽기 판정 불가: log 파일 없음' rv51-nolog-line; rv_out_has "$RV_A" rv51-nolog-path ;;
      nomark)      rv_out_has '함께 읽기 판정 불가: 요구 대조 표지 없음' rv51-nomark-line ;;
      pass)        rv_out_lacks '함께 읽기' rv51-pass-no-line ;;
    esac
  done
  rv_clear_state_dir
  local a; a=$(rv_folder a); rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; rv_snap
  rv_ss tasks "$STATE"; rv_exit 0 rv51-auto-exit0; rv_out_lacks '함께 읽기' rv51-auto-no-line; rv_same_state rv51-auto-unchanged
}

test_rv_52_record_output_has_no_pass_count_line() { # [3.4 · 13절] spec-approved · mode 기록 뒤 출력에 `통과 기록:` 줄이 없다
  local a; a=$(rv_folder a); rv_log_wait "$a"
  rv_state UNSET 0 0 0 "$a"
  rv_ss spec-approved "$STATE"; rv_exit 0 rv52-spec-exit0; rv_out_lacks '통과 기록:' rv52-spec-no-line
  rv_ss mode review "$STATE"; rv_exit 0 rv52-mode-exit0; rv_out_lacks '통과 기록:' rv52-mode-no-line
}

# ═════════════════════════════════ 여러 훅이 함께 (설계 2.8) ═════════════════════════════════

test_rv_44_register_new_folder_while_waiting_parks_review() { # [2.8 · M5] 대기 중 새 작업 폴더 log.md Write → 등록 · 보관 줄 review · 대기인 동안 그쪽으로 못 감 · 돌아오면 다시 막힘
  rv_review_case wait
  rv_l1; rv_assert_wait_block T01 "$RV_A" rv44-precondition
  local n; n=$(rv_folder n); rv_log_lines "$n" '# log'
  rv_ss task-switch "$n" "$STATE"; rv_exit 2 rv44-switch-away-while-waiting-refused
  rv_register_write "$n"; rv_exit 0 rv44-register-exit0
  assert_state TASK_PATH "$n" rv44-now-new; rv_mode UNSET rv44-new-unset
  rv_line "PARKED=1 review 0 $RV_A" rv44-parked-review
  rv_ss task-switch "$RV_A" "$STATE"; rv_exit 0 rv44-switch-back
  rv_l1; rv_assert_wait_block T01 "$RV_A" rv44-blocked-again
}

test_rv_45_clear_keeps_pass_lines() { # [2.3 · 2.8] clear → 통과 줄 남음 → 다시 합의 · mode review 뒤 통과한 task 는 대기 아님
  rv_review_case wait
  rv_ss review-pass T01 "$STATE"; rv_exit 0 rv45-pass
  rv_clear; rv_exit 0 rv45-clear-exit0
  rv_line "REVIEWED=$(rv_fp_t01) $RV_A" rv45-reviewed-kept; rv_mode UNSET rv45-unset; assert_state SPEC 0 rv45-spec0
  rv_ss spec-approved "$STATE"; rv_exit 0 rv45-spec
  rv_ss mode review "$STATE"; rv_exit 0 rv45-mode
  rv_l1; rv_assert_pass rv45-not-waiting
}

test_rv_46_quarantine_drops_pass_lines() { # [2.3 · 2.8] 손상 격리 → 통과 줄 없음 → 다시 합의 뒤 닫힌 task 가 대기
  rv_review_case pass
  rv_l1; rv_assert_pass rv46-precondition
  echo "MODE=auto" >> "$STATE"
  rv_l1; rv_exit 2 rv46-quarantined-blocks
  [ "$(rv_corrupt_n)" -ge 1 ] || fail rv46-corrupt-file
  rv_no_line "REVIEWED=$(rv_fp_t01) $RV_A" rv46-reviewed-gone
  rv_register_write "$RV_A"; rv_exit 0 rv46-register
  rv_ss spec-approved "$STATE"; rv_exit 0 rv46-spec
  rv_ss mode review "$STATE"; rv_exit 0 rv46-mode
  rv_l1; rv_exit 2 rv46-waits-again; rv_err_has '함께 읽지 않았다' rv46-wait-word; rv_err_has T01 rv46-task
}

test_rv_47_clear_then_mode_auto_passes_limit() { # [D-07 — 지금 동작을 적는 한계] 대기 중 clear → spec-approved → mode auto 성공 → L1 통과(이 시험이 실패하면 README 한계 ②를 고친다)
  rv_review_case wait
  rv_l1; rv_assert_wait_block T01 "$RV_A" rv47-precondition
  rv_clear; rv_exit 0 rv47-clear
  rv_ss spec-approved "$STATE"; rv_exit 0 rv47-spec
  rv_ss mode auto "$STATE"; rv_exit 0 rv47-mode-auto
  rv_l1; rv_exit 0 rv47-l1-passes
}

test_rv_48_switching_to_new_folder_agreement_passes_limit() { # [D-08 — 지금 동작을 적는 한계] 대기 중 새 폴더 등록(승인 창 없음) → spec-approved · mode auto 도 묻지 않음 → 새 폴더 L1 통과 · review 보관 줄 그대로 · 돌아오면 막힘
  rv_review_case wait
  rv_l1; rv_assert_wait_block T01 "$RV_A" rv48-precondition
  local n; n=$(rv_folder n); rv_log_lines "$n" '# log'
  rv_register_write "$n"; rv_exit 0 rv48-register
  rv_bash 'bash ~/.claude/hooks/set-state.sh spec-approved'; rv_exit 0 rv48-spec-bash-exit0; rv_out_lacks '"ask"' rv48-spec-no-ask
  rv_bash 'bash ~/.claude/hooks/set-state.sh mode auto'; rv_exit 0 rv48-mode-bash-exit0; rv_out_lacks '"ask"' rv48-mode-no-ask
  rv_ss spec-approved "$STATE"; rv_exit 0 rv48-spec
  rv_ss mode auto "$STATE"; rv_exit 0 rv48-mode
  rv_l1; rv_exit 0 rv48-new-folder-l1-passes
  rv_line "PARKED=1 review 0 $RV_A" rv48-review-parked
  rv_ss task-switch "$RV_A" "$STATE"; rv_exit 0 rv48-switch-back
  rv_l1; rv_assert_wait_block T01 "$RV_A" rv48-blocked-again
}

test_rv_49_state_file_edit_refusal_lists_review_commands() { # [D-11] 상태파일 직접 편집 거부 문구에 mode <auto|lazy|review> · review-pass <task>
  rv_review_case wait
  rv_run gate-guard.sh "$(rv_json PreToolUse Edit "$STATE")"
  rv_exit 2 rv49-exit2
  rv_err_has 'mode <auto|lazy|review>' rv49-mode-list
  rv_err_has 'review-pass <task>' rv49-review-pass
}

test_rv_50_reinject_review_line_and_waiting_lines() { # [3.7] review 줄 · 대기 줄(rc 4) · 열림 줄 없음(rc 5) · 판정 불가(rc 1 · 2 · 3) · rc 0 은 둘째 줄 없음 · auto · lazy · UNSET 은 둘 다 없음
  local cs
  for cs in wait noopen undecidable nomark nolog pass; do
    rv_clear_state_dir
    rv_review_case "$cs"
    rv_reinject
    rv_exit 0 "rv50-$cs-exit0"
    rv_out_has '[게이트] MODE=review' "rv50-$cs-mode-line"
    rv_out_has 'review-pass' "rv50-$cs-mode-line-howto"
    case "$cs" in
      wait)        rv_out_has '[리뷰] 함께 읽기 대기 — T01' rv50-wait-line ;;
      noopen)      rv_out_has '[리뷰] 열림 줄 없음' rv50-noopen-line ;;
      undecidable) rv_out_has '[리뷰] 함께 읽기 판정 불가' rv50-undecidable-line ;;
      nomark)      rv_out_has '[리뷰] 함께 읽기 판정 불가' rv50-nomark-line; rv_out_has '요구 대조 표지 없음' rv50-nomark-reason ;;
      nolog)       rv_out_has '[리뷰] 함께 읽기 판정 불가' rv50-nolog-line; rv_out_has 'log 파일 없음' rv50-nolog-reason; rv_out_has "$RV_A" rv50-nolog-path ;;
      pass)        rv_out_lacks '[리뷰]' rv50-pass-no-line ;;
    esac
  done
  # 차례: review 줄 → [리뷰] 줄 → 빚 줄
  rv_clear_state_dir
  RV_A=$(rv_folder a); rv_log_wait "$RV_A"; rv_state review 1 0 1 "$RV_A"
  rv_reinject
  local lm lr ld
  lm=$(printf '%s\n' "$HOOK_STDOUT" | grep -nF '[게이트] MODE=review' | head -1 | cut -d: -f1)
  lr=$(printf '%s\n' "$HOOK_STDOUT" | grep -nF '[리뷰] 함께 읽기 대기' | head -1 | cut -d: -f1)
  ld=$(printf '%s\n' "$HOOK_STDOUT" | grep -nF '긴급 빚' | head -1 | cut -d: -f1)
  { [ -n "$lm" ] && [ -n "$lr" ] && [ -n "$ld" ] && [ "$lm" -lt "$lr" ] && [ "$lr" -lt "$ld" ]; } || { rv_dbg; fail rv50-order; }
  local m
  for m in auto lazy UNSET; do
    rv_clear_state_dir
    RV_A=$(rv_folder a); rv_log_closed "$RV_A"; rv_state "$m" 1 0 0 "$RV_A"
    rv_reinject
    rv_exit 0 "rv50-$m-exit0"; rv_out_lacks '[리뷰]' "rv50-$m-no-review-line"; rv_out_lacks 'MODE=review' "rv50-$m-no-mode-line"
  done
}

# ═════════════════════════════════ auto · lazy 무변경 — 종전 비교 (설계 9절) ═════════════════════════════════
# 의도해서 바뀌는 문구(설계 9절) — 새 글은 설계 3.5 · 3.7 · 3.4 절 글자 그대로. 워커 차단 문구(:298)와 set-state 사용법(:27)은
#   설계가 새 글을 글자로 적지 않아 바꿈을 걸지 않고, 그 문구가 나오는 장면을 비교에서 뺐다(보고 — 설계 모호).
RV_P_SPEC0_OLD='③ 자율성 2택(auto/lazy)을 물어 기록'
RV_P_SPEC0_NEW='③ 자율성 3택(auto/lazy/review)을 물어 기록'
RV_P_UNSET1_OLD='사용자에게 2택을 물어'
RV_P_UNSET1_NEW='사용자에게 3택을 물어'
RV_P_UNSET2_OLD='set-state.sh mode <auto|lazy> .claude/lazymode/'
RV_P_UNSET2_NEW='set-state.sh mode <auto|lazy|review> .claude/lazymode/'
RV_P_UNSET3_OLD='  • lazy — 매 diff 사용자 이해 게이트(주관식→판정 워커) — 학습·OSS 기여용. (implementation-lazymode.md)
'
RV_P_UNSET3_NEW='  • lazy — 매 diff 사용자 이해 게이트(주관식→판정 워커) — 학습·OSS 기여용. (implementation-lazymode.md)
  • review — auto 처럼 자율 실행하되 task 를 닫을 때마다 그 변경을 사용자와 함께 읽고 통과해야 다음 L1 — PR 리뷰와 같은 페이지 + 대화. (review-with-user.md)
'
RV_P_EDIT_OLD='(spec-approved | mode <auto|lazy> | emergency | debt-clear | gate-pass)'
RV_P_EDIT_NEW='(spec-approved | mode <auto|lazy|review> | emergency | debt-clear | gate-pass | review-pass <task>)'
RV_P_UNEXPECTED_OLD='auto | lazy 중 하나를'
RV_P_UNEXPECTED_NEW='auto | lazy | review 중 하나를'
RV_P_SMG_OLD='  ② 자율성 2택 질문 — auto(합의 후 자율 실행, 기본 권장) / lazy(매 diff 이해 게이트 — 학습·OSS)'
RV_P_SMG_NEW='  ② 자율성 3택 질문 — auto(합의 후 자율 실행, 기본 권장) / lazy(매 diff 이해 게이트 — 학습·OSS) / review(task 마다 함께 읽기)'
RV_P_TMG_OLD='자율성 2택(auto 기본 권장/lazy)'
RV_P_TMG_NEW='자율성 3택(auto 기본 권장/lazy/review)'
RV_P_MODEERR_OLD='유효 모드: auto | lazy (받은'
RV_P_MODEERR_NEW='유효 모드: auto | lazy | review (받은'

# 파일 전체를 한 덩어리로(RS = 0x01 — 훅 파일에 없는 바이트) 바이트로(LC_ALL=C) 읽는다. bash 의 *"$x"* 패턴 맞추기는 bash 3.2 에서
#   30KB 한글 파일에 수십 초가 걸려 awk index 로 센다. 덩어리가 둘 이상(0x01 이 있음)이면 -1 을 내 실패하게 한다.
rv_count_in_file() { # <파일> <고정 문자열> → 겹치지 않는 출현 수
  _RV_S="$2" LC_ALL=C awk 'BEGIN { RS = "\001" }
    { s = $0; o = ENVIRON["_RV_S"]; while ((i = index(s, o)) > 0) { c++; s = substr(s, i + length(o)) } }
    END { print (NR > 1 ? -1 : c + 0) }' "$1"
}
rv_legacy_patch() { # <sandbox 사본 파일 이름> <옛 글> <새 글> — 옛 글이 정확히 한 번 · 바꾼 뒤 새 글이 정확히 한 번
  local f="$RV_LEGACY_DIR/$1" n
  n=$(rv_count_in_file "$f" "$2")
  [ "$n" = 1 ] || { echo "  [dbg] $1: 옛 글 $n 번 — $2"; fail "legacy-patch-old-not-once-$1"; }
  _RV_O="$2" _RV_N="$3" LC_ALL=C awk 'BEGIN { RS = "\001" }
    { o = ENVIRON["_RV_O"]; i = index($0, o); printf "%s%s%s", substr($0, 1, i - 1), ENVIRON["_RV_N"], substr($0, i + length(o)) }' \
    "$f" > "$f.tmp" && mv -f "$f.tmp" "$f"
  n=$(rv_count_in_file "$f" "$3")
  [ "$n" = 1 ] || { echo "  [dbg] $1: 새 글 $n 번 — $3"; fail "legacy-patch-new-not-once-$1"; }
}
rv_legacy_init() { # fixture 사본 → $RV_LEGACY_DIR (SCRIPT_DIR 기준 state-lib.sh source 가 사본끼리 맞물림) + 의도한 문구 바꿈
  RV_LEGACY_DIR="$SANDBOX/legacy-rv"
  [ -d "$RV_LEGACY_DIR" ] && return 0
  mkdir -p "$RV_LEGACY_DIR"
  local name
  for name in state-lib.sh set-state.sh gate-guard.sh reinject-mode.sh session-mode-guard.sh task-mode-guard.sh; do
    [ -f "$RV_LEGACY_SOURCE/$name" ] || fail legacy-fixture-missing
    cp "$RV_LEGACY_SOURCE/$name" "$RV_LEGACY_DIR/$name"
  done
  [ "${RV_LEGACY_UNPATCHED:-0}" != 1 ] || return 0
  rv_legacy_patch gate-guard.sh "$RV_P_SPEC0_OLD" "$RV_P_SPEC0_NEW"
  rv_legacy_patch gate-guard.sh "$RV_P_UNSET1_OLD" "$RV_P_UNSET1_NEW"
  rv_legacy_patch gate-guard.sh "$RV_P_UNSET2_OLD" "$RV_P_UNSET2_NEW"
  rv_legacy_patch gate-guard.sh "$RV_P_UNSET3_OLD" "$RV_P_UNSET3_NEW"
  rv_legacy_patch gate-guard.sh "$RV_P_EDIT_OLD" "$RV_P_EDIT_NEW"
  rv_legacy_patch gate-guard.sh "$RV_P_UNEXPECTED_OLD" "$RV_P_UNEXPECTED_NEW"
  rv_legacy_patch session-mode-guard.sh "$RV_P_SMG_OLD" "$RV_P_SMG_NEW"
  rv_legacy_patch task-mode-guard.sh "$RV_P_TMG_OLD" "$RV_P_TMG_NEW"
  rv_legacy_patch set-state.sh "$RV_P_MODEERR_OLD" "$RV_P_MODEERR_NEW"
}
# 장면 — 상태 · log 를 세우고 RV_SCENE_HOOK(훅 파일 이름 · set-state 면 set-state.sh) · RV_SCENE_JSON 또는 RV_SCENE_ARGS 를 정한다.
#   폴더 이름은 고정(두 실행이 같은 경로를 쓰게). 상태 디렉토리는 실행마다 비운다(사이드카 기억이 넘어가지 않게).
rv_scene() { # <이름>
  local a b n; a=$(rv_folder sa); b=$(rv_folder sb); n="$REPO/docs/plans/2026-12-19/sn"
  rm -rf "$n"
  RV_SCENE_HOOK=gate-guard.sh; RV_SCENE_JSON=""; RV_SCENE_ARGS=()
  local L1J; L1J=$(rv_json PreToolUse Write "$REPO/$RV_L1")
  case "$1" in
    # gate-guard Edit/Write — auto
    g-auto-closed)        rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-auto-wait)          rv_log_wait "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-auto-closed-worker) rv_log_closed "$a"; rv_log_lines "$b" '# log'; rv_state auto 1 0 0 "$a"; rv_parked 1 auto 0 "$b"; RV_SCENE_JSON=$(rv_json PreToolUse Write "$REPO/$RV_L1" worker-1) ;;
    g-auto-empty)         rv_log_empty "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-auto-tab)           rv_log_tab "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-auto-nolog)         rm -f "$a/log.md"; rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-auto-nomark)        rv_log_nomark "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-auto-reviewed-line) rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; rv_reviewed "$(rv_fp_t01)" "$a"; RV_SCENE_JSON=$L1J ;;
    g-auto-violation)     rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' '' 닫음)"; rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-auto-debt-violation) rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' '' 닫음)"; rv_state auto 1 0 1 "$a"; RV_SCENE_JSON=$L1J ;;
    g-auto-bad-debt)      rv_log_bad "$a"; rv_state auto 1 0 1 "$a"; RV_SCENE_JSON=$L1J ;;
    g-auto-post)          rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$(rv_json PostToolUse Write "$REPO/$RV_L1") ;;
    g-auto-docs)          rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$(rv_json PreToolUse Write "$a/log.md") ;;
    g-auto-bash)          rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$(rv_bash_json 'ls src') ;;
    g-main-bash-switch)   rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$(rv_bash_json "bash ~/.claude/hooks/set-state.sh task-switch $b") ;;
    # gate-guard — lazy
    g-lazy-pre)           rv_log_closed "$a"; rv_state lazy 1 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-lazy-pre-empty)     rv_log_empty "$a"; rv_state lazy 1 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-lazy-post)          rv_log_closed "$a"; rv_state lazy 1 0 0 "$a"; RV_SCENE_JSON=$(rv_json PostToolUse Write "$REPO/$RV_L1") ;;
    g-lazy-pending)       rv_log_closed "$a"; rv_state lazy 1 1 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-lazy-bash)          rv_log_closed "$a"; rv_state lazy 1 0 0 "$a"; RV_SCENE_JSON=$(rv_bash_json 'sed -i s/a/b/ src/app.sh') ;;
    # gate-guard — 고르기 전(문구가 바뀌는 장면 — 사본에 같은 바꿈)
    g-spec0)              rv_log_closed "$a"; rv_state UNSET 0 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-unset)              rv_log_closed "$a"; rv_state UNSET 1 0 0 "$a"; RV_SCENE_JSON=$L1J ;;
    g-state-edit)         rv_state auto 1 0 0 "$a"; RV_SCENE_JSON=$(rv_json PreToolUse Edit "$STATE") ;;
    # set-state
    s-spec-approved)      rv_log_closed "$a"; rv_state UNSET 0 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(spec-approved "$STATE") ;;
    s-mode-auto)          rv_log_closed "$a"; rv_state UNSET 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(mode auto "$STATE") ;;
    s-mode-lazy)          rv_log_tab "$a"; rv_state UNSET 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(mode lazy "$STATE") ;;
    s-mode-auto-from-lazy) rv_log_closed "$a"; rv_state lazy 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(mode auto "$STATE") ;;
    s-mode-bad)           rv_state UNSET 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(mode xyz "$STATE") ;;
    s-gate-pass)          rv_log_closed "$a"; rv_state lazy 1 1 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(gate-pass "$STATE") ;;
    s-emergency-auto)     rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(emergency "$STATE") ;;
    s-emergency-lazy)     rv_log_empty "$a"; rv_state lazy 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(emergency "$STATE") ;;
    s-emergency-nolog)    rm -f "$a/log.md"; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(emergency "$STATE") ;;
    s-tasks)              rv_log_closed "$a"; rv_log_lines "$b" '# log'; rv_state auto 1 0 0 "$a"; rv_parked 1 lazy 1 "$b"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(tasks "$STATE") ;;
    s-tasks-lazy-empty)   rv_log_empty "$a"; rv_state lazy 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(tasks "$STATE") ;;
    s-switch-auto)        rv_log_closed "$a"; rv_log_lines "$b" '# log'; rv_state auto 1 0 0 "$a"; rv_parked 1 lazy 0 "$b"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(task-switch "$b" "$STATE") ;;
    s-switch-auto-nolog)  rm -f "$a/log.md"; rv_log_lines "$b" '# log'; rv_state auto 1 0 0 "$a"; rv_parked 1 lazy 0 "$b"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(task-switch "$b" "$STATE") ;;
    s-switch-lazy-pending) rv_log_closed "$a"; rv_log_lines "$b" '# log'; rv_state lazy 1 1 0 "$a"; rv_parked 1 auto 0 "$b"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(task-switch "$b" "$STATE") ;;
    s-switch-register)    rv_log_closed "$a"; mkdir -p "$n"; rv_log_lines "$n" '# log'; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(task-switch "$n" "$STATE") ;;
    s-close-lazy-pending) rv_log_closed "$a"; rv_log_lines "$b" '# log'; rv_state auto 1 0 0 "$a"; rv_parked 1 lazy 1 "$b"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(task-close "$b" "$STATE") ;;
    s-close-auto)         rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(task-close "$a" "$STATE") ;;
    s-close-auto-bad)     rv_log_bad "$a"; rv_state lazy 1 0 0 "$a"; RV_SCENE_HOOK=set-state.sh; RV_SCENE_ARGS=(task-close "$a" "$STATE") ;;
    # reinject
    r-auto-closed)        rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=reinject-mode.sh; RV_SCENE_JSON=$(json_prompt '다음') ;;
    r-auto-empty)         rv_log_empty "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=reinject-mode.sh; RV_SCENE_JSON=$(json_prompt '다음') ;;
    r-auto-tab)           rv_log_tab "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=reinject-mode.sh; RV_SCENE_JSON=$(json_prompt '다음') ;;
    r-auto-nolog)         rm -f "$a/log.md"; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=reinject-mode.sh; RV_SCENE_JSON=$(json_prompt '다음') ;;
    r-auto-debt)          rv_log_wait "$a"; rv_state auto 1 0 1 "$a"; RV_SCENE_HOOK=reinject-mode.sh; RV_SCENE_JSON=$(json_prompt '다음') ;;
    r-lazy-closed)        rv_log_closed "$a"; rv_log_lines "$b" '# log'; rv_state lazy 1 1 0 "$a"; rv_parked 1 auto 0 "$b"; RV_SCENE_HOOK=reinject-mode.sh; RV_SCENE_JSON=$(json_prompt '다음') ;;
    r-unset)              rv_log_closed "$a"; rv_state UNSET 1 0 0 "$a"; RV_SCENE_HOOK=reinject-mode.sh; RV_SCENE_JSON=$(json_prompt '다음') ;;
    # task-mode-guard 등록 · session-mode-guard
    t-register-from-auto) rv_log_closed "$a"; mkdir -p "$n"; rv_log_lines "$n" '# log'; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=task-mode-guard.sh; RV_SCENE_JSON=$(rv_json PostToolUse Write "$n/log.md") ;;
    t-register-from-lazy) rv_log_closed "$a"; mkdir -p "$n"; rv_log_lines "$n" '# log'; rv_state lazy 1 1 0 "$a"; RV_SCENE_HOOK=task-mode-guard.sh; RV_SCENE_JSON=$(rv_json PostToolUse Write "$n/log.md") ;;
    t-reentry)            rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=task-mode-guard.sh; RV_SCENE_JSON=$(rv_json PostToolUse Write "$a/log.md") ;;
    c-clear)              rv_log_closed "$a"; rv_log_lines "$b" '# log'; rv_state lazy 1 1 0 "$a"; rv_parked 1 auto 0 "$b"; RV_SCENE_HOOK=session-mode-guard.sh
                          RV_SCENE_JSON=$(jq -cn --arg c "$REPO" --arg s "$SID" '{hook_event_name:"SessionStart", session_id:$s, cwd:$c, source:"clear"}') ;;
    c-startup)            rv_log_closed "$a"; rv_state auto 1 0 0 "$a"; RV_SCENE_HOOK=session-mode-guard.sh
                          RV_SCENE_JSON=$(jq -cn --arg c "$REPO" --arg s "$SID" '{hook_event_name:"SessionStart", session_id:$s, cwd:$c, source:"startup"}') ;;
    *) fail "rv-scene-unknown-$1" ;;
  esac
}
rv_same_as_legacy() { # <장면> — 종전 사본과 새 훅의 종료 코드 · stdout · stderr · 실행 뒤 상태 바이트가 같다
  local name=$1 side cap="$SANDBOX/rv-cap" part
  rv_legacy_init
  mkdir -p "$cap"
  for side in legacy new; do
    rv_clear_state_dir; rv_scene "$name"
    if [ "$side" = legacy ]; then RV_HOOKS=$RV_LEGACY_DIR; else RV_HOOKS=$HOOKS_DIR; fi
    if [ "$RV_SCENE_HOOK" = set-state.sh ]; then rv_ss "${RV_SCENE_ARGS[@]}"; else rv_run "$RV_SCENE_HOOK" "$RV_SCENE_JSON"; fi
    RV_HOOKS=$HOOKS_DIR
    cp "$SANDBOX/rv.out" "$cap/$side-$name.out"; cp "$SANDBOX/rv.err" "$cap/$side-$name.err"
    printf '%s\n' "$HOOK_EXIT" > "$cap/$side-$name.exit"
    if [ -f "$STATE" ]; then cp "$STATE" "$cap/$side-$name.state"; else : > "$cap/$side-$name.state"; fi
  done
  for part in exit out err state; do
    cmp -s "$cap/legacy-$name.$part" "$cap/new-$name.$part" || {
      echo "  [dbg] $name $part legacy=$(head -c 220 "$cap/legacy-$name.$part" | tr '\n' '~') new=$(head -c 220 "$cap/new-$name.$part" | tr '\n' '~')"
      fail "same-as-legacy-$name-$part"; }
  done
}

test_rv_60_gate_guard_auto_lazy_same_as_legacy() { # [M5 · 9절] gate-guard 의 auto · lazy(닫힌 task · 열림 줄 없음 · 칸 탭 · log 없음 포함) · 고르기 전 장면이 종전과 바이트까지 같다
  local s
  for s in g-auto-closed g-auto-wait g-auto-closed-worker g-auto-empty g-auto-tab g-auto-nolog g-auto-nomark g-auto-reviewed-line \
           g-auto-violation g-auto-debt-violation g-auto-bad-debt g-auto-post g-auto-docs g-auto-bash g-main-bash-switch \
           g-lazy-pre g-lazy-pre-empty g-lazy-post g-lazy-pending g-lazy-bash g-spec0 g-unset g-state-edit; do
    rv_same_as_legacy "$s"
  done
}

test_rv_61_set_state_auto_lazy_same_as_legacy() { # [M5 · 9절] set-state 의 auto · lazy 장면(기록 뒤 출력 · emergency · tasks · 전환 · 지우기 · lazy 대기 거부)이 종전과 같다
  local s
  for s in s-spec-approved s-mode-auto s-mode-lazy s-mode-auto-from-lazy s-mode-bad s-gate-pass s-emergency-auto s-emergency-lazy \
           s-emergency-nolog s-tasks s-tasks-lazy-empty s-switch-auto s-switch-auto-nolog s-switch-lazy-pending s-switch-register \
           s-close-lazy-pending s-close-auto s-close-auto-bad; do
    rv_same_as_legacy "$s"
  done
}

test_rv_62_reinject_auto_lazy_unset_same_as_legacy() { # [M5 · 9절 · 3.7] reinject 의 auto · lazy · UNSET 출력이 종전과 같다([리뷰] 줄 없음)
  local s
  for s in r-auto-closed r-auto-empty r-auto-tab r-auto-nolog r-auto-debt r-lazy-closed r-unset; do
    rv_same_as_legacy "$s"
  done
}

test_rv_63_register_and_session_start_same_as_legacy() { # [M5 · 9절] task-mode-guard 등록 · session-mode-guard clear · startup 이 종전(3택 문구 바꿈만)과 같다
  local s
  for s in t-register-from-auto t-register-from-lazy t-reentry c-clear c-startup; do
    rv_same_as_legacy "$s"
  done
}

# ═════════════════════ 고친 계약(task 이름은 글자 그대로 · NUL 은 판정 불가) + 지금도 맞지만 시험이 없던 review 분기의 차례
rv_reviewed_n() { grep -c '^REVIEWED=' "$STATE" 2>/dev/null || true; }

test_rv_70_review_pass_compares_task_names_as_text_not_numbers() { # 표에 01(모두 닫음) · T02(열림) — review-pass 1 · 1.0 은 기록 없음 · 01 은 기록 · 그 뒤 L1 통과
  local a fp; a=$(rv_folder a)
  rv_log "$a" "$(rv_row 01 '명세 1' '요구 a' 'src/app.sh:1 c1' 닫음)" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"
  rv_state review 1 0 0 "$a"
  local arg
  for arg in 1 1.0; do
    rv_ss review-pass "$arg" "$STATE"
    [ "$HOOK_EXIT" != 0 ] || { rv_dbg; fail "rv70-$arg-not-exit0"; }
    [ "$(rv_reviewed_n)" = 0 ] || { rv_state_dbg; fail "rv70-$arg-no-reviewed-line"; }
  done
  rv_l1; rv_assert_wait_block 01 "$a" rv70-still-waiting
  fp=$(rv_fp 01 "명세 1${RV_TAB}요구 a${RV_TAB}src/app.sh:1 c1")
  rv_ss review-pass 01 "$STATE"; rv_exit 0 rv70-01-exit0
  rv_line "REVIEWED=$fp $a" rv70-01-reviewed-line
  [ "$(rv_reviewed_n)" = 1 ] || { rv_state_dbg; fail rv70-01-single-line; }
  rv_l1; rv_assert_pass rv70-l1-after-pass
}

test_rv_71_tasks_1_and_01_are_different_tasks() { # 표에 1(닫음) · 01(열림) — 판정 불가가 아니라 1 만 대기 · 1 을 통과하면 대기 없음
  local a; a=$(rv_folder a)
  rv_log "$a" "$(rv_row 1 '명세 1' '요구 a' 'src/app.sh:1 c1' 닫음)" "$(rv_row 01 '명세 2' '요구 b' '' 열림)"
  rv_state review 1 0 0 "$a"
  rv_wait "$a"; rv_rc 4 rv71-waiting-rc4; rv_libout 1 rv71-only-1-waits
  rv_l1
  rv_block_common rv71-l1
  rv_err_has '함께 읽지 않았다' rv71-wait-word
  rv_err_lacks '판정할 수 없다' rv71-not-undecidable
  rv_ss review-pass 1 "$STATE"; rv_exit 0 rv71-pass-1
  rv_line "REVIEWED=$(rv_fp 1 "명세 1${RV_TAB}요구 a${RV_TAB}src/app.sh:1 c1") $a" rv71-reviewed-line
  rv_wait "$a"; rv_rc 0 rv71-after-pass-rc0
  rv_l1; rv_assert_pass rv71-l1-after-pass
}

test_rv_72_nul_byte_in_log_blocks_l1_as_undecidable() { # 닫음 줄 뒤 NUL 에 이어 다른 task(T03)의 닫음 줄 — T01 은 통과 · T02 열림이어도 L1 exit 2(판정 불가)
  local a; a=$(rv_folder a)
  printf '# log\n\n## 요구 대조\n\n%s\n%s\n%s\n| T01 | 명세 1 | 요구 a | src/app.sh:1 c1 | 닫음 |\0| T03 | 명세 9 | 요구 z | src/z.sh:1 c9 | 닫음 |\n| T02 | 명세 3 | 요구 c | | 열림 |\n\n## 리뷰 ledger\n' \
    "$RV_MARK" "$RV_HEAD" "$RV_SEP" > "$a/log.md"
  [ "$(LC_ALL=C tr -dc '\000' < "$a/log.md" | wc -c | tr -d ' ')" = 1 ] || fail rv72-fixture-one-nul
  rv_state review 1 0 0 "$a"; rv_reviewed "$(rv_fp T01 "명세 1${RV_TAB}요구 a${RV_TAB}src/app.sh:1 c1")" "$a"
  rv_l1
  rv_exit 2 rv72-exit2
  rv_err_has '판정할 수 없다' rv72-undecidable-word
  rv_err_lacks '함께 읽지 않았다' rv72-not-wait-word
  rv_not_quarantined rv72; rv_mode review rv72-mode-kept
}

test_rv_73_closed_row_with_empty_made_cell_blocks_by_req_check_first() { # review 에서도 닫음 줄의 만든 곳 빈 칸은 요구 대조가 먼저 막는다
  local a; a=$(rv_folder a)
  rv_log "$a" "$(rv_row T01 '명세 1' '요구 a' '' 닫음)" "$(rv_row T02 '명세 3' '요구 c' '' 열림)"
  rv_state review 1 0 0 "$a"
  rv_l1
  rv_exit 2 rv73-exit2
  rv_err_has '[gate-guard] 요구 대조' rv73-reqcheck-word
  rv_err_lacks '함께 읽지 않았다' rv73-not-review-wait
  rv_not_quarantined rv73; rv_mode review rv73-mode-kept
}

test_rv_74_compact_reread_gate_blocks_in_review() { # review 통과 상태 + 압축 표지(.compact) · 아직 안 읽음 → 메인 L1 exit 2(미독) — 표지 없으면 통과(짝)
  rv_review_case pass
  rv_l1; rv_assert_pass rv74-before-compact
  printf '%s\n' "$(( $(date +%s) - 100 ))" > "$STATE_DIR/$SID.compact"
  rv_l1
  rv_exit 2 rv74-exit2
  rv_err_has '압축 뒤 작업 기록 미독' rv74-reread-word
  rv_err_has "$RV_A/log.md" rv74-lists-log
  rv_err_lacks '[gate-guard] review' rv74-not-review-gate
  rv_not_quarantined rv74; rv_mode review rv74-mode-kept
}

test_rv_75_worker_write_with_parked_task_gets_notice_in_review() { # review 통과 상태 + 보관 줄 → 워커 L1 exit 0 + additionalContext "[작업] … 2026-12-19/a" — 보관 줄 없으면 알림 없음(짝)
  rv_review_case pass
  rv_l1 worker-1
  rv_exit 0 rv75-noparked-exit0
  rv_out_lacks '[작업]' rv75-noparked-no-notice
  local b; b=$(rv_folder b); rv_log_lines "$b" '# log'; rv_parked 1 auto 0 "$b"
  rv_l1 worker-1
  rv_exit 0 rv75-exit0
  printf '%s' "$HOOK_STDOUT" | jq -se --arg n '2026-12-19/a' 'length == 1
      and .[0].hookSpecificOutput.hookEventName == "PreToolUse"
      and (.[0].hookSpecificOutput.additionalContext | type == "string" and startswith("[작업]") and contains($n))
      and (.[0].hookSpecificOutput | has("permissionDecision") | not)' >/dev/null 2>&1 \
    || { rv_dbg; fail rv75-notice; }
}

test_rv_76_deployed_tools_path_is_l1() { # ~/.claude/tools/review-page/x.py Write 는 SPEC=0 · MODE=UNSET 에서 막힌다 — ~/.claude 의 배포 밖 경로는 통과(짝)
  mkdir -p "$HOME_DIR/.claude/tools/review-page" "$HOME_DIR/.claude/notes"
  local t="$HOME_DIR/.claude/tools/review-page/x.py"
  rv_state UNSET 0 0 0 -
  rv_write "$t"; rv_exit 2 rv76-spec0-exit2; rv_err_has 'SPEC=0' rv76-spec0-word
  rv_write "$HOME_DIR/.claude/notes/x.md"; rv_exit 0 rv76-spec0-control-not-deploy
  rv_state UNSET 1 0 0 -
  rv_write "$t"; rv_exit 2 rv76-unset-exit2; rv_err_has 'MODE=UNSET' rv76-unset-word
  rv_write "$HOME_DIR/.claude/notes/x.md"; rv_exit 0 rv76-unset-control-not-deploy
}
