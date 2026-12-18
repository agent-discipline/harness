# state-schema.sh — 상태 스키마 케이스 (SCHEMA=5 — 설계 docs/plans/2026-12-18/record-keeping/design.md 2절. 처음 = v4 SCHEMA=4, harness-v4-slimdown task-04)
#   손상(디렉토리·깨진 내용·구 모드값·구/미지 SCHEMA) → quarantine + UNSET 재생성 + 게이트 재질문
#   중단된 쓰기(temp 잔재) 무손상 / 동시 세션 격리 / session_id sanitize / init SCHEMA=5

# 손상 상태에서 gate-guard PreToolUse(코드 파일)를 돌리면: quarantine 파일 생성 + STATE는 UNSET 정규파일 + 차단.
_assert_quarantined_to_unset() { # <assert-prefix>
  ls -d "$STATE".corrupt-* >/dev/null 2>&1 || fail "$1-no-quarantine"
  [ -f "$STATE" ] || fail "$1-not-regular"
  assert_state SCHEMA 5 "$1-schema"
  assert_state MODE UNSET "$1-mode"
}

# 대조군(U2 — 설계 7.8절 그린 위장): 손상 하나만 뺀 같은 꼴의 SCHEMA=5 파일은 격리되지 않고 L1 이 통과해야 한다.
#   이것이 먼저 서야 뒤의 "격리됨"이 그 손상 때문임을 안다 — 스키마 숫자가 틀려 격리된 것을 손상 검사로 착각하지 않게.
_ss_valid_control() { # <상태 파일 내용(printf 꼴 아님 — 글자 그대로)> <assert-prefix>
  printf '%s' "$1" > "$STATE"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 0 "$2-control-pass"
  if ls -d "$STATE".corrupt-* >/dev/null 2>&1; then fail "$2-control-quarantined"; fi
}

test_ss_01() { # 타입 이상: STATE 자리에 디렉토리 → quarantine + UNSET + 차단 (실측 미해결 버그 재현)
  mkdir -p "$STATE"                       # STATE 경로를 디렉토리로 손상
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 dir-corrupt-block
  _assert_quarantined_to_unset dir-corrupt
  [ -d "$(ls -d "$STATE".corrupt-* | head -1)" ] || fail dir-corrupt-quarantine-is-dir
}

test_ss_02() { # 깨진 내용(SCHEMA 없음·키 없음) → quarantine + UNSET + 차단
  printf 'garbage not a state file\n' > "$STATE"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 garbage-block
  _assert_quarantined_to_unset garbage
}

test_ss_03() { # 구 모드값(구 형식 파일: SCHEMA 없음 + MODE=auto-implements + WRITE_PHASE) → quarantine, 자동 변환 금지
  printf 'MODE=auto-implements\nPENDING_GATE=0\nWRITE_PHASE=impl\n' > "$STATE"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 oldmode-block
  _assert_quarantined_to_unset oldmode
  # 자동 변환 금지: auto-implements → auto 로 이월하지 않고 UNSET (재질문)
  assert_state MODE UNSET oldmode-no-autoconvert
}

test_ss_04() { # 미지 SCHEMA(SCHEMA=2) → quarantine + UNSET + 차단
  printf 'SCHEMA=2\nMODE=auto\nPENDING_GATE=0\n' > "$STATE"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 unknown-schema-block
  _assert_quarantined_to_unset unknown-schema
}

test_ss_18() { # [v4 마이그레이션] 구 SCHEMA=3 파일(pair 등 구 모드값 포함) → quarantine + UNSET + 차단 (자동 변환 금지)
  printf 'SCHEMA=3\nMODE=pair\nPENDING_GATE=0\nFAST_DEBT=1\n' > "$STATE"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 v3-schema-block
  _assert_quarantined_to_unset v3-schema
}

test_ss_19() { # [U2 · 설계 7.8 그린 위장] 지금 스키마(SCHEMA=5)인데 구 모드값(refactor) → enum 밖 → quarantine + UNSET + 차단
  _ss_valid_control $'SCHEMA=5\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\n' v4-oldmode   # MODE 만 다른 대조군은 통과
  printf 'SCHEMA=5\nMODE=refactor\nSPEC=1\nPENDING_GATE=0\nDEBT=0\n' > "$STATE"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 v4-oldmode-block
  _assert_quarantined_to_unset v4-oldmode
}

test_ss_05() { # 유효 SCHEMA=5 + 유효 MODE(+SPEC=1) → quarantine 없음(무손상 통과)
  write_state auto
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 0 valid-pass
  if ls -d "$STATE".corrupt-* >/dev/null 2>&1; then fail valid-should-not-quarantine; fi
  assert_state MODE auto valid-mode-preserved
}

test_ss_06() { # 중단된 쓰기: temp(.state.*) 잔재가 있어도 실 상태 무손상, 정상 갱신 진행
  write_state lazy 0
  printf 'SCHEMA=3\nMODE=pair\n' > "$STATE_DIR/.state.orphan"   # 이전 크래시 잔재 흉내
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PostToolUse Edit "$REPO/src/a.c")"
  assert_exit 0 orphan-pass
  assert_state MODE lazy orphan-mode-intact         # orphan을 상태로 오인하지 않음
  assert_state PENDING_GATE 1 orphan-pending-set
  assert_single_line MODE orphan-single
  [ -f "$STATE_DIR/.state.orphan" ] || fail orphan-untouched   # temp는 자연 남음(청소는 별개)
}

test_ss_07() { # 동시 세션 격리: 다른 session_id 상태는 서로 간섭하지 않음
  write_state auto                                   # SID = auto
  local sid2="${SID}x2"
  local st2="$STATE_DIR/$sid2"
  { echo "SCHEMA=5"; echo "MODE=lazy"; echo "SPEC=1"; echo "PENDING_GATE=0"; echo "DEBT=0"; } > "$st2"
  mkdir -p "$REPO/src"
  local j2; j2=$(jq -cn --arg f "$REPO/src/a.c" --arg c "$REPO" --arg s "$sid2" \
    '{hook_event_name:"PostToolUse", tool_name:"Edit", tool_input:{file_path:$f}, cwd:$c, session_id:$s}')
  run_hook gate-guard.sh "$j2"                        # SID2(lazy) PostToolUse → SID2 PENDING=1
  assert_exit 0 iso-exit
  [ "$(grep -c '^PENDING_GATE=1' "$st2")" = "1" ] || fail iso-sid2-pending
  # SID(auto)는 그대로 — PENDING 없음, MODE=auto
  assert_state MODE auto iso-sid1-mode
  [ "$(grep -c '^PENDING_GATE=1' "$STATE")" = "0" ] || fail iso-sid1-untouched
}

test_ss_08() { # [loop3] session_id sanitize 정책: 허용 외 문자 → stateless(상태 파일 미생성·게이트 inert), 경로 탈출 없음
  local raw='a/../../b_c!x'                           # 허용 외 문자(/·.·_·!) 포함 → sanitize 빈 문자열 → stateless
  local j; j=$(jq -cn --arg c "$REPO" --arg s "$raw" \
    '{hook_event_name:"SessionStart", session_id:$s, cwd:$c, source:"startup"}')
  run_hook session-mode-guard.sh "$j"
  assert_exit 0 sanitize-exit
  # stateless: lazymode 아래 세션 상태 파일(정규 파일)이 하나도 생기지 않는다(숨김 로그 제외)
  local n; n=$(find "$REPO/.claude/lazymode" -maxdepth 1 -type f ! -name '.*' 2>/dev/null | wc -l)
  [ "$n" = "0" ] || fail sanitize-no-state
  # 정제 변형(abcx·cksum suffix) 파일도 생기지 않는다(cksum 정책 폐지)
  if ls "$REPO/.claude/lazymode/" 2>/dev/null | grep -qE 'abcx'; then fail sanitize-no-variant; fi
  # 경로 탈출 흔적 없음(.claude 상위·lazymode 밖 파일 생성 안 됨)
  if [ -e "$REPO/.claude/b" ]; then fail sanitize-escape; fi
  if [ -e "$SANDBOX/b" ]; then fail sanitize-escape-outside; fi
  return 0
}

test_ss_09() { # session-mode-guard init: SCHEMA=5·UNSET·SPEC=0 생성, WRITE_PHASE 없음
  rm -f "$STATE"                                      # 없는 상태에서 init
  local j; j=$(jq -cn --arg c "$REPO" --arg s "$SID" \
    '{hook_event_name:"SessionStart", session_id:$s, cwd:$c, source:"startup"}')
  run_hook session-mode-guard.sh "$j"
  assert_exit 0 init-exit
  assert_state SCHEMA 5 init-schema
  assert_state MODE UNSET init-mode
  assert_state SPEC 0 init-spec
  assert_state DEBT 0 init-debt
  if grep -q '^WRITE_PHASE=' "$STATE"; then fail init-no-write-phase; fi
  return 0
}

test_ss_10() { # source=clear → MODE·SPEC·PENDING 리셋하되 **DEBT 는 보존**(긴급 빚 크로스-clear — 구현 리뷰 codex#4)
  write_state auto 0 1                                 # DEBT=1 · SPEC=1
  local j; j=$(jq -cn --arg c "$REPO" --arg s "$SID" \
    '{hook_event_name:"SessionStart", session_id:$s, cwd:$c, source:"clear"}')
  run_hook session-mode-guard.sh "$j"
  assert_exit 0 clear-exit
  assert_state MODE UNSET clear-reset
  assert_state SPEC 0 clear-spec-reset
  assert_state DEBT 1 clear-debt-preserved
  assert_state SCHEMA 5 clear-schema
}

test_ss_11() { # [Fix9] 동일 SID 병렬 state_set 다수 → 최종 파일 유효(SCHEMA 1행·키 단일, 손상 아님)
  source_state_lib state_set                          # 라이브러리 직접 구동(원자 writer 경합 검증) — 불러오기 실패 = 실패
  write_state auto
  local pids="" i p
  for i in 0 1 0 1 0 1 0 1; do
    ( state_set "$STATE" PENDING_GATE "$i" DEBT "$i" ) &   # 다중 KEY=V 원자 쌍
    pids="$pids $!"
  done
  for p in $pids; do wait "$p"; done
  assert_single_line SCHEMA par-schema-single
  assert_single_line MODE par-mode-single
  assert_single_line PENDING_GATE par-pending-single
  assert_single_line DEBT par-debt-single
  assert_state SCHEMA 5 par-schema
  # 최종 상태는 손상이 아니어야 한다 — ensure_valid(gate PreToolUse auto) 통과 + quarantine 없음
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 0 par-valid-after
  if ls -d "$STATE".corrupt-* >/dev/null 2>&1; then fail par-no-quarantine; fi
}

test_ss_12() { # [Fix9 · U2 설계 7.8 그린 위장] SCHEMA=5 + PENDING_GATE=2 (비트 enum 밖) → quarantine + UNSET + 차단
  _ss_valid_control $'SCHEMA=5\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\n' pending2
  printf 'SCHEMA=5\nMODE=auto\nSPEC=1\nPENDING_GATE=2\nDEBT=0\n' > "$STATE"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 pending2-block
  _assert_quarantined_to_unset pending2
}

test_ss_13() { # [Fix9] 잠긴 lock → ensure_valid flock -w 실패 → 판정 불가 → PreToolUse 차단(fail-closed)
  write_state auto
  mkdir -p "$REPO/src"
  exec 8>>"$STATE.lock"; flock -x 8                    # 테스트가 lock 점유
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  flock -u 8 2>/dev/null || true; exec 8>&-            # 해제
  assert_exit 2 locked-block
  assert_stderr_match '검증 실패' locked-msg
}

test_ss_14() { # [loop3] sanitize 정책: 허용 외 문자(a_b) → 빈 문자열(stateless), 무손실(ab) → 원형. a_b → 게이트 inert
  source_state_lib state_sanitize_sid
  local s1 s2
  s1=$(state_sanitize_sid 'a_b' 2>/dev/null)                     # 밑줄 = 허용 외 → 빈 문자열
  s2=$(state_sanitize_sid 'ab' 2>/dev/null)
  [ -z "$s1" ] || fail sanitize-not-empty
  [ "$s2" = "ab" ] || fail sanitize-clean-passthrough            # 무손실 → 원형
  # a_b 세션으로 gate-guard PreToolUse(코드 파일) → sid 빈 문자열 → inert(통과·상태 파일 미생성)
  mkdir -p "$REPO/src"
  local j; j=$(jq -cn --arg f "$REPO/src/a.c" --arg c "$REPO" --arg s 'a_b' \
    '{hook_event_name:"PreToolUse", tool_name:"Write", tool_input:{file_path:$f}, cwd:$c, session_id:$s}')
  run_hook gate-guard.sh "$j"
  assert_exit 0 sanitize-inert-pass
  local n; n=$(find "$REPO/.claude/lazymode" -maxdepth 1 -type f ! -name '.*' 2>/dev/null | wc -l)
  [ "$n" = "0" ] || fail sanitize-inert-no-state
}

test_ss_17() { # [loop3+] sid 끝 개행("abc\n") — 명령치환 strip 우회 차단: jq \z 앵커로 stateless
  mkdir -p "$REPO/src"
  local j; j=$(jq -cn --arg f "$REPO/src/b.c" --arg c "$REPO" \
    '{hook_event_name:"PreToolUse", tool_name:"Write", tool_input:{file_path:$f}, cwd:$c, session_id:"abc\n"}')
  run_hook gate-guard.sh "$j"
  assert_exit 0 newline-sid-inert
  # "abc" 이름의 상태 파일이 생기면 정상 sid 와 충돌 — 미생성 검증
  [ ! -e "$REPO/.claude/lazymode/abc" ] || fail newline-sid-no-collision-file
}

test_ss_15() { # [loop3 · U2 설계 7.8 그린 위장] SCHEMA=5 + SPEC·PENDING_GATE·DEBT 유실(SCHEMA·MODE만) → quarantine + UNSET + 차단
  _ss_valid_control $'SCHEMA=5\nMODE=lazy\nSPEC=1\nPENDING_GATE=0\nDEBT=0\n' keyloss
  printf 'SCHEMA=5\nMODE=lazy\n' > "$STATE"           # SPEC·PENDING_GATE·DEBT 전부 유실
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 keyloss-block
  _assert_quarantined_to_unset keyloss
}

test_ss_16() { # [loop3 · U2 설계 7.8 그린 위장] SCHEMA=5 + DEBT 만 유실(SPEC·PENDING_GATE 존재) → quarantine + UNSET + 차단
  _ss_valid_control $'SCHEMA=5\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\n' debt-loss
  printf 'SCHEMA=5\nMODE=auto\nSPEC=1\nPENDING_GATE=0\n' > "$STATE"   # DEBT 유실
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 debt-loss-block
  _assert_quarantined_to_unset debt-loss
}

test_ss_20() { # [v4 · U2 설계 7.8 그린 위장] SCHEMA=5 + SPEC 만 유실 → quarantine + UNSET + 차단 (SPEC 도 정확히 1회 필수)
  _ss_valid_control $'SCHEMA=5\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\n' spec-loss
  printf 'SCHEMA=5\nMODE=auto\nPENDING_GATE=0\nDEBT=0\n' > "$STATE"   # SPEC 유실
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 spec-loss-block
  _assert_quarantined_to_unset spec-loss
}

# ── state_set 인자 검증: 키·값에 개행(\n)·CR(\r)이 하나라도 있으면 아무것도 쓰지 않고 rc 2
#   (값에 "\nPARKED=1 auto 0 /x" 같은 줄을 실어 상태 파일에 꾸민 줄을 끼워 넣는 길을 막는다)
# 거부 뒤 공통 확인: rc 2 · 상태 파일 바이트 동일 · 끼워 넣으려던 줄 없음 · 잠금·임시 파일 찌꺼기 없음.
_assert_state_set_rejected() { # <rc> <before-copy> <injected-fixed-string> <assert-prefix>
  [ "$1" = "2" ] || { echo "  [dbg] rc=$1"; fail "$4-rc"; }
  cmp -s "$2" "$STATE" || { echo "  [dbg] state=$(head -c 240 "$STATE" | tr '\n\r' '|^')"; fail "$4-bytes-changed"; }
  assert_file_not_contains "$STATE" "$3" "$4-injected-line"
  [ ! -e "$STATE.lock" ] || fail "$4-lock-left"
  local n; n=$(find "$STATE_DIR" -maxdepth 1 -name '.state.*' | wc -l)
  [ "$n" = "0" ] || { echo "  [dbg] temp=$n"; fail "$4-temp-left"; }
}

test_ss_21() { # state_set 값에 개행 → rc 2, 상태 파일 바이트 그대로, 꾸민 줄 없음
  source_state_lib state_set state_get
  write_state auto
  cp "$STATE" "$SANDBOX/before"
  local rc=0
  state_set "$STATE" MODE $'auto\nPARKED=1 auto 0 /x' || rc=$?
  _assert_state_set_rejected "$rc" "$SANDBOX/before" 'PARKED=1' nl-val
}

test_ss_22() { # state_set 값에 CR → rc 2, 상태 파일 바이트 그대로
  source_state_lib state_set state_get
  write_state auto
  cp "$STATE" "$SANDBOX/before"
  local rc=0
  state_set "$STATE" MODE $'auto\rPARKED=1 auto 0 /x' || rc=$?
  _assert_state_set_rejected "$rc" "$SANDBOX/before" 'PARKED=1' cr-val
}

test_ss_23() { # state_set 키에 개행 → rc 2, 상태 파일 바이트 그대로
  source_state_lib state_set state_get
  write_state auto
  cp "$STATE" "$SANDBOX/before"
  local rc=0
  state_set "$STATE" $'TASK_PATH\nPARKED' 1 || rc=$?
  _assert_state_set_rejected "$rc" "$SANDBOX/before" 'PARKED' nl-key
}

test_ss_24() { # 여러 쌍 중 뒤 쌍에만 개행 → 전체 거부(앞 쌍도 반영되지 않음)
  source_state_lib state_set state_get
  write_state auto 0 0 1                               # SPEC=1 · DEBT=0
  cp "$STATE" "$SANDBOX/before"
  local rc=0
  state_set "$STATE" DEBT 1 TASK_PATH $'/x\nPARKED=1 auto 0 /x' || rc=$?
  _assert_state_set_rejected "$rc" "$SANDBOX/before" 'PARKED=1' multi
  assert_state DEBT 0 multi-front-pair-not-applied
  assert_file_not_contains "$STATE" 'TASK_PATH=' multi-back-key-absent
}

test_ss_25() { # 파일이 없을 때 개행 값 → rc 2, 상태 파일이 생기지 않음, 잠금·임시 파일 없음
  source_state_lib state_set state_get
  rm -f "$STATE"
  local rc=0
  state_set "$STATE" MODE $'auto\nPARKED=1 auto 0 /x' || rc=$?
  [ "$rc" = "2" ] || { echo "  [dbg] rc=$rc"; fail absent-rc; }
  [ ! -e "$STATE" ] || fail absent-file-created
  [ ! -e "$STATE.lock" ] || fail absent-lock-left
  local n; n=$(find "$STATE_DIR" -maxdepth 1 -name '.state.*' | wc -l)
  [ "$n" = "0" ] || { echo "  [dbg] temp=$n"; fail absent-temp-left; }
}

test_ss_26() { # 반대 사례: 개행·CR 없는 값(공백·=·탭·한글·빈 문자열)은 rc 0으로 쓰이고 그대로 읽힌다
  source_state_lib state_set state_get
  write_state auto
  local v=$'/a b/c=d\te/한글 폴더' rc=0
  state_set "$STATE" TASK_PATH "$v" X_EMPTY "" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail plain-rc; }
  [ "$(state_get "$STATE" TASK_PATH)" = "$v" ] || { echo "  [dbg] got=$(state_get "$STATE" TASK_PATH)"; fail plain-value; }
  assert_single_line X_EMPTY plain-empty-key
  assert_state X_EMPTY "" plain-empty-value
  assert_state MODE auto plain-other-keys-kept
}

# ═══ 작업마다 게이트 상태 (설계 docs/plans/2026-12-18/record-keeping/design.md — 개정 3.1) ═══════════════════════
# 공통 도우미 — 경로가 있어야 하는 시험은 샌드박스에 실제 디렉토리와 log.md 를 만든다(설계 7절 공통 준비 · F6).
_ss_task_dir() { # <이름> → stdout: 실재 작업 폴더(canonical — pwd -P) · log.md 를 만든다
  local d="$REPO/docs/plans/2026-12-18/$1"
  mkdir -p "$d"; printf 'l\n' > "$d/log.md"
  (cd "$d" && pwd -P)
}
_ss_tp() { printf 'TASK_PATH=%s\n' "$1" >> "$STATE"; }                    # <경로> — 글자 그대로
_ss_parked_n() { grep -c '^PARKED=' "$STATE" 2>/dev/null || true; }
_ss_corrupt_n() { find "$STATE_DIR" -maxdepth 1 -name "$SID.corrupt-*" | wc -l | tr -d ' '; }
_ss_has_line() { # <줄 전체(글자 그대로)> <assert-id>
  grep -qxF -- "$1" "$STATE" || { echo "  [dbg] 줄 없음: $(printf '%s' "$1" | tr '\t\r' '^~') | state=$(tr '\n\t\r' '|^~' < "$STATE" | head -c 400)"; fail "$2"; }
}
_ss_no_line() { # <줄 전체> <assert-id>
  if grep -qxF -- "$1" "$STATE"; then echo "  [dbg] 있으면 안 되는 줄: $1"; fail "$2"; fi
}
_ss_same_bytes() { # <사본> <assert-id>
  cmp -s "$1" "$STATE" || { echo "  [dbg] state=$(tr '\n\t\r' '|^~' < "$STATE" | head -c 400)"; fail "$2"; }
}
_ss_no_temp() { # <assert-id> — 임시 파일(.state.*) 찌꺼기 없음
  local n; n=$(find "$STATE_DIR" -maxdepth 1 -name '.state.*' | wc -l | tr -d ' ')
  [ "$n" = "0" ] || { echo "  [dbg] temp=$n"; fail "$1"; }
}
_ss_single_keys() { # <assert-prefix> — 알려진 키가 한 줄씩(TASK_PATH 는 있을 때)
  local k
  for k in SCHEMA MODE SPEC PENDING_GATE DEBT; do assert_single_line "$k" "$1-single-$k"; done
  [ "$(grep -c '^TASK_PATH=' "$STATE" || true)" -le 1 ] || fail "$1-single-TASK_PATH"
  [ "$(head -1 "$STATE")" = "SCHEMA=5" ] || { echo "  [dbg] line1=$(head -1 "$STATE")"; fail "$1-line1-schema5"; }
}

# ── U2 · 설계 7.2 "R6 옛 스키마" — 값이 모두 유효한 SCHEMA=4 파일은 격리 → UNSET → 새 파일 SCHEMA=5(자동 변환 없음)
test_ss_27() { # [U2 · 2.2 · 7.2 R6] 유효한 SCHEMA=4 파일(SPEC=1·auto·TASK_PATH) → L1 Pre 차단 + 격리 하나 + 새 파일 SCHEMA=5·UNSET·SPEC=0
  local a; a=$(_ss_task_dir a)
  printf 'SCHEMA=4\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\nTASK_PATH=%s\n' "$a" > "$STATE"
  cp "$STATE" "$SANDBOX/old4"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 r6-old-schema-block
  [ "$(_ss_corrupt_n)" = "1" ] || fail r6-one-quarantine
  cmp -s "$SANDBOX/old4" "$(ls -d "$STATE".corrupt-* | head -1)" || fail r6-quarantine-holds-original
  assert_state SCHEMA 5 r6-new-schema
  assert_state MODE UNSET r6-mode-unset
  assert_state SPEC 0 r6-spec-0
  assert_file_not_contains "$STATE" 'TASK_PATH=' r6-no-autoconvert-taskpath
}

# ── RK-FIX3 T2 · 격리할 때 긴급 빚(DEBT=1)은 새 파일로 옮긴다(DEBT 는 세션 공통 — 작업을 넘어 따라다니는 빚).
#   합의(MODE·SPEC·PENDING_GATE) · TASK_PATH · 보관 줄은 옮기지 않는다(옛 SCHEMA=4 는 다시 묻는다).
#   옮기는 조건 = 격리되는 파일에 줄 전체가 정확히 `DEBT=1` 인 줄이 하나라도 있음(두 줄 · DEBT=0 과 섞임 포함 — 빚 알림이 조용히
#   사라지는 쪽보다 확인 한 번이 드는 쪽이 안전). DEBT=0 만 · 줄 없음 · DEBT=1x · DEBT=11 은 DEBT=0.
_ss_old4() { # <DEBT 줄들(끝 개행 포함, 빈 값 = 줄 없음)> — SCHEMA=4 · auto · SPEC=1 · TASK_PATH=a 꼴을 STATE 에 쓰고 $SANDBOX/old 에 사본
  local a; a=$(_ss_task_dir a)
  printf 'SCHEMA=4\nMODE=auto\nSPEC=1\nPENDING_GATE=0\n%sTASK_PATH=%s\n' "$1" "$a" > "$STATE"
  cp "$STATE" "$SANDBOX/old"
}
_ss_debt_carried() { # <want DEBT> <assert-prefix> — 격리 하나 · 사본은 옛 내용 그대로 · 새 파일 SCHEMA=5·UNSET·SPEC=0·PENDING=0·DEBT=<want> · TASK_PATH·보관 줄 없음
  [ "$(_ss_corrupt_n)" = "1" ] || fail "$2-one-quarantine"
  cmp -s "$SANDBOX/old" "$(ls -d "$STATE".corrupt-* | head -1)" || fail "$2-quarantine-holds-original"
  assert_state SCHEMA 5 "$2-schema"
  assert_state MODE UNSET "$2-mode"
  assert_state SPEC 0 "$2-spec"
  assert_state PENDING_GATE 0 "$2-pending"
  assert_single_line DEBT "$2-debt-single"
  assert_state DEBT "$1" "$2-debt"
  assert_file_not_contains "$STATE" 'TASK_PATH=' "$2-no-taskpath"
  [ "$(_ss_parked_n)" = "0" ] || fail "$2-no-parked"
}

test_ss_68() { # [RK-FIX3 T2] SCHEMA=4 · DEBT=1 한 줄 → gate-guard Pre 격리 뒤 새 파일 DEBT=1(합의 · TASK_PATH 는 옮기지 않음)
  _ss_old4 $'DEBT=1\n'
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 debt-carry-gg-block
  _ss_debt_carried 1 debt-carry-gg
}

test_ss_69() { # [RK-FIX3 T2] SCHEMA=4 · DEBT=1 한 줄 → reinject(UserPromptSubmit) 격리 뒤 새 파일 DEBT=1 · 출력에 빚 줄(test_rm_03 문구)
  _ss_old4 $'DEBT=1\n'
  run_hook_stdout reinject-mode.sh "$(json_prompt '계속 진행해줘')"
  assert_exit 0 debt-carry-ri-exit
  _ss_debt_carried 1 debt-carry-ri
  assert_stdout_match '긴급 빚 미해소' debt-carry-ri-line
}

test_ss_70() { # [RK-FIX3 T2] SCHEMA=4 · DEBT=1 한 줄 → set-state(spec-approved · tasks) 격리 뒤 새 파일 DEBT=1
  local c
  for c in spec-approved tasks; do
    rm -f "$STATE".corrupt-*
    _ss_old4 $'DEBT=1\n'
    set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" "$c" "$STATE" >/dev/null 2>&1; set -e
    _ss_debt_carried 1 "debt-carry-ss-$c"
  done
}

test_ss_71() { # [RK-FIX3 T2 대조군] DEBT=0 · DEBT 줄 없음 · DEBT=1x · DEBT=11 → 격리 뒤 새 파일 DEBT=0 (gate-guard · reinject 빚 줄 없음)
  local d i=0
  for d in $'DEBT=0\n' '' $'DEBT=1x\n' $'DEBT=11\n'; do
    i=$((i+1))
    rm -f "$STATE".corrupt-*
    _ss_old4 "$d"
    mkdir -p "$REPO/src"
    run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
    assert_exit 2 "debt-nocarry-gg-block-$i"
    _ss_debt_carried 0 "debt-nocarry-gg-$i"
    rm -f "$STATE".corrupt-*
    _ss_old4 "$d"
    run_hook_stdout reinject-mode.sh "$(json_prompt '계속 진행해줘')"
    _ss_debt_carried 0 "debt-nocarry-ri-$i"
    assert_stdout_no_match '긴급 빚 미해소' "debt-nocarry-ri-line-$i"
  done
}

test_ss_73() { # [RK-FIX3 T2] DEBT=1 줄이 둘이거나 DEBT=0 과 섞여도(순서 둘 다) 하나라도 있으면 → 격리 뒤 새 파일 DEBT=1 (gate-guard · reinject 빚 줄)
  local d i=0
  for d in $'DEBT=1\nDEBT=1\n' $'DEBT=0\nDEBT=1\n' $'DEBT=1\nDEBT=0\n'; do
    i=$((i+1))
    rm -f "$STATE".corrupt-*
    _ss_old4 "$d"
    mkdir -p "$REPO/src"
    run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
    assert_exit 2 "debt-multi-gg-block-$i"
    _ss_debt_carried 1 "debt-multi-gg-$i"
    rm -f "$STATE".corrupt-*
    _ss_old4 "$d"
    run_hook_stdout reinject-mode.sh "$(json_prompt '계속 진행해줘')"
    _ss_debt_carried 1 "debt-multi-ri-$i"
    assert_stdout_match '긴급 빚 미해소' "debt-multi-ri-line-$i"
  done
}

# ── RK-FIX4 G1 · 격리되는 상태 경로가 정규 파일이 아니거나 읽을 수 없을 때의 빚 옮김
#   타입 이상(디렉토리 · 심링크 · fifo)은 읽지 않는다 → 새 파일 DEBT=0(심링크 대상에 DEBT=1 이 있어도). 읽기 실패한 정규 파일은 DEBT=1.
_ss_quarantined_debt() { # <want DEBT> <assert-prefix> — 격리 하나 · 새 정규 파일 SCHEMA=5 · UNSET · SPEC=0 · DEBT=<want>
  [ "$(_ss_corrupt_n)" = "1" ] || fail "$2-one-quarantine"
  [ -f "$STATE" ] && [ ! -L "$STATE" ] || fail "$2-regular"
  assert_state SCHEMA 5 "$2-schema"
  assert_state MODE UNSET "$2-mode"
  assert_state SPEC 0 "$2-spec"
  assert_single_line DEBT "$2-debt-single"
  assert_state DEBT "$1" "$2-debt"
}
_ss_gg_pre() { mkdir -p "$REPO/src"; run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"; }

test_ss_74() { # [RK-FIX4 G1] 상태 경로가 디렉토리 → 격리 뒤 DEBT=0 / 심링크(대상에 DEBT=1) → DEBT=0 · 대상은 읽지도 바꾸지도 않는다
  mkdir -p "$STATE"
  _ss_gg_pre
  assert_exit 2 debt-type-dir-block
  _ss_quarantined_debt 0 debt-type-dir
  rm -rf "$STATE".corrupt-*
  printf 'SCHEMA=4\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=1\n' > "$SANDBOX/target"; cp "$SANDBOX/target" "$SANDBOX/target.orig"
  rm -f "$STATE"; ln -s "$SANDBOX/target" "$STATE"
  _ss_gg_pre
  assert_exit 2 debt-type-symlink-block
  _ss_quarantined_debt 0 debt-type-symlink
  cmp -s "$SANDBOX/target" "$SANDBOX/target.orig" || fail debt-type-symlink-target-untouched
}

test_ss_75() { # [RK-FIX4 G1] 상태 경로가 fifo → 훅이 멈추지 않고 끝나며(시간 제한 10초) 격리 뒤 DEBT=0
  command -v timeout >/dev/null 2>&1 || fail debt-type-fifo-no-timeout
  mkfifo "$STATE" || fail debt-type-fifo-mkfifo
  mkdir -p "$REPO/src"
  set +e
  HOOK_STDERR=$(json_file PreToolUse Write "$REPO/src/a.c" | env HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    XDG_CONFIG_HOME="$XDG_DIR" timeout 10 bash "$HOOKS_DIR/gate-guard.sh" 2>&1 >/dev/null)
  HOOK_EXIT=$?
  set -e
  [ "$HOOK_EXIT" != "124" ] || fail debt-type-fifo-hang
  assert_exit 2 debt-type-fifo-block
  _ss_quarantined_debt 0 debt-type-fifo
}

test_ss_76() { # [RK-FIX4 G1] 읽기 권한 없는 정규 파일(옛 형식 · DEBT=0 줄만) → 격리 뒤 DEBT=1(읽기 실패는 빚이 있는 것으로)
  [ "$(id -u)" != "0" ] || skip_test root-ignores-chmod
  printf 'SCHEMA=4\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\n' > "$STATE"
  chmod 000 "$STATE"
  if cat "$STATE" >/dev/null 2>&1; then chmod 644 "$STATE"; skip_test chmod-000-still-readable; fi
  _ss_gg_pre
  chmod 644 "$STATE".corrupt-* 2>/dev/null || true
  assert_exit 2 debt-unreadable-block
  _ss_quarantined_debt 1 debt-unreadable
}

# ── RK-FIX4 G2 · `DEBT=1` 줄 판정의 경계 — 줄 전체가 정확히 `DEBT=1` 일 때만. 뒤 공백 · 앞 공백 · CR 은 아니다.
#   바탕은 SCHEMA=5 의 유효한 파일이라 그 DEBT 줄 하나가 손상의 유일한 까닭이다(CR 은 그것만으로 격리 대상). 대조군이 먼저 선다.
test_ss_77() { # [RK-FIX4 G2] DEBT=1 뒤 공백 · 앞 공백 · CR → 격리 뒤 새 파일 DEBT=0 / 같은 바탕의 바른 DEBT=1 은 격리되지 않는다
  local v i=0
  _ss_valid_control $'SCHEMA=5\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=1\n' debt-edge
  for v in 'DEBT=1 ' ' DEBT=1' $'DEBT=1\r'; do
    i=$((i+1))
    rm -f "$STATE".corrupt-*
    printf 'SCHEMA=5\nMODE=auto\nSPEC=1\nPENDING_GATE=0\n%s\n' "$v" > "$STATE"
    _ss_gg_pre
    assert_exit 2 "debt-edge-block-$i"
    _ss_quarantined_debt 0 "debt-edge-$i"
  done
}

test_ss_72() { # [RK-FIX3 T2] 같은 격리 경로의 다른 손상(SCHEMA=5 · DEBT=1 · 보관 줄 MODE 가 enum 밖) → 새 파일 DEBT=1 / 같은 꼴 DEBT=0 이면 DEBT=0
  local want
  _ss_parked_base
  for want in 1 0; do
    rm -f "$STATE".corrupt-*
    printf '%s' "${SS_BASE/DEBT=0/DEBT=$want}" > "$STATE"
    printf 'PARKED=1 fast 0 %s\n' "$(_ss_task_dir d)" >> "$STATE"
    cp "$STATE" "$SANDBOX/old"
    mkdir -p "$REPO/src"
    run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
    assert_exit 2 "debt-carry-parked-$want-block"
    _ss_debt_carried "$want" "debt-carry-parked-$want"
  done
}

# ── U2 · 설계 2.2 · 7.2 "검증" — PARKED 줄 검증. 대조군(유효한 보관 줄)이 먼저 통과해야 손상 판정이 그 줄 때문임을 안다.
#   유효 바탕 = SCHEMA=5 · auto · SPEC=1 · TASK_PATH=a · 보관 줄 둘(값이 다른 것 · 경로에 공백 · = · 탭).
_ss_parked_base() { # → SS_BASE(글자), SS_A · SS_B · SS_C(실재 폴더)
  SS_A=$(_ss_task_dir a); SS_B=$(_ss_task_dir 'b k=v'); SS_C=$(_ss_task_dir $'c with\ttab')
  SS_BASE=$(printf 'SCHEMA=5\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\nTASK_PATH=%s\nPARKED=1 lazy 1 %s\nPARKED=0 UNSET 0 %s\n' "$SS_A" "$SS_B" "$SS_C")
  SS_BASE="$SS_BASE"$'\n'
}
_ss_parked_corrupt_case() { # <덧붙일 줄들(끝 개행 포함)> <assert-prefix> — 대조군 통과 뒤 손상 꼴 → 차단 + 격리 + SCHEMA=5 UNSET
  _ss_valid_control "$SS_BASE" "$2"
  printf '%s%s' "$SS_BASE" "$1" > "$STATE"
  cp "$STATE" "$SANDBOX/bad"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 "$2-block"
  [ "$(_ss_corrupt_n)" = "1" ] || fail "$2-one-quarantine"
  cmp -s "$SANDBOX/bad" "$(ls -d "$STATE".corrupt-* | head -1)" || fail "$2-quarantine-holds-original"
  _assert_quarantined_to_unset "$2"
  [ "$(_ss_parked_n)" = "0" ] || fail "$2-parked-gone-with-file"     # 손상이면 보관 줄도 함께 격리(fail-closed — 2.2)
}

test_ss_28() { # [U2 · 2.1 · 2.2] 유효한 PARKED 줄 여럿(경로에 공백·=·탭) → 격리 없음 · L1 통과 · 상태 바이트 그대로
  _ss_parked_base
  printf '%s' "$SS_BASE" > "$STATE"; cp "$STATE" "$SANDBOX/base"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 0 parked-valid-pass
  [ "$(_ss_corrupt_n)" = "0" ] || fail parked-valid-no-quarantine
  _ss_same_bytes "$SANDBOX/base" parked-valid-bytes          # PARKED 는 중복 키가 아니다(여러 줄이 정상)
}

test_ss_29() { # [U2 · 2.2 · 7.2] 보관 줄 MODE 가 enum 밖(fast) → 격리
  _ss_parked_base
  _ss_parked_corrupt_case "$(printf 'PARKED=1 fast 0 %s' "$(_ss_task_dir d)")"$'\n' parked-mode
}

test_ss_30() { # [U2 · 2.2 · 7.2] 보관 줄 경로가 상대 경로 → 격리
  _ss_parked_base
  _ss_parked_corrupt_case $'PARKED=1 auto 0 docs/plans/2026-12-18/d\n' parked-relative
}

test_ss_31() { # [U2 · 2.2 · 7.2] 보관 줄끼리 경로 중복 → 격리
  _ss_parked_base
  local d; d=$(_ss_task_dir d)
  _ss_parked_corrupt_case "$(printf 'PARKED=1 auto 0 %s\nPARKED=0 UNSET 0 %s' "$d" "$d")"$'\n' parked-dup
}

test_ss_32() { # [U2 · 2.2 · 7.2] 보관 줄 경로 = TASK_PATH → 격리
  _ss_parked_base
  _ss_parked_corrupt_case "$(printf 'PARKED=0 UNSET 0 %s' "$SS_A")"$'\n' parked-eq-taskpath
}

test_ss_33() { # [U2 · 2.2 · 7.2] 보관 줄 칸 수 부족(PENDING 칸 없음) → 격리
  _ss_parked_base
  _ss_parked_corrupt_case "$(printf 'PARKED=1 auto %s' "$(_ss_task_dir d)")"$'\n' parked-fields
}

test_ss_34() { # [U2 · 2.2] 보관 줄 비트 칸이 0/1 밖(PENDING=2) → 격리
  _ss_parked_base
  _ss_parked_corrupt_case "$(printf 'PARKED=1 auto 2 %s' "$(_ss_task_dir d)")"$'\n' parked-bit
}

test_ss_35() { # [U2 · 2.2 · 7.2] 파일 안 CR — 모르는 키 값 가운데(그 키 자체는 손상 아님 — 대조군 X_NOTE=ab 통과) → 격리
  _ss_parked_base
  _ss_valid_control "$SS_BASE"$'X_NOTE=ab\n' cr-unknown-key-plain
  rm -f "$STATE".corrupt-*
  _ss_parked_corrupt_case $'X_NOTE=a\rb\n' cr-unknown-key
}

test_ss_36() { # [U2 · 2.2 · 7.2] 파일 안 CR — 보관 줄 끝(경로 칸 정규식은 CR 도 받으므로 CR 규칙만 잡는다) → 격리
  _ss_parked_base
  _ss_parked_corrupt_case "$(printf 'PARKED=0 UNSET 0 %s\r' "$(_ss_task_dir d)")"$'\n' cr-parked-end
}

# ── U3 · 설계 2.4 · 6 (f) — state_canon_dir <dir> <base>: task-mode-guard 의 canon 을 옮긴 것(동작 무변경).
#   상대 경로는 <base> 기준 · `..`·끝 `/` 정리 · 실재하는 부분의 심볼릭 링크는 풀린다 · 없는 경로도 받는다(realpath -m).
test_ss_40() { # [U3 · 2.4 · 6(f)] state_canon_dir — 상대(base 기준) · .. · 끝 / · 심볼릭 링크 · 절대 경로는 base 무시
  source_state_lib state_canon_dir
  local base got
  base=$(cd "$REPO" && pwd -P)
  mkdir -p "$REPO/real/t"; ln -s "$REPO/real" "$REPO/link"
  got=$(state_canon_dir "docs/plans/x" "$REPO"); [ "$got" = "$base/docs/plans/x" ] || { echo "  [dbg] got=$got"; fail canon-relative; }
  got=$(state_canon_dir "../d" "$REPO/real");    [ "$got" = "$base/d" ]            || { echo "  [dbg] got=$got"; fail canon-relative-dotdot; }
  got=$(state_canon_dir "$REPO/a/../b" "/");     [ "$got" = "$base/b" ]            || { echo "  [dbg] got=$got"; fail canon-dotdot; }
  got=$(state_canon_dir "$REPO/c/" "/");         [ "$got" = "$base/c" ]            || { echo "  [dbg] got=$got"; fail canon-trailing-slash; }
  got=$(state_canon_dir "$REPO/link/t" "/");     [ "$got" = "$base/real/t" ]       || { echo "  [dbg] got=$got"; fail canon-symlink; }
  got=$(state_canon_dir "$REPO/link/new/x" "/"); [ "$got" = "$base/real/new/x" ]   || { echo "  [dbg] got=$got"; fail canon-symlink-missing-tail; }
  got=$(state_canon_dir "$REPO/e" "/no/such/base"); [ "$got" = "$base/e" ]         || { echo "  [dbg] got=$got"; fail canon-absolute-ignores-base; }
}

# ── U4 · 설계 2.3 A6 · 2.4 — state_task_register <state> <folder>
#   rc 0 새로 등록 · 10 이미 지금 작업 · 11 보관된 작업(무변경) · 4 폴더 꼴 거부(잠금 전) · 6 SCHEMA≠5(파일 없음 포함, 쓰지 않음) · 1 잠금·쓰기 실패.
#   바탕: auto · SPEC=1 · PENDING=0 · DEBT=1 · TASK_PATH=a · 보관 줄 c(SPEC=1 lazy PENDING=1) · 모르는 키 X_KEEP=1.
_ss_reg_base() { # → SS_A SS_B SS_C
  SS_A=$(_ss_task_dir a); SS_B=$(_ss_task_dir b); SS_C=$(_ss_task_dir 'c sp')
  write_state auto 0 1 1; _ss_tp "$SS_A"; write_parked 1 lazy 1 "$SS_C"; echo 'X_KEEP=1' >> "$STATE"
}

test_ss_41() { # [U4 · 2.4] 처음 보는 폴더 → rc 0: 맨 위 UNSET/0/0·TASK_PATH=새 폴더, 앞 작업은 값 그대로 보관, DEBT·보관 줄·모르는 키 유지
  source_state_lib state_task_register state_ensure_valid state_get
  _ss_reg_base
  local rc=0; state_task_register "$STATE" "$SS_B" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail reg-new-rc; }
  _ss_single_keys reg-new
  assert_state MODE UNSET reg-new-mode
  assert_state SPEC 0 reg-new-spec
  assert_state PENDING_GATE 0 reg-new-pending
  assert_state TASK_PATH "$SS_B" reg-new-taskpath
  assert_state DEBT 1 reg-new-debt-kept
  _ss_has_line "PARKED=1 auto 0 $SS_A" reg-new-prev-parked
  _ss_has_line "PARKED=1 lazy 1 $SS_C" reg-new-old-parked-kept
  [ "$(_ss_parked_n)" = "2" ] || fail reg-new-parked-count
  _ss_has_line 'X_KEEP=1' reg-new-unknown-key-kept
  _ss_no_temp reg-new-no-temp
  local vrc=0; state_ensure_valid "$STATE" || vrc=$?
  [ "$vrc" = "0" ] && [ "${STATE_QUARANTINED:-x}" = "0" ] || { echo "  [dbg] vrc=$vrc q=${STATE_QUARANTINED:-}"; fail reg-new-result-valid; }
}

test_ss_42() { # [U4 · 2.4] 보관 값은 지금 작업의 맨 위 값 그대로 — lazy · PENDING_GATE=1 · SPEC=1 → PARKED=1 lazy 1 <a>
  source_state_lib state_task_register
  local a b; a=$(_ss_task_dir a); b=$(_ss_task_dir b)
  write_state lazy 1 0 1; _ss_tp "$a"
  local rc=0; state_task_register "$STATE" "$b" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail reg-values-rc; }
  _ss_has_line "PARKED=1 lazy 1 $a" reg-values-parked
  assert_state PENDING_GATE 0 reg-values-top-pending-reset
  assert_state MODE UNSET reg-values-top-mode
}

test_ss_43() { # [U4 · 2.2 · 2.4] 지금 작업이 없거나(TASK_PATH 줄 없음 · 빈 값) 절대 경로가 아니면 보관하지 않는다(합의를 잃는 쪽)
  source_state_lib state_task_register
  local b rc; b=$(_ss_task_dir b)
  write_state auto                                           # TASK_PATH 줄 없음
  rc=0; state_task_register "$STATE" "$b" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail reg-noprev-rc; }
  [ "$(_ss_parked_n)" = "0" ] || fail reg-noprev-no-parked
  assert_state TASK_PATH "$b" reg-noprev-taskpath
  write_state auto; _ss_tp ''                                 # 빈 값
  rc=0; state_task_register "$STATE" "$b" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail reg-emptyprev-rc; }
  [ "$(_ss_parked_n)" = "0" ] || fail reg-emptyprev-no-parked
  assert_single_line TASK_PATH reg-emptyprev-single
  assert_state TASK_PATH "$b" reg-emptyprev-taskpath
  write_state auto; _ss_tp 'docs/plans/rel'                  # 상대 경로
  rc=0; state_task_register "$STATE" "$b" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail reg-relprev-rc; }
  [ "$(_ss_parked_n)" = "0" ] || fail reg-relprev-no-parked
  assert_state TASK_PATH "$b" reg-relprev-taskpath
}

test_ss_44() { # [U4 · 2.4] 폴더 = TASK_PATH → rc 10, 상태 바이트 그대로
  source_state_lib state_task_register
  _ss_reg_base; cp "$STATE" "$SANDBOX/before"
  local rc=0; state_task_register "$STATE" "$SS_A" || rc=$?
  [ "$rc" = "10" ] || { echo "  [dbg] rc=$rc"; fail reg-current-rc; }
  _ss_same_bytes "$SANDBOX/before" reg-current-bytes
}

test_ss_45() { # [U4 · 2.4 · 3.1] 폴더 = 보관된 작업 → rc 11, 상태 바이트 그대로(자동 전환 없음)
  source_state_lib state_task_register
  _ss_reg_base; cp "$STATE" "$SANDBOX/before"
  local rc=0; state_task_register "$STATE" "$SS_C" || rc=$?
  [ "$rc" = "11" ] || { echo "  [dbg] rc=$rc"; fail reg-parked-rc; }
  _ss_same_bytes "$SANDBOX/before" reg-parked-bytes
}

test_ss_46() { # [U4 · 2.4 · 6(b)] 폴더 꼴 거부 → rc 4(잠금 전): 상대 · 빈 값 · 개행(줄 주입) · CR — 상태 바이트 그대로, 잠금 파일도 안 생김
  source_state_lib state_task_register
  _ss_reg_base; cp "$STATE" "$SANDBOX/before"
  local rc f i=0
  for f in 'docs/plans/2026-12-18/b' '' "$SS_B"$'\nPARKED=1 auto 0 /x' "$SS_B"$'\r'; do
    i=$((i+1)); rc=0; state_task_register "$STATE" "$f" || rc=$?
    [ "$rc" = "4" ] || { echo "  [dbg] case=$i rc=$rc"; fail "reg-shape-rc-$i"; }
    _ss_same_bytes "$SANDBOX/before" "reg-shape-bytes-$i"
    [ ! -e "$STATE.lock" ] || fail "reg-shape-no-lock-$i"
  done
  assert_file_not_contains "$STATE" 'PARKED=1 auto 0 /x' reg-shape-no-injected
  # rc 4 는 SCHEMA 검사(잠금 안)보다 앞 — 옛 꼴 파일에서도 상대 경로는 4
  printf 'SCHEMA=4\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\n' > "$STATE"
  rc=0; state_task_register "$STATE" 'rel/x' || rc=$?
  [ "$rc" = "4" ] || { echo "  [dbg] rc=$rc"; fail reg-shape-before-schema; }
}

test_ss_47() { # [U4 · A6 · 2.3 · 7.2] SCHEMA=4(나머지 유효, SPEC=1·auto·TASK_PATH=a) → rc 6, 바이트 그대로, 격리 없음 · SCHEMA 검사가 rc 10 보다 앞 · 파일 없음도 rc 6
  source_state_lib state_task_register
  local a b rc; a=$(_ss_task_dir a); b=$(_ss_task_dir b)
  printf 'SCHEMA=4\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\nTASK_PATH=%s\n' "$a" > "$STATE"
  cp "$STATE" "$SANDBOX/before"
  rc=0; state_task_register "$STATE" "$b" || rc=$?
  [ "$rc" = "6" ] || { echo "  [dbg] rc=$rc"; fail a6-reg-rc; }
  _ss_same_bytes "$SANDBOX/before" a6-reg-bytes           # 고장 내기: SCHEMA 검사를 지우면 SCHEMA=5 + PARKED=1 auto 0 a 가 된다
  [ "$(_ss_corrupt_n)" = "0" ] || fail a6-reg-no-quarantine   # 함수는 격리하지 않는다
  rc=0; state_task_register "$STATE" "$a" || rc=$?
  [ "$rc" = "6" ] || { echo "  [dbg] rc=$rc"; fail a6-reg-schema-before-10; }
  _ss_same_bytes "$SANDBOX/before" a6-reg-bytes-2
  rm -f "$STATE"
  rc=0; state_task_register "$STATE" "$b" || rc=$?
  [ "$rc" = "6" ] || { echo "  [dbg] rc=$rc"; fail a6-reg-absent-rc; }
  [ ! -e "$STATE" ] || fail a6-reg-absent-not-created
}

test_ss_48() { # [U4 · 2.4] 잠금을 남이 쥐고 있으면 rc 1, 상태 바이트 그대로(잠금 안에서만 읽고 쓴다)
  source_state_lib state_task_register
  _ss_reg_base; cp "$STATE" "$SANDBOX/before"
  local rc=0
  exec 8>>"$STATE.lock"; flock -x 8
  state_task_register "$STATE" "$SS_B" || rc=$?
  flock -u 8 2>/dev/null || true; exec 8>&-
  [ "$rc" = "1" ] || { echo "  [dbg] rc=$rc"; fail reg-lock-rc; }
  _ss_same_bytes "$SANDBOX/before" reg-lock-bytes
}

test_ss_49() { # [U4 · 2.4 구현 주의 — 경로 칸 바이트 보존] 끝 공백 · 탭 · = · 한글 폴더를 차례로 등록 → TASK_PATH·보관 줄의 경로가 바이트 그대로
  source_state_lib state_task_register
  local p rc last="" z
  write_state auto
  for p in "$(_ss_task_dir 'a ')" "$(_ss_task_dir $'b\tc')" "$(_ss_task_dir 'k=v')" "$(_ss_task_dir '기록 정리')"; do
    rc=0; state_task_register "$STATE" "$p" || rc=$?
    [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc p=$p"; fail reg-bytes-rc; }
    [ "$(grep '^TASK_PATH=' "$STATE")" = "TASK_PATH=$p" ] || { echo "  [dbg] $(grep '^TASK_PATH=' "$STATE" | tr '\t' '^')"; fail reg-bytes-taskpath; }
    [ -z "$last" ] || _ss_has_line "PARKED=0 UNSET 0 $last" reg-bytes-parked
    last=$p
  done
  z=$(_ss_task_dir z); rc=0; state_task_register "$STATE" "$z" || rc=$?
  _ss_has_line "PARKED=0 UNSET 0 $last" reg-bytes-parked-last
  [ "$(_ss_parked_n)" = "4" ] || fail reg-bytes-parked-count
}

# ── U13 · 설계 2.4 · 3.7 · 7.7 clear — state_task_reset_all: MODE·SPEC·PENDING_GATE=UNSET/0/0, PARKED 전부 삭제, DEBT·TASK_PATH 유지
#   rc 0 · 6(SCHEMA≠5, 쓰지 않음) · 1(잠금). 보관 줄은 write_parked 로 손으로 둔다(U5·U7 전 — 설계 11절).
test_ss_50() { # [U13 · 2.4] reset_all(SCHEMA=5) → rc 0: 맨 위 UNSET/0/0, 보관 줄 0, DEBT=1·TASK_PATH 유지, 결과가 유효
  source_state_lib state_task_reset_all state_ensure_valid
  local a b c; a=$(_ss_task_dir a); b=$(_ss_task_dir b); c=$(_ss_task_dir 'c sp')
  write_state lazy 1 1 1; _ss_tp "$a"; write_parked 1 auto 0 "$b"; write_parked 0 lazy 1 "$c"
  local rc=0; state_task_reset_all "$STATE" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail resetall-rc; }
  _ss_single_keys resetall
  assert_state MODE UNSET resetall-mode
  assert_state SPEC 0 resetall-spec
  assert_state PENDING_GATE 0 resetall-pending
  assert_state DEBT 1 resetall-debt-kept
  assert_state TASK_PATH "$a" resetall-taskpath-kept
  [ "$(_ss_parked_n)" = "0" ] || fail resetall-parked-gone
  _ss_no_temp resetall-no-temp
  local vrc=0; state_ensure_valid "$STATE" || vrc=$?
  [ "$vrc" = "0" ] && [ "${STATE_QUARANTINED:-x}" = "0" ] || fail resetall-result-valid
}

test_ss_51() { # [U13 · A6 · 2.3] reset_all: SCHEMA=4 → rc 6·바이트 그대로·격리 없음 / 파일 없음 → rc 6·안 생김 / 잠금 점유 → rc 1·바이트 그대로
  source_state_lib state_task_reset_all
  local a rc; a=$(_ss_task_dir a)
  printf 'SCHEMA=4\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=1\nTASK_PATH=%s\n' "$a" > "$STATE"
  cp "$STATE" "$SANDBOX/before"
  rc=0; state_task_reset_all "$STATE" || rc=$?
  [ "$rc" = "6" ] || { echo "  [dbg] rc=$rc"; fail resetall-a6-rc; }
  _ss_same_bytes "$SANDBOX/before" resetall-a6-bytes
  [ "$(_ss_corrupt_n)" = "0" ] || fail resetall-a6-no-quarantine
  rm -f "$STATE"
  rc=0; state_task_reset_all "$STATE" || rc=$?
  [ "$rc" = "6" ] || { echo "  [dbg] rc=$rc"; fail resetall-absent-rc; }
  [ ! -e "$STATE" ] || fail resetall-absent-not-created
  write_state auto 0 1; _ss_tp "$a"; write_parked 1 auto 0 "$(_ss_task_dir b)"
  cp "$STATE" "$SANDBOX/before2"
  exec 8>>"$STATE.lock"; flock -x 8
  rc=0; state_task_reset_all "$STATE" || rc=$?
  flock -u 8 2>/dev/null || true; exec 8>&-
  [ "$rc" = "1" ] || { echo "  [dbg] rc=$rc"; fail resetall-lock-rc; }
  _ss_same_bytes "$SANDBOX/before2" resetall-lock-bytes
}

test_ss_52() { # [U13 · 3.7 · 7.7 clear] 보관 줄 둘 + DEBT=1 + reset-pending 표지 → source=clear: 보관 0, 맨 위 UNSET/0/0, DEBT=1·TASK_PATH 유지, 표지 정리
  local a b c; a=$(_ss_task_dir a); b=$(_ss_task_dir b); c=$(_ss_task_dir 'c sp')
  write_state auto 1 1 1; _ss_tp "$a"; write_parked 1 auto 0 "$b"; write_parked 1 lazy 1 "$c"
  printf '%s\n' "$b" > "$STATE.reset-pending"
  local j; j=$(jq -cn --arg c "$REPO" --arg s "$SID" '{hook_event_name:"SessionStart", session_id:$s, cwd:$c, source:"clear"}')
  run_hook session-mode-guard.sh "$j"
  assert_exit 0 clear-parked-exit
  [ "$(_ss_corrupt_n)" = "0" ] || fail clear-parked-no-quarantine
  _ss_single_keys clear-parked
  assert_state MODE UNSET clear-parked-mode
  assert_state SPEC 0 clear-parked-spec
  assert_state PENDING_GATE 0 clear-parked-pending
  assert_state DEBT 1 clear-parked-debt-kept
  assert_state TASK_PATH "$a" clear-parked-taskpath-kept
  [ "$(_ss_parked_n)" = "0" ] || fail clear-parked-all-gone       # 고장 내기: state_set 리셋으로 되돌리면 보관 줄이 남는다
  [ ! -e "$STATE.reset-pending" ] || fail clear-parked-marker-cleared
}

# ── U7 · 설계 2.4 — state_task_switch <state> <folder>
#   rc 0 바꿈 · 10 이미 지금 작업 · 2 등록 안 됨 · 3 지금 작업의 PENDING_GATE=1 · 6 SCHEMA≠5(파일 없음 포함) · 1 잠금·쓰기 실패.
#   판정 차례 = SCHEMA → TASK_PATH 같음(10) → PENDING(3) → 보관 줄 없음(2). 대상의 값은 그 보관 줄에서만 온다(R5).
#   바탕(_ss_reg_base): auto · SPEC=1 · PENDING=0 · DEBT=1 · TASK_PATH=a · PARKED=1 lazy 1 <c sp> · X_KEEP=1.
test_ss_53() { # [U7 · 2.4 rc 0] 보관된 c 로 바꾸면 맨 위 = c 보관 줄의 세 값(lazy·SPEC=1·PENDING=1)·TASK_PATH=c, 앞 작업 a 는 값 그대로 보관, c 줄 없어짐, DEBT·모르는 키 유지
  source_state_lib state_task_switch state_ensure_valid
  _ss_reg_base
  local rc=0; state_task_switch "$STATE" "$SS_C" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail sw-rc; }
  _ss_single_keys sw
  assert_state TASK_PATH "$SS_C" sw-taskpath
  assert_state MODE lazy sw-mode-from-parked
  assert_state SPEC 1 sw-spec-from-parked
  assert_state PENDING_GATE 1 sw-pending-from-parked
  assert_state DEBT 1 sw-debt-kept
  _ss_has_line "PARKED=1 auto 0 $SS_A" sw-prev-parked
  _ss_no_line "PARKED=1 lazy 1 $SS_C" sw-target-line-gone
  [ "$(_ss_parked_n)" = "1" ] || fail sw-parked-count
  _ss_has_line 'X_KEEP=1' sw-unknown-key-kept
  _ss_no_temp sw-no-temp
  local vrc=0; state_ensure_valid "$STATE" || vrc=$?
  [ "$vrc" = "0" ] && [ "${STATE_QUARANTINED:-x}" = "0" ] || { echo "  [dbg] vrc=$vrc q=${STATE_QUARANTINED:-}"; fail sw-result-valid; }
}

test_ss_54() { # [U7 · 2.4 rc 0 · R5] 미합의 보관 줄(0 UNSET 0)로 바꾸면 맨 위도 SPEC=0·UNSET — 전환이 합의를 만들지 않는다
  source_state_lib state_task_switch
  local a b rc; a=$(_ss_task_dir a); b=$(_ss_task_dir b)
  write_state auto 0 0 1; _ss_tp "$a"; write_parked 0 UNSET 0 "$b"
  rc=0; state_task_switch "$STATE" "$b" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail sw-unagreed-rc; }
  assert_state SPEC 0 sw-unagreed-spec0
  assert_state MODE UNSET sw-unagreed-unset
  _ss_has_line "PARKED=1 auto 0 $a" sw-unagreed-prev-parked
}

test_ss_55() { # [U7 · 2.4 rc 10] 대상 = TASK_PATH → rc 10 · 바이트 그대로 — PENDING_GATE=1 이어도 10(판정 차례: 10 이 3 보다 앞)
  source_state_lib state_task_switch
  _ss_reg_base; cp "$STATE" "$SANDBOX/before"
  local rc=0; state_task_switch "$STATE" "$SS_A" || rc=$?
  [ "$rc" = "10" ] || { echo "  [dbg] rc=$rc"; fail sw-same-rc; }
  _ss_same_bytes "$SANDBOX/before" sw-same-bytes
  write_state lazy 1 0 1; _ss_tp "$SS_A"; write_parked 0 UNSET 0 "$SS_B"; cp "$STATE" "$SANDBOX/before2"
  rc=0; state_task_switch "$STATE" "$SS_A" || rc=$?
  [ "$rc" = "10" ] || { echo "  [dbg] rc=$rc"; fail sw-same-pending-rc; }
  _ss_same_bytes "$SANDBOX/before2" sw-same-pending-bytes
}

test_ss_56() { # [U7 · 2.4 rc 3 · 지적 2] 지금 작업 PENDING_GATE=1 → 등록된 대상도 · 등록 안 된 대상도 rc 3(rc 2 보다 앞) · 바이트 그대로
  source_state_lib state_task_switch
  local a b z rc; a=$(_ss_task_dir a); b=$(_ss_task_dir b); z=$(_ss_task_dir z)
  write_state lazy 1 0 1; _ss_tp "$a"; write_parked 1 auto 0 "$b"; cp "$STATE" "$SANDBOX/before"
  rc=0; state_task_switch "$STATE" "$b" || rc=$?
  [ "$rc" = "3" ] || { echo "  [dbg] rc=$rc"; fail sw-pending-registered-rc; }
  _ss_same_bytes "$SANDBOX/before" sw-pending-registered-bytes
  rc=0; state_task_switch "$STATE" "$z" || rc=$?
  [ "$rc" = "3" ] || { echo "  [dbg] rc=$rc"; fail sw-pending-unregistered-rc; }
  _ss_same_bytes "$SANDBOX/before" sw-pending-unregistered-bytes
}

test_ss_57() { # [U7 · 2.4 rc 2] 등록 안 된 폴더 → rc 2 · 바이트 그대로(함수는 등록하지 않는다 — 등록 분기는 set-state 몫)
  source_state_lib state_task_switch
  _ss_reg_base; cp "$STATE" "$SANDBOX/before"
  local rc=0; state_task_switch "$STATE" "$SS_B" || rc=$?
  [ "$rc" = "2" ] || { echo "  [dbg] rc=$rc"; fail sw-unregistered-rc; }
  _ss_same_bytes "$SANDBOX/before" sw-unregistered-bytes
}

test_ss_58() { # [U7 · U11 · A6 · 2.3 · 7.2] switch · close: SCHEMA=4(나머지 유효 + 보관 줄) → rc 6 · 바이트 그대로 · 격리 없음 / 파일 없음 → rc 6 · 안 생김 / 잠금 점유 → rc 1 · 바이트 그대로
  source_state_lib state_task_switch state_task_close
  local a c rc nf; a=$(_ss_task_dir a); c=$(_ss_task_dir c)
  printf 'SCHEMA=4\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\nTASK_PATH=%s\nPARKED=1 lazy 0 %s\n' "$a" "$c" > "$STATE"
  cp "$STATE" "$SANDBOX/before"
  rc=0; state_task_switch "$STATE" "$c" || rc=$?
  [ "$rc" = "6" ] || { echo "  [dbg] rc=$rc"; fail a6-sw-rc; }
  _ss_same_bytes "$SANDBOX/before" a6-sw-bytes          # 고장 내기: SCHEMA 검사를 지우면 SCHEMA=5 + 맨 위 c + PARKED=1 auto 0 a 가 된다
  rc=0; state_task_close "$STATE" "$c" || rc=$?
  [ "$rc" = "6" ] || { echo "  [dbg] rc=$rc"; fail a6-close-parked-rc; }
  _ss_same_bytes "$SANDBOX/before" a6-close-parked-bytes
  rc=0; state_task_close "$STATE" "$a" || rc=$?
  [ "$rc" = "6" ] || { echo "  [dbg] rc=$rc"; fail a6-close-current-rc; }
  _ss_same_bytes "$SANDBOX/before" a6-close-current-bytes
  [ "$(_ss_corrupt_n)" = "0" ] || fail a6-sw-close-no-quarantine
  nf="$STATE_DIR/absent-state"
  rc=0; state_task_switch "$nf" "$c" || rc=$?
  [ "$rc" = "6" ] || { echo "  [dbg] rc=$rc"; fail a6-sw-absent-rc; }
  rc=0; state_task_close "$nf" "$c" || rc=$?
  [ "$rc" = "6" ] || { echo "  [dbg] rc=$rc"; fail a6-close-absent-rc; }
  [ ! -e "$nf" ] || fail a6-absent-not-created
  _ss_reg_base; cp "$STATE" "$SANDBOX/before3"
  exec 8>>"$STATE.lock"; flock -x 8
  rc=0; state_task_switch "$STATE" "$SS_C" || rc=$?
  local rc2=0; state_task_close "$STATE" "$SS_A" || rc2=$?
  flock -u 8 2>/dev/null || true; exec 8>&-
  [ "$rc" = "1" ] || { echo "  [dbg] rc=$rc"; fail sw-lock-rc; }
  [ "$rc2" = "1" ] || { echo "  [dbg] rc=$rc2"; fail close-lock-rc; }
  _ss_same_bytes "$SANDBOX/before3" sw-close-lock-bytes
}

test_ss_59() { # [U7 · 2.4 "register 와 같은 조건"] 지금 작업이 없으면(TASK_PATH 줄 없음 · 빈 값) 보관하지 않고 대상만 지금 작업이 된다
  source_state_lib state_task_switch
  local a rc; a=$(_ss_task_dir a)
  write_state UNSET 0 0 0; write_parked 1 auto 0 "$a"
  rc=0; state_task_switch "$STATE" "$a" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail sw-nocur-rc; }
  assert_state TASK_PATH "$a" sw-nocur-taskpath
  assert_state SPEC 1 sw-nocur-spec
  [ "$(_ss_parked_n)" = "0" ] || fail sw-nocur-nothing-parked
  write_state UNSET 0 0 0; _ss_tp ''; write_parked 1 auto 0 "$a"
  rc=0; state_task_switch "$STATE" "$a" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail sw-emptycur-rc; }
  assert_state TASK_PATH "$a" sw-emptycur-taskpath
  [ "$(_ss_parked_n)" = "0" ] || fail sw-emptycur-nothing-parked
  _ss_single_keys sw-emptycur
}

test_ss_60() { # [U7 · 2.4 구현 주의 — 경로 칸 바이트 보존] 끝 공백 폴더(지금 작업)와 탭 폴더(보관) 사이를 오가도 TASK_PATH·보관 줄의 경로가 바이트 그대로
  source_state_lib state_task_switch
  local p t rc; p=$(_ss_task_dir 'p sp '); t=$(_ss_task_dir $'t\tab')
  write_state auto 0 0 1; _ss_tp "$p"; write_parked 0 UNSET 0 "$t"
  rc=0; state_task_switch "$STATE" "$t" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail sw-bytes-rc; }
  _ss_has_line "TASK_PATH=$t" sw-bytes-tab-current
  _ss_has_line "PARKED=1 auto 0 $p" sw-bytes-trailing-space-parked   # 고장 내기: 경로 칸을 read -r s m p path 로 가르면 끝 공백이 잘린다
  rc=0; state_task_switch "$STATE" "$p" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail sw-bytes-back-rc; }
  _ss_has_line "TASK_PATH=$p" sw-bytes-trailing-space-current
  _ss_has_line "PARKED=0 UNSET 0 $t" sw-bytes-tab-parked
}

# ── U11 · 설계 2.4 · 3.4 — state_task_close <state> <folder>
#   rc 0 지움 · 2 등록 안 됨 · 3 대상의 PENDING_GATE=1 · 6 SCHEMA≠5(test_ss_58) · 1 잠금(test_ss_58).
test_ss_61() { # [U11 · 2.4] 보관된 작업을 지우면 그 PARKED 줄만 없어진다 — 나머지 줄은 그대로
  source_state_lib state_task_close
  local a b c rc; a=$(_ss_task_dir a); b=$(_ss_task_dir b); c=$(_ss_task_dir c)
  write_state auto 0 1 1; _ss_tp "$a"; write_parked 1 lazy 0 "$b"; write_parked 0 UNSET 0 "$c"; echo 'X_KEEP=1' >> "$STATE"
  grep -vxF "PARKED=1 lazy 0 $b" "$STATE" | LC_ALL=C sort > "$SANDBOX/want"
  rc=0; state_task_close "$STATE" "$b" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail close-parked-rc; }
  _ss_no_line "PARKED=1 lazy 0 $b" close-parked-line-gone
  LC_ALL=C sort "$STATE" | cmp -s - "$SANDBOX/want" || { echo "  [dbg] state=$(tr '\n' '|' < "$STATE")"; fail close-parked-rest-same; }
  [ "$(head -1 "$STATE")" = "SCHEMA=5" ] || fail close-parked-line1
}

test_ss_62() { # [U11 · 2.4 · R12] 지금 작업을 지우면 TASK_PATH 줄 없음 · MODE·SPEC·PENDING_GATE = UNSET/0/0 · 보관 줄·DEBT·모르는 키 그대로 · 결과 유효
  source_state_lib state_task_close state_ensure_valid
  _ss_reg_base
  local rc=0; state_task_close "$STATE" "$SS_A" || rc=$?
  [ "$rc" = "0" ] || { echo "  [dbg] rc=$rc"; fail close-cur-rc; }
  if grep -q '^TASK_PATH=' "$STATE"; then fail close-cur-taskpath-gone; fi
  assert_state MODE UNSET close-cur-mode
  assert_state SPEC 0 close-cur-spec
  assert_state PENDING_GATE 0 close-cur-pending
  assert_state DEBT 1 close-cur-debt-kept
  _ss_has_line "PARKED=1 lazy 1 $SS_C" close-cur-parked-kept
  _ss_has_line 'X_KEEP=1' close-cur-unknown-key-kept
  _ss_single_keys close-cur
  local vrc=0; state_ensure_valid "$STATE" || vrc=$?
  [ "$vrc" = "0" ] && [ "${STATE_QUARANTINED:-x}" = "0" ] || { echo "  [dbg] vrc=$vrc q=${STATE_QUARANTINED:-}"; fail close-cur-result-valid; }
}

test_ss_63() { # [U11 · 2.4 rc 2 · rc 3] 등록 안 된 폴더 → rc 2 / 보관된 대상 PENDING_GATE=1 → rc 3 / 지금 작업 PENDING_GATE=1 → rc 3 — 모두 바이트 그대로
  source_state_lib state_task_close
  _ss_reg_base; cp "$STATE" "$SANDBOX/before"
  local rc=0; state_task_close "$STATE" "$SS_B" || rc=$?
  [ "$rc" = "2" ] || { echo "  [dbg] rc=$rc"; fail close-unregistered-rc; }
  _ss_same_bytes "$SANDBOX/before" close-unregistered-bytes
  rc=0; state_task_close "$STATE" "$SS_C" || rc=$?                  # 바탕의 c = PARKED=1 lazy 1
  [ "$rc" = "3" ] || { echo "  [dbg] rc=$rc"; fail close-parked-pending-rc; }
  _ss_same_bytes "$SANDBOX/before" close-parked-pending-bytes
  write_state lazy 1 0 1; _ss_tp "$SS_A"; cp "$STATE" "$SANDBOX/before2"
  rc=0; state_task_close "$STATE" "$SS_A" || rc=$?
  [ "$rc" = "3" ] || { echo "  [dbg] rc=$rc"; fail close-current-pending-rc; }
  _ss_same_bytes "$SANDBOX/before2" close-current-pending-bytes
}

# ── U12 · 설계 2.4 — state_task_list <state> · state_task_label <경로>
test_ss_64() { # [U12 · 2.4] list = 보관 줄만, 파일 차례, 줄마다 `<SPEC> <MODE> <PENDING> <경로>`(경로 바이트 그대로) · 잠금 없이 읽음(남이 쥐어도 같은 출력) · 보관 없으면 빈 출력
  source_state_lib state_task_list
  local a b c t p; a=$(_ss_task_dir a); c=$(_ss_task_dir 'c sp'); t=$(_ss_task_dir $'t\tab'); p=$(_ss_task_dir 'p sp ')
  write_state auto 0 0 1; _ss_tp "$a"; write_parked 1 lazy 1 "$c"; write_parked 0 UNSET 0 "$t"; write_parked 1 auto 0 "$p"
  printf '%s\n' "1 lazy 1 $c" "0 UNSET 0 $t" "1 auto 0 $p" > "$SANDBOX/want"
  state_task_list "$STATE" > "$SANDBOX/got" 2>/dev/null || true
  cmp -s "$SANDBOX/want" "$SANDBOX/got" || { echo "  [dbg] got=$(tr '\n\t' '|^' < "$SANDBOX/got") want=$(tr '\n\t' '|^' < "$SANDBOX/want")"; fail list-lines; }
  exec 8>>"$STATE.lock"; flock -x 8
  state_task_list "$STATE" > "$SANDBOX/got2" 2>/dev/null || true
  flock -u 8 2>/dev/null || true; exec 8>&-
  cmp -s "$SANDBOX/want" "$SANDBOX/got2" || fail list-no-lock
  write_state auto 0 0 1; _ss_tp "$a"
  state_task_list "$STATE" > "$SANDBOX/got3" 2>/dev/null || true
  [ ! -s "$SANDBOX/got3" ] || { echo "  [dbg] got3=$(tr '\n' '|' < "$SANDBOX/got3")"; fail list-empty; }
}

test_ss_65() { # [U12 · 2.4] label: …/docs/plans/YYYY-MM-DD/<이름> → YYYY-MM-DD/<이름>(공백·한글 그대로) · 그 밖(날짜 아닌 칸 · plans 밖) → basename
  source_state_lib state_task_label
  [ "$(state_task_label /r/docs/plans/2026-12-18/x)" = "2026-12-18/x" ] || fail label-dated
  [ "$(state_task_label '/r/docs/plans/2026-12-18/기록 정리')" = "2026-12-18/기록 정리" ] || fail label-dated-korean-space
  [ "$(state_task_label /r/docs/plans/abc/x)" = "x" ] || fail label-not-date-basename
  [ "$(state_task_label /r/notes/x)" = "x" ] || fail label-outside-basename
}

# ── U15 · 설계 7.3 원자성 — 병렬 register · close · state_set 뒤 등록된 경로 집합 = (P − C) ∪ R
_ss_atomic_case() { # <assert-prefix> <C 의 P 번호들(공백)> — P = p1..p4 를 차례로 등록(지금 작업 p4), 그다음 병렬 섞기
  local pre="$1" cset="$2" i rc pids="" p
  local -a P R
  write_state UNSET 0 0 0
  for i in 1 2 3 4; do P[$i]=$(_ss_task_dir "p$i"); R[$i]=$(_ss_task_dir "r$i"); done
  for i in 1 2 3 4; do rc=0; state_task_register "$STATE" "${P[$i]}" || rc=$?; [ "$rc" = "0" ] || fail "$pre-seed-$i"; done
  assert_state TASK_PATH "${P[4]}" "$pre-seed-current"
  mkdir -p "$SANDBOX/atomic-$pre"
  for i in 1 2 3 4; do ( rc=0; state_task_register "$STATE" "${R[$i]}" || rc=$?; echo "$rc" > "$SANDBOX/atomic-$pre/reg$i" ) & pids="$pids $!"; done
  for i in $cset; do ( rc=0; state_task_close "$STATE" "${P[$i]}" || rc=$?; echo "$rc" > "$SANDBOX/atomic-$pre/close$i" ) & pids="$pids $!"; done
  for i in 0 1 0 1 0 1; do ( state_set "$STATE" DEBT "$i" ) & pids="$pids $!"; done
  for p in $pids; do wait "$p" || true; done
  for p in "$SANDBOX/atomic-$pre"/*; do [ "$(cat "$p")" = "0" ] || { echo "  [dbg] $(basename "$p") rc=$(cat "$p")"; fail "$pre-op-rc"; }; done
  { for i in 1 2 3 4; do case " $cset " in *" $i "*) ;; *) printf '%s\n' "${P[$i]}" ;; esac; printf '%s\n' "${R[$i]}"; done; } | LC_ALL=C sort > "$SANDBOX/atomic-$pre.want"
  { grep '^TASK_PATH=' "$STATE" | cut -d= -f2- | grep -v '^$' || true
    grep '^PARKED=' "$STATE" | sed -E 's/^PARKED=[01] (UNSET|auto|lazy) [01] //' || true; } | LC_ALL=C sort > "$SANDBOX/atomic-$pre.got"
  cmp -s "$SANDBOX/atomic-$pre.want" "$SANDBOX/atomic-$pre.got" || { echo "  [dbg] got=$(tr '\n' '|' < "$SANDBOX/atomic-$pre.got") want=$(tr '\n' '|' < "$SANDBOX/atomic-$pre.want")"; fail "$pre-path-set"; }
  [ -z "$(uniq -d "$SANDBOX/atomic-$pre.got")" ] || fail "$pre-no-dup"
  [ "$(grep -c '^PARKED=' "$STATE" || true)" = "$(grep -cE '^PARKED=[01] (UNSET|auto|lazy) [01] /' "$STATE" || true)" ] || fail "$pre-parked-enum"
  _ss_single_keys "$pre"
  [ "$(_ss_corrupt_n)" = "0" ] || fail "$pre-no-quarantine"
  local vrc=0; state_ensure_valid "$STATE" || vrc=$?
  [ "$vrc" = "0" ] && [ "${STATE_QUARANTINED:-x}" = "0" ] || fail "$pre-result-valid"
}

test_ss_66() { # [U15 · 7.3 원자성] 병렬 register(R) · close(C = 보관된 p1·p2 — 지금 작업 아님) · state_set DEBT → 경로 집합 = (P − C) ∪ R · 키 단일 · 격리 없음
  source_state_lib state_task_register state_task_close state_set state_ensure_valid
  _ss_atomic_case atomic-parked "1 2"
}

test_ss_67() { # [U15 · 7.3 원자성] 같은 섞기, C 에 지금 작업 p4 가 든 변형(p3·p4) → 경로 집합 = (P − C) ∪ R (TASK_PATH 가 없어도 같은 식)
  source_state_lib state_task_register state_task_close state_set state_ensure_valid
  _ss_atomic_case atomic-current "3 4"
}
