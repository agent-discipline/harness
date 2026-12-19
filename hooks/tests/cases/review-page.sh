# review-page.sh — 함께 읽는 리뷰 페이지 생성 도구 `tools/review-page/build_review_page.py` 시험 (task 02)
# 계약 정본: docs/plans/2026-12-19/review-with-user/requirement-spec.md V1~V7 · 5절(도구)
#            + design.md 5.2(부르는 법 · 종료 코드) · 5.3(입력 꼴) · 5.4(검사) · 8.2(rp_01~rp_14)
#            + log.md 진행 중 결정 2026-12-19 11:25 두 줄(task 도중 base 브랜치 합침 = 실패 /
#              작업 폴더 `review/` 아래 페이지 커밋은 기록 커밋이 아니다).
# 설계: blind 테스트 워커(구현 미열람). 기대값(종료 코드 · 줄 수 · 낱말)은 손으로 적고, 고정 자료가 맞는지는
#   시험이 git 에서 따로 얻어 확인한다(rp_numstat). 입력 도우미 rp_file 은 덩어리를 "파일 전체 한 덩어리"로 만들 뿐
#   diff 를 읽거나 줄 수 · 빠짐없음을 계산하지 않는다(도구의 답을 미리 내는 그린 위장 방지).
# 문구: stderr · stdout 문구는 낱말이 달라질 수 있어 핵심 낱말만 잡는다 — 아래 RP_W_* 가 그 전부.
# 관례: sandbox_init 은 러너가 각 테스트 앞에서 부른다($REPO = main 에 init 커밋 하나). 테스트 이름은 러너의
#   수집 정규식(`test_[a-z0-9_]+`)에 맞춘 영문 규칙 문장, 사례 id(rp_NN)는 이름 앞머리.

# ── 잡는 낱말 (구현 워커에게 넘기는 목록) ───────────────────────────────────
RP_W_FAIL='실패:'               # 검사 실패(exit 1)의 stderr 첫 줄 머리 — 예상 밖 예외도 같다(design 5.4 끝, rp_06)
RP_W_LOST='안 실린'             # 덩어리에 들지 않은 줄(rp_02 · rp_04) — 그 줄의 글도 함께 본다
RP_W_MISSING_COMMIT='빠진'      # commits 에서 커밋이 빠짐(rp_03)
RP_W_MERGE_SELF='스스로'        # 합침 커밋이 스스로 만든 줄(rp_07 ②)
RP_W_OUT_OF_RANGE='범위 밖'     # 합침이 범위 밖에서 읽지 않은 커밋을 끌어옴(rp_07 ③ ⑤) — 그 커밋 SHA(앞 7자)도 본다
RP_W_EMPTY_RANGE='읽을 커밋'    # 빈 범위(rp_12)
RP_W_NOT_UTF8='UTF-8'           # UTF-8 이 아닌 내용(rp_09 ⑦)
RP_W_CHECK_ONLY='확인용'        # ONLY 출력 끝(rp_14)
RP_W_RECORDS='기록 커밋'        # 목차 · stdout 의 기록 커밋(rp_13)
RP_W_NO_CODE='읽을 코드'        # 모두 기록 커밋인 범위의 목차 문구(rp_13 ⑥)
RP_W_EMPTY_FILE='빈 파일'       # 빈 파일 추가(rp_09 ④)
RP_W_RENAME_ONLY='이름만'       # 내용 같은 이름 바꿈(rp_05)
RP_W_BINARY='바이너리'          # 바이너리 파일(rp_06)
# stdout 줄 수: 한 줄에 `추가 A/A` … `삭제 D/D`(A · D = 읽은 커밋들의 numstat 합, 바이너리 · 합침 · 기록 커밋 뺌).

# ── 준비 · 실행 ─────────────────────────────────────────────────────────────
rp_setup() {
  command -v python3 >/dev/null 2>&1 || skip_test no-python3
  RP_TOOL="$HOOKS_DIR/../tools/review-page/build_review_page.py"
  [ -f "$RP_TOOL" ] || fail tool-missing
  RP_REPO=$REPO
  RP_BASE=$(rp_git rev-parse HEAD)
  rp_out out
}
rp_git() { git -C "$RP_REPO" -c user.email=t@test -c user.name=t -c core.autocrlf=false "$@"; }
rp_put() { # <저장소 안 경로> <글 — 바이트 그대로>
  mkdir -p "$(dirname "$RP_REPO/$1")"
  printf '%s' "$2" > "$RP_REPO/$1"
}
rp_commit() { # <메시지> → 새 커밋 SHA(전체)
  rp_git add -A >/dev/null 2>&1
  rp_git commit -qm "$1" >/dev/null 2>&1
  rp_git rev-parse HEAD
}
rp_rebase_here() { RP_BASE=$(rp_git rev-parse HEAD); }   # 범위 앞 준비 커밋을 쌓은 뒤 base 를 옮긴다
rp_out() { # <이름> → RP_OUT = sandbox 안 새 페이지 폴더(data/ 만 있음 — 저장소 밖)
  RP_OUT="$SANDBOX/$1"
  mkdir -p "$RP_OUT/data"
}
rp_run() { # [VAR=값 ...] → HOOK_EXIT · HOOK_STDOUT · HOOK_STDERR (lib.sh assert_* 를 그대로 쓴다)
  set +e
  HOOK_STDOUT=$(env "$@" HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    XDG_CONFIG_HOME="$XDG_DIR" python3 "$RP_TOOL" "$RP_REPO" "$RP_OUT" 2>"$SANDBOX/rp.err")
  HOOK_EXIT=$?
  set -e
  HOOK_STDERR=$(cat "$SANDBOX/rp.err")
}
rp_numstat() { # <부모> <커밋> → "추가 삭제" — 고정 자료 확인용(도구와 따로 git 에서). 바이너리 '-' 는 뺀다.
  rp_git diff --no-ext-diff --no-textconv --numstat -M "$1" "$2" \
    | awk -F'\t' '$1 != "-" { a += $1; d += $2 } END { printf "%d %d", a, d }'
}
rp_fixture_numstat() { # <부모> <커밋> <"추가 삭제"> <assert-id> — 손으로 적은 기대값이 git 과 맞는지
  local got; got=$(rp_numstat "$1" "$2")
  [ "$got" = "$3" ] || { echo "  [dbg] numstat=$got want=$3"; fail "$4"; }
}
rp_short() { printf '%s' "$1" | cut -c1-7; }

# ── 입력 데이터 (design 5.3 꼴) ─────────────────────────────────────────────
rp_count() { # <rev:path> → 줄 수(\n 으로만 가름 · 끝 줄바꿈 없는 마지막 줄도 셈 · 빈 파일 0)
  rp_git cat-file blob "$1" > "$SANDBOX/blob.tmp" || return 1
  LC_ALL=C awk 'END { print NR }' "$SANDBOX/blob.tmp"
}
rp_whole_chunk() { # <lines|old_lines> <줄 수> <rev:path> → 덩어리 목록 JSON(파일 전체 한 덩어리, 0 줄이면 [])
  local key=$1 n=$2 first
  if [ "$n" = "0" ]; then printf '[]'; return 0; fi
  first=$(rp_git cat-file blob "$3" | head -n 1 | tr -d '\r' | awk '{ print $1 }') || return 1
  jq -cn --arg k "$key" --argjson n "$n" --arg s "$first" \
    '[{($k): [1, $n], starts: $s, title: "파일 전체", what: ["시험 덩어리"], why: ["시험"]}]'
}
rp_file() { # <꼴> <커밋> <경로> [옛 경로] → c<N>.json 의 파일 항목 한 줄
  # 꼴(시험이 손으로 고른다 — 도구처럼 git 에서 상태를 읽지 않는다):
  #   A 추가 · M 수정 · R 이름 바꿈(내용 바뀜) · D 삭제 — 파일 전체 한 덩어리
  #   R100 내용 같은 이름 바꿈 · BIN-A 바이너리 추가 · EMPTY-A 빈 파일 추가 — 덩어리 없음([])
  local kind=$1 sha=$2 path=$3 old=${4:-} n chunks head
  head=$(jq -cn --arg p "$path" '{path: $p, role: ["시험 파일"], imports_note: "import 없음"}') || return 1
  case $kind in
    A|M|R) n=$(rp_count "$sha:$path") || return 1
           chunks=$(rp_whole_chunk lines "$n" "$sha:$path") || return 1 ;;
    D)     n=$(rp_count "$sha^1:$path") || return 1
           chunks=$(rp_whole_chunk old_lines "$n" "$sha^1:$path") || return 1 ;;
    R100|BIN-A|EMPTY-A) chunks='[]' ;;
    *) echo "rp_file: 모르는 꼴 $kind" >&2; return 1 ;;
  esac
  case $kind in
    A|EMPTY-A) jq -c --argjson c "$chunks" '. + {why_new: ["시험으로 더함"], chunks: $c}' <<<"$head" ;;
    BIN-A)     jq -c --argjson c "$chunks" '. + {why_new: ["시험으로 더함"], binary_note: ["시험 바이너리"], chunks: $c}' <<<"$head" ;;
    M)         jq -c --argjson c "$chunks" '. + {why_change: ["시험으로 고침"], chunks: $c}' <<<"$head" ;;
    R|R100)    jq -c --argjson c "$chunks" --arg o "$old" '. + {old_path: $o, why_change: ["시험으로 옮김"], chunks: $c}' <<<"$head" ;;
    D)         jq -c --argjson c "$chunks" '. + {why_delete: ["시험으로 지움 — 지워도 된다"], chunks: $c}' <<<"$head" ;;
  esac
}
rp_cjson() { # <N> <커밋> <파일 항목 JSON...> → $RP_OUT/data/c<N>.json
  local n=$1 sha=$2 files; shift 2
  files=$(printf '%s\n' "$@" | jq -cs '.')
  jq -n --arg sha "$sha" --argjson files "$files" \
    '{sha: $sha, gist: "시험 커밋", problem: ["시험 문제"], fix: ["시험 고침"],
      rules: [{rule: "시험 규칙", tests: "이 시험"}], files: $files}' > "$RP_OUT/data/c$n.json"
}
rp_review() { # <base> <head> <"commits SHA ..."> [merges JSON] [<"records_only SHA ...">] → $RP_OUT/data/review.json
  local m=${4:-}
  [ -n "$m" ] || m='{}'
  jq -n --arg b "$1" --arg h "$2" --arg cs "$3" --argjson m "$m" --arg rs "${5:-}" \
    '{target: {kind: "range", label: "T01", title: "시험 범위"}, base: $b, head: $h,
      commits: ($cs | split(" ") | map(select(length > 0))), merges: $m,
      records_only: ($rs | split(" ") | map(select(length > 0))),
      summary: ["시험 요약"], reading: ["시험 읽는 순서"]}' > "$RP_OUT/data/review.json"
}
rp_merges() { # <합침 SHA...> → {"<sha>": "한 줄 설명", ...}
  printf '%s\n' "$@" | jq -Rcs 'split("\n") | map(select(length > 0)) | map({(.): "base 브랜치를 합침"}) | add // {}'
}
rp_jq_edit() { # <파일> <jq 필터>
  jq "$2" "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# ── assert ───────────────────────────────────────────────────────────────────
rp_assert_no_table() { # <assert-id 앞머리> — 만든 HTML 어디에도 <table 이 없다(V6)
  local hits
  hits=$(find "$RP_OUT" -maxdepth 1 -name '*.html' -exec grep -il '<table' {} + 2>/dev/null || true)
  [ -z "$hits" ] || { echo "  [dbg] <table in: $hits"; fail "$1-no-table"; }
}
rp_assert_ok() { # <assert-id 앞머리> <추가 합> <삭제 합>
  assert_exit 0 "$1-exit0"
  assert_stdout_match "추가 $2/$2([^0-9].*)?삭제 $3/$3([^0-9]|\$)" "$1-stdout-counts"
  rp_assert_no_table "$1"
}
rp_assert_fail() { # <assert-id 앞머리> — exit 1 · stderr 첫 줄이 `실패:` · traceback 아님
  assert_exit 1 "$1-exit1"
  printf '%s\n' "$HOOK_STDERR" | head -n 1 | grep -q "^$RP_W_FAIL" \
    || { echo "  [dbg] stderr=$(printf '%s' "$HOOK_STDERR" | head -c 240)"; fail "$1-fail-prefix"; }
  assert_stderr_no_match 'Traceback' "$1-no-traceback"
}
rp_assert_no_pages() { # <assert-id> — 페이지 폴더에 data/ 말고 아무것도 없다(임시 파일 포함)
  local extra
  extra=$(find "$RP_OUT" -mindepth 1 -maxdepth 1 ! -name data)
  [ -z "$extra" ] || { echo "  [dbg] 남은 것: $extra"; fail "$1"; }
}
rp_assert_files() { # <assert-id> <파일 이름...> — 페이지 폴더에 있고 비어 있지 않다
  local id=$1 f; shift
  for f in "$@"; do [ -s "$RP_OUT/$f" ] || { echo "  [dbg] 없음: $f"; fail "$id"; }; done
}
rp_assert_absent() { # <assert-id> <파일 이름...>
  local id=$1 f; shift
  for f in "$@"; do [ ! -e "$RP_OUT/$f" ] || { echo "  [dbg] 있으면 안 됨: $f"; fail "$id"; }; done
}
rp_snapshot() { # → 페이지 폴더의 data/ 밖 파일 이름 · 바이트(cksum)
  (cd "$RP_OUT" && find . -path ./data -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r f; do cksum "$f"; done)
}

# ── rp_00 · 사용법 ───────────────────────────────────────────────────────────
test_rp_00_wrong_arguments_exit_2_and_write_nothing() { # design 5.2 — 종료 2 = 사용법
  rp_setup
  set +e
  python3 "$RP_TOOL" >/dev/null 2>&1; local rc0=$?
  python3 "$RP_TOOL" "$RP_REPO" >/dev/null 2>&1; local rc1=$?
  set -e
  [ "$rc0" = "2" ] || { echo "  [dbg] rc=$rc0"; fail rp00-no-args-exit2; }
  [ "$rc1" = "2" ] || { echo "  [dbg] rc=$rc1"; fail rp00-one-arg-exit2; }
  rp_assert_no_pages rp00-no-pages
}

# ── rp_01 · 덮으면 통과 ─────────────────────────────────────────────────────
test_rp_01_fully_covered_add_and_modify_commits_write_pages_with_counts() { # V1 · design 5.2 출력
  rp_setup
  rp_put a.txt $'alpha-1\nalpha-2\nalpha-3\nalpha-4\n'
  local c1; c1=$(rp_commit add-a)
  rp_put a.txt $'alpha-1\nalpha-2-changed\nalpha-3\nalpha-4\nalpha-5\n'
  rp_put b.txt $'beta-1\nbeta-2\nbeta-3\n'
  local c2; c2=$(rp_commit change-a-add-b)
  rp_fixture_numstat "$RP_BASE" "$c1" "4 0" rp01-fixture-c1   # 합은 커밋마다 더한 것(4+5 · 0+1)
  rp_fixture_numstat "$c1" "$c2" "5 1" rp01-fixture-c2
  rp_review "$RP_BASE" "$c2" "$c1 $c2"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" a.txt)"
  rp_cjson 2 "$c2" "$(rp_file M "$c2" a.txt)" "$(rp_file A "$c2" b.txt)"
  rp_run
  rp_assert_ok rp01 9 1
  rp_assert_files rp01-files index.html c1.html c2.html style.css
  assert_file_contains "$RP_OUT/c2.html" 'alpha-2-changed' rp01-new-line-on-page
  assert_file_contains "$RP_OUT/c2.html" 'beta-3' rp01-added-file-on-page
}

# ── rp_02 · 빠진 줄이면 하나도 쓰지 않는다 ──────────────────────────────────
test_rp_02_missing_line_fails_and_leaves_pages_untouched() { # V1 · design 5.2 "실패면 하나도 쓰지 않는다"
  rp_setup
  rp_put a.txt $'keep-1\nkeep-2\nkeep-3\nkeep-4\nlostline-five\nkeep-6\n'
  local c1; c1=$(rp_commit add-a)
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" a.txt)"
  rp_run
  rp_assert_ok rp02-good 6 0
  local before; before=$(rp_snapshot)
  [ -n "$before" ] || fail rp02-snapshot-empty
  # 덩어리를 1~3 줄로 줄인다 — 4~6 줄(lostline-five 포함)이 안 실린다
  rp_jq_edit "$RP_OUT/data/c1.json" '.files[0].chunks[0].lines = [1, 3]'
  rp_run
  rp_assert_fail rp02
  assert_stderr_match "$RP_W_LOST" rp02-stderr-lost-word
  assert_stderr_match 'lostline-five' rp02-stderr-line-text
  [ "$(rp_snapshot)" = "$before" ] || { echo "  [dbg] after=$(rp_snapshot | tr '\n' '~')"; fail rp02-old-pages-same-bytes; }
  # 새 폴더에서는 아무것도 생기지 않는다
  local bad="$RP_OUT/data"
  rp_out out2
  cp "$bad"/*.json "$RP_OUT/data/"
  rp_run
  rp_assert_fail rp02-fresh
  rp_assert_no_pages rp02-fresh-no-pages
}

# ── rp_03 · 범위의 커밋 대조 ────────────────────────────────────────────────
test_rp_03_commit_list_missing_or_reordered_fails() { # design 5.4-1 첫 부모 사슬과 차례까지 같다
  rp_setup
  rp_put a.txt $'one-1\n'
  local c1; c1=$(rp_commit c1)
  rp_put b.txt $'two-1\n'
  local c2; c2=$(rp_commit c2)
  # ① c1 을 뺌 — 남은 c2 를 c1.json 으로(데이터는 맞게)
  rp_review "$RP_BASE" "$c2" "$c2"
  rp_cjson 1 "$c2" "$(rp_file A "$c2" b.txt)"
  rp_run
  rp_assert_fail rp03-missing
  assert_stderr_match "$RP_W_MISSING_COMMIT" rp03-missing-word
  rp_assert_no_pages rp03-missing-no-pages
  # ② 차례를 바꿈
  rp_out out2
  rp_review "$RP_BASE" "$c2" "$c2 $c1"
  rp_cjson 1 "$c2" "$(rp_file A "$c2" b.txt)"
  rp_cjson 2 "$c1" "$(rp_file A "$c1" a.txt)"
  rp_run
  rp_assert_fail rp03-reordered
  rp_assert_no_pages rp03-reordered-no-pages
}

# ── rp_04 · 삭제 ─────────────────────────────────────────────────────────────
test_rp_04_deleted_file_needs_old_lines_covering_every_removed_line() { # V7 · design 5.3 삭제(D)
  rp_setup
  rp_put d.txt $'gone-1\ngone-2\ngone-3\ngone-4\ngone-5\n'
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_git rm -q d.txt
  local c1; c1=$(rp_commit delete-d)
  rp_fixture_numstat "$RP_BASE" "$c1" "0 5" rp04-fixture
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file D "$c1" d.txt)"
  rp_run
  rp_assert_ok rp04 0 5
  assert_file_contains "$RP_OUT/c1.html" 'gone-5' rp04-removed-line-on-page
  rp_out out2
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file D "$c1" d.txt)"
  rp_jq_edit "$RP_OUT/data/c1.json" '.files[0].chunks[0].old_lines = [1, 4]'
  rp_run
  rp_assert_fail rp04-short
  assert_stderr_match "$RP_W_LOST" rp04-short-lost-word
  assert_stderr_match 'gone-5' rp04-short-line-text
  rp_assert_no_pages rp04-short-no-pages
}

# ── rp_05 · 이름 바꿈 ───────────────────────────────────────────────────────
test_rp_05_rename_shows_both_paths_and_checks_old_path() { # V7 · design 5.3 이름 바꿈(R) · R100
  rp_setup
  rp_put before-name.txt $'r-1\nr-2\nr-3\nr-4\nr-5\nr-6\nr-7\nr-8\nr-9\nr-10\n'
  rp_put same-a.txt $'s-1\ns-2\ns-3\n'
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_git mv before-name.txt after-name.txt
  rp_put after-name.txt $'r-1\nr-2\nr-3\nr-4\nr-5\nr-6\nr-7\nr-8\nr-9\nr-10-new\n'
  local c1; c1=$(rp_commit rename-with-change)
  rp_fixture_numstat "$RP_BASE" "$c1" "1 1" rp05-fixture
  rp_git diff --name-status -M "$RP_BASE" "$c1" | grep -q '^R' || fail rp05-fixture-not-rename
  # ① 맞게 적음
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file R "$c1" after-name.txt before-name.txt)"
  rp_run
  rp_assert_ok rp05 1 1
  assert_file_contains "$RP_OUT/c1.html" 'before-name.txt' rp05-old-path-on-page
  assert_file_contains "$RP_OUT/c1.html" 'after-name.txt' rp05-new-path-on-page
  # ② old_path 가 틀림
  rp_out out2
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file R "$c1" after-name.txt wrong-name.txt)"
  rp_run
  rp_assert_fail rp05-wrong-old
  rp_assert_no_pages rp05-wrong-old-no-pages
  # ③ 내용 같은 이름 바꿈 — 덩어리 없이 통과
  rp_rebase_here
  rp_git mv same-a.txt same-b.txt
  local c2; c2=$(rp_commit rename-only)
  rp_fixture_numstat "$RP_BASE" "$c2" "0 0" rp05-r100-fixture
  rp_out out3
  rp_review "$RP_BASE" "$c2" "$c2"
  rp_cjson 1 "$c2" "$(rp_file R100 "$c2" same-b.txt same-a.txt)"
  rp_run
  rp_assert_ok rp05-r100 0 0
  assert_file_contains "$RP_OUT/c1.html" 'same-a.txt' rp05-r100-old-path
  assert_file_contains "$RP_OUT/c1.html" 'same-b.txt' rp05-r100-new-path
  assert_file_contains "$RP_OUT/c1.html" "$RP_W_RENAME_ONLY" rp05-r100-rename-only-word
}

# ── rp_06 · 바이너리 ────────────────────────────────────────────────────────
test_rp_06_binary_file_needs_binary_note_and_is_not_counted_as_lines() { # design 5.3 바이너리
  rp_setup
  printf '\000\001\002bin\000\377' > "$RP_REPO/bin.dat"
  rp_put t.txt $'text-1\ntext-2\n'
  local c1; c1=$(rp_commit add-binary)
  rp_git diff --numstat "$RP_BASE" "$c1" | grep -q '^-	-	bin.dat' || fail rp06-fixture-not-binary
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file BIN-A "$c1" bin.dat)" "$(rp_file A "$c1" t.txt)"
  rp_run
  rp_assert_ok rp06 2 0
  assert_file_contains "$RP_OUT/c1.html" 'bin.dat' rp06-binary-path-on-page
  assert_file_contains "$RP_OUT/c1.html" "$RP_W_BINARY" rp06-binary-word
  rp_out out2
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file BIN-A "$c1" bin.dat)" "$(rp_file A "$c1" t.txt)"
  rp_jq_edit "$RP_OUT/data/c1.json" '(.files[] | select(.path == "bin.dat")) |= del(.binary_note)'
  rp_run
  rp_assert_fail rp06-no-note
  rp_assert_no_pages rp06-no-note-no-pages
}

# ── rp_07 · 합침 (D-05) ─────────────────────────────────────────────────────
test_rp_07a_clean_base_merge_in_pr_range_passes_only_when_listed() { # ① base = merge-base
  rp_setup
  rp_git checkout -q -b feat
  rp_put a.txt $'feat-a-1\nfeat-a-2\n'
  local f1; f1=$(rp_commit f1)
  rp_git checkout -q main
  rp_put m.txt $'main-1\n'
  local m1; m1=$(rp_commit m1)
  rp_git checkout -q feat
  rp_git merge -q --no-ff --no-edit main >/dev/null 2>&1
  local x; x=$(rp_git rev-parse HEAD)
  rp_put a.txt $'feat-a-1\nfeat-a-2\nfeat-a-3\n'
  local f2; f2=$(rp_commit f2)
  local base; base=$(rp_git merge-base main feat)
  [ "$base" = "$m1" ] || fail rp07a-fixture-base
  rp_review "$base" "$f2" "$f1 $x $f2" "$(rp_merges "$x")"
  rp_cjson 1 "$f1" "$(rp_file A "$f1" a.txt)"
  rp_cjson 2 "$f2" "$(rp_file M "$f2" a.txt)"
  rp_run
  rp_assert_ok rp07a 3 0
  rp_assert_files rp07a-files index.html c1.html c2.html
  rp_assert_absent rp07a-no-merge-page c3.html
  # merges 에서 빠뜨림 → 실패
  rp_out out2
  rp_review "$base" "$f2" "$f1 $x $f2" '{}'
  rp_cjson 1 "$f1" "$(rp_file A "$f1" a.txt)"
  rp_cjson 2 "$f2" "$(rp_file M "$f2" a.txt)"
  rp_run
  rp_assert_fail rp07a-unlisted
  rp_assert_no_pages rp07a-unlisted-no-pages
}

test_rp_07b_merge_that_writes_its_own_lines_fails() { # ② diff-tree --cc 출력이 있으면 실패
  rp_setup
  rp_git checkout -q -b feat
  rp_put a.txt $'feat-a-1\nfeat-a-2\n'
  local f1; f1=$(rp_commit f1)
  rp_git checkout -q main
  rp_put m.txt $'main-1\n'
  rp_commit m1 >/dev/null
  rp_git checkout -q feat
  rp_git merge -q --no-ff --no-commit main >/dev/null 2>&1 || true
  rp_put a.txt $'feat-a-1\nfeat-a-2\nevil-merge-line\n'
  rp_git add a.txt
  rp_git commit -qm evil-merge >/dev/null 2>&1
  local x; x=$(rp_git rev-parse HEAD)
  rp_git rev-parse -q --verify "$x^2" >/dev/null || fail rp07b-fixture-not-merge
  [ "$(rp_git diff-tree --cc -p "$x" | wc -l | tr -d ' ')" -gt 1 ] || fail rp07b-fixture-cc-empty
  local base; base=$(rp_git merge-base main feat)
  rp_review "$base" "$x" "$f1 $x" "$(rp_merges "$x")"
  rp_cjson 1 "$f1" "$(rp_file A "$f1" a.txt)"
  rp_run
  rp_assert_fail rp07b
  assert_stderr_match "$RP_W_MERGE_SELF" rp07b-self-word
  rp_assert_no_pages rp07b-no-pages
}

test_rp_07c_merging_a_non_base_branch_pulls_unread_commits_and_fails() { # ③ 첫 부모 사슬을 맞게 적어도 실패
  rp_setup
  rp_git checkout -q -b other
  rp_put o1.txt $'other-1\n'
  local o1; o1=$(rp_commit o1)
  rp_put o2.txt $'other-2\n'
  local o2; o2=$(rp_commit o2)
  rp_git checkout -q main
  rp_git checkout -q -b feat
  rp_put a.txt $'feat-a-1\n'
  local f1; f1=$(rp_commit f1)
  rp_git merge -q --no-ff --no-edit other >/dev/null 2>&1
  local x; x=$(rp_git rev-parse HEAD)
  rp_put a.txt $'feat-a-1\nfeat-a-2\n'
  local f2; f2=$(rp_commit f2)
  local base; base=$(rp_git merge-base main feat)
  [ "$base" = "$RP_BASE" ] || fail rp07c-fixture-base
  rp_review "$base" "$f2" "$f1 $x $f2" "$(rp_merges "$x")"
  rp_cjson 1 "$f1" "$(rp_file A "$f1" a.txt)"
  rp_cjson 2 "$f2" "$(rp_file M "$f2" a.txt)"
  rp_run
  rp_assert_fail rp07c
  assert_stderr_match "$RP_W_OUT_OF_RANGE" rp07c-out-of-range-word
  assert_stderr_match "$(rp_short "$o1")" rp07c-names-o1
  assert_stderr_match "$(rp_short "$o2")" rp07c-names-o2
  rp_assert_no_pages rp07c-no-pages
}

test_rp_07d_pr_merging_base_branch_twice_passes() { # ④
  rp_setup
  rp_git checkout -q -b feat
  rp_put a.txt $'feat-a-1\n'
  local f1; f1=$(rp_commit f1)
  rp_git checkout -q main
  rp_put m1.txt $'main-1\n'
  rp_commit m1 >/dev/null
  rp_git checkout -q feat
  rp_git merge -q --no-ff --no-edit main >/dev/null 2>&1
  local x1; x1=$(rp_git rev-parse HEAD)
  rp_put a.txt $'feat-a-1\nfeat-a-2\n'
  local f2; f2=$(rp_commit f2)
  rp_git checkout -q main
  rp_put m2.txt $'main-2\n'
  local m2; m2=$(rp_commit m2)
  rp_git checkout -q feat
  rp_git merge -q --no-ff --no-edit main >/dev/null 2>&1
  local x2; x2=$(rp_git rev-parse HEAD)
  rp_put a.txt $'feat-a-1\nfeat-a-2\nfeat-a-3\n'
  local f3; f3=$(rp_commit f3)
  local base; base=$(rp_git merge-base main feat)
  [ "$base" = "$m2" ] || fail rp07d-fixture-base
  rp_review "$base" "$f3" "$f1 $x1 $f2 $x2 $f3" "$(rp_merges "$x1" "$x2")"
  rp_cjson 1 "$f1" "$(rp_file A "$f1" a.txt)"
  rp_cjson 2 "$f2" "$(rp_file M "$f2" a.txt)"
  rp_cjson 3 "$f3" "$(rp_file M "$f3" a.txt)"
  rp_run
  rp_assert_ok rp07d 3 0
  rp_assert_files rp07d-files index.html c1.html c2.html c3.html
}

test_rp_07e_task_range_with_base_branch_merged_midway_fails() { # ⑤ 진행 중 결정 11:25 — 실패로 둔다
  rp_setup
  rp_git checkout -q -b feat
  rp_put t0.txt $'task-start\n'
  local t0; t0=$(rp_commit task-start)
  rp_put a.txt $'feat-a-1\n'
  local f1; f1=$(rp_commit f1)
  rp_git checkout -q main
  rp_put m1.txt $'main-1\n'
  local m1; m1=$(rp_commit m1)
  rp_put m2.txt $'main-2\n'
  local m2; m2=$(rp_commit m2)
  rp_git checkout -q feat
  rp_git merge -q --no-ff --no-edit main >/dev/null 2>&1
  local x; x=$(rp_git rev-parse HEAD)
  rp_put a.txt $'feat-a-1\nfeat-a-2\n'
  local f2; f2=$(rp_commit f2)
  rp_review "$t0" "$f2" "$f1 $x $f2" "$(rp_merges "$x")"
  rp_cjson 1 "$f1" "$(rp_file A "$f1" a.txt)"
  rp_cjson 2 "$f2" "$(rp_file M "$f2" a.txt)"
  rp_run
  rp_assert_fail rp07e
  assert_stderr_match "$RP_W_OUT_OF_RANGE" rp07e-out-of-range-word
  assert_stderr_match "$(rp_short "$m1")" rp07e-names-m1
  assert_stderr_match "$(rp_short "$m2")" rp07e-names-m2
  rp_assert_no_pages rp07e-no-pages
}

# ── rp_08 · 합침 없는 범위 ──────────────────────────────────────────────────
test_rp_08_range_without_merges_and_empty_merges_object_passes() { # V7 — 앞선 도구의 KeyError 구멍
  rp_setup
  rp_put only.txt $'solo-1\nsolo-2\n'
  local c1; c1=$(rp_commit solo)
  rp_review "$RP_BASE" "$c1" "$c1" '{}'
  rp_cjson 1 "$c1" "$(rp_file A "$c1" only.txt)"
  rp_run
  rp_assert_ok rp08 2 0
  rp_assert_files rp08-files index.html c1.html style.css
}

# ── rp_09 · 코드가 git 원문 그대로 (D-10) ──────────────────────────────────
test_rp_09a_special_characters_are_escaped_on_the_page() { # ① V5 · V6
  rp_setup
  rp_put esc.txt $'esc-head\nif (a < b && c > d) { s = "q"; t = \'r\'; }\n'
  local c1; c1=$(rp_commit esc)
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" esc.txt)"
  rp_run
  rp_assert_ok rp09a 2 0
  assert_file_contains "$RP_OUT/c1.html" 'a &lt; b &amp;&amp; c &gt; d' rp09a-escaped-lt-amp-gt
  assert_file_not_contains "$RP_OUT/c1.html" 'a < b && c > d' rp09a-no-raw-markup
  # 따옴표: 글 내용 안이라 날것도 안전 — 엔티티 꼴 또는 날것 어느 쪽이든 받는다(해석)
  grep -qE 's = (&quot;|&#34;|&#x22;|")q(&quot;|&#34;|&#x22;|")' "$RP_OUT/c1.html" || fail rp09a-double-quote
  grep -qE "t = (&#x27;|&#39;|&apos;|')r(&#x27;|&#39;|&apos;|')" "$RP_OUT/c1.html" || fail rp09a-single-quote
}

test_rp_09b_crlf_file_modification_passes_with_numstat_counts() { # ②
  rp_setup
  rp_put crlf.txt $'c-1\r\nc-2\r\nc-3\r\n'
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_put crlf.txt $'c-1\r\nc-2-new\r\nc-3\r\n'
  local c1; c1=$(rp_commit crlf)
  rp_fixture_numstat "$RP_BASE" "$c1" "1 1" rp09b-fixture
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file M "$c1" crlf.txt)"
  rp_run
  rp_assert_ok rp09b 1 1
  assert_file_contains "$RP_OUT/c1.html" 'c-2-new' rp09b-new-line-on-page
}

test_rp_09c_carriage_return_inside_a_line_stays_one_line() { # ③ 줄은 \n 으로만 가른다
  rp_setup
  rp_put mid.txt $'mid-head\nalpha midcrL\rmidcrR beta\nmid-tail\n'
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_put mid.txt $'mid-head\nalpha midcrL\rmidcrR gamma\nmid-tail\n'
  local c1; c1=$(rp_commit midcr)
  rp_fixture_numstat "$RP_BASE" "$c1" "1 1" rp09c-fixture
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file M "$c1" mid.txt)"
  rp_run
  rp_assert_ok rp09c 1 1
  # 해석: "CR 앞뒤 글자가 같은 줄 요소 안에" = 두 표지 사이에 태그가 둘 이하(CR 을 보이는 표시 요소 하나는 허용)이고
  #   줄바꿈이 없다. 줄이 둘로 갈라지면 줄 요소를 닫고 새 줄 요소(줄 번호 · 표시)를 여느라 태그가 그보다 많다.
  grep -qE 'midcrL[^<]*(<[^>]*>[^<]*){0,2}midcrR gamma' "$RP_OUT/c1.html" || fail rp09c-new-line-one-element
  grep -qE 'midcrL[^<]*(<[^>]*>[^<]*){0,2}midcrR beta' "$RP_OUT/c1.html" || fail rp09c-old-line-one-element
}

test_rp_09d_empty_file_addition_passes_without_chunks() { # ④
  rp_setup
  : > "$RP_REPO/empty.txt"
  local c1; c1=$(rp_commit empty)
  rp_fixture_numstat "$RP_BASE" "$c1" "0 0" rp09d-fixture
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file EMPTY-A "$c1" empty.txt)"
  rp_run
  rp_assert_ok rp09d 0 0
  assert_file_contains "$RP_OUT/c1.html" 'empty.txt' rp09d-path-on-page
  assert_file_contains "$RP_OUT/c1.html" "$RP_W_EMPTY_FILE" rp09d-empty-word
}

test_rp_09e_only_trailing_newline_change_counts_one_and_one() { # ⑤ `\ No newline` 표지는 줄이 아니다
  rp_setup
  rp_put nl.txt $'one\ntwo\n'
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_put nl.txt $'one\ntwo'
  local c1; c1=$(rp_commit drop-final-newline)
  rp_fixture_numstat "$RP_BASE" "$c1" "1 1" rp09e-fixture
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file M "$c1" nl.txt)"
  rp_run
  rp_assert_ok rp09e 1 1
  assert_file_not_contains "$RP_OUT/c1.html" 'No newline at end of file' rp09e-marker-not-a-code-line
}

test_rp_09f_rename_and_delete_in_one_commit_pass() { # ⑥
  rp_setup
  rp_put old.txt $'o-1\no-2\no-3\no-4\no-5\no-6\no-7\no-8\no-9\no-10\n'
  rp_put del.txt $'del-1\ndel-2\ndel-3\n'
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_git mv old.txt new.txt
  rp_put new.txt $'o-1\no-2\no-3\no-4\no-5\no-6\no-7\no-8\no-9\no-10-x\n'
  rp_git rm -q del.txt
  local c1; c1=$(rp_commit rename-and-delete)
  rp_fixture_numstat "$RP_BASE" "$c1" "1 4" rp09f-fixture
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file R "$c1" new.txt old.txt)" "$(rp_file D "$c1" del.txt)"
  rp_run
  rp_assert_ok rp09f 1 4
  assert_file_contains "$RP_OUT/c1.html" 'del-3' rp09f-deleted-line-on-page
}

test_rp_09g_non_utf8_content_fails_without_traceback() { # ⑦ 조용히 바꾸지 않는다
  rp_setup
  printf 'head-ok\nbad \377\376 byte\nlast\n' > "$RP_REPO/bad.txt"
  local c1; c1=$(rp_commit non-utf8)
  rp_git diff --numstat "$RP_BASE" "$c1" | grep -q '^3	0	bad.txt' || fail rp09g-fixture-text
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" bad.txt)"
  rp_run
  rp_assert_fail rp09g
  assert_stderr_match "$RP_W_NOT_UTF8" rp09g-utf8-word
  assert_stderr_match 'bad\.txt' rp09g-names-path
  rp_assert_no_pages rp09g-no-pages
}

test_rp_09i_non_utf8_without_nul_fails_even_with_binary_note() { # 바이너리 = NUL 이 있을 때만 — UTF-8 이 아닌 글은 binary_note 로 넘기지 못한다
  rp_setup
  printf 'new \307\321 line\nsecret = 1\n' > "$RP_REPO/enc.txt"
  local c1; c1=$(rp_commit non-utf8-no-nul)
  # 자료 확인: NUL 은 없고 UTF-8 로 풀리지 않는다
  rp_git cat-file blob "$c1:enc.txt" | python3 -I -c '
import sys
b = sys.stdin.buffer.read()
if b"\0" in b: sys.exit("nul")
try:
    b.decode("utf-8")
except UnicodeDecodeError:
    sys.exit(0)
sys.exit("utf8-ok")' || fail rp09i-fixture-no-nul-not-utf8
  # ① binary_note 를 줌(덩어리 없음)
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file BIN-A "$c1" enc.txt)"
  rp_run
  rp_assert_fail rp09i-note
  assert_stderr_match "$RP_W_NOT_UTF8" rp09i-note-utf8-word
  assert_stderr_match 'enc\.txt' rp09i-note-names-path
  rp_assert_no_pages rp09i-note-no-pages
  # ② binary_note 없이 덩어리로
  rp_out out2
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" enc.txt)"
  rp_run
  rp_assert_fail rp09i-chunks
  assert_stderr_match "$RP_W_NOT_UTF8" rp09i-chunks-utf8-word
  assert_stderr_match 'enc\.txt' rp09i-chunks-names-path
  rp_assert_no_pages rp09i-chunks-no-pages
}

test_rp_09h_textconv_and_external_diff_settings_do_not_change_result() { # ⑧ --no-ext-diff --no-textconv
  rp_setup
  rp_put .gitattributes $'*.txt diff=upper\n'
  rp_put tc.txt $'apple\nbanana\ncherry\n'
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_put tc.txt $'apple\nblueberry\ncherry\n'
  local c1; c1=$(rp_commit tc)
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file M "$c1" tc.txt)"
  rp_run
  rp_assert_ok rp09h-plain 1 1
  local plain_out=$HOOK_STDOUT data1="$RP_OUT/data"
  # 저장소 설정에 textconv(a → Z)와 외부 diff(엉뚱한 글을 내는 스크립트)를 건다
  printf '#!/bin/sh\necho EXTERNAL-DIFF-OUTPUT\n' > "$SANDBOX/ext.sh"
  chmod +x "$SANDBOX/ext.sh"
  rp_git config diff.upper.textconv 'sed s/a/Z/g'
  rp_git config diff.external "$SANDBOX/ext.sh"
  rp_git diff "$RP_BASE" "$c1" | grep -q EXTERNAL-DIFF-OUTPUT || fail rp09h-fixture-ext-diff-active
  rp_out out2
  cp "$data1"/*.json "$RP_OUT/data/"
  rp_run
  rp_assert_ok rp09h-configured 1 1
  [ "$HOOK_STDOUT" = "$plain_out" ] || { echo "  [dbg] plain=$plain_out"; echo "  [dbg] conf=$HOOK_STDOUT"; fail rp09h-same-stdout; }
  assert_file_contains "$RP_OUT/c1.html" 'blueberry' rp09h-original-new-line
  assert_file_contains "$RP_OUT/c1.html" 'apple' rp09h-original-context
  assert_file_not_contains "$RP_OUT/c1.html" 'Zpple' rp09h-no-textconv-text
  assert_file_not_contains "$RP_OUT/c1.html" 'EXTERNAL-DIFF-OUTPUT' rp09h-no-external-diff-text
}

# ── rp_10 · 표 없음 ──────────────────────────────────────────────────────────
test_rp_10_generated_html_has_no_table() { # V6 — 여러 꼴을 섞은 범위에서 만든 HTML 전부
  rp_setup
  rp_put keep.txt $'k-1\nk-2\nk-3\nk-4\nk-5\nk-6\nk-7\nk-8\n'
  rp_put gone.txt $'g-1\ng-2\n'
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_put keep.txt $'k-1\nk-2-new\nk-3\nk-4\nk-5\nk-6\nk-7\nk-8\n'
  rp_put new.txt $'n-1\nn-2\n'
  rp_git rm -q gone.txt
  printf '\000table-bin\000' > "$RP_REPO/b.dat"
  local c1; c1=$(rp_commit mixed)
  rp_git mv keep.txt moved.txt
  rp_put moved.txt $'k-1\nk-2-new\nk-3\nk-4\nk-5\nk-6\nk-7\nk-8-new\n'
  local c2; c2=$(rp_commit rename)
  rp_fixture_numstat "$RP_BASE" "$c1" "3 3" rp10-fixture-c1
  rp_fixture_numstat "$c1" "$c2" "1 1" rp10-fixture-c2
  rp_review "$RP_BASE" "$c2" "$c1 $c2"
  rp_cjson 1 "$c1" "$(rp_file M "$c1" keep.txt)" "$(rp_file A "$c1" new.txt)" \
    "$(rp_file D "$c1" gone.txt)" "$(rp_file BIN-A "$c1" b.dat)"
  rp_cjson 2 "$c2" "$(rp_file R "$c2" moved.txt keep.txt)"
  rp_run
  rp_assert_ok rp10 4 4
  local n; n=$(find "$RP_OUT" -maxdepth 1 -name '*.html' | wc -l | tr -d ' ')
  [ "$n" -ge 3 ] || { echo "  [dbg] html=$n"; fail rp10-html-files-exist; }   # 빈 검사로 통과하지 않게
  rp_assert_diff_lines_on_page "$RP_BASE" "$c1" "$RP_OUT/c1.html" rp10-c1-all-diff-lines
  rp_assert_diff_lines_on_page "$c1" "$c2" "$RP_OUT/c2.html" rp10-c2-all-diff-lines
}

# ── rp_11 · 경로에 공백 ─────────────────────────────────────────────────────
test_rp_11_paths_with_spaces_and_non_ascii_pass() { # V7 · -z 목록
  rp_setup
  rp_put 'my dir/a file.txt' $'sp-1\nsp-2\n'
  rp_put '공백 폴더/한글 이름.txt' $'ko-1\n'
  local c1; c1=$(rp_commit spaces)
  rp_put 'my dir/a file.txt' $'sp-1\nsp-2-new\n'
  local c2; c2=$(rp_commit spaces-mod)
  rp_review "$RP_BASE" "$c2" "$c1 $c2"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" 'my dir/a file.txt')" "$(rp_file A "$c1" '공백 폴더/한글 이름.txt')"
  rp_cjson 2 "$c2" "$(rp_file M "$c2" 'my dir/a file.txt')"
  rp_run
  rp_assert_ok rp11 4 1
  assert_file_contains "$RP_OUT/c1.html" 'a file.txt' rp11-space-path-on-page
  assert_file_contains "$RP_OUT/c1.html" '한글 이름.txt' rp11-non-ascii-path-on-page
}

# ── rp_12 · 빈 범위 ──────────────────────────────────────────────────────────
test_rp_12_empty_range_fails() { # design 5.4-1 빈 범위
  rp_setup
  rp_review "$RP_BASE" "$RP_BASE" ""
  rp_run
  rp_assert_fail rp12
  assert_stderr_match "$RP_W_EMPTY_RANGE" rp12-empty-range-word
  rp_assert_no_pages rp12-no-pages
}

# ── rp_13 · 기록 커밋 (D-06 · 진행 중 결정 11:09 · 11:25) ──────────────────
RP_WF='docs/plans/2026-12-19/work'
rp_records_files() { # 기록 파일 다섯(작업 폴더 셋 + NEXT + 측정 로그)을 바꾼다 — <꼬리 글>
  rp_put "$RP_WF/log.md" "log $1"$'\n'
  rp_put "$RP_WF/decisions.md" "decisions $1"$'\n'
  rp_put "$RP_WF/requirement-spec.md" "spec $1"$'\n'
  rp_put docs/plans/NEXT.md "next $1"$'\n'
  rp_put docs/measurement-log.md "measure $1"$'\n'
}
test_rp_13a_records_only_commit_is_listed_by_files() { # ① 코드 사이의 기록 커밋 — c<N> 차례에서 빠진다
  rp_setup
  rp_put code1.txt $'code-1\ncode-2\n'
  local c1; c1=$(rp_commit code1)
  rp_records_files one
  local r; r=$(rp_commit records)
  rp_put code2.txt $'code-3\n'
  local c2; c2=$(rp_commit code2)
  rp_review "$RP_BASE" "$c2" "$c1 $r $c2" '{}' "$r"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" code1.txt)"
  rp_cjson 2 "$c2" "$(rp_file A "$c2" code2.txt)"
  rp_run
  rp_assert_ok rp13a 3 0
  rp_assert_files rp13a-files index.html c1.html c2.html
  rp_assert_absent rp13a-no-records-page c3.html
  assert_file_contains "$RP_OUT/index.html" "$RP_W_RECORDS" rp13a-records-word
  local p
  for p in "$RP_WF/log.md" "$RP_WF/decisions.md" "$RP_WF/requirement-spec.md" docs/plans/NEXT.md docs/measurement-log.md; do
    assert_file_contains "$RP_OUT/index.html" "$p" "rp13a-lists-$(basename "$p")"
  done
}

rp_records_case_fails() { # <assert-id> <경로...> — 그 경로들을 바꾼 커밋을 records_only 에 적으면 실패
  local id=$1 p; shift
  rp_rebase_here
  for p in "$@"; do rp_put "$p" "case $id"$'\n'; done
  local r; r=$(rp_commit "$id")
  rp_out "out-$id"
  rp_review "$RP_BASE" "$r" "$r" '{}' "$r"
  rp_run
  rp_assert_fail "$id"
  rp_assert_no_pages "$id-no-pages"
}
test_rp_13b_records_only_rejects_paths_outside_the_record_files() { # ② ③ ④
  # ⑧(11:25 — review/ 페이지는 기록 아님)은 고친 계약으로 뒤집혔다: 작업 폴더 review/ 아래는 기록 커밋으로 받는다(rp_25).
  rp_setup
  rp_records_case_fails rp13b-design-doc "$RP_WF/log.md" "$RP_WF/design.md"          # ② 같은 작업 폴더의 설계 문서
  rp_records_case_fails rp13b-outside-plans docs/notes.md                           # ③ docs/plans/ 밖
  rp_records_case_fails rp13b-nested-docs docs/a/plans/x/y/log.md                   # ④ 루트에 붙지 않은 docs
}

test_rp_13c_repo_root_named_docs_uses_no_prefix() { # ⑤ 루트 이름이 소문자 docs
  rp_setup
  RP_REPO="$SANDBOX/d/docs"
  mkdir -p "$RP_REPO"
  git -C "$RP_REPO" init -q -b main
  rp_put README.md $'docs repo\n'
  rp_commit init >/dev/null
  rp_rebase_here
  rp_put plans/x/y/log.md $'log in docs repo\n'
  local r1; r1=$(rp_commit records-no-prefix)
  rp_review "$RP_BASE" "$r1" "$r1" '{}' "$r1"
  rp_run
  rp_assert_ok rp13c-no-prefix 0 0
  rp_records_case_fails rp13c-docs-prefix docs/plans/x/y/log.md
}

test_rp_13d_range_of_only_record_commits_passes_with_no_code_notice() { # ⑥
  rp_setup
  rp_put "$RP_WF/log.md" $'log 1\n'
  rp_put docs/plans/NEXT.md $'next 1\n'
  local r1; r1=$(rp_commit rec1)
  rp_put docs/measurement-log.md $'measure 1\n'
  local r2; r2=$(rp_commit rec2)
  rp_review "$RP_BASE" "$r2" "$r1 $r2" '{}' "$r1 $r2"
  rp_run
  rp_assert_ok rp13d 0 0
  assert_stdout_match "$RP_W_RECORDS 2([^0-9]|\$)" rp13d-stdout-record-count
  rp_assert_files rp13d-index index.html
  local cpages; cpages=$(find "$RP_OUT" -maxdepth 1 -name 'c*.html')
  [ -z "$cpages" ] || { echo "  [dbg] $cpages"; fail rp13d-no-commit-pages; }
  assert_file_contains "$RP_OUT/index.html" "$RP_W_NO_CODE" rp13d-no-code-notice
}

test_rp_13e_record_commit_not_listed_is_read_as_code() { # ⑦ 적지 않으면 보통 커밋처럼 덩어리로
  rp_setup
  rp_put "$RP_WF/log.md" $'log a\nlog b\n'
  local r; r=$(rp_commit rec-unlisted)
  rp_review "$RP_BASE" "$r" "$r" '{}' ""
  rp_cjson 1 "$r" "$(rp_file A "$r" "$RP_WF/log.md")"
  rp_run
  rp_assert_ok rp13e 2 0
  rp_assert_files rp13e-files index.html c1.html
}

# ── rp_14 · ONLY (확인용) ───────────────────────────────────────────────────
test_rp_14_only_narrows_line_checks_but_never_the_range_check() { # design 5.2 ONLY
  rp_setup
  rp_put a.txt $'only-a-1\n'
  local c1; c1=$(rp_commit c1)
  rp_put b.txt $'only-b-1\nonly-b-2\nonly-b-3\n'
  local c2; c2=$(rp_commit c2)
  # ① 범위 검사는 ONLY 에서도 돈다 — c1 을 빼면 실패
  rp_review "$RP_BASE" "$c2" "$c2"
  rp_cjson 1 "$c2" "$(rp_file A "$c2" b.txt)"
  rp_run ONLY=1
  rp_assert_fail rp14-range
  rp_assert_no_pages rp14-range-no-pages
  # ② 2 장의 덩어리를 비움 — ONLY 없이는 실패(대조군), ONLY=1 이면 통과 · 확인용 · 목차 없음
  rp_out out2
  rp_review "$RP_BASE" "$c2" "$c1 $c2"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" a.txt)"
  rp_cjson 2 "$c2" "$(rp_file A "$c2" b.txt)"
  rp_jq_edit "$RP_OUT/data/c2.json" '.files[0].chunks = []'
  rp_run
  rp_assert_fail rp14-control
  rp_assert_no_pages rp14-control-no-pages
  rp_run ONLY=1
  assert_exit 0 rp14-only-exit0
  assert_stdout_match "$RP_W_CHECK_ONLY" rp14-only-check-word
  # ONLY 의 결과는 페이지 폴더 아래 check/ 에 쓴다(rp_18a) — 폴더 바로 아래에는 아무것도 생기지 않는다
  rp_assert_files rp14-only-c1 check/c1.html
  rp_assert_absent rp14-only-no-index index.html c1.html c2.html check/index.html check/c2.html
  if grep -il '<table' "$RP_OUT/check/"*.html >/dev/null 2>&1; then fail rp14-only-no-table; fi
}

# ── rp_15 · 고친 파일의 지운 줄 덩어리 `old_lines` (메인 판정으로 더해진 계약) ──
# 계약: M · R 파일의 덩어리도 `lines` 대신 `old_lines: [시작, 끝]`(부모 쪽 줄 번호)을 가질 수 있다.
#   가리키는 옛 줄은 모두 이 커밋이 지운 줄 · `starts` 는 그 옛 첫 줄에서 · 실린 지운 줄은 실린 것으로 센다 ·
#   상한 45 줄은 같다 · chunks 차례 = 페이지 차례, old_lines 덩어리는 그 삭제가 일어난 자리(앞뒤 lines 덩어리 사이).
# 고정 자료(손으로 적음): 옛 파일 80 줄 = h-1..h-3(옛 1~3) · del-1..del-74(옛 4~77) · t-1..t-3(옛 78~80)
#   새 파일 7 줄 = added-top(새 1) · h-1..h-3(새 2~4) · t-1..t-3(새 5~7) → 추가 1 · 삭제 74.
#   지운 74 줄은 새 4 줄과 5 줄 사이에서 일어났다 — 맞는 차례 = lines[1,4] · old_lines … · lines[5,7].
rp15_commit() { # → RP15_C (지운 커밋) · RP_BASE = 그 부모
  local i old new
  old=$'h-1\nh-2\nh-3\n'
  for i in $(seq 1 74); do old="${old}del-$i"$'\n'; done
  old="${old}"$'t-1\nt-2\nt-3\n'
  new=$'added-top\nh-1\nh-2\nh-3\nt-1\nt-2\nt-3\n'
  rp_put big.txt "$old"
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_put big.txt "$new"
  RP15_C=$(rp_commit delete-block)
  rp_fixture_numstat "$RP_BASE" "$RP15_C" "1 74" rp15-fixture
  [ "$(rp_count "$RP_BASE:big.txt")" = "80" ] || fail rp15-fixture-old-80
}
rp15_chunk() { # <lines|old_lines> <시작> <끝> <starts> → 덩어리 JSON 한 줄
  jq -cn --arg k "$1" --argjson a "$2" --argjson b "$3" --arg s "$4" \
    '{($k): [$a, $b], starts: $s, title: "덩어리", what: ["시험 덩어리"], why: ["시험"]}'
}
rp15_write() { # <덩어리 JSON...> → 새 페이지 폴더에 review.json · c1.json(big.txt 를 M 으로, 덩어리는 손으로)
  local chunks; chunks=$(printf '%s\n' "$@" | jq -cs '.')
  rp_review "$RP_BASE" "$RP15_C" "$RP15_C"
  rp_cjson 1 "$RP15_C" "$(jq -cn --argjson c "$chunks" \
    '{path: "big.txt", role: ["시험 파일"], imports_note: "import 없음", why_change: ["시험으로 고침"], chunks: $c}')"
}
rp15_fails() { # <assert-id> — exit 1 · 실패: · traceback 아님 · 아무것도 안 씀
  rp_run
  rp_assert_fail "$1"
  rp_assert_no_pages "$1-no-pages"
}

test_rp_15a_old_lines_chunks_cover_a_long_deleted_block_in_modified_file() { # (a)
  rp_setup
  rp15_commit
  rp15_write "$(rp15_chunk lines 1 4 added-top)" "$(rp15_chunk old_lines 4 48 del-1)" \
    "$(rp15_chunk old_lines 49 77 del-46)" "$(rp15_chunk lines 5 7 t-1)"
  rp_run
  rp_assert_ok rp15a 1 74
  assert_file_contains "$RP_OUT/c1.html" 'del-1' rp15a-first-deleted-on-page
  assert_file_contains "$RP_OUT/c1.html" 'del-45' rp15a-chunk1-last-on-page
  assert_file_contains "$RP_OUT/c1.html" 'del-74' rp15a-last-deleted-on-page
  assert_file_contains "$RP_OUT/c1.html" 'added-top' rp15a-added-on-page
}

test_rp_15b_missing_old_lines_chunk_reports_unshown_deleted_lines() { # (b)
  rp_setup
  rp15_commit
  # 뒤쪽 lines 덩어리도 둔다면 남은 지운 줄이 그 덩어리에 붙어 실린다(계약대로 통과) — 붙을 덩어리가 없어야 안 실린 줄이다.
  rp15_write "$(rp15_chunk lines 1 4 added-top)" "$(rp15_chunk old_lines 4 48 del-1)"
  rp15_fails rp15b
  assert_stderr_match "$RP_W_LOST" rp15b-lost-word
  assert_stderr_match 'del-74' rp15b-line-text
}

test_rp_15c_old_lines_range_with_an_undeleted_old_line_fails() { # (c) old_lines[1,3] = 지우지 않은 옛 줄(h-1..h-3)만 — 차례 · 크기는 맞다
  # 덩어리 차례: lines[1,1](added-top) → old_lines[1,3](문맥 h-1..h-3) → old_lines[4,48] · [49,77](지운 줄) → lines[5,7].
  #   diff 의 줄 차례와 맞고 모두 ≤45 줄이라, "지우지 않은 옛 줄" 검사 말고는 실패할 까닭이 없다(까닭 낱말을 본다).
  rp_setup
  rp15_commit
  rp15_write "$(rp15_chunk lines 1 1 added-top)" "$(rp15_chunk old_lines 1 3 h-1)" "$(rp15_chunk old_lines 4 48 del-1)" \
    "$(rp15_chunk old_lines 49 77 del-46)" "$(rp15_chunk lines 5 7 t-1)"
  rp15_fails rp15c
  assert_stderr_match '지우지 않은' rp15c-undeleted-word
  assert_stderr_no_match '차례' rp15c-not-order
}

test_rp_15d_old_lines_chunk_over_45_lines_fails() { # (d) 46 줄 + 28 줄 — 모두 지운 줄, 상한만 어김
  rp_setup
  rp15_commit
  rp15_write "$(rp15_chunk lines 1 4 added-top)" "$(rp15_chunk old_lines 4 49 del-1)" \
    "$(rp15_chunk old_lines 50 77 del-47)" "$(rp15_chunk lines 5 7 t-1)"
  rp15_fails rp15d
}

test_rp_15e_lines_chunks_alone_cannot_pass_the_long_deletion() { # (e) 대조군 — 지운 74 줄이 어느 lines 덩어리에 붙어도 45 를 넘는다
  rp_setup
  rp15_commit
  rp15_write "$(rp15_chunk lines 1 4 added-top)" "$(rp15_chunk lines 5 7 t-1)"
  rp15_fails rp15e
}

test_rp_15f_old_lines_chunks_out_of_place_fail() { # (f) 차례 — old_lines 덩어리를 lines[1,4] 앞에 두면 삭제 자리와 맞지 않는다
  rp_setup
  rp15_commit
  rp15_write "$(rp15_chunk old_lines 4 48 del-1)" "$(rp15_chunk old_lines 49 77 del-46)" \
    "$(rp15_chunk lines 1 4 added-top)" "$(rp15_chunk lines 5 7 t-1)"
  rp15_fails rp15f
}

# ═════════════════════ 고친 계약(합침 · 바이너리 · ONLY · 기록 커밋 꼴 · 쓰기 실패 · 보이지 않는 글자 · 빈 인자)
#   + 지금도 맞지만 지키는 시험이 없던 검사(지우지 않은 옛 줄 · 접기 · 지운 줄이 붙는 자리 · diff 줄이 모두 페이지에)

# ── 도우미 ──────────────────────────────────────────────────────────────────
rp_merge_tree_or_skip() { # git merge-tree --write-tree 가 없으면 이 시험을 할 수 없다(git 2.38 이상)
  rp_git merge-tree --write-tree HEAD HEAD >/dev/null 2>&1 || skip_test no-merge-tree-write-tree
}
rp_auto_merge_tree() { # <부모1> <부모2> → 자동 합침 결과 트리(충돌이면 빈 글) — 고정 자료 확인용
  rp_git merge-tree --write-tree "$1" "$2" 2>/dev/null | head -n 1 || true
}
rp_assert_merge_fails() { # <assert-id> — exit 1 · `합침` 까닭 · 범위 검사 탓이 아님 · 아무것도 안 씀
  rp_assert_fail "$1"
  assert_stderr_match '합침' "$1-merge-word"
  assert_stderr_no_match '범위 밖' "$1-not-range-check"
  rp_assert_no_pages "$1-no-pages"
}
rp_cksums() { # <파일 이름...> → 페이지 폴더 안 그 파일들의 cksum(없으면 MISSING)
  local f
  for f in "$@"; do if [ -f "$RP_OUT/$f" ]; then (cd "$RP_OUT" && cksum "$f"); else echo "MISSING $f"; fi; done
}
# 도구와 따로: git diff 에서 더하거나 지운 줄의 글을 모두 뽑아, 그 글(HTML 이스케이프 꼴 — 따옴표는 엔티티 · 날것 모두 받음)이
#   페이지에 있는지 본다. 빈 줄 · CR 이 든 줄은 이 도우미로 가르지 못해 뺀다(빈 줄은 어디에나 있고, CR 은 표지로 바뀐다 — rp_09).
rp_assert_diff_lines_on_page() { # <부모> <커밋> <html> <assert-id>
  rp_git diff --no-ext-diff --no-textconv --no-color -M -U0 "$1" "$2" > "$SANDBOX/diff.lines" || fail "$4-git-diff"
  local miss
  miss=$(python3 -I - "$SANDBOX/diff.lines" "$3" <<'PY'
import html, sys
diff = open(sys.argv[1], "rb").read().decode("utf-8").split("\n")
page = open(sys.argv[2], encoding="utf-8").read()
miss, n, in_hunk = [], 0, False
for line in diff:
    if line.startswith("diff --git "):
        in_hunk = False
    elif line.startswith("@@"):
        in_hunk = True
    elif in_hunk and line[:1] in "+-":
        t = line[1:]
        if t == "" or "\r" in t:
            continue
        n += 1
        if html.escape(t, quote=True) not in page and html.escape(t, quote=False) not in page:
            miss.append(t)
if n == 0:
    print("NO-LINES")
for t in miss:
    print(t)
PY
) || fail "$4-helper"
  [ -z "$miss" ] || { echo "  [dbg] 페이지에 없는 diff 줄: $(printf '%s' "$miss" | tr '\n' '~' | head -c 240)"; fail "$4"; }
}

# ── rp_16 · 합침 커밋 = 자동 합침 결과 (계약: 부모 둘 · merge-tree --write-tree 트리 = 합침 트리) ─────
rp16_branches() { # shared.txt 를 준비 커밋에 두고 trunk · feat 를 그 커밋에서 가른다(지금 feat)
  rp_put shared.txt "$1"
  rp_commit prep >/dev/null
  rp_git branch trunk
  rp_git checkout -q -b feat
}
test_rp_16a_merge_with_strategy_ours_dropping_base_change_fails() { # (a) trunk 가 더한 줄을 `-s ours` 가 버린다 — --cc 에는 안 보인다
  rp_setup
  rp_merge_tree_or_skip
  rp16_branches $'s-1\ns-2\ns-3\n'
  rp_put a.txt $'feat-a-1\n'
  local f1; f1=$(rp_commit f1)
  rp_git checkout -q trunk
  rp_put shared.txt $'s-1\ns-2\ns-3\ntrunk-added\n'
  local t1; t1=$(rp_commit t1)
  rp_git checkout -q feat
  rp_git merge -q -s ours --no-edit trunk >/dev/null 2>&1
  local x; x=$(rp_git rev-parse HEAD)
  rp_git rev-parse -q --verify "$x^2" >/dev/null || fail rp16a-fixture-not-merge
  [ "$(rp_auto_merge_tree "$f1" "$t1")" != "$(rp_git rev-parse "$x^{tree}")" ] || fail rp16a-fixture-same-tree
  local base; base=$(rp_git merge-base trunk feat)
  [ "$base" = "$t1" ] || fail rp16a-fixture-base
  rp_review "$base" "$x" "$f1 $x" "$(rp_merges "$x")"
  rp_cjson 1 "$f1" "$(rp_file A "$f1" a.txt)"
  rp_run
  rp_assert_merge_fails rp16a
}

test_rp_16b_conflicted_merge_resolved_with_theirs_fails() { # (b) 같은 줄을 달리 바꿔 충돌 → --theirs 로 해소(feat 의 줄을 버림)
  rp_setup
  rp_merge_tree_or_skip
  rp16_branches $'s-1\ns-2\ns-3\n'
  rp_put shared.txt $'s-1\nfeat-2\ns-3\n'
  local f1; f1=$(rp_commit f1)
  rp_git checkout -q trunk
  rp_put shared.txt $'s-1\ntrunk-2\ns-3\n'
  local t1; t1=$(rp_commit t1)
  rp_git checkout -q feat
  if rp_git merge -q --no-edit trunk >/dev/null 2>&1; then fail rp16b-fixture-no-conflict; fi
  rp_git checkout --theirs shared.txt
  rp_git add shared.txt
  rp_git commit -q --no-edit >/dev/null 2>&1
  local x; x=$(rp_git rev-parse HEAD)
  rp_git rev-parse -q --verify "$x^2" >/dev/null || fail rp16b-fixture-not-merge
  [ "$(rp_git show "$x:shared.txt" | sed -n 2p)" = "trunk-2" ] || fail rp16b-fixture-theirs
  local base; base=$(rp_git merge-base trunk feat)
  [ "$base" = "$t1" ] || fail rp16b-fixture-base
  rp_review "$base" "$x" "$f1 $x" "$(rp_merges "$x")"
  rp_cjson 1 "$f1" "$(rp_file M "$f1" shared.txt)"
  rp_run
  rp_assert_merge_fails rp16b
}

test_rp_16c_clean_auto_merge_touching_the_same_file_passes() { # (c) feat 은 2번째 줄 앞에, trunk 는 끝에 — 충돌 없는 자동 합침
  rp_setup
  rp_merge_tree_or_skip
  rp16_branches $'s-1\ns-2\ns-3\ns-4\ns-5\n'
  rp_put shared.txt $'s-1\nfeat-inserted\ns-2\ns-3\ns-4\ns-5\n'
  local f1; f1=$(rp_commit f1)
  rp_git checkout -q trunk
  rp_put shared.txt $'s-1\ns-2\ns-3\ns-4\ns-5\ntrunk-end\n'
  local t1; t1=$(rp_commit t1)
  rp_git checkout -q feat
  rp_git merge -q --no-ff --no-edit trunk >/dev/null 2>&1 || fail rp16c-fixture-merge-conflict
  local x; x=$(rp_git rev-parse HEAD)
  [ "$(rp_auto_merge_tree "$f1" "$t1")" = "$(rp_git rev-parse "$x^{tree}")" ] || fail rp16c-fixture-auto-tree
  rp_git show "$x:shared.txt" | grep -qx 'feat-inserted' || fail rp16c-fixture-feat-line
  rp_git show "$x:shared.txt" | grep -qx 'trunk-end' || fail rp16c-fixture-trunk-line
  local base; base=$(rp_git merge-base trunk feat)
  [ "$base" = "$t1" ] || fail rp16c-fixture-base
  rp_fixture_numstat "$f1^1" "$f1" "1 0" rp16c-fixture-f1
  rp_review "$base" "$x" "$f1 $x" "$(rp_merges "$x")"
  rp_cjson 1 "$f1" "$(rp_file M "$f1" shared.txt)"
  rp_run
  rp_assert_ok rp16c 1 0
  rp_assert_files rp16c-files index.html c1.html
  rp_assert_absent rp16c-no-merge-page c2.html
  assert_file_contains "$RP_OUT/c1.html" 'feat-inserted' rp16c-feat-line-on-page
}

# 합침 판정은 저장소 · 사용자의 속성과 merge 설정에 좌우되지 않는다 — `merge=ours` 속성 + 저장소 설정 `merge.ours.driver true` 로
#   충돌 없이 trunk 의 변경을 버린 합침도 실패다.
rp16_driver_drops_trunk_change() { # <committed|info> <assert-id> → RP16_F1 · RP16_X · RP16_BASE (지금 feat)
  rp_put a.txt $'a-1\na-2\na-3\n'
  if [ "$1" = committed ]; then rp_put .gitattributes $'a.txt merge=ours\n'; fi
  rp_commit prep >/dev/null
  if [ "$1" = info ]; then
    mkdir -p "$RP_REPO/.git/info"
    printf 'a.txt merge=ours\n' > "$RP_REPO/.git/info/attributes"
    rp_git ls-files --error-unmatch .gitattributes >/dev/null 2>&1 && fail "$2-fixture-attributes-committed"
  fi
  rp_git config merge.ours.driver true
  rp_git branch trunk
  rp_git checkout -q -b feat
  rp_put a.txt $'a-1\na-2\nfeat-3\n'
  RP16_F1=$(rp_commit f1)
  rp_git checkout -q trunk
  rp_put a.txt $'trunk-1\na-2\na-3\n'
  local t1; t1=$(rp_commit t1)
  rp_git checkout -q feat
  rp_git merge -q --no-edit trunk >/dev/null 2>&1 || fail "$2-fixture-merge-conflict"
  RP16_X=$(rp_git rev-parse HEAD)
  rp_git rev-parse -q --verify "$RP16_X^2" >/dev/null || fail "$2-fixture-not-merge"
  rp_git check-attr merge -- a.txt | grep -q ': merge: ours$' || fail "$2-fixture-attr-active"
  # 자료 확인: trunk 의 1행 변경이 합침 결과에서 버려졌다(feat 의 3행만 남음)
  [ "$(rp_git show "$t1:a.txt" | sed -n 1p)" = "trunk-1" ] || fail "$2-fixture-trunk-line"
  [ "$(rp_git show "$RP16_X:a.txt")" = $'a-1\na-2\nfeat-3' ] || { echo "  [dbg] merged=$(rp_git show "$RP16_X:a.txt" | tr '\n' '~')"; fail "$2-fixture-trunk-change-dropped"; }
  RP16_BASE=$(rp_git merge-base trunk feat)
  [ "$RP16_BASE" = "$t1" ] || fail "$2-fixture-base"
}
test_rp_16d_merge_driver_from_committed_gitattributes_dropping_base_change_fails() { # 장면 (a) — 커밋한 .gitattributes
  rp_setup
  rp_merge_tree_or_skip
  rp16_driver_drops_trunk_change committed rp16d
  rp_review "$RP16_BASE" "$RP16_X" "$RP16_F1 $RP16_X" "$(rp_merges "$RP16_X")"
  rp_cjson 1 "$RP16_F1" "$(rp_file M "$RP16_F1" a.txt)"
  rp_run
  rp_assert_merge_fails rp16d
}

test_rp_16e_merge_driver_from_info_attributes_dropping_base_change_fails() { # 장면 (b) — .git/info/attributes(커밋 안 함)
  rp_setup
  rp_merge_tree_or_skip
  rp16_driver_drops_trunk_change info rp16e
  rp_review "$RP16_BASE" "$RP16_X" "$RP16_F1 $RP16_X" "$(rp_merges "$RP16_X")"
  rp_cjson 1 "$RP16_F1" "$(rp_file M "$RP16_F1" a.txt)"
  rp_run
  rp_assert_merge_fails rp16e
}

rp16_clean_merge() { # rp_16c 와 같은 충돌 없는 합침 → RP16_F1 · RP16_X · RP16_BASE (지금 feat)
  rp16_branches $'s-1\ns-2\ns-3\ns-4\ns-5\n'
  rp_put shared.txt $'s-1\nfeat-inserted\ns-2\ns-3\ns-4\ns-5\n'
  RP16_F1=$(rp_commit f1)
  rp_git checkout -q trunk
  rp_put shared.txt $'s-1\ns-2\ns-3\ns-4\ns-5\ntrunk-end\n'
  local t1; t1=$(rp_commit t1)
  rp_git checkout -q feat
  rp_git merge -q --no-ff --no-edit trunk >/dev/null 2>&1 || fail rp16-clean-fixture-merge-conflict
  RP16_X=$(rp_git rev-parse HEAD)
  rp_git rev-parse -q --verify "$RP16_X^2" >/dev/null || fail rp16-clean-fixture-not-merge
  rp_git show "$RP16_X:shared.txt" | grep -qx 'trunk-end' || fail rp16-clean-fixture-trunk-line
  RP16_BASE=$(rp_git merge-base trunk feat)
  [ "$RP16_BASE" = "$t1" ] || fail rp16-clean-fixture-base
}
test_rp_16f_clean_merge_in_repo_whose_object_path_has_colon_passes() { # 객체 폴더 경로의 `:`(GIT_ALTERNATE_OBJECT_DIRECTORIES 가름표)
  rp_setup
  RP_REPO="$SANDBOX/co:lon/repo"
  mkdir -p "$RP_REPO"
  git -C "$RP_REPO" init -q -b main
  rp_put README.md $'colon repo\n'
  rp_commit init >/dev/null
  rp_merge_tree_or_skip
  rp_git rev-parse --path-format=absolute --git-path objects | grep -q 'co:lon' || fail rp16f-fixture-colon-in-objects-path
  rp16_clean_merge
  rp_review "$RP16_BASE" "$RP16_X" "$RP16_F1 $RP16_X" "$(rp_merges "$RP16_X")"
  rp_cjson 1 "$RP16_F1" "$(rp_file M "$RP16_F1" shared.txt)"
  rp_run
  rp_assert_ok rp16f 1 0
  rp_assert_files rp16f-files index.html c1.html
  assert_file_contains "$RP_OUT/c1.html" 'feat-inserted' rp16f-feat-line-on-page
}

rp_objects_list() { find "$RP_REPO/.git/objects" -type f | LC_ALL=C sort; }   # 대상 저장소 객체 폴더의 파일 목록
test_rp_16g_merge_check_writes_no_objects_into_target_repo() { # 다시 합친 트리가 저장소에 없는 합침(-s ours)을 검사해도 객체가 늘지 않는다
  rp_setup
  rp_merge_tree_or_skip
  rp16_branches $'s-1\ns-2\ns-3\n'
  rp_put a.txt $'feat-a-1\n'
  local f1; f1=$(rp_commit f1)
  rp_git checkout -q trunk
  rp_put shared.txt $'s-1\ns-2\ns-3\ntrunk-added\n'
  local t1; t1=$(rp_commit t1)
  rp_git checkout -q feat
  rp_git merge -q -s ours --no-edit trunk >/dev/null 2>&1
  local x; x=$(rp_git rev-parse HEAD)
  rp_git rev-parse -q --verify "$x^2" >/dev/null || fail rp16g-fixture-not-merge
  # 자료 확인: 두 부모를 다시 합치면 저장소에 없는 객체가 생긴다(사본에서 — 대상 저장소는 건드리지 않는다)
  local copy="$SANDBOX/copy"
  git clone -q --no-local "$RP_REPO" "$copy" >/dev/null 2>&1 || fail rp16g-fixture-clone
  local cb ca
  cb=$(find "$copy/.git/objects" -type f | wc -l | tr -d ' ')
  git -C "$copy" merge-tree --write-tree "$f1" "$t1" >/dev/null 2>&1 || fail rp16g-fixture-copy-merge-tree
  ca=$(find "$copy/.git/objects" -type f | wc -l | tr -d ' ')
  [ "$ca" -gt "$cb" ] || { echo "  [dbg] copy objects $cb -> $ca"; fail rp16g-fixture-merge-tree-writes-objects; }
  local before; before=$(rp_objects_list)
  [ -n "$before" ] || fail rp16g-fixture-objects-listed
  rp_review "$t1" "$x" "$f1 $x" "$(rp_merges "$x")"
  rp_cjson 1 "$f1" "$(rp_file A "$f1" a.txt)"
  rp_run
  rp_assert_merge_fails rp16g   # 합침 검사가 실제로 돌았다
  local after; after=$(rp_objects_list)
  [ "$after" = "$before" ] || { echo "  [dbg] 늘어난 객체: $(comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | tr '\n' '~' | head -c 240)"; fail rp16g-no-new-objects; }
}

# ── rp_17 · 바이너리 판정은 내용으로 (옛 · 새 내용에 NUL 이 있을 때만 바이너리 — UTF-8 이 아닌 글은 rp_09g · rp_09i) ──
rp17_binary_note_only() { # <c.json> — 그 파일 항목의 덩어리를 비우고 binary_note 만 둔다
  rp_jq_edit "$1" '.files[0] |= (.chunks = [] | .binary_note = ["git 이 바이너리로 보는 글 파일"])'
}
test_rp_17a_text_file_marked_minus_diff_still_needs_chunks() { # (a) .gitattributes `*.lock -diff` — git 은 바이너리로 보지만 내용은 글
  rp_setup
  rp_put .gitattributes $'*.lock -diff\n'
  rp_put deps.lock $'dep-a 1.0\ndep-b 2.0\n'
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_put deps.lock $'dep-a 1.0\ndep-b 2.0\ndep-c-added 3.0\n'
  local c1; c1=$(rp_commit add-dep)
  rp_git diff --numstat "$RP_BASE" "$c1" | grep -q '^-	-	deps.lock' || fail rp17a-fixture-git-says-binary
  # ① binary_note 만 — 더한 줄이 페이지에 실리지 않으니 실패
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file M "$c1" deps.lock)"
  rp17_binary_note_only "$RP_OUT/data/c1.json"
  rp_run
  rp_assert_fail rp17a-note-only
  assert_stderr_match 'deps\.lock' rp17a-note-only-names-file
  rp_assert_no_pages rp17a-note-only-no-pages
  # ② 덩어리에 실음 — 통과, 더한 줄의 글이 페이지에
  rp_out out2
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file M "$c1" deps.lock)"
  rp_run
  assert_exit 0 rp17a-chunks-exit0
  assert_file_contains "$RP_OUT/c1.html" 'dep-c-added 3.0' rp17a-added-line-on-page
  rp_assert_no_table rp17a-chunks
}

test_rp_17b_text_file_over_big_file_threshold_still_needs_chunks() { # (b) core.bigFileThreshold 10 — git 은 큰 파일을 바이너리로 본다
  rp_setup
  rp_git config core.bigFileThreshold 10
  rp_put big-text.txt $'this line is longer than ten bytes\nsecond-line-of-text\n'
  local c1; c1=$(rp_commit add-big-text)
  rp_git diff --numstat "$RP_BASE" "$c1" | grep -q '^-	-	big-text.txt' || fail rp17b-fixture-git-says-binary
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" big-text.txt)"
  rp17_binary_note_only "$RP_OUT/data/c1.json"
  rp_run
  rp_assert_fail rp17b-note-only
  assert_stderr_match 'big-text\.txt' rp17b-note-only-names-file
  rp_assert_no_pages rp17b-note-only-no-pages
}

# ── rp_18 · ONLY 는 check/ 에 · 전체 실행은 옛 c<N>.html 을 지운다 ───────────────────────
rp18_two_commits() { # → RP18_C1 · RP18_C2 · 전체 실행 한 번(index · c1 · c2)
  rp_put a.txt $'only-a-1\nonly-a-2\n'
  RP18_C1=$(rp_commit c1)
  rp_put b.txt $'only-b-1\nonly-b-2\nonly-b-3\n'
  RP18_C2=$(rp_commit c2)
  rp_review "$RP_BASE" "$RP18_C2" "$RP18_C1 $RP18_C2"
  rp_cjson 1 "$RP18_C1" "$(rp_file A "$RP18_C1" a.txt)"
  rp_cjson 2 "$RP18_C2" "$(rp_file A "$RP18_C2" b.txt)"
  rp_run
  rp_assert_ok rp18-full 5 0
  rp_assert_files rp18-full-files index.html c1.html c2.html
}
test_rp_18a_only_writes_into_check_folder_and_keeps_pages_byte_for_byte() { # ONLY=2 → <폴더>/check/c2.html(확인용) · 폴더 바로 아래 페이지는 바이트 그대로
  rp_setup
  rp18_two_commits
  local before; before=$(rp_cksums index.html c1.html c2.html)
  # 데이터를 바꿔 ONLY 결과가 옛 c2.html 과 달라지게 한다 — 바로 아래에 쓰면 바이트가 바뀐다
  rp_jq_edit "$RP_OUT/data/c2.json" '.files[0].chunks[0].title = "확인 중 바꾼 제목"'
  rp_run ONLY=2
  assert_exit 0 rp18a-exit0
  rp_assert_files rp18a-check-page check/c2.html
  assert_file_contains "$RP_OUT/check/c2.html" "$RP_W_CHECK_ONLY" rp18a-check-word-in-page
  assert_file_contains "$RP_OUT/check/c2.html" '확인 중 바꾼 제목' rp18a-check-page-is-new
  rp_assert_absent rp18a-no-check-index check/index.html check/c1.html
  [ "$(rp_cksums index.html c1.html c2.html)" = "$before" ] || { echo "  [dbg] after=$(rp_cksums index.html c1.html c2.html | tr '\n' '~')"; fail rp18a-pages-same-bytes; }
}

test_rp_18b_full_run_removes_commit_pages_it_did_not_make() { # 커밋 둘 → 범위를 커밋 하나로 줄여 다시 → c2.html 없음
  rp_setup
  rp18_two_commits
  rp_review "$RP18_C1" "$RP18_C2" "$RP18_C2"
  rp_cjson 1 "$RP18_C2" "$(rp_file A "$RP18_C2" b.txt)"
  rm -f "$RP_OUT/data/c2.json"
  rp_run
  rp_assert_ok rp18b 3 0
  assert_file_contains "$RP_OUT/c1.html" 'only-b-3' rp18b-c1-is-the-new-commit
  rp_assert_absent rp18b-stale-c2-removed c2.html
}

# ── rp_19 · 기록 커밋의 파일이 gitlink · 심링크 ───────────────────────────────────
test_rp_19_record_commit_with_gitlink_or_symlink_fails() { # 경로는 기록 파일 꼴(docs/plans/a/b/log.md)이어도 꼴이 파일이 아니면 실패
  rp_setup
  local p=docs/plans/a/b/log.md
  # ① gitlink(160000)
  rp_git update-index --add --cacheinfo "160000,$RP_BASE,$p"
  rp_git commit -qm gitlink-record >/dev/null 2>&1
  local r1; r1=$(rp_git rev-parse HEAD)
  rp_git ls-tree "$r1" -- "$p" | grep -q '^160000 commit' || fail rp19-fixture-gitlink
  rp_review "$RP_BASE" "$r1" "$r1" '{}' "$r1"
  rp_run
  rp_assert_fail rp19-gitlink
  assert_stderr_match "$p" rp19-gitlink-names-path
  rp_assert_no_pages rp19-gitlink-no-pages
  # ② 심링크(120000) — 새 범위 · 같은 꼴의 다른 작업 폴더(gitlink 를 건드리지 않는다)
  mkdir -p "$RP_REPO/$p"   # gitlink 자리에 빈 폴더 — 없으면 다음 커밋이 gitlink 삭제를 함께 싣는다
  rp_rebase_here
  local q=docs/plans/a/c/log.md
  mkdir -p "$RP_REPO/docs/plans/a/c"
  ln -s ../../../../README.md "$RP_REPO/$q"
  local r2; r2=$(rp_commit symlink-record)
  rp_git ls-tree "$r2" -- "$q" | grep -q '^120000 blob' || fail rp19-fixture-symlink
  [ "$(rp_git diff --name-only "$RP_BASE" "$r2")" = "$q" ] || fail rp19-fixture-symlink-only-path
  rp_out out2
  rp_review "$RP_BASE" "$r2" "$r2" '{}' "$r2"
  rp_run
  rp_assert_fail rp19-symlink
  assert_stderr_match "$q" rp19-symlink-names-path
  rp_assert_no_pages rp19-symlink-no-pages
}

# ── rp_20 · 쓰는 도중 실패 ───────────────────────────────────────────────────────
test_rp_20_write_failure_leaves_no_tmp_and_old_pages_unchanged() { # c2.html 자리에 디렉토리 → exit 1 · .tmp 없음 · c1.html · index.html 바이트 그대로
  rp_setup
  rp18_two_commits
  rm -f "$RP_OUT/c2.html"
  mkdir -p "$RP_OUT/c2.html"
  : > "$RP_OUT/c2.html/keep"
  local before; before=$(rp_cksums index.html c1.html)
  rp_jq_edit "$RP_OUT/data/c1.json" '.files[0].chunks[0].title = "실패할 실행의 새 제목"'   # 바뀌면 바이트가 달라진다
  rp_run
  rp_assert_fail rp20
  local tmps; tmps=$(find "$RP_OUT" -name '*.tmp')
  [ -z "$tmps" ] || { echo "  [dbg] 남은 임시: $tmps"; fail rp20-no-tmp-left; }
  [ "$(rp_cksums index.html c1.html)" = "$before" ] || { echo "  [dbg] after=$(rp_cksums index.html c1.html | tr '\n' '~')"; fail rp20-old-pages-same-bytes; }
}

test_rp_20b_failure_while_replacing_pages_leaves_no_tmp() { # 임시 파일은 다 쓴 뒤 바꾸는 도중(c2.html 을 바꾸지 못함)에 실패해도 남지 않는다
  rp_setup
  command -v chflags >/dev/null 2>&1 || skip_test no-chflags
  rp18_two_commits
  rp_jq_edit "$RP_OUT/data/c2.json" '.files[0].chunks[0].title = "바꾸다 실패할 새 제목"'   # c2.html 을 새로 써야 하게
  # 잠근 파일은 sandbox 정리(rm -rf)도 막는다 — 실패로 끝나도 풀리게 정리 trap 을 덮어쓴다
  trap 'chflags nouchg "$RP_OUT/c2.html" 2>/dev/null; chmod -R u+rwX "$SANDBOX" 2>/dev/null; rm -rf "$SANDBOX"' EXIT
  chflags uchg "$RP_OUT/c2.html"
  if mv "$RP_OUT/c1.html" "$RP_OUT/c2.html" 2>/dev/null; then fail rp20b-fixture-locked-file-replaceable; fi   # 잠금이 바꾸기를 막는다
  [ -s "$RP_OUT/c1.html" ] || fail rp20b-fixture-c1-kept
  rp_run
  local tmps; tmps=$(find "$RP_OUT" -name '*.tmp')
  chflags nouchg "$RP_OUT/c2.html"
  rp_assert_fail rp20b
  [ -z "$tmps" ] || { echo "  [dbg] 남은 임시: $tmps"; fail rp20b-no-tmp-left; }
}

# ── rp_21 · 보이지 않는 글자 ─────────────────────────────────────────────────────
test_rp_21_invisible_characters_are_shown_as_code_points() { # U+202E · U+200B · U+0001 — 날것은 없고 `U+XXXX` 글이 있다
  rp_setup
  rp_put inv.txt "$(printf 'inv-head\nrlo [\342\200\256] here\nzwsp [\342\200\213] here\nctl [\001] here\n')"$'\n'
  local c1; c1=$(rp_commit invisible)
  rp_fixture_numstat "$RP_BASE" "$c1" "4 0" rp21-fixture
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" inv.txt)"
  rp_run
  rp_assert_ok rp21 4 0
  local page="$RP_OUT/c1.html" name raw
  for name in 202E 200B 0001; do
    case $name in 202E) raw=$'\342\200\256' ;; 200B) raw=$'\342\200\213' ;; 0001) raw=$'\001' ;; esac
    assert_file_contains "$page" "U+$name" "rp21-shows-U+$name"
    if LC_ALL=C grep -qF -- "$raw" "$page"; then fail "rp21-no-raw-U+$name"; fi
  done
}

rp21_raw() { # <코드 포인트 16진> → 그 글자의 UTF-8 바이트
  case $1 in
    061C) printf '\330\234' ;; 2060) printf '\342\201\240' ;; 00AD) printf '\302\255' ;;
    0085) printf '\302\205' ;; 2028) printf '\342\200\250' ;; 202E) printf '\342\200\256' ;;
  esac
}
test_rp_21b_more_invisible_characters_in_code_lines_are_shown_as_code_points() { # U+061C · U+2060 · U+00AD · U+0085 · U+2028
  rp_setup
  local body='inv-head\n' name
  for name in 061C 2060 00AD 0085 2028; do body="${body}mark-$name [$(rp21_raw "$name")] here\n"; done
  printf "$body" > "$RP_REPO/inv2.txt"
  local c1; c1=$(rp_commit invisible-more)
  rp_fixture_numstat "$RP_BASE" "$c1" "6 0" rp21b-fixture   # 줄은 \n 으로만 — U+0085 · U+2028 은 줄을 가르지 않는다
  for name in 061C 2060 00AD 0085 2028; do
    rp_git cat-file blob "$c1:inv2.txt" | LC_ALL=C grep -qF -- "$(rp21_raw "$name")" || fail "rp21b-fixture-raw-U+$name"
  done
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" inv2.txt)"
  rp_run
  rp_assert_ok rp21b 6 0
  local page="$RP_OUT/c1.html"
  for name in 061C 2060 00AD 0085 2028; do
    grep -qE "mark-$name \\[[^]]*U\\+$name[^]]*\\] here" "$page" || fail "rp21b-shows-U+$name"
    if LC_ALL=C grep -qF -- "$(rp21_raw "$name")" "$page"; then fail "rp21b-no-raw-U+$name"; fi
  done
}

test_rp_21c_rlo_in_file_path_and_commit_subject_is_shown_as_code_point() { # U+202E 가 경로(1 장) · 커밋 제목(2 장 · 목차)에
  rp_setup
  local rlo; rlo=$(rp21_raw 202E)
  local p="rlo-${rlo}-name.txt"
  rp_put "$p" $'path-1\npath-2\n'
  local c1; c1=$(rp_commit plain-subject)
  rp_put subj.txt $'subj-1\n'
  local c2; c2=$(rp_commit "subject ${rlo} reversed")
  # 자료 확인: 경로와 제목에 날것 U+202E 가 들었다
  rp_git diff --name-only -z "$RP_BASE" "$c1" | LC_ALL=C grep -qF -- "$rlo" || fail rp21c-fixture-path
  rp_git log -1 --format=%s "$c2" | LC_ALL=C grep -qF -- "$rlo" || fail rp21c-fixture-subject
  rp_review "$RP_BASE" "$c2" "$c1 $c2"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" "$p")"
  rp_cjson 2 "$c2" "$(rp_file A "$c2" subj.txt)"
  rp_run
  rp_assert_ok rp21c 3 0
  rp_assert_files rp21c-files index.html c1.html c2.html
  local f
  for f in index.html c1.html c2.html; do
    if LC_ALL=C grep -qF -- "$rlo" "$RP_OUT/$f"; then fail "rp21c-no-raw-in-$f"; fi
  done
  grep -qE 'rlo-.{0,80}U\+202E.{0,80}-name\.txt' "$RP_OUT/c1.html" || fail rp21c-path-marker-c1
  grep -qE 'subject .{0,80}U\+202E.{0,80} reversed' "$RP_OUT/c2.html" || fail rp21c-subject-marker-c2
  grep -qE 'subject .{0,80}U\+202E.{0,80} reversed' "$RP_OUT/index.html" || fail rp21c-subject-marker-index
}

# ── rp_22 · 빈 저장소 인자 ───────────────────────────────────────────────────────
test_rp_22_empty_repo_argument_exit_2() { # `git -C ""` 는 지금 폴더를 읽는다 — 지금 폴더가 맞는 저장소여도 사용법 오류
  rp_setup
  rp_put a.txt $'a-1\n'
  local c1; c1=$(rp_commit c1)
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" a.txt)"
  set +e
  (cd "$RP_REPO" && env HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    python3 "$RP_TOOL" "" "$RP_OUT" >/dev/null 2>"$SANDBOX/rp.err")
  HOOK_EXIT=$?
  set -e
  HOOK_STDERR=$(cat "$SANDBOX/rp.err")
  assert_exit 2 rp22-exit2
  rp_assert_no_pages rp22-no-pages
}

# ── rp_23 · 바뀐 줄이 든 덩어리는 접지 않는다 ─────────────────────────────────────
test_rp_23_fold_on_chunk_with_changed_lines_fails() {
  rp_setup
  rp_put f.txt $'fold-1\nfold-2\n'
  local c1; c1=$(rp_commit add-f)
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" f.txt)"
  rp_jq_edit "$RP_OUT/data/c1.json" '.files[0].chunks[0].fold = true'
  rp_run
  rp_assert_fail rp23
  assert_stderr_match '접' rp23-fold-word
  assert_stderr_no_match "$RP_W_LOST" rp23-not-lost-lines
  rp_assert_no_pages rp23-no-pages
}

# ── rp_24 · 여러 덩어리로 나눈 파일에서 지운 줄이 붙는 자리 ─────────────────────────
#   새 파일 10 줄(a-1..a-5 · b-1..b-5)을 lines[1,5] · lines[6,10] 둘로 나눈다. 지운 줄 하나가 맨 앞 · 두 덩어리 사이 · 끝에 있다.
rp24_case() { # <assert-id> <옛 파일 글> <지운 줄 글>
  rp_out "out-$1"
  rp_put mid.txt "$2"
  rp_commit "prep-$1" >/dev/null
  rp_rebase_here
  rp_put mid.txt $'a-1\na-2\na-3\na-4\na-5\nb-1\nb-2\nb-3\nb-4\nb-5\n'
  local c; c=$(rp_commit "del-$1")
  rp_fixture_numstat "$RP_BASE" "$c" "0 1" "$1-fixture"
  rp_review "$RP_BASE" "$c" "$c"
  rp_cjson 1 "$c" "$(jq -cn --argjson k1 "$(rp15_chunk lines 1 5 a-1)" --argjson k2 "$(rp15_chunk lines 6 10 b-1)" \
    '{path: "mid.txt", role: ["시험 파일"], imports_note: "import 없음", why_change: ["시험으로 고침"], chunks: [$k1, $k2]}')"
  rp_run
  rp_assert_ok "$1" 0 1
  assert_file_contains "$RP_OUT/c1.html" "$3" "$1-deleted-line-on-page"
  rp_assert_diff_lines_on_page "$RP_BASE" "$c" "$RP_OUT/c1.html" "$1-all-diff-lines"
}
test_rp_24a_deleted_line_at_file_start_attaches_to_first_chunk() {
  rp_setup
  rp24_case rp24a $'gone-top\na-1\na-2\na-3\na-4\na-5\nb-1\nb-2\nb-3\nb-4\nb-5\n' gone-top
}
test_rp_24b_deleted_line_between_two_chunks_attaches() {
  rp_setup
  rp24_case rp24b $'a-1\na-2\na-3\na-4\na-5\ngone-mid\nb-1\nb-2\nb-3\nb-4\nb-5\n' gone-mid
}
test_rp_24c_deleted_line_at_file_end_attaches_to_last_chunk() {
  rp_setup
  rp24_case rp24c $'a-1\na-2\na-3\na-4\na-5\nb-1\nb-2\nb-3\nb-4\nb-5\ngone-end\n' gone-end
}

# ═════════════════════ 고친 계약 2: 함께 읽은 페이지 폴더도 기록 커밋 · 바이너리 알림 · ONLY 쓰기 실패 · <title> 표지

# ── rp_25 · 작업 폴더의 review/ 아래(깊이 무관)는 기록 커밋으로 받는다 ─────────────
RP_PF='docs/plans/a/b/review'
test_rp_25a_review_page_folder_commit_is_listed_by_files_without_content() {
  rp_setup
  rp_put "$RP_PF/T02/index.html" $'<p>pagewordzeta</p>\n'
  rp_put "$RP_PF/T02/data/c1.json" $'{"gist": "pagewordzeta"}\n'
  local r; r=$(rp_commit review-pages)
  # 자료 확인: 이 커밋은 페이지 폴더의 두 파일만 바꿨다
  [ "$(rp_git diff --name-only "$RP_BASE" "$r" | LC_ALL=C sort | tr '\n' ' ')" = "$RP_PF/T02/data/c1.json $RP_PF/T02/index.html " ] \
    || fail rp25a-fixture-two-page-files
  rp_review "$RP_BASE" "$r" "$r" '{}' "$r"
  rp_run
  rp_assert_ok rp25a 0 0
  assert_stdout_match "$RP_W_RECORDS 1([^0-9]|\$)" rp25a-stdout-record-count
  local cpages; cpages=$(find "$RP_OUT" -maxdepth 1 -name 'c*.html')
  [ -z "$cpages" ] || { echo "  [dbg] $cpages"; fail rp25a-no-commit-pages; }
  assert_file_contains "$RP_OUT/index.html" "$RP_W_RECORDS" rp25a-records-word
  assert_file_contains "$RP_OUT/index.html" "$RP_PF/T02/index.html" rp25a-lists-index-html
  assert_file_contains "$RP_OUT/index.html" "$RP_PF/T02/data/c1.json" rp25a-lists-data-json
  assert_file_not_contains "$RP_OUT/index.html" 'pagewordzeta' rp25a-content-not-on-page
}

test_rp_25b_review_page_files_with_log_in_one_commit_pass() {
  rp_setup
  rp_put docs/plans/a/b/log.md $'log with pages\n'
  rp_put "$RP_PF/T02/index.html" $'<p>page</p>\n'
  rp_put "$RP_PF/T02/data/c1.json" $'{}\n'
  local r; r=$(rp_commit log-and-pages)
  [ "$(rp_git diff --name-only "$RP_BASE" "$r" | wc -l | tr -d ' ')" = "3" ] || fail rp25b-fixture-three-files
  rp_review "$RP_BASE" "$r" "$r" '{}' "$r"
  rp_run
  rp_assert_ok rp25b 0 0
  assert_file_contains "$RP_OUT/index.html" 'docs/plans/a/b/log.md' rp25b-lists-log
  assert_file_contains "$RP_OUT/index.html" "$RP_PF/T02/index.html" rp25b-lists-page
}

test_rp_25c_review_page_files_with_code_file_fail_naming_the_code_file() {
  rp_setup
  rp_put "$RP_PF/T02/index.html" $'<p>page</p>\n'
  rp_put src/x.py $'print(1)\n'
  local r; r=$(rp_commit pages-and-code)
  rp_review "$RP_BASE" "$r" "$r" '{}' "$r"
  rp_run
  rp_assert_fail rp25c
  assert_stderr_match 'src/x\.py' rp25c-names-code-file
  rp_assert_no_pages rp25c-no-pages
}

rp25_rejected() { # <assert-id> <경로> — 그 경로 하나만 바꾼 커밋을 records_only 에 적으면 실패하고 stderr 에 그 경로
  rp_records_case_fails "$1" "$2"
  assert_stderr_match "$(printf '%s' "$2" | sed 's/\./\\./g')" "$1-names-path"
}
test_rp_25d_review_folders_outside_a_work_folder_are_not_records() {
  rp_setup
  rp25_rejected rp25d-plans-one-level docs/plans/a/review/x.html       # 작업 폴더(plans/<a>/<b>/)가 아님
  rp25_rejected rp25d-docs-review docs/review/x.html                   # plans/ 밖
  rp25_rejected rp25d-src-review src/review/x.py                       # docs/ 밖
  rp25_rejected rp25d-reviews-plural docs/plans/a/b/reviews/x.html     # 폴더 이름이 review 가 아님
  rp25_rejected rp25d-review-file docs/plans/a/b/review                # review 가 폴더가 아니라 파일
  rp25_rejected rp25d-review-upper docs/plans/a/c/Review/x.html        # 대문자 — 이름은 정확히 review(a/c: 대소문자를 가리지 않는 파일 시스템에서 위 review 파일과 부딪히지 않게)
  rp25_rejected rp25d-review-deeper docs/plans/a/b/c/review/x.html     # 작업 폴더 한 단계 아래의 review/
  # `..` 조각: 일반 커밋으로는 만들 수 없어 트리를 직접 짓는다(a/d/review/../x.html — 작업 폴더의 review/ 밖. a/d: 위 a/b/review 파일과 겹치지 않게)
  rp_rebase_here
  local blob leaf root r
  blob=$(printf 'dotdot\n' | rp_git hash-object -w --stdin)
  leaf=$(printf '100644 blob %s\tx.html\n' "$blob" | rp_git mktree)
  root=$(rp25_tree_with "$(rp_git rev-parse 'HEAD^{tree}')" "$leaf" docs plans a d review ..)
  r=$(rp_git commit-tree "$root" -p HEAD -m dotdot)
  rp_git update-ref HEAD "$r"
  [ "$(rp_git diff-tree -r --name-only "$RP_BASE" "$r")" = "docs/plans/a/d/review/../x.html" ] || fail rp25d-fixture-dotdot-path
  rp_out out-rp25d-dotdot
  rp_review "$RP_BASE" "$r" "$r" '{}' "$r"
  rp_run
  rp_assert_fail rp25d-dotdot
  rp_assert_no_pages rp25d-dotdot-no-pages
  assert_stderr_match 'review/\.\./x\.html' rp25d-dotdot-names-path
}
rp25_tree_with() { # <트리|빈 글> <넣을 트리> <이름...> → 그 트리의 이름1/이름2/…/ 자리에 넣을 트리를 끼운 새 트리
  local base=$1 child=$2 name=$3 sub=""; shift 3
  [ -z "$base" ] || sub=$(rp_git ls-tree "$base" | awk -F'\t' -v n="$name" '$2 == n { split($1, a, " "); if (a[2] == "tree") print a[3] }')
  [ $# -eq 0 ] || child=$(rp25_tree_with "$sub" "$child" "$@")
  { [ -z "$base" ] || rp_git ls-tree "$base" | awk -F'\t' -v n="$name" '$2 != n'; printf '040000 tree %s\t%s\n' "$child" "$name"; } | rp_git mktree
}

test_rp_25e_symlink_under_review_folder_fails() {
  rp_setup
  local q="$RP_PF/T02/link.html"
  mkdir -p "$RP_REPO/$RP_PF/T02"
  ln -s ../../../../../../README.md "$RP_REPO/$q"
  local r; r=$(rp_commit symlink-page)
  rp_git ls-tree "$r" -- "$q" | grep -q '^120000 blob' || fail rp25e-fixture-symlink
  [ "$(rp_git diff --name-only "$RP_BASE" "$r")" = "$q" ] || fail rp25e-fixture-symlink-only-path
  rp_review "$RP_BASE" "$r" "$r" '{}' "$r"
  rp_run
  rp_assert_fail rp25e
  rp_assert_no_pages rp25e-no-pages
}

test_rp_25f_rename_out_of_review_folder_fails() {
  rp_setup
  rp_put "$RP_PF/T02/x.html" $'<p>moved page</p>\n'
  rp_commit prep >/dev/null
  rp_rebase_here
  mkdir -p "$RP_REPO/src"
  rp_git mv "$RP_PF/T02/x.html" src/x.html
  local r; r=$(rp_commit move-out)
  rp_git diff --name-status -M "$RP_BASE" "$r" | grep -q "^R100	$RP_PF/T02/x.html	src/x.html\$" || fail rp25f-fixture-rename
  rp_review "$RP_BASE" "$r" "$r" '{}' "$r"
  rp_run
  rp_assert_fail rp25f
  rp_assert_no_pages rp25f-no-pages
}

# ── rp_26 · 바이너리로 처리한 파일은 stdout 에도 알린다 ────────────────────────────
test_rp_26_binary_handled_file_is_reported_on_stdout_and_index() {
  rp_setup
  printf 'a\000b\n' > "$RP_REPO/flip.dat"
  rp_commit prep >/dev/null
  rp_rebase_here
  rp_put flip.dat $'text one\ntext two\n'
  local c1; c1=$(rp_commit bin-to-text)
  # 자료 확인: 옛 내용에 NUL 이 있고 새 내용에는 없다 · git 도 바이너리로 본다
  rp_git cat-file blob "$RP_BASE:flip.dat" | python3 -I -c 'import sys; sys.exit(0 if b"\0" in sys.stdin.buffer.read() else 1)' \
    || fail rp26-fixture-old-has-nul
  [ "$(rp_git cat-file blob "$c1:flip.dat")" = $'text one\ntext two' ] || fail rp26-fixture-new-text
  rp_git diff --numstat "$RP_BASE" "$c1" | grep -q '^-	-	flip.dat' || fail rp26-fixture-git-says-binary
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(jq -cn '{path: "flip.dat", role: ["시험 파일"], imports_note: "import 없음",
    why_change: ["바이너리를 글로 바꿈"], binary_note: ["옛 내용이 바이너리"], chunks: []}')"
  rp_run
  rp_assert_ok rp26 0 0
  printf '%s\n' "$HOOK_STDOUT" | grep "$RP_W_BINARY" | grep -qF 'flip.dat' \
    || { echo "  [dbg] stdout=$(printf '%s' "$HOOK_STDOUT" | tr '\n' '~' | head -c 240)"; fail rp26-stdout-binary-line-names-path; }
  # index.html: 바이너리 문단(파일별 목록과 따로)에 개수 · 장 링크 · 그 경로가 함께
  python3 -I - "$RP_OUT/index.html" <<'PY' || fail rp26-index-binary-paragraph
import sys
page = open(sys.argv[1], encoding="utf-8").read()
i = page.find("줄로 보이지 않은 파일 1개")
sec = page[i:page.find("</ul>", i)] if i >= 0 else ""
sys.exit(0 if 'href="c1.html#f' in sec and "flip.dat" in sec else 1)
PY
  # 바이너리가 없는 범위의 stdout 에는 그 낱말이 없다(대조군)
  rp_out out2
  rp_rebase_here
  rp_put plain.txt $'plain-1\n'
  local c2; c2=$(rp_commit plain)
  rp_review "$RP_BASE" "$c2" "$c2"
  rp_cjson 1 "$c2" "$(rp_file A "$c2" plain.txt)"
  rp_run
  rp_assert_ok rp26-plain 1 0
  assert_stdout_no_match "$RP_W_BINARY" rp26-plain-no-binary-word
  if grep -qF '줄로 보이지 않은 파일' "$RP_OUT/index.html"; then fail rp26-plain-index-no-binary-paragraph; fi
  # stdout 의 바이너리 줄은 경로의 제어 글자를 표지(U+001B)로 낸다 — 날 ESC 바이트 없음
  rp_out out3
  rp_rebase_here
  local esc_name; esc_name="bin$(printf '\033')x.dat"
  printf 'a\000b\n' > "$RP_REPO/$esc_name"
  local c3; c3=$(rp_commit bin-esc)
  [ "$(rp_git diff --name-only -z "$RP_BASE" "$c3" | tr -d '\0')" = "$esc_name" ] || fail rp26-fixture-esc-path
  rp_review "$RP_BASE" "$c3" "$c3"
  rp_cjson 1 "$c3" "$(rp_file BIN-A "$c3" "$esc_name")"
  rp_run
  rp_assert_ok rp26-esc 0 0
  if printf '%s' "$HOOK_STDOUT" | LC_ALL=C grep -q "$(printf '\033')"; then fail rp26-esc-stdout-no-raw-esc; fi
  printf '%s\n' "$HOOK_STDOUT" | grep "$RP_W_BINARY" | grep -qF 'binU+001Bx.dat' || fail rp26-esc-stdout-marker
}

# ── rp_27 · ONLY 의 쓰기 실패(데이터에 짝 없는 서로게이트)도 check/ 를 남기지 않는다 ──────
test_rp_27_only_with_lone_surrogate_fails_and_leaves_no_check_folder() {
  rp_setup
  rp_put a.txt $'sur-1\n'
  local c1; c1=$(rp_commit c1)
  rp_review "$RP_BASE" "$c1" "$c1"
  rp_cjson 1 "$c1" "$(rp_file A "$c1" a.txt)"
  # 설명 글(problem)에 JSON 글 "\ud800" 을 넣는다 — jq 는 서로게이트를 U+FFFD 로 바꾸므로 파이썬으로 쓴다
  python3 -I - "$RP_OUT/data/c1.json" <<'PY' || fail rp27-fixture-write
import json, sys
p = sys.argv[1]
d = json.load(open(p, encoding="utf-8"))
d["problem"] = ["짝 없는 \ud800 서로게이트"]
open(p, "w", encoding="utf-8").write(json.dumps(d, ensure_ascii=True))
PY
  grep -qF '\ud800' "$RP_OUT/data/c1.json" || fail rp27-fixture-surrogate-in-json
  [ ! -e "$RP_OUT/check" ] || fail rp27-fixture-no-check-before
  rp_run ONLY=1
  rp_assert_fail rp27
  [ ! -e "$RP_OUT/check" ] || { echo "  [dbg] 남은 것: $(find "$RP_OUT/check" | tr '\n' ' ')"; fail rp27-no-check-folder-left; }
}

# ── rp_28 · <title> 은 표지를 글자로만(태그 없이) ─────────────────────────────────
test_rp_28_title_shows_rlo_as_plain_code_point_text() {
  rp_setup
  local rlo; rlo=$(rp21_raw 202E)
  rp_put t.txt $'title-1\n'
  local c1; c1=$(rp_commit "subject ${rlo} reversed")
  rp_git log -1 --format=%s "$c1" | LC_ALL=C grep -qF -- "$rlo" || fail rp28-fixture-subject
  rp_review "$RP_BASE" "$c1" "$c1"
  # 대상 이름(label)에도 U+202E — 목차 · 장 페이지의 <title> 에 실린다
  jq --arg r "$rlo" '.target.label = ("T" + $r + "01")' "$RP_OUT/data/review.json" > "$RP_OUT/data/review.json.tmp"
  mv "$RP_OUT/data/review.json.tmp" "$RP_OUT/data/review.json"
  jq -r .target.label "$RP_OUT/data/review.json" | LC_ALL=C grep -qF -- "$rlo" || fail rp28-fixture-label
  rp_cjson 1 "$c1" "$(rp_file A "$c1" t.txt)"
  rp_run
  rp_assert_ok rp28 1 0
  local f
  for f in index.html c1.html; do
    grep -q '<title>' "$RP_OUT/$f" || fail "rp28-$f-has-title"
    if LC_ALL=C grep -qF -- "$rlo" "$RP_OUT/$f"; then fail "rp28-$f-no-raw"; fi
    grep -qE '<title>[^<]*T[^<]*U\+202E[^<]*01[^<]*</title>' "$RP_OUT/$f" \
      || { echo "  [dbg] $(grep -o '<title>.*</title>' "$RP_OUT/$f" | head -c 240)"; fail "rp28-$f-title-label-plain-marker"; }
  done
  grep -qE '<title>[^<]*subject [^<]*U\+202E[^<]* reversed[^<]*</title>' "$RP_OUT/c1.html" \
    || { echo "  [dbg] $(grep -o '<title>.*</title>' "$RP_OUT/c1.html" | head -c 240)"; fail rp28-c1-title-subject-plain-marker; }
}
