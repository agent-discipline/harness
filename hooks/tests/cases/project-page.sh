# project-page.sh — 프로젝트 리뷰 페이지 도구 `tools/review-page/build_project_page.py` 시험 (project-review task 01)
# 계약 정본: docs/plans/2026-12-20/project-review/requirement-spec.md P2(파일 빠짐없음) · P3(줄 빠짐없음) · P4(덩어리 칸)
#            · P6 + task 01 브리핑의 도구 계약(부르는 법 · project.json · <id>.json · 종료 코드 · stdout 끝줄).
# 설계: blind 테스트 워커(구현 미열람). 기대값(종료 코드 · 파일 수 · 줄 번호 · 낱말)은 손으로 적는다 — 도우미는 git 에서
#   줄 수를 세거나 배정을 계산하지 않는다(도구의 답을 미리 내는 그린 위장 방지).
# 덩어리 설명 칸은 기존 c<N>.json 덩어리와 같은 이름(title · what · why · review · talk · starts)을 쓴다(review-with-user 규칙 9).
# 관례: sandbox_init 이 각 테스트 앞에서 $REPO(main 에 README.md 한 줄 "base" 커밋 하나)를 만든다. 테스트 이름은 러너의
#   수집 정규식(`test_[a-z0-9_]+`)에 맞춘 영문 규칙 문장, 사례 id(pp_NN)는 이름 앞머리.
# 도구가 없으면 건너뜀이 아니라 실패(tool-missing)다 — python3 가 없을 때만 건너뛴다.

# ── 잡는 낱말 (계약에 적힌 그대로) ──────────────────────────────────────────
PP_W_UNASSIGNED='배정 안 된 파일'
PP_W_TWO_UNITS='두 단위에 속한 파일'
PP_W_NOT_READ='아직 읽지 않음'

# ── 준비 · 실행 ─────────────────────────────────────────────────────────────
pp_setup() {
  command -v python3 >/dev/null 2>&1 || skip_test no-python3
  PP_TOOL="$HOOKS_DIR/../tools/review-page/build_project_page.py"
  [ -f "$PP_TOOL" ] || fail tool-missing
  PP_REPO=$REPO
  pp_out out
}
pp_git() { git -C "$PP_REPO" -c user.email=t@test -c user.name=t -c core.autocrlf=false "$@"; }
pp_put() { # <저장소 안 경로> <글 — 바이트 그대로>
  mkdir -p "$(dirname "$PP_REPO/$1")"
  printf '%s' "$2" > "$PP_REPO/$1"
}
pp_commit() { # <메시지> → 새 커밋 SHA
  pp_git add -A >/dev/null 2>&1
  pp_git commit -qm "$1" >/dev/null 2>&1
  pp_git rev-parse HEAD
}
pp_out() { # <이름> → PP_OUT = sandbox 안 새 페이지 폴더(data/ 만 있음 — 저장소 밖)
  PP_OUT="$SANDBOX/$1"
  mkdir -p "$PP_OUT/data"
}
pp_run() { # → HOOK_EXIT · HOOK_STDOUT · HOOK_STDERR (lib.sh assert_* 를 그대로 쓴다)
  set +e
  HOOK_STDOUT=$(env HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    XDG_CONFIG_HOME="$XDG_DIR" python3 "$PP_TOOL" "$PP_REPO" "$PP_OUT" 2>"$SANDBOX/pp.err")
  HOOK_EXIT=$?
  set -e
  HOOK_STDERR=$(cat "$SANDBOX/pp.err")
}

# ── 입력 데이터 ─────────────────────────────────────────────────────────────
pp_read() { # <id> <제목> <파일 또는 패턴...> → read 단위 JSON 한 줄
  local id=$1 title=$2; shift 2
  jq -cn --arg id "$id" --arg t "$title" --args '{id: $id, title: $t, kind: "read", files: $ARGS.positional}' "$@"
}
pp_skip() { # <id> <제목> <까닭> <파일 또는 패턴...> → skip 단위 JSON 한 줄
  local id=$1 title=$2 reason=$3; shift 3
  jq -cn --arg id "$id" --arg t "$title" --arg r "$reason" --args \
    '{id: $id, title: $t, kind: "skip", reason: $r, files: $ARGS.positional}' "$@"
}
pp_project() { # <head — 빈 글이면 칸을 두지 않음> <단위 JSON...> → $PP_OUT/data/project.json
  local head=$1 units; shift
  units=$(printf '%s\n' "$@" | jq -cs '.')
  jq -n --arg h "$head" --argjson u "$units" \
    '{target: {label: "시험 프로젝트"}, summary: "시험 요약", units: $u} + (if $h == "" then {} else {head: $h} end)' \
    > "$PP_OUT/data/project.json"
}
pp_chunk() { # <파일> <시작> <끝> <starts — 시작 줄에 든 글> → 덩어리 JSON 한 줄
  jq -cn --arg f "$1" --argjson a "$2" --argjson b "$3" --arg s "$4" \
    '{file: $f, lines: [$a, $b], starts: $s, title: "덩어리", what: ["시험 덩어리"], why: ["시험"], review: [], talk: []}'
}
pp_unit_data() { # <id> <덩어리 JSON...> → $PP_OUT/data/<id>.json
  local id=$1 chunks; shift
  chunks=$(printf '%s\n' "$@" | jq -cs '.')
  jq -n --argjson c "$chunks" '{chunks: $c}' > "$PP_OUT/data/$id.json"
}
pp_jq_edit() { # <파일> <jq 필터>
  jq "$2" "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# ── assert ───────────────────────────────────────────────────────────────────
pp_html_cksums() { # → 페이지 폴더 바로 아래 html 파일의 이름 · 바이트(cksum)
  (cd "$PP_OUT" && find . -maxdepth 1 -name '*.html' -type f | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done)
}
pp_assert_no_html() { # <assert-id> — 페이지 폴더에 html 이 하나도 없다
  local hits; hits=$(find "$PP_OUT" -maxdepth 1 -name '*.html')
  [ -z "$hits" ] || { echo "  [dbg] 있으면 안 됨: $hits"; fail "$1"; }
}
pp_assert_last_line() { # <기대 끝줄> <assert-id>
  local last; last=$(printf '%s\n' "$HOOK_STDOUT" | sed '/^$/d' | tail -n 1)
  [ "$last" = "$1" ] || { echo "  [dbg] last='$last' want='$1'"; fail "$2"; }
}
pp_assert_input_error() { # <assert-id> — 종료 2 · stderr 에 까닭 · traceback 아님 · html 없음
  assert_exit 2 "$1-exit2"
  [ -n "$HOOK_STDERR" ] || fail "$1-stderr-reason"
  assert_stderr_no_match 'Traceback' "$1-no-traceback"
  pp_assert_no_html "$1-no-html"
}
pp_assert_check_fail() { # <assert-id> — 종료 1 · 성공 끝줄 없음 · html 없음
  assert_exit 1 "$1-exit1"
  assert_stdout_no_match '단위 [0-9]+ · 읽음' "$1-no-success-line"
  pp_assert_no_html "$1-no-html"
}

# 끝줄의 `읽음 A · 읽지 않음 B` = read 단위에 속한 파일 수 · skip 단위에 속한 파일 수(A + B = 파일 N).
# 공통 자료: a.txt 5 줄 · b.txt 2 줄. u01(read) = README.md · a.txt, u02(skip) = b.txt.
pp_two_files() {
  pp_put a.txt $'line-1\nline-2\nline-3\nline-4\nline-5\n'
  pp_put b.txt $'bee-1\nbee-2\n'
  pp_commit two-files >/dev/null
  pp_two_files_project
}
pp_two_files_project() { # 커밋 없이 project.json 만 다시 쓴다 — 바뀐 것 없는 커밋은 실패(종료 1)해 set -e 로 시험이 죽는다
  pp_project "" "$(pp_read u01 '읽을 단위' README.md a.txt)" "$(pp_skip u02 '읽지 않을 단위' '시험 자료' b.txt)"
}

# ── pp_01 · 성공 한 건 ──────────────────────────────────────────────────────
test_pp_01_full_assignment_and_full_lines_write_map_and_unit_page() { # P2 · P3 · 지도 · 끝줄
  pp_setup
  pp_put src/a.py $'alpha_one = 1\nalpha_two = 2\nalpha_three = 3\n'
  pp_put src/lib/b.py $'beta_one = 1\nbeta_two = 2\n'
  : > "$PP_REPO/src/empty.txt"
  printf 'png\000\001\002bin' > "$PP_REPO/src/logo.bin"
  pp_put deps.lock $'dep-a 1.0\n'
  pp_commit fixture >/dev/null
  [ "$(pp_git ls-tree -r --name-only HEAD | wc -l | tr -d ' ')" = "6" ] || fail pp01-fixture-six-files
  pp_project "" "$(pp_read u01 '공통 코드' README.md 'src/**')" "$(pp_skip u02 '잠금 파일' '생성물이라 읽지 않는다' '*.lock')"
  # 읽는 차례: b.py → a.py → README.md (파일 차례가 아님). 빈 파일 · 바이너리는 덩어리 없음.
  pp_unit_data u01 "$(pp_chunk src/lib/b.py 1 2 beta_one)" "$(pp_chunk src/a.py 1 3 alpha_one)" "$(pp_chunk README.md 1 1 base)"
  pp_run
  assert_exit 0 pp01-exit0
  # 읽음 5 = README.md · src/a.py · src/lib/b.py · src/empty.txt · src/logo.bin, 읽지 않음 1 = deps.lock
  pp_assert_last_line '파일 6 · 단위 2 · 읽음 5 · 읽지 않음 1 · 페이지 1' pp01-last-line
  [ -s "$PP_OUT/index.html" ] || fail pp01-index-written
  [ -s "$PP_OUT/u01.html" ] || fail pp01-unit-page-written
  [ ! -e "$PP_OUT/u02.html" ] || fail pp01-no-skip-page
  # 지도: 제목 · 파일 목록 · skip 의 까닭 · 페이지 링크
  assert_file_contains "$PP_OUT/index.html" '공통 코드' pp01-index-title-u01
  assert_file_contains "$PP_OUT/index.html" '잠금 파일' pp01-index-title-u02
  assert_file_contains "$PP_OUT/index.html" 'src/lib/b.py' pp01-index-file-list
  assert_file_contains "$PP_OUT/index.html" 'deps.lock' pp01-index-skip-file
  assert_file_contains "$PP_OUT/index.html" '생성물이라 읽지 않는다' pp01-index-skip-reason
  assert_file_contains "$PP_OUT/index.html" 'u01.html' pp01-index-link
  # 단위 페이지: 모든 줄 · 덩어리 차례대로
  local w
  for w in alpha_one alpha_two alpha_three beta_one beta_two; do
    assert_file_contains "$PP_OUT/u01.html" "$w" "pp01-page-line-$w"
  done
  python3 -I - "$PP_OUT/u01.html" <<'PY' || fail pp01-page-reading-order
import sys
p = open(sys.argv[1], encoding="utf-8").read()
b, a = p.find("beta_two"), p.find("alpha_one")
sys.exit(0 if 0 <= b < a else 1)
PY
}

# ── pp_02 · 배정 안 된 파일 ─────────────────────────────────────────────────
test_pp_02_unassigned_file_fails_listing_it() { # P2
  pp_setup
  pp_two_files
  pp_put stray.txt $'stray\n'
  pp_commit stray >/dev/null
  pp_run
  pp_assert_check_fail pp02
  assert_stdout_match "$PP_W_UNASSIGNED 1개:" pp02-word-count
  assert_stdout_match 'stray\.txt' pp02-names-path
  assert_stdout_no_match "$PP_W_TWO_UNITS" pp02-not-two-units
}

# ── pp_03 · 두 단위에 속한 파일 ─────────────────────────────────────────────
test_pp_03_file_in_two_units_fails_naming_both_units() { # P2
  pp_setup
  pp_two_files
  pp_project "" "$(pp_read u01 '읽을 단위' README.md a.txt)" "$(pp_skip u02 '읽지 않을 단위' '시험 자료' b.txt '*.txt')"
  pp_run
  pp_assert_check_fail pp03
  assert_stdout_match "$PP_W_TWO_UNITS 1개:" pp03-word-count
  assert_stdout_match 'a\.txt \(u01, u02\)' pp03-names-path-and-units
  assert_stdout_no_match 'b\.txt \(' pp03-b-only-in-u02   # b.txt 는 u02 의 두 패턴에 맞지만 단위는 하나
  assert_stdout_no_match "$PP_W_UNASSIGNED" pp03-not-unassigned
}

# ── pp_04 · skip 에 까닭 없음 ───────────────────────────────────────────────
test_pp_04_skip_unit_without_reason_is_input_error() { # P2 "까닭과 함께" · 입력 오류
  pp_setup
  pp_two_files
  pp_jq_edit "$PP_OUT/data/project.json" '.units[1] |= del(.reason)'
  pp_run
  pp_assert_input_error pp04-absent
  pp_out out2
  pp_two_files_project
  pp_jq_edit "$PP_OUT/data/project.json" '.units[1].reason = ""'
  pp_run
  pp_assert_input_error pp04-empty
}

# ── pp_05 · 맞는 파일이 없는 패턴 ───────────────────────────────────────────
test_pp_05_pattern_matching_no_file_is_input_error() {
  pp_setup
  pp_two_files
  pp_project "" "$(pp_read u01 '읽을 단위' README.md a.txt 'nowhere/**')" "$(pp_skip u02 '읽지 않을 단위' '시험 자료' b.txt)"
  pp_run
  pp_assert_input_error pp05
  assert_stderr_match 'nowhere/' pp05-names-pattern
}

# ── pp_06 · `*` 는 `/` 를 넘지 않고 `**` 는 넘는다 ──────────────────────────
test_pp_06_single_star_stops_at_slash_double_star_crosses() {
  pp_setup
  pp_put top.txt $'top\n'
  pp_put d/x.txt $'x\n'
  pp_put d/e/y.txt $'y\n'
  pp_commit tree >/dev/null
  # ① `*.txt` 는 top.txt 만, `d/*` 는 d/x.txt 만 — d/e/y.txt 가 남는다
  pp_project "" "$(pp_skip u01 '모두' '시험 자료' README.md '*.txt' 'd/*')"
  pp_run
  pp_assert_check_fail pp06-single
  assert_stdout_match "$PP_W_UNASSIGNED 1개:" pp06-single-count
  assert_stdout_match 'd/e/y\.txt' pp06-single-names-deep
  assert_stdout_no_match "$PP_W_TWO_UNITS" pp06-single-not-two-units
  # ② `d/**` 는 d/x.txt · d/e/y.txt 둘 다
  pp_out out2
  pp_project "" "$(pp_skip u01 '모두' '시험 자료' README.md '*.txt' 'd/**')"
  pp_run
  assert_exit 0 pp06-double-exit0
  pp_assert_last_line '파일 4 · 단위 1 · 읽음 0 · 읽지 않음 4 · 페이지 0' pp06-double-last-line   # 넷 모두 skip 단위
}

# ── pp_07 · 줄 빠짐 ──────────────────────────────────────────────────────────
test_pp_07_missing_lines_in_read_unit_fail() { # P3
  pp_setup
  pp_two_files
  pp_unit_data u01 "$(pp_chunk README.md 1 1 base)" "$(pp_chunk a.txt 1 3 line-1)"
  pp_run
  pp_assert_check_fail pp07
  assert_stdout_match 'a\.txt' pp07-names-file
}

# ── pp_08 · 줄 겹침 ──────────────────────────────────────────────────────────
test_pp_08_overlapping_lines_in_read_unit_fail() { # P3 "정확히 한 번"
  pp_setup
  pp_two_files
  pp_unit_data u01 "$(pp_chunk README.md 1 1 base)" "$(pp_chunk a.txt 1 3 line-1)" "$(pp_chunk a.txt 3 5 line-3)"
  pp_run
  pp_assert_check_fail pp08
  assert_stdout_match 'a\.txt' pp08-names-file
}

# ── pp_09 · 단위 밖 파일을 가리킨 덩어리 ────────────────────────────────────
test_pp_09_chunk_on_file_outside_the_unit_fails() { # P3
  pp_setup
  pp_two_files
  pp_unit_data u01 "$(pp_chunk README.md 1 1 base)" "$(pp_chunk a.txt 1 5 line-1)" "$(pp_chunk b.txt 1 2 bee-1)"
  pp_run
  pp_assert_check_fail pp09
  assert_stdout_match 'b\.txt' pp09-names-file
}

# ── pp_16 · 파일 범위 밖 줄 ─────────────────────────────────────────────
test_pp_16_chunk_lines_beyond_file_end_fail() { # P3 — a.txt 는 5 줄
  pp_setup
  pp_two_files
  pp_unit_data u01 "$(pp_chunk README.md 1 1 base)" "$(pp_chunk a.txt 1 6 line-1)"
  pp_run
  pp_assert_check_fail pp16
  assert_stdout_match 'a\.txt' pp16-names-file
}

# ── pp_10 · 데이터 없는 read 단위는 실패가 아니다 ────────────────────────────
test_pp_10_read_unit_without_data_is_shown_as_not_read_yet() {
  pp_setup
  pp_two_files
  pp_run
  assert_exit 0 pp10-exit0
  pp_assert_last_line '파일 3 · 단위 2 · 읽음 2 · 읽지 않음 1 · 페이지 0' pp10-last-line   # README.md · a.txt / b.txt
  [ -s "$PP_OUT/index.html" ] || fail pp10-index-written
  [ ! -e "$PP_OUT/u01.html" ] || fail pp10-no-unit-page
  assert_file_contains "$PP_OUT/index.html" "$PP_W_NOT_READ" pp10-not-read-word
  assert_file_not_contains "$PP_OUT/index.html" 'u01.html' pp10-no-link
}

# ── pp_11 · 실패하면 html 을 새로 쓰지 않는다 ───────────────────────────────
test_pp_11_failed_check_leaves_existing_html_byte_for_byte() {
  pp_setup
  pp_two_files
  pp_unit_data u01 "$(pp_chunk README.md 1 1 base)" "$(pp_chunk a.txt 1 5 line-1)"
  pp_run
  assert_exit 0 pp11-good-exit0
  local before; before=$(pp_html_cksums)
  printf '%s\n' "$before" | grep -q 'index.html' || fail pp11-snapshot-index
  printf '%s\n' "$before" | grep -q 'u01.html' || fail pp11-snapshot-unit
  # 제목을 바꿔 다시 쓰면 바이트가 달라지게 하고, 줄을 빠뜨려 실패시킨다(종료 1)
  pp_jq_edit "$PP_OUT/data/project.json" '.units[0].title = "바뀐 제목"'
  pp_jq_edit "$PP_OUT/data/u01.json" '.chunks[1].lines = [1, 4]'
  pp_run
  assert_exit 1 pp11-check-exit1
  [ "$(pp_html_cksums)" = "$before" ] || { echo "  [dbg] after=$(pp_html_cksums | tr '\n' '~')"; fail pp11-check-same-bytes; }
  # 입력 오류(종료 2)도 같다
  pp_jq_edit "$PP_OUT/data/u01.json" '.chunks[1].lines = [1, 5]'
  pp_jq_edit "$PP_OUT/data/project.json" '.units[0].kind = "maybe"'
  pp_run
  assert_exit 2 pp11-input-exit2
  [ "$(pp_html_cksums)" = "$before" ] || { echo "  [dbg] after=$(pp_html_cksums | tr '\n' '~')"; fail pp11-input-same-bytes; }
}

# ── pp_12 · 커밋의 내용을 싣는다(작업 트리 아님) ────────────────────────────
test_pp_12_page_shows_committed_content_not_working_tree() {
  pp_setup
  pp_two_files
  pp_put a.txt $'line-1\nline-2\nline-3\nline-4\nworktree-only-5\nworktree-only-6\n'   # 커밋하지 않음
  pp_unit_data u01 "$(pp_chunk README.md 1 1 base)" "$(pp_chunk a.txt 1 5 line-1)"
  pp_run
  assert_exit 0 pp12-exit0
  assert_file_contains "$PP_OUT/u01.html" 'line-5' pp12-committed-line
  assert_file_not_contains "$PP_OUT/u01.html" 'worktree-only' pp12-no-worktree-line
}

# ── pp_13 · 표 없음 · 이스케이프 ────────────────────────────────────────────
test_pp_13_pages_have_no_table_and_escape_text() {
  # 글 칸마다 다른 표지 글을 넣는다 — 만들어진 html 모두에서 날것 0 번 · 이스케이프 꼴 1 번 이상.
  pp_setup
  local wp='p<x-path>&.txt'   # 파일 이름에 < 와 &
  pp_put x.html $'<x-code>codeline()</x-code>\nplain\n'
  pp_put "$wp" $'path-file\n'
  pp_put b.txt $'bee\n'
  pp_commit markup >/dev/null
  pp_git ls-tree -r --name-only -z HEAD | tr '\0' '\n' | grep -qxF "$wp" || fail pp13-fixture-path
  jq -n --arg wp "$wp" '{target: {label: "<x-label>"}, summary: "<x-summary> a&b \"q\"",
    units: [{id: "u01", title: "<x-read-title>", kind: "read", reason: "<x-read-reason>", files: ["README.md", "x.html", $wp]},
            {id: "u02", title: "<x-skip-title>", kind: "skip", reason: "<x-skip-reason>", files: ["b.txt"]}]}' \
    > "$PP_OUT/data/project.json"
  local mk='{title: "<x-chunk-title>", what: ["<x-what>"], why: ["<x-why>"], review: ["<x-review>"], talk: ["<x-talk>"]}'
  jq -n --arg wp "$wp" "$mk as \$m | {chunks: [
      (\$m + {file: \"README.md\", lines: [1, 1], starts: \"base\"}),
      (\$m + {file: \"x.html\", lines: [1, 2], starts: \"x-code\"}),
      (\$m + {file: \$wp, lines: [1, 1], starts: \"path-file\"})]}" > "$PP_OUT/data/u01.json"
  pp_run
  assert_exit 0 pp13-exit0
  [ -s "$PP_OUT/index.html" ] && [ -s "$PP_OUT/u01.html" ] || fail pp13-pages-exist   # 빈 검사로 통과하지 않게
  local all="$SANDBOX/all.html" m
  cat "$PP_OUT"/*.html > "$all"
  for m in x-label x-summary x-read-title x-read-reason x-skip-title x-skip-reason \
           x-chunk-title x-what x-why x-review x-talk x-path x-code; do
    if grep -qF "<$m>" "$all"; then fail "pp13-raw-$m"; fi
    grep -qF "&lt;$m&gt;" "$all" || fail "pp13-escaped-$m"
  done
  grep -qF '&lt;x-path&gt;&amp;.txt' "$all" || fail pp13-escaped-path-amp
  # & 와 " (summary 한 칸): 날것 0 번 · 엔티티 꼴 1 번 이상
  if grep -qF 'a&b' "$all"; then fail pp13-raw-amp; fi
  grep -qF 'a&amp;b' "$all" || fail pp13-escaped-amp
  if grep -qF '"q"' "$all"; then fail pp13-raw-quote; fi
  grep -qE '(&quot;|&#34;|&#x22;)q(&quot;|&#34;|&#x22;)' "$all" || fail pp13-escaped-quote
  local hits; hits=$(grep -il '<table' "$PP_OUT"/*.html || true)
  [ -z "$hits" ] || { echo "  [dbg] <table in: $hits"; fail pp13-no-table; }
}

# ── pp_14 · 대상 저장소를 바꾸지 않는다 ─────────────────────────────────────
test_pp_14_target_repo_status_and_head_unchanged() { # 4절 금지영역
  pp_setup
  pp_two_files
  pp_put a.txt $'line-1\nchanged-in-worktree\n'   # 고친 파일과 추적 밖 파일이 있는 작업 트리
  pp_put untracked.txt $'u\n'
  pp_unit_data u01 "$(pp_chunk README.md 1 1 base)" "$(pp_chunk a.txt 1 5 line-1)"
  local st0 h0; st0=$(pp_git status --porcelain); h0=$(pp_git rev-parse HEAD)
  [ -n "$st0" ] || fail pp14-fixture-dirty
  pp_run
  assert_exit 0 pp14-exit0
  [ "$(pp_git status --porcelain)" = "$st0" ] || { echo "  [dbg] status=$(pp_git status --porcelain | tr '\n' '~')"; fail pp14-status-same; }
  [ "$(pp_git rev-parse HEAD)" = "$h0" ] || fail pp14-head-same
  [ "$(cat "$PP_REPO/a.txt")" = $'line-1\nchanged-in-worktree' ] || fail pp14-worktree-file-same
}

# ── pp_15 · 입력 오류는 종료 2 ──────────────────────────────────────────────
test_pp_15_invalid_input_exits_2() {
  pp_setup
  pp_two_files
  # ① kind 가 read · skip 이 아님
  pp_jq_edit "$PP_OUT/data/project.json" '.units[0].kind = "maybe"'
  pp_run
  pp_assert_input_error pp15-kind
  # ② 단위 id 중복
  pp_out out2
  pp_project "" "$(pp_read u01 '읽을 단위' README.md a.txt)" "$(pp_skip u01 '같은 id' '시험 자료' b.txt)"
  pp_run
  pp_assert_input_error pp15-dup-id
  # ③ head 를 못 찾음
  pp_out out3
  pp_project "0000000000000000000000000000000000000bad" "$(pp_read u01 '읽을 단위' README.md a.txt)" "$(pp_skip u02 '읽지 않을 단위' '시험 자료' b.txt)"
  pp_run
  pp_assert_input_error pp15-bad-head
  # ④ id 꼴 위반(`[a-z0-9_-]+` 가 아님 — 대문자 · 공백)
  pp_out out5
  pp_project "" "$(pp_read 'U 01' '읽을 단위' README.md a.txt)" "$(pp_skip u02 '읽지 않을 단위' '시험 자료' b.txt)"
  pp_run
  pp_assert_input_error pp15-bad-id
  # ⑤ project.json 없음
  pp_out out4
  pp_run
  pp_assert_input_error pp15-no-project
}

# ── pp_17 · 예약된 단위 id ──────────────────────────────────────────────────
test_pp_17_reserved_unit_ids_are_input_errors() { # index · project 는 지도 · 입력 파일 이름과 부딪힌다
  pp_setup
  pp_two_files
  local id
  for id in index project; do
    pp_out "out-$id"
    pp_project "" "$(pp_read "$id" '읽을 단위' README.md a.txt)" "$(pp_skip u02 '읽지 않을 단위' '시험 자료' b.txt)"
    pp_run
    pp_assert_input_error "pp17-$id"
  done
}

# ── pp_18 · 페이지 폴더가 대상 저장소 안 ────────────────────────────────────
test_pp_18_page_folder_inside_target_repo_is_input_error() { # 4절 — 페이지는 대상 저장소 밖
  pp_setup
  pp_two_files
  local outside=$PP_OUT
  PP_OUT="$PP_REPO/pages"
  mkdir -p "$PP_OUT/data"
  cp "$outside/data/project.json" "$PP_OUT/data/"
  local st0; st0=$(pp_git status --porcelain -uall)
  printf '%s\n' "$st0" | grep -q 'pages/data/project.json' || fail pp18-fixture-untracked-data
  pp_run
  pp_assert_input_error pp18
  [ "$(pp_git status --porcelain -uall)" = "$st0" ] || { echo "  [dbg] status=$(pp_git status --porcelain -uall | tr '\n' '~')"; fail pp18-status-same; }
}

# ── pp_19 · 옛 단위 페이지 ──────────────────────────────────────────────────
test_pp_19_successful_run_removes_stale_unit_pages_only() {
  pp_setup
  pp_two_files
  pp_unit_data u01 "$(pp_chunk README.md 1 1 base)" "$(pp_chunk a.txt 1 5 line-1)"
  pp_run
  assert_exit 0 pp19-first-exit0
  [ -s "$PP_OUT/u01.html" ] || fail pp19-first-unit-page
  printf '<p>notes</p>\n' > "$PP_OUT/notes.html"
  local notes0; notes0=$(cksum < "$PP_OUT/notes.html")
  # ① 실패한 실행(입력 오류)에서는 옛 u01.html 이 남는다
  mv "$PP_OUT/data/u01.json" "$SANDBOX/u01.json.keep"
  pp_jq_edit "$PP_OUT/data/project.json" '.units[0].kind = "maybe"'
  pp_run
  assert_exit 2 pp19-fail-exit2
  [ -s "$PP_OUT/u01.html" ] || fail pp19-fail-keeps-unit-page
  # ② 성공한 실행: 데이터가 없어진 u01 의 옛 페이지는 지워지고, project.json 에 없는 이름의 html 은 남는다
  pp_two_files_project
  pp_run
  assert_exit 0 pp19-exit0
  pp_assert_last_line '파일 3 · 단위 2 · 읽음 2 · 읽지 않음 1 · 페이지 0' pp19-last-line
  [ ! -e "$PP_OUT/u01.html" ] || fail pp19-stale-unit-page-removed
  [ -f "$PP_OUT/notes.html" ] || fail pp19-other-html-kept
  [ "$(cksum < "$PP_OUT/notes.html")" = "$notes0" ] || fail pp19-other-html-same-bytes
}

# ── pp_20 · `**/` 는 폴더 0 개에도 맞는다 ───────────────────────────────────
test_pp_20_double_star_slash_matches_zero_folders() {
  pp_setup
  pp_put src/x.txt $'x0\n'
  pp_put src/a/b/x.txt $'x2\n'
  pp_commit tree >/dev/null
  pp_project "" "$(pp_skip u01 '모두' '시험 자료' README.md 'src/**/x.txt')"
  pp_run
  assert_exit 0 pp20-exit0
  pp_assert_last_line '파일 3 · 단위 1 · 읽음 0 · 읽지 않음 3 · 페이지 0' pp20-last-line   # README.md · src/x.txt · src/a/b/x.txt
}

# ── pp_21 · 저장소 밖 심링크가 저장소 안 폴더를 가리키는 페이지 폴더 ───────────
test_pp_21_page_folder_symlink_into_target_repo_is_input_error() { # 4절 — 경로는 실제 위치로 판정
  pp_setup
  pp_two_files
  local outside=$PP_OUT
  mkdir -p "$PP_REPO/inside"
  ln -s "$PP_REPO/inside" "$SANDBOX/link"
  PP_OUT="$SANDBOX/link"
  mkdir -p "$PP_OUT/data"
  cp "$outside/data/project.json" "$PP_OUT/data/"
  local st0; st0=$(pp_git status --porcelain -uall)
  printf '%s\n' "$st0" | grep -q 'inside/data/project.json' || fail pp21-fixture-data-inside-repo
  pp_run
  pp_assert_input_error pp21
  [ "$(pp_git status --porcelain -uall)" = "$st0" ] || { echo "  [dbg] status=$(pp_git status --porcelain -uall | tr '\n' '~')"; fail pp21-status-same; }
}

# ── pp_22 · 저장소 경로를 앞머리로 갖는 옆 폴더는 막지 않는다 ─────────────────
test_pp_22_sibling_folder_with_repo_path_prefix_is_allowed() { # $SANDBOX/repo 옆의 $SANDBOX/repo2
  pp_setup
  pp_out repo2
  case "$PP_OUT" in "$PP_REPO"*) ;; *) fail pp22-fixture-prefix ;; esac
  pp_two_files
  pp_run
  assert_exit 0 pp22-exit0
  [ -s "$PP_OUT/index.html" ] || fail pp22-index-written
}

# ── pp_23 · 지도에서 read 단위의 표지 ───────────────────────────────────────
test_pp_23_read_unit_is_labelled_on_the_map() { # 데이터 없는 read 단위 — 제목에는 그 글이 없다
  pp_setup
  pp_two_files
  pp_project "" "$(pp_read u01 'alpha-title' README.md a.txt)" "$(pp_skip u02 'beta-title' '시험 자료' b.txt)"
  grep -qF '읽을 단위' "$PP_OUT/data/project.json" && fail pp23-fixture-word-not-in-input
  pp_run
  assert_exit 0 pp23-exit0
  assert_file_contains "$PP_OUT/index.html" '읽을 단위' pp23-read-label
}

# ── pp_24 · 대소문자만 바꾼 저장소 경로 아래 페이지 폴더 ─────────────────────
test_pp_24_case_variant_path_into_target_repo_is_input_error() { # 대소문자를 가리지 않는 파일 시스템에서만
  pp_setup
  mkdir -p "$SANDBOX/caseprobe"
  [ -d "$SANDBOX/CASEPROBE" ] || skip_test case-sensitive-filesystem
  local alt; alt="$(dirname "$PP_REPO")/$(basename "$PP_REPO" | tr '[:lower:]' '[:upper:]')"
  [ "$alt" != "$PP_REPO" ] || fail pp24-fixture-alt-differs
  pp_two_files
  local outside=$PP_OUT
  PP_OUT="$alt/pages"
  mkdir -p "$PP_OUT/data"
  cp "$outside/data/project.json" "$PP_OUT/data/"
  local st0; st0=$(pp_git status --porcelain -uall)
  printf '%s\n' "$st0" | grep -q 'pages/data/project.json' || fail pp24-fixture-data-inside-repo
  pp_run
  pp_assert_input_error pp24
  [ "$(pp_git status --porcelain -uall)" = "$st0" ] || { echo "  [dbg] status=$(pp_git status --porcelain -uall | tr '\n' '~')"; fail pp24-status-same; }
}
