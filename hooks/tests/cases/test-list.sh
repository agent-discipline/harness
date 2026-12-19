# test-list.sh — 명세의 테스트 목록 칸: 파서 `state_testlist_scan <명세 파일>` · gate-guard 의 판정 `test_list_gate` (v4.15 · task 01)
# 계약 정본: docs/plans/2026-12-19/test-first-and-count/requirement-spec.md 2절 H1 ~ H7 · K4
#            + 그 아래 `<!-- test-list:v1 -->` 표 23줄 — 줄마다 테스트 하나(목록의 테스트 23 + 구현 워커가 더한 갈림길 4
#              `tl_p13` ~ `p15` · `tl_h10` = 27 — 명세 R3).
#            + review 모드 3(`tl_h11` ~ `tl_h13` — `tl_h13` 은 필요성 리뷰가 더한 갈림길) — docs/plans/2026-12-19/deploy-integration/requirement-spec.md I2 · I3.
#   파서: rc 0 찼다(출력 없음) · rc 1 판정 불가(stdout 까닭 한 줄 · 행 번호가 있으면 함께) · rc 2 보지 않음(출력 없음)
#         · rc 3 비었다(stdout 까닭 한 줄 · 행 번호).
#   훅: 차단 = exit 2 · stderr 에 `테스트 목록` · 명세 경로 · 까닭 낱말(`비었다` / `판정 불가`) · 푸는 길의 `해당 없음 — `.
#       긴급(DEBT=1) = exit 0 · stderr 한 줄 · stdout 에 additionalContext JSON 하나(요구 대조와 함께면 JSON 은 요구 대조의 것 하나).
# 설계: 구현보다 먼저 쓴 테스트(명세 R2 — 구현을 보지 않고 명세의 꼴에서 출발). 출력 글자 전체를 고정하지 않고 rc · 낱말 ·
#   행 번호 · 경로 · JSON 덩어리 수 · 상태 파일 값을 본다.
# 관례: sandbox_init 은 run.sh 러너가 각 테스트 앞에서 호출한다. 테스트 이름은 러너의 수집 정규식(`test_[a-z0-9_]+`)에 맞춰
#   영문 규칙 문장으로, 층(p = 파서 · h = 훅 · c = 연결)과 번호를 앞머리에 둔다. 주석에 명세 목록의 문장을 그대로 둔다.
#   도우미는 req-check.sh · req-check-gate.sh 의 것을 이 파일에 필요한 만큼만 다시 적었다(접두 tl_ — 겹치지 않게).

# ── 목록의 꼴(명세 H1 · H2 의 글자 그대로) ───────────────────────────────────────────
TL_MARK='<!-- test-list:v1 -->'
TL_HEAD='| 불변식 | 지키는 테스트(이름 = 규칙 문장) | 층 |'
TL_SEP='|---|---|---|'
TL_FULL_ROW='| H1 | 표지가 없으면 보지 않는다 | 파서 |'
TL_BLANK_ROW='| | | |'
TL_OLD_HEAD='| 불변식 | 지키는 테스트(이름 = 규칙 문장) |'   # 옛 명세 틀의 두 칸 머리 줄

# ── 명세 파일 만들기 ──────────────────────────────────────────────────────────────
tl_preamble() { printf '%s\n' '# 요구사항 명세서' '' '## 1. 목표·대상 (필수)' '' '- 목표 한 문장' '' '## 2. 경계·불변식 (필수)' '' '- 불변식 → 지키는 테스트:' ''; }
tl_after() { printf '%s\n' '' '## 3. 기준소스 (필수)' '' '- 기준'; }
tl_write_spec() { # <파일> <구역 줄...> → 앞 글 + 구역 줄 + 다음 절(## 3.)
  local file=$1; shift
  mkdir -p "$(dirname "$file")"
  printf '%s\n' "$(tl_preamble)" "$@" "$(tl_after)" > "$file"
}
tl_spec() { # <구역 줄...> → $TL_SPEC(파서 층 — sandbox 안 작업 폴더 밖)
  TL_SPEC="$SANDBOX/plans/t1/requirement-spec.md"
  tl_write_spec "$TL_SPEC" "$@"
}
tl_line() { # <고정 문자열> → $TL_SPEC 에서 그 글자가 처음 나오는 행 번호(고정 자료 자체 확인)
  local number
  number=$(grep -nF -- "$1" "$TL_SPEC" | head -1 | cut -d: -f1 || true)
  [ -n "$number" ] || { echo "  [dbg] fixture 에 '$1' 없음"; fail fixture-needle-missing; }
  printf '%s' "$number"
}
tl_marker_line() { # <n> → 줄 전체(앞뒤 공백 · \r 무시)가 표지인 n 번째 행 번호
  local number
  number=$(awk -v mark="$TL_MARK" -v want="$1" '{ s = $0; sub(/\r$/, "", s); gsub(/^[ \t]+|[ \t]+$/, "", s); if (s == mark && ++n == want) { print NR; exit } }' "$TL_SPEC")
  [ -n "$number" ] || { echo "  [dbg] fixture 에 표지 줄 $1 번째 없음"; fail fixture-marker-missing; }
  printf '%s' "$number"
}

# ── 파서 실행 · 단언 ──────────────────────────────────────────────────────────────
TL_FN_MISSING_RC=97
tl_scan() { # <파일> → TL_OUT · TL_RC · TL_ERR — 함수가 없으면 rc 97 을 받아 그 자리에서 실패시킨다(rc 127 이 우연히 맞지 않게)
  set +e
  TL_OUT=$(env HOME="$HOME_DIR" bash -c '. "$1" 2>/dev/null; declare -F state_testlist_scan >/dev/null || exit "$3"; state_testlist_scan "$2"' \
    _ "$HOOKS_DIR/state-lib.sh" "$1" "$TL_FN_MISSING_RC" 2>"$SANDBOX/scan.err")
  TL_RC=$?
  set -e
  TL_ERR=$(head -c 240 "$SANDBOX/scan.err" 2>/dev/null || true)
  [ "$TL_RC" != "$TL_FN_MISSING_RC" ] || { echo "  [dbg] state-lib 에 함수 없음: state_testlist_scan"; fail state-lib-missing-state_testlist_scan; }
}
tl_dbg() { local out=${TL_OUT//$'\n'/\~}; echo "  [dbg] rc=$TL_RC out=${out:0:300} err=$TL_ERR"; }
tl_assert_rc() { [ "$TL_RC" = "$1" ] || { tl_dbg; fail "$2"; }; }                       # <want> <id>
tl_assert_empty() { [ -z "$TL_OUT" ] || { tl_dbg; fail "$1"; }; }                       # <id>
tl_assert_one_line() { # <id> — 까닭은 비지 않은 한 줄
  local lines; lines=$(printf '%s\n' "$TL_OUT" | grep -c . || true)
  { [ -n "$TL_OUT" ] && [ "$lines" = "1" ]; } || { tl_dbg; fail "$1"; }
}
tl_assert_has_number() { # <행 번호> <id> — 까닭에 그 수가 낱말로(앞뒤가 숫자 아님)
  printf '%s' "$TL_OUT" | grep -qE "(^|[^0-9])$1([^0-9]|\$)" || { tl_dbg; echo "  [dbg] want line=$1"; fail "$2"; }
}

# ── 훅 층 셋업(req-check-gate.sh 의 rg_ 도우미와 같은 방식) ───────────────────────────
tl_folder() { # <이름> → stdout: 작업 폴더(canonical 절대 경로) — 폴더만 만든다
  local folder
  folder=$(realpath -m -- "$REPO/docs/plans/2026-12-19/$1")
  mkdir -p "$folder"
  printf '%s' "$folder"
}
tl_state() { # <MODE> <PENDING_GATE> <DEBT> <SPEC> <TASK_PATH|-> → 상태 파일 통째로(SCHEMA=5)
  {
    echo "SCHEMA=5"; echo "MODE=$1"; echo "SPEC=$4"; echo "PENDING_GATE=$2"; echo "DEBT=$3"
    if [ "$5" != "-" ]; then echo "TASK_PATH=$5"; fi
  } > "$STATE"
}
tl_spec_empty() { tl_write_spec "$1/requirement-spec.md" "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_BLANK_ROW"; }          # <폴더>
tl_spec_filled() { tl_write_spec "$1/requirement-spec.md" "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_FULL_ROW"; }          # <폴더>
tl_spec_old_head() { tl_write_spec "$1/requirement-spec.md" "$TL_MARK" "$TL_OLD_HEAD" '|---|---|' '| H1 | 규칙 |'; }  # <폴더> — 판정 불가
# 요구 대조가 걸리는 log(닫음 + 넷째 칸 빈 칸 — templates/log.md 의 표 꼴)
TL_RQ_MARK='<!-- req-check:v1 -->'
TL_RQ_HEAD='| task | 원문 위치 | 요구 | 만든 곳 / 넘긴 곳 | 상태 |'
tl_log_violation() { # <폴더>
  printf '%s\n' '# 작업 log' '' '## 요구 대조' '' "$TL_RQ_MARK" "$TL_RQ_HEAD" '|---|---|---|---|---|' \
    '| T01 | 규약 §1 | 요구-닫음-빈칸 | | 닫음 |' '' '## 고장 내기' > "$1/log.md"
}
tl_json() { # <event> <tool> <file_path> [agent] — agent none = 메인(agent_id 키 없음)
  jq -cn --arg e "$1" --arg t "$2" --arg f "$3" --arg agent "${4:-none}" --arg s "$SID" --arg c "$REPO" '
    {session_id:$s, cwd:$c, permission_mode:"auto", hook_event_name:$e, tool_name:$t,
     tool_input:({file_path:$f}
       + (if $t == "Write" then {content:"x"} elif $t == "Edit" then {old_string:"a", new_string:"b"}
          else {edits:[{old_string:"a", new_string:"b"}]} end)),
     tool_use_id:"toolu_tl"}
    + (if $agent == "none" then {} else {agent_id:$agent, agent_type:"general-purpose"} end)'
}
TL_L1="src/app.sh"   # L1 쓰기 대상(REPO 안 · docs 밖)
tl_run() { # <json> [태그] → HOOK_EXIT · HOOK_STDOUT · HOOK_STDERR · TL_OUT_FILE
  local capture="$SANDBOX/tl-capture" tag="${2:-last}"
  mkdir -p "$capture"
  set +e
  printf '%s' "$1" | env HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    XDG_CONFIG_HOME="$XDG_DIR" bash "$HOOKS_DIR/gate-guard.sh" > "$capture/$tag.out" 2> "$capture/$tag.err"
  HOOK_EXIT=$?
  set -e
  TL_OUT_FILE="$capture/$tag.out"
  HOOK_STDOUT=$(cat "$capture/$tag.out")
  HOOK_STDERR=$(cat "$capture/$tag.err")
}
tl_l1() { tl_run "$(tl_json PreToolUse "${1:-Write}" "$REPO/$TL_L1" "${2:-none}")" "${3:-last}"; }   # [tool] [agent] [태그]
tl_hdbg() { local out=${HOOK_STDOUT//$'\n'/\~} err=${HOOK_STDERR//$'\n'/\~}; echo "  [dbg] exit=$HOOK_EXIT stdout=${out:0:200} stderr=${err:0:300}"; }
tl_assert_exit() { [ "$HOOK_EXIT" = "$1" ] || { tl_hdbg; fail "$2"; }; }                                      # <want> <id>
tl_err_has() { printf '%s' "$HOOK_STDERR" | grep -qF -- "$1" || { tl_hdbg; echo "  [dbg] want-in-stderr=$1"; fail "$2"; }; }   # <고정 문자열> <id>
tl_err_lacks() { if printf '%s' "$HOOK_STDERR" | grep -qF -- "$1"; then tl_hdbg; fail "$2"; fi; }               # <고정 문자열> <id>
tl_count_lines() { if [ -z "$1" ]; then echo 0; else printf '%s\n' "$1" | grep -c . || true; fi; }
# 막힘의 공통 꼴: exit 2 · `테스트 목록` · 명세 경로 · 푸는 길의 `해당 없음 — `
tl_assert_list_block() { # <명세 경로> <id>
  tl_assert_exit 2 "$2-exit2"
  tl_err_has '테스트 목록' "$2-word"
  tl_err_has "$1" "$2-path"
  tl_err_has '해당 없음 — ' "$2-how-not-applicable"
}
# stdout 이 정확히 JSON 하나 · 키 = hookSpecificOutput{hookEventName:"PreToolUse", additionalContext:string}
TL_CONTEXT_FILTER='
  length == 1
  and (.[0] | type == "object")
  and ((.[0] | keys) == ["hookSpecificOutput"])
  and ((.[0].hookSpecificOutput | keys) == ["additionalContext", "hookEventName"])
  and .[0].hookSpecificOutput.hookEventName == "PreToolUse"
  and (.[0].hookSpecificOutput.additionalContext | type == "string")'
tl_assert_single_context_json() { # <id> → TL_CONTEXT = additionalContext 글
  jq -se "$TL_CONTEXT_FILTER" < "$TL_OUT_FILE" >/dev/null 2>&1 || { tl_hdbg; fail "$1-one-json"; }
  TL_CONTEXT=$(jq -sr '.[0].hookSpecificOutput.additionalContext' < "$TL_OUT_FILE")
}
tl_context_has() { printf '%s' "$TL_CONTEXT" | grep -qF -- "$1" || { echo "  [dbg] context=${TL_CONTEXT:0:300}"; fail "$2"; }; }
tl_context_lacks() { if printf '%s' "$TL_CONTEXT" | grep -qF -- "$1"; then echo "  [dbg] context=${TL_CONTEXT:0:300}"; fail "$2"; fi; }

# ══ 파서(state-lib.sh) — 12 ══════════════════════════════════════════════════════════

test_tl_p01_one_row_with_all_three_cells_filled_is_filled() { # H2 세 칸이 모두 찬 줄이 하나 있으면 찼다고 판정한다
  # 모든 칸이 빈 줄은 무시한다(H2) — 찬 줄 하나와 빈 줄 하나가 함께 있어도 찼다.
  tl_spec "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_FULL_ROW" "$TL_BLANK_ROW"
  tl_scan "$TL_SPEC"
  tl_assert_rc 0 p01-rc0
  tl_assert_empty p01-no-output
}

test_tl_p02_not_applicable_with_reason_is_filled_without_table() { # H2 해당 없음에 이유가 있으면 표가 없어도 찼다고 판정한다
  tl_spec "$TL_MARK" '- 해당 없음 — 테스트 코드가 없는 문서 작업이다'
  tl_scan "$TL_SPEC"
  tl_assert_rc 0 p02-rc0
  tl_assert_empty p02-no-output
}

test_tl_p03_not_applicable_in_the_middle_of_a_line_is_not_a_not_applicable_line() { # H2 틀의 안내 문장처럼 해당 없음이 줄 가운데에 있는 줄은 해당 없음 줄이 아니다
  # 안내 문장을 표 뒤(같은 구역 안)에 둔다 — 표지와 머리 줄 사이의 글을 어떻게 읽느냐와 섞이지 않게.
  # 빈 표: 안내 문장을 "이유 있는" 해당 없음 줄로 읽으면 rc 0 이 되어 어긋난다.
  tl_spec "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_BLANK_ROW" '' "- 테스트 코드가 없는 작업은 '해당 없음 — 이유'로 적는다"
  tl_scan "$TL_SPEC"
  tl_assert_rc 3 p03-rc3-empty
  tl_assert_one_line p03-one-line
  # 찬 표: 안내 문장을 "이유 없는" 해당 없음 줄로 읽으면 rc 3 이 되어 어긋난다.
  tl_spec "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_FULL_ROW" '' "- 테스트 코드가 없는 작업은 '해당 없음 — 이유'로 적는다"
  tl_scan "$TL_SPEC"
  tl_assert_rc 0 p03-filled-rc0
  tl_assert_empty p03-filled-no-output
}

test_tl_p04_all_rows_blank_is_empty() { # H3 표의 줄이 모두 비었으면 비었다고 판정한다
  tl_spec "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_BLANK_ROW" '| - | — | ? |'
  tl_scan "$TL_SPEC"
  tl_assert_rc 3 p04-rc3
  tl_assert_one_line p04-one-line
}

test_tl_p05_partially_filled_row_is_empty_even_with_a_full_row() { # H3 일부 칸만 찬 줄이 있으면 찬 줄이 따로 있어도 비었다고 판정한다
  tl_spec "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_FULL_ROW" '| H3 | | 훅 |'
  local line; line=$(tl_line '| H3 | | 훅 |')
  tl_scan "$TL_SPEC"
  tl_assert_rc 3 p05-rc3
  tl_assert_one_line p05-one-line
  tl_assert_has_number "$line" p05-reason-line
}

test_tl_p06_not_applicable_without_reason_is_empty() { # H3 해당 없음에 이유가 없으면 비었다고 판정한다
  tl_spec "$TL_MARK" '- 해당 없음'
  local line; line=$(tl_line '- 해당 없음')
  tl_scan "$TL_SPEC"
  tl_assert_rc 3 p06-rc3
  tl_assert_one_line p06-one-line
  tl_assert_has_number "$line" p06-reason-line
  # 줄표 뒤가 빈 칸인 해당 없음 줄도 이유가 없다(빈 표와 함께 — 표를 보지 않고 비었다)
  tl_spec "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_BLANK_ROW" '' '- 해당 없음 —'
  line=$(tl_line '- 해당 없음 —')
  tl_scan "$TL_SPEC"
  tl_assert_rc 3 p06-dash-without-reason-rc3
  tl_assert_has_number "$line" p06-dash-without-reason-line
}

test_tl_p07_marker_with_missing_or_different_header_is_undecidable() { # H3 표지는 있는데 머리 줄이 없거나 다르면 판정 불가다
  # 없다: 표지 뒤 구역에 표가 없다
  tl_spec "$TL_MARK" '목록은 아직 쓰지 않았다.'
  tl_scan "$TL_SPEC"
  tl_assert_rc 1 p07-missing-rc1
  # 다르다: 칸은 셋이지만 글자가 다른 머리 줄(칸 수만 세는 구현도 잡는다 — 두 칸 옛 머리 줄은 h02)
  tl_spec "$TL_MARK" '| 불변식 | 테스트 | 층 |' "$TL_SEP" "$TL_FULL_ROW"
  local line; line=$(tl_line '| 불변식 | 테스트 | 층 |')
  tl_scan "$TL_SPEC"
  tl_assert_rc 1 p07-different-rc1
  tl_assert_has_number "$line" p07-different-reason-line
}

test_tl_p08_two_marker_lines_are_undecidable() { # H3 표지 줄이 둘 이상이면 판정 불가다
  tl_spec "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_FULL_ROW" '' "$TL_MARK" "$TL_HEAD" "$TL_SEP" '| H2 | 둘째 표의 찬 줄 | 훅 |'
  local first second; first=$(tl_marker_line 1); second=$(tl_marker_line 2)
  tl_scan "$TL_SPEC"
  tl_assert_rc 1 p08-rc1
  tl_assert_one_line p08-one-line
  tl_assert_has_number "$first" p08-reason-first-marker
  tl_assert_has_number "$second" p08-reason-second-marker
}

test_tl_p09_symlinked_or_unreadable_spec_is_undecidable() { # H3 명세가 심링크이거나 읽을 수 없으면 판정 불가다
  tl_spec "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_FULL_ROW"
  mkdir -p "$SANDBOX/plans/t2"
  ln -s "$TL_SPEC" "$SANDBOX/plans/t2/requirement-spec.md"
  tl_scan "$SANDBOX/plans/t2/requirement-spec.md"
  tl_assert_rc 1 p09-symlink-rc1
  [ "$(id -u)" != "0" ] || skip_test root-reads-anything
  chmod 000 "$TL_SPEC"
  tl_scan "$TL_SPEC"
  chmod 600 "$TL_SPEC"
  tl_assert_rc 1 p09-unreadable-rc1
}

test_tl_p10_marker_quoted_in_a_sentence_is_not_a_marker() { # H1 문장 안에 인용한 표지는 표지가 아니다
  tl_spec "표지 줄은 \`$TL_MARK\` 를 표 바로 위에 둔다." "$TL_HEAD" "$TL_SEP" "$TL_BLANK_ROW"
  tl_scan "$TL_SPEC"
  tl_assert_rc 2 p10-rc2-not-checked
  tl_assert_empty p10-no-output
}

test_tl_p11_region_ends_before_the_next_h2_line() { # H1 구역은 다음 `## ` 줄 앞에서 끝난다(그 뒤의 표는 세지 않는다)
  # 구역 안의 표는 비었다(rc 3). `## ` 를 넘어 해당 없음 줄 · 찬 표를 읽으면 rc 0, `### ` 에서 구역을 끝내면 표가 없어 rc 1 —
  #   둘 다 어긋난다. 표지와 머리 줄 사이의 글(`### 소제목`)은 구역 안의 글이고, 구역 안의 첫 표를 읽는다(H1).
  tl_spec "$TL_MARK" '### 소제목' '' "$TL_HEAD" "$TL_SEP" "$TL_BLANK_ROW" '' '## 2.1 다음 절' '' \
    '- 해당 없음 — 다음 절의 줄이다' '' "$TL_HEAD" "$TL_SEP" "$TL_FULL_ROW"
  tl_scan "$TL_SPEC"
  tl_assert_rc 3 p11-rc3-region-only
  tl_assert_one_line p11-one-line
}

test_tl_p12_spec_without_marker_is_not_checked() { # H4 표지가 없으면 보지 않는다
  tl_spec "$TL_HEAD" "$TL_SEP" "$TL_BLANK_ROW"
  tl_scan "$TL_SPEC"
  tl_assert_rc 2 p12-rc2
  tl_assert_empty p12-no-output
}

# ── 구현 워커가 더한 갈림길(명세 R3 — 목록 23줄 밖, 구현의 갈림길마다 하나) ───────────────────────────

test_tl_p13_escaped_pipe_inside_a_cell_is_not_a_cell_boundary() { # H1 칸 안의 `\|` 는 경계가 아니다
  # 경계로 읽으면 칸이 넷이 되어 판정 불가(rc 1) — 경계가 아니면 세 칸이 모두 찬 줄이라 찼다.
  tl_spec "$TL_MARK" "$TL_HEAD" "$TL_SEP" '| H1 | a \| b 를 하나의 칸으로 읽는다 | 파서 |'
  tl_scan "$TL_SPEC"
  tl_assert_rc 0 p13-rc0
}

test_tl_p14_separator_line_not_dashes_per_cell_is_undecidable() { # H1 구분 줄은 칸마다 `-` 하나 이상이어야 한다
  tl_spec "$TL_MARK" "$TL_HEAD" '|---|   |---|' "$TL_FULL_ROW"
  local line; line=$(tl_line '|---|   |---|')
  tl_scan "$TL_SPEC"
  tl_assert_rc 1 p14-rc1
  tl_assert_has_number "$line" p14-reason-line
}

test_tl_p15_row_with_other_than_three_cells_is_undecidable() { # H3 칸 수가 셋이 아닌 줄이 있으면 판정 불가다
  tl_spec "$TL_MARK" "$TL_HEAD" "$TL_SEP" "$TL_FULL_ROW" '| H2 | 넷째 칸이 있는 줄 | 파서 | 덧 |'
  local line; line=$(tl_line '| H2 | 넷째 칸이 있는 줄 | 파서 | 덧 |')
  tl_scan "$TL_SPEC"
  tl_assert_rc 1 p15-rc1
  tl_assert_has_number "$line" p15-reason-line
}

# ══ 훅(gate-guard.sh) — 9 ════════════════════════════════════════════════════════════

test_tl_h01_empty_list_blocks_l1_write_with_file_reason_and_how_to_fix() { # H3 목록이 비었으면 L1 쓰기를 막고 메시지에 파일과 까닭과 푸는 길이 있다
  local f1; f1=$(tl_folder f1)
  tl_spec_empty "$f1"; tl_state auto 0 0 1 "$f1"
  tl_l1 Write
  tl_assert_list_block "$f1/requirement-spec.md" h01
  tl_err_has '비었다' h01-reason-empty
}

test_tl_h02_undecidable_blocks_with_message_distinct_from_empty() { # H3 판정 불가이면 L1 쓰기를 막고 메시지가 비었다와 구분된다
  local f1; f1=$(tl_folder f1)
  tl_spec_old_head "$f1"; tl_state auto 0 0 1 "$f1"
  tl_l1 Write
  tl_assert_list_block "$f1/requirement-spec.md" h02
  tl_err_has '판정 불가' h02-reason-undecidable
  tl_err_lacks '비었다' h02-not-empty-word
  tl_err_has "$TL_HEAD" h02-expected-header
}

test_tl_h03_filled_list_passes_l1_write_with_no_output() { # H2 목록이 찼으면 L1 쓰기를 통과시키고 아무것도 내지 않는다
  # 워커 쓰기(보관한 작업 없음)로 본다 — 메인 첫 쓰기의 구현 주체 알림 JSON 이 섞이지 않게.
  local f1; f1=$(tl_folder f1)
  tl_spec_filled "$f1"; tl_state auto 0 0 1 "$f1"
  tl_l1 Write agent-1
  tl_assert_exit 0 h03-exit0
  [ -z "$HOOK_STDOUT" ] || { tl_hdbg; fail h03-no-stdout; }
  [ -z "$HOOK_STDERR" ] || { tl_hdbg; fail h03-no-stderr; }
}

test_tl_h04_missing_spec_passes_with_no_output() { # H4 명세 파일이 없으면 통과시키고 아무것도 내지 않는다
  local f1; f1=$(tl_folder f1)
  [ ! -e "$f1/requirement-spec.md" ] || fail h04-fixture-no-spec
  tl_state auto 0 0 1 "$f1"
  tl_l1 Write agent-1
  tl_assert_exit 0 h04-exit0
  [ -z "$HOOK_STDOUT" ] || { tl_hdbg; fail h04-no-stdout; }
  [ -z "$HOOK_STDERR" ] || { tl_hdbg; fail h04-no-stderr; }
}

test_tl_h05_emergency_does_not_block_and_notifies_with_one_stderr_line_and_one_json() { # H5 긴급에서는 막지 않고 stderr 한 줄과 JSON 하나로 알린다
  # 워커 쓰기 + 보관한 작업 한 줄: 목록 검사가 JSON 을 낸 뒤 RQ_NOTICED=1 을 세우지 않으면 worker_task_notice 가 둘째 JSON 을 낸다.
  local f1 f2; f1=$(tl_folder f1); f2=$(tl_folder f2-parked)
  tl_spec_empty "$f1"; tl_state auto 0 1 1 "$f1"; write_parked 1 auto 0 "$f2"
  tl_l1 Write agent-5
  tl_assert_exit 0 h05-exit0
  [ "$(tl_count_lines "$HOOK_STDERR")" = 1 ] || { tl_hdbg; fail h05-one-stderr-line; }
  tl_err_has '테스트 목록' h05-stderr-word
  tl_assert_single_context_json h05
  tl_context_has '테스트 목록' h05-context-word
  tl_context_has "$f1/requirement-spec.md" h05-context-path
}

test_tl_h06_emergency_with_req_check_gives_a_single_stdout_json() { # H5 요구 대조와 함께 걸린 긴급에서 stdout의 JSON은 하나다
  local f1; f1=$(tl_folder f1)
  tl_spec_empty "$f1"; tl_log_violation "$f1"; tl_state auto 0 1 1 "$f1"
  tl_l1 Write
  tl_assert_exit 0 h06-exit0
  tl_assert_single_context_json h06
  tl_context_has '요구 대조' h06-json-is-req-check
  tl_context_lacks '테스트 목록' h06-json-not-test-list
  tl_err_has '테스트 목록' h06-stderr-test-list-line
  [ "$(tl_count_lines "$HOOK_STDERR")" = 2 ] || { tl_hdbg; fail h06-two-stderr-lines; }
}

test_tl_h07_worker_write_gets_the_same_decision() { # H6 워커의 쓰기도 같은 판정이다
  local f1; f1=$(tl_folder f1)
  tl_spec_empty "$f1"; tl_state auto 0 0 1 "$f1"
  tl_l1 Write agent-7
  tl_assert_list_block "$f1/requirement-spec.md" h07
  tl_err_has '비었다' h07-reason-empty
}

test_tl_h08_lazy_gets_the_same_decision_and_blocked_write_sets_no_pending() { # H6 lazy에서도 같은 판정이고 막힌 쓰기는 PENDING을 세우지 않는다
  local f1; f1=$(tl_folder f1)
  # PENDING_GATE=1 — 목록 판정이 PENDING 판정보다 앞이어야 목록 메시지로 막히고, 상태는 1 그대로다(req-check-gate b05 와 같은 꼴).
  tl_spec_empty "$f1"; tl_state lazy 1 0 1 "$f1"
  tl_l1 Edit
  tl_assert_list_block "$f1/requirement-spec.md" h08
  tl_err_lacks '이해 게이트가 미처리' h08-not-pending-message
  assert_state PENDING_GATE 1 h08-pending-unchanged
}

test_tl_h09_writing_the_spec_itself_is_not_blocked() { # H6 명세를 고치는 쓰기는 막지 않는다
  local f1; f1=$(tl_folder f1)
  tl_spec_empty "$f1"; tl_state auto 0 0 1 "$f1"
  tl_run "$(tl_json PreToolUse Edit "$f1/requirement-spec.md")"
  tl_assert_exit 0 h09-exit0
  tl_err_lacks '테스트 목록' h09-no-test-list-message
}

test_tl_h10_post_tool_use_does_not_run_the_list_check() { # H6 PostToolUse 에서는 목록 검사가 돌지 않는다(구현 워커가 더한 갈림길 — R3)
  local f1; f1=$(tl_folder f1)
  tl_spec_empty "$f1"; tl_state auto 0 0 1 "$f1"
  tl_run "$(tl_json PostToolUse Write "$REPO/$TL_L1" agent-1)"
  tl_assert_exit 0 h10-exit0
  tl_err_lacks '테스트 목록' h10-no-test-list-message
}

# ══ 연결 — 2 ═════════════════════════════════════════════════════════════════════════

test_tl_c01_real_template_copied_as_is_is_blocked_as_empty_not_undecidable() { # H7 실제 명세 틀을 그대로 복사한 명세는 판정 불가가 아니라 비었다로 막힌다
  local template="$HOOKS_DIR/../templates/requirement-spec.md" f1
  [ -f "$template" ] || fail c01-template-exists
  grep -qxF -- "$TL_MARK" "$template" || { echo "  [dbg] 틀에 표지 줄(줄 전체)이 없다: $TL_MARK"; fail c01-template-has-marker; }
  grep -qxF -- "$TL_HEAD" "$template" || { echo "  [dbg] 틀에 머리 줄(줄 전체)이 없다: $TL_HEAD"; fail c01-template-has-header; }
  f1=$(tl_folder f1)
  cp -- "$template" "$f1/requirement-spec.md"
  tl_state auto 0 0 1 "$f1"
  tl_l1 Write
  tl_assert_list_block "$f1/requirement-spec.md" c01
  tl_err_has '비었다' c01-reason-empty
}

test_tl_c02_req_check_violation_with_empty_list_shows_only_the_req_check_message() { # K4 요구 대조가 걸린 상태에서 목록도 비었으면 요구 대조의 메시지만 그대로 나온다
  local f1 without with; f1=$(tl_folder f1)
  tl_log_violation "$f1"; tl_state auto 0 0 1 "$f1"
  [ ! -e "$f1/requirement-spec.md" ] || fail c02-fixture-no-spec
  tl_l1 Write none without
  tl_assert_exit 2 c02-without-list-exit2
  tl_err_has '요구 대조' c02-without-list-req-check
  without=$HOOK_STDERR
  tl_spec_empty "$f1"
  tl_l1 Write none with
  tl_assert_exit 2 c02-with-list-exit2
  tl_err_lacks '테스트 목록' c02-no-test-list-message
  with=$HOOK_STDERR
  [ "$without" = "$with" ] || { echo "  [dbg] without=${without:0:300}"; echo "  [dbg] with=${with:0:300}"; fail c02-same-stderr; }
  [ -z "$HOOK_STDOUT" ] || { tl_hdbg; fail c02-no-stdout; }
}

# ══ review 모드 — 3(통합 명세 docs/plans/2026-12-19/deploy-integration/requirement-spec.md I2 · I3 · D03) ══════════
# 함께 읽기 게이트(review_gate)의 상태는 log 의 요구 대조 표로 만든다(review-mode.sh 의 rv_log_wait 와 같은 꼴):
#   열림 줄만 → 게이트 풀림 / 닫은 task(넷째 칸 찬 줄 — 요구 대조는 걸리지 않는다) + 열림 task · 통과 기록 없음 → 함께 읽기 대기.
TL_RV_OPEN_ROW='| T02 | 명세 3 | 요구 c | | 열림 |'
tl_log_review_open() { # <폴더> — 열림 줄 하나: 함께 읽기 게이트가 걸리지 않는다
  printf '%s\n' '# 작업 log' '' '## 요구 대조' '' "$TL_RQ_MARK" "$TL_RQ_HEAD" '|---|---|---|---|---|' \
    "$TL_RV_OPEN_ROW" '' '## 고장 내기' > "$1/log.md"
}
tl_log_review_wait() { # <폴더> — T01 닫음(찬 줄) + T02 열림, REVIEWED 없음: 함께 읽기 대기(T01)
  printf '%s\n' '# 작업 log' '' '## 요구 대조' '' "$TL_RQ_MARK" "$TL_RQ_HEAD" '|---|---|---|---|---|' \
    '| T01 | 명세 1 | 요구 a | src/app.sh:1 c1 | 닫음 |' "$TL_RV_OPEN_ROW" '' '## 고장 내기' > "$1/log.md"
}
TL_RV_WORD='[gate-guard] review'          # 함께 읽기 게이트 메시지의 머리(review_gate 의 모든 갈래가 이 글로 시작한다)
TL_RV_WAIT_WORD='함께 읽지 않았다'          # 그 가운데 대기 갈래의 낱말

test_tl_h11_review_mode_empty_list_blocks_l1_write_with_the_same_message_as_auto() { # I2 review 모드에서 목록이 비었으면 L1 쓰기를 막고 메시지가 auto와 같다
  local f1 auto_exit auto_out auto_err; f1=$(tl_folder f1)
  tl_log_review_open "$f1"
  # 고정 자료 확인: 이 log 로는 review 모드에서 함께 읽기 게이트가 걸리지 않는다(목록이 차면 통과) — 아래 막힘은 목록 검사의 것이다.
  tl_spec_filled "$f1"; tl_state review 0 0 1 "$f1"
  tl_l1 Write agent-1 fixture
  tl_assert_exit 0 h11-fixture-review-gate-open
  tl_err_lacks "$TL_RV_WORD" h11-fixture-no-review-message
  # 같은 명세(빈 목록) · 같은 대상 · 같은 쓰는 이(메인)로 auto 와 review 를 각각 부른다.
  tl_spec_empty "$f1"
  tl_state auto 0 0 1 "$f1"; tl_l1 Write none auto
  tl_assert_list_block "$f1/requirement-spec.md" h11-auto
  tl_err_has '비었다' h11-auto-reason-empty
  auto_exit=$HOOK_EXIT; auto_out=$HOOK_STDOUT; auto_err=$HOOK_STDERR
  tl_state review 0 0 1 "$f1"; tl_l1 Write none review
  tl_assert_list_block "$f1/requirement-spec.md" h11-review
  [ "$HOOK_EXIT" = "$auto_exit" ] || { tl_hdbg; fail h11-same-exit; }
  [ "$HOOK_STDERR" = "$auto_err" ] || { echo "  [dbg] auto=${auto_err:0:300}"; echo "  [dbg] review=${HOOK_STDERR:0:300}"; fail h11-same-stderr; }
  [ "$HOOK_STDOUT" = "$auto_out" ] || { echo "  [dbg] auto-out=${auto_out:0:200} review-out=${HOOK_STDOUT:0:200}"; fail h11-same-stdout; }
}

test_tl_h12_review_mode_list_with_review_gate_shows_only_list_message_and_filled_list_shows_review_gate_message() { # I3 review 모드에서 목록과 함께 읽기 게이트가 함께 걸리면 목록의 메시지만 나오고, 목록이 차면 함께 읽기 게이트의 메시지가 나온다
  local f1; f1=$(tl_folder f1)
  tl_log_review_wait "$f1"; tl_state review 0 0 1 "$f1"
  # (가) 둘 다 걸림: 목록의 메시지가 있고 함께 읽기 게이트의 메시지는 없다(review_gate 를 먼저 부르면 목록 낱말이 없어 실패).
  #     쓰는 이 = 워커 — review 모드에서 워커의 쓰기도 목록 검사로 막힌다.
  tl_spec_empty "$f1"
  tl_l1 Write agent-1 both
  tl_assert_list_block "$f1/requirement-spec.md" h12-both
  tl_err_has '비었다' h12-both-reason-empty
  tl_err_lacks "$TL_RV_WORD" h12-both-no-review-message
  # (나) 목록만 채움: 같은 log 그대로 — 함께 읽기 게이트의 메시지가 나오고 목록의 메시지는 없다.
  tl_spec_filled "$f1"
  tl_l1 Write none filled
  tl_assert_exit 2 h12-filled-exit2
  tl_err_has "$TL_RV_WORD" h12-filled-review-message
  # 아래 둘(대기 낱말 · T01)은 고정 자료가 대기 갈래를 만드는지의 확인이다.
  tl_err_has "$TL_RV_WAIT_WORD" h12-filled-review-wait
  tl_err_has 'T01' h12-filled-review-task
  tl_err_lacks '테스트 목록' h12-filled-no-list-message
}

test_tl_h13_review_mode_req_check_with_empty_list_and_review_wait_shows_only_the_req_check_message() { # I3 review 모드에서 요구 대조 위반 · 빈 목록 · 함께 읽기 대기가 함께 걸리면 요구 대조의 메시지만 나온다(필요성 리뷰가 더한 갈림길)
  local f1; f1=$(tl_folder f1)
  tl_spec_empty "$f1"; tl_state review 0 0 1 "$f1"
  # 고정 자료 확인: 대기 log + 빈 목록이면 요구 대조는 걸리지 않고 다음 검사가 막는다 — 아래 위반 줄만 더하면 셋이 함께 걸린다.
  tl_log_review_wait "$f1"
  tl_l1 Write none fixture
  tl_assert_exit 2 h13-fixture-exit2
  tl_err_lacks '요구 대조' h13-fixture-no-req-check
  # 위반 줄(닫음 + 넷째 칸 빈 칸)을 더한다 — 닫은 task 는 함께 읽기 대기에도 든다.
  printf '%s\n' '# 작업 log' '' '## 요구 대조' '' "$TL_RQ_MARK" "$TL_RQ_HEAD" '|---|---|---|---|---|' \
    '| T00 | 명세 0 | 요구-닫음-빈칸 | | 닫음 |' '| T01 | 명세 1 | 요구 a | src/app.sh:1 c1 | 닫음 |' "$TL_RV_OPEN_ROW" '' '## 고장 내기' > "$f1/log.md"
  tl_l1 Write none all
  tl_assert_exit 2 h13-all-exit2
  tl_err_has '요구 대조' h13-all-req-check
  tl_err_lacks '테스트 목록' h13-all-no-list-message
  tl_err_lacks "$TL_RV_WORD" h13-all-no-review-message
  [ -z "$HOOK_STDOUT" ] || { tl_hdbg; fail h13-no-stdout; }
}
