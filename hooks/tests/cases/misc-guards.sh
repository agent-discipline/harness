# task-mode-guard · reinject/session 파싱 가드 · set-state CLI 케이스 (v4 SCHEMA=5)
# v4 삭제 매핑(task-04 acceptance): tp_*(template-guard 훅 삭제) · sc_*(scope-guard 훅 삭제) ·
#   tm_11(task.md 트리거 삭제 — spec 내 표로 대체) · setmode_*(set-mode → set-state 대체, 아래 st_* 가 후신).
# 2026-11-20 삭제 매핑: cp_01~03(capture-prompt 훅 삭제 — 프롬프트 기록·turn 헤더는 그 훅 고유 동작).

test_tm_01() { # [v4 · U5 4.2] 새 requirement-spec.md 첫 Write → SPEC=0·MODE=UNSET 등록 · 안내는 stdout JSON(additionalContext)
  write_state auto
  mkdir -p "$REPO/docs/plans/a"; echo t > "$REPO/docs/plans/a/requirement-spec.md"
  _tk_run task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/a/requirement-spec.md")"
  assert_exit 0 first-reset-exit
  assert_state MODE UNSET first-reset
  assert_state SPEC 0 first-reset-spec
  assert_state SCHEMA 5 first-reset-schema
  # U5(설계 4.2): 안내는 모델에게 보이는 stdout JSON 으로 — 종전 stderr 문구('새 작업 폴더 감지')는 지운다
  _tk_ctx_assert reset-msg
  _tk_ctx_has '새 작업' reset-msg-new-task
}

test_tm_02() { # [v4] 같은 폴더 spec 재작성은 리셋하지 않는다
  write_state auto
  mkdir -p "$REPO/docs/plans/a"; echo t > "$REPO/docs/plans/a/requirement-spec.md"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/a/requirement-spec.md")"
  # 사용자가 합의·모드를 다시 기록했다고 가정
  sed -i 's/^MODE=.*/MODE=auto/; s/^SPEC=.*/SPEC=1/' "$STATE"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/a/requirement-spec.md")"
  assert_state MODE auto no-rereset
  assert_state SPEC 1 no-rereset-spec
}

test_tm_03() { # [v4 · U5 3.1] 다른 작업 폴더 spec → 새 작업 등록(UNSET) + 앞 작업은 값 그대로 보관
  write_state auto
  mkdir -p "$REPO/docs/plans/a" "$REPO/docs/plans/b"
  echo t > "$REPO/docs/plans/a/requirement-spec.md"; echo t > "$REPO/docs/plans/b/requirement-spec.md"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/a/requirement-spec.md")"
  sed -i 's/^MODE=.*/MODE=auto/; s/^SPEC=.*/SPEC=1/' "$STATE"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/b/requirement-spec.md")"
  assert_exit 0 new-task-exit
  assert_state MODE UNSET new-task-reset
  assert_state SPEC 0 new-task-reset-spec
  # U5(설계 3.1 · 7.8 "뜻이 바뀌는 것"): 앞 작업 a 의 합의(SPEC=1·auto·PENDING 0)는 지워지지 않고 보관 줄로 남는다
  _st_has_line "PARKED=1 auto 0 $(cd "$REPO/docs/plans/a" && pwd -P)" new-task-prev-parked
  [ "$(_st_parked_n)" = "1" ] || fail new-task-parked-count
}

test_tm_04() { # [v4] 상대경로 spec 도 리셋 (사전 case 매칭)
  write_state auto
  mkdir -p "$REPO/docs/plans/a"; echo t > "$REPO/docs/plans/a/requirement-spec.md"
  local j; j=$(jq -cn --arg f "docs/plans/a/requirement-spec.md" --arg c "$REPO" --arg s "$SID" \
    '{hook_event_name:"PostToolUse", tool_name:"Write", tool_input:{file_path:$f}, cwd:$c, session_id:$s}')
  run_hook task-mode-guard.sh "$j"
  assert_state MODE UNSET relative-spec-reset
}

test_tm_07() { # [v4 긴급 경로] log.md 생성도 리셋 트리거 + **DEBT 는 유지** (직전 SPEC=1 잔존 우회 차단 + 크로스-태스크 빚)
  write_state auto 0 1                                 # 직전 작업: auto·SPEC=1·DEBT=1
  mkdir -p "$REPO/docs/plans/em"; echo l > "$REPO/docs/plans/em/log.md"
  _tk_run task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/em/log.md")"
  assert_exit 0 log-reset-exit
  assert_state MODE UNSET log-reset-mode
  assert_state SPEC 0 log-reset-spec                   # 잔존 SPEC=1 을 타고 긴급 확인 우회 불가
  assert_state DEBT 1 log-reset-debt-kept              # 빚은 리셋되지 않는다
  # U5(설계 4.2): 긴급 경로 안내는 stdout JSON 의 additionalContext 에(stderr 는 모델에게 안 보인다)
  _tk_ctx_assert log-reset-emergency-guide
  _tk_ctx_has '긴급' log-reset-emergency-guide-word
}

test_tm_08() { # [v4] 같은 작업 폴더 내 log.md 추가(정상 경로: spec 다음 log) → 재리셋 안 함
  write_state auto
  mkdir -p "$REPO/docs/plans/mp"; echo m > "$REPO/docs/plans/mp/requirement-spec.md"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/mp/requirement-spec.md")"
  sed -i 's/^MODE=.*/MODE=auto/; s/^SPEC=.*/SPEC=1/' "$STATE"   # 사용자가 합의·모드 재기록
  echo l > "$REPO/docs/plans/mp/log.md"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/mp/log.md")"
  assert_state MODE auto same-folder-no-rereset
  assert_state SPEC 1 same-folder-spec-kept
}

test_tm_09() { # [v4] 구 진입점(master-plan.md·task.md)은 더 이상 트리거가 아니다 (v4 문서 구조 폐지)
  write_state auto
  mkdir -p "$REPO/docs/plans/old"
  echo m > "$REPO/docs/plans/old/master-plan.md"; echo t > "$REPO/docs/plans/old/task.md"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/old/master-plan.md")"
  assert_state MODE auto old-masterplan-no-reset
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/old/task.md")"
  assert_state MODE auto old-taskmd-no-reset
}

test_tm_06() { # [v4 · U5 4.2 · 7.1 "등록 안내가 모델에게 보임"] 안내 = stdout JSON additionalContext(정상 경로 spec-approved→auto/lazy + 긴급 emergency), stderr 에는 안내 없음, 구 모드명 부재
  write_state auto
  mkdir -p "$REPO/docs/plans/z"; echo t > "$REPO/docs/plans/z/requirement-spec.md"
  _tk_run task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/z/requirement-spec.md")"
  assert_exit 0 tm-guide-exit
  _tk_ctx_assert tm-guide-json
  _tk_ctx_has 'spec-approved' tm-guide-spec
  _tk_ctx_has 'auto' tm-choice-auto
  _tk_ctx_has 'lazy' tm-choice-lazy
  _tk_ctx_has 'emergency' tm-guide-emergency
  if printf '%s' "$TK_CTX" | grep -qE 'pair|refactor|fast|auto-implements|lazy-write|WRITE_PHASE'; then fail tm-no-old-mode; fi
  # 7.8 그린 위장 주의: 같은 글을 stderr 에도 두면 안내가 모델에게 안 보여도 통과한다 — stderr 에는 안내가 없어야 한다
  assert_stderr_no_match 'spec-approved|emergency' tm-guide-not-in-stderr
}

test_tm_05() { # [loop3] task-mode-guard: garbage stdin → rc 0 + 경고
  run_hook task-mode-guard.sh 'not-json {{{'
  assert_exit 0 task-garbage-exit
  assert_stderr_match 'stdin JSON 파싱 실패' task-garbage-warn
}

# ── stdin 파싱 가드 (malformed/빈 stdin → set -e 사망 금지, 비차단 계약대로 경고 1줄 + exit 0)

test_rm_01() { # [loop3] reinject-mode: garbage stdin → rc 0 + 경고
  run_hook reinject-mode.sh 'not-json {{{'
  assert_exit 0 reinject-garbage-exit
  assert_stderr_match 'stdin JSON 파싱 실패' reinject-garbage-warn
}

test_rm_02() { # [loop3+] 비객체 유효 JSON("x"·[]·1) → set -e 사망 금지, rc 0 + 경고 (4훅 대표 2종)
  run_hook reinject-mode.sh '"x"'
  assert_exit 0 reinject-nonobject-exit
  assert_stderr_match 'stdin JSON 파싱 실패' reinject-nonobject-warn
  run_hook gate-guard.sh '[]'
  assert_exit 0 gate-nonobject-exit
  assert_stderr_match 'stdin JSON 파싱 실패' gate-nonobject-warn
}

test_sg_01() { # [loop3] session-mode-guard: garbage stdin → rc 0 + 경고
  run_hook session-mode-guard.sh 'not-json {{{'
  assert_exit 0 session-garbage-exit
  assert_stderr_match 'stdin JSON 파싱 실패' session-garbage-warn
}

test_sg_02() { # [loop3] session-mode-guard: 빈 stdin → rc 0 + 경고 (-z 분기)
  run_hook session-mode-guard.sh ''
  assert_exit 0 session-empty-exit
  assert_stderr_match 'stdin JSON 파싱 실패' session-empty-warn
}

# ── 긴급 빚(DEBT) 재주입 (구 FAST_DEBT 후신 — 크로스-태스크·모드 무관)

test_rm_03() { # [v4] MODE=auto + DEBT=1 → auto 라인 + 빚 1줄 재주입(stdout)
  write_state auto 0 1
  run_hook_stdout reinject-mode.sh "$(json_prompt '계속 진행해줘')"
  assert_exit 0 reinject-debt-exit
  assert_stdout_match 'MODE=auto' reinject-debt-base
  assert_stdout_match '긴급 빚 미해소' reinject-debt-line
  assert_stdout_match '차기 L1 진입 시 빚 우선' reinject-debt-priority
}

test_rm_04() { # [v4] MODE=auto + DEBT=0 → base 라인만, 빚 줄 미표시
  write_state auto 0 0
  run_hook_stdout reinject-mode.sh "$(json_prompt '계속')"
  assert_exit 0 reinject-nodebt-exit
  assert_stdout_match 'MODE=auto' reinject-nodebt-base
  assert_stdout_no_match '긴급 빚 미해소' reinject-nodebt-hidden
}

test_rm_05() { # [v4] MODE=lazy + DEBT=1 → lazy 라인 + 빚 줄 표시 (모드 무관)
  write_state lazy 0 1
  run_hook_stdout reinject-mode.sh "$(json_prompt '계속')"
  assert_exit 0 reinject-lazy-exit
  assert_stdout_match 'MODE=lazy' reinject-lazy-base
  assert_stdout_match '긴급 빚 미해소' reinject-lazy-debt-shown
}

test_rm_06() { # [v4] MODE=UNSET + DEBT=1 → 빚 줄 표시(새 작업 리셋 후에도 안 사라짐 — 크로스-태스크)
  write_state UNSET 0 1 0
  run_hook_stdout reinject-mode.sh "$(json_prompt '계속')"
  assert_exit 0 reinject-unset-exit
  assert_stdout_match '긴급 빚 미해소' reinject-unset-debt-shown
}

test_rm_07() { # [2026-11-14] MODE=lazy → 자기완결·사전 점검 규칙이 재주입 줄에(요약 뒤에도 매 턴 보이게), 여전히 한 줄
  write_state lazy 0 0
  run_hook_stdout reinject-mode.sh "$(json_prompt '계속')"
  assert_exit 0 reinject-lazy-selfcontained-exit
  assert_stdout_match 'MODE=lazy' reinject-lazy-selfcontained-base
  assert_stdout_match '자기완결' reinject-lazy-selfcontained-rule
  assert_stdout_match '파일:줄' reinject-lazy-selfcontained-code
  assert_stdout_match '다시 붙인다' reinject-lazy-selfcontained-repaste
  assert_stdout_match '사전 점검' reinject-lazy-precheck
  # 물리적 줄 수 — $(...) 캡처는 끝 개행을 지우므로 파일로 받아 바이트 그대로 센다(빈 줄 추가도 위반)
  local raw="$SANDBOX/rm07.out"
  printf '%s' "$(json_prompt '계속')" | env HOME="$HOME_DIR" XDG_CONFIG_HOME="$XDG_DIR" bash "$HOOKS_DIR/reinject-mode.sh" > "$raw" 2>/dev/null
  [ "$(wc -l < "$raw")" = "1" ] && [ "$(tail -c1 "$raw" | od -An -c | tr -d ' ')" = '\n' ] \
    || { echo "  [dbg] lines=$(wc -l < "$raw") bytes=$(wc -c < "$raw")"; fail reinject-lazy-single-line; }
}

test_rm_08() { # [2026-11-14] MODE=auto → lazy 전용 자기완결 문구 미표시
  write_state auto 0 0
  run_hook_stdout reinject-mode.sh "$(json_prompt '계속')"
  assert_exit 0 reinject-auto-noselfcontained-exit
  assert_stdout_match 'MODE=auto' reinject-auto-noselfcontained-base
  assert_stdout_no_match '자기완결' reinject-auto-noselfcontained-rule
}

test_rm_09() { # [2026-11-14] MODE=UNSET + DEBT=0 → 출력 없음(이번 변경 전과 동일 — R1 UNSET 불변)
  write_state UNSET 0 0 0
  run_hook_stdout reinject-mode.sh "$(json_prompt '계속')"
  assert_exit 0 reinject-unset-nodebt-exit
  local raw="$SANDBOX/rm09.out"   # 0바이트여야 한다 — $(...) 캡처는 개행만 출력돼도 빈 문자열로 보이므로 파일로 확인
  printf '%s' "$(json_prompt '계속')" | env HOME="$HOME_DIR" XDG_CONFIG_HOME="$XDG_DIR" bash "$HOOKS_DIR/reinject-mode.sh" > "$raw" 2>/dev/null
  [ ! -s "$raw" ] || { echo "  [dbg] bytes=$(wc -c < "$raw")"; fail reinject-unset-nodebt-empty; }
  # 상태파일이 실제로 해석됐는지(조용한 조기 종료로 빈 출력이 된 게 아닌지) — 같은 상태에 DEBT=1이면 빚 줄이 나와야 한다
  write_state UNSET 0 1 0
  run_hook_stdout reinject-mode.sh "$(json_prompt '계속')"
  assert_stdout_match '긴급 빚 미해소' reinject-unset-nodebt-state-resolved
}

# ── set-state.sh CLI (구 set-mode.sh 후신 — 게이트 상태 기록의 유일 경로)

test_st_01() { # [v4] mode auto 기록
  write_state UNSET 0 0 1
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" mode auto "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 0 setstate-mode-exit
  assert_state MODE auto setstate-mode-recorded
}

test_st_02() { # [v4] enum 밖 모드(pair 등 구 모드 포함)는 거부하고 상태 무변경
  write_state UNSET
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" mode pair "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 2 setstate-reject-exit
  assert_state MODE UNSET setstate-unchanged
}

test_st_03() { # [v4 · U11 3.6] spec-approved → SPEC=1 (다른 키 무변경) — 지금 작업(TASK_PATH)이 있을 때(없으면 거부 — test_st_45)
  write_state UNSET 0 0 0
  echo "TASK_PATH=$(_tk_dir st03)" >> "$STATE"
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" spec-approved "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 0 setstate-spec-exit
  assert_state SPEC 1 setstate-spec-recorded
  assert_state MODE UNSET setstate-spec-mode-intact
}

test_st_04() { # [v4] emergency → MODE=auto·SPEC=1·DEBT=1 원자 1회 (선행조건: TASK_PATH 의 log.md 실존)
  write_state UNSET 0 0 0
  mkdir -p "$REPO/docs/plans/em"; echo l > "$REPO/docs/plans/em/log.md"
  echo "TASK_PATH=$REPO/docs/plans/em" >> "$STATE"
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" emergency "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 0 setstate-em-exit
  assert_state MODE auto setstate-em-mode
  assert_state SPEC 1 setstate-em-spec
  assert_state DEBT 1 setstate-em-debt
  assert_single_line MODE setstate-em-mode-single
  assert_single_line SPEC setstate-em-spec-single
  assert_single_line DEBT setstate-em-debt-single
}

test_st_05() { # [v4] debt-clear → DEBT=0 / gate-pass → PENDING_GATE=0
  write_state lazy 1 1
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" debt-clear "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 0 setstate-debtclear-exit
  assert_state DEBT 0 setstate-debtclear
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" gate-pass "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 0 setstate-gatepass-exit
  assert_state PENDING_GATE 0 setstate-gatepass
}

test_st_07() { # [v4 선행조건] SPEC=0 에서 mode 기록 → 거부 + 상태 무변경 (구현 리뷰 codex#3)
  write_state UNSET 0 0 0
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" mode auto "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 2 setstate-mode-no-spec-reject
  assert_state MODE UNSET setstate-mode-no-spec-unchanged
}

test_st_08() { # [v4 선행조건] log.md 없는 emergency → 거부 + 상태 무변경 (문서 없는 긴급 진입 차단)
  write_state UNSET 0 0 0                              # TASK_PATH 없음
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" emergency "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 2 setstate-em-no-log-reject
  assert_state SPEC 0 setstate-em-no-log-unchanged
  assert_state DEBT 0 setstate-em-no-log-debt-unchanged
}

test_st_09() { # [post-fix I3] 손상 상태 → 격리·재생성 직후 기록 거부(직전 합의 신뢰 불가)
  printf 'garbage state\n' > "$STATE"
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" spec-approved "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 2 setstate-quarantined-reject
  ls -d "$STATE".corrupt-* >/dev/null 2>&1 || fail setstate-quarantined-happened
  assert_state SPEC 0 setstate-quarantined-not-recorded
}

test_tm_12() { # [post-fix I2] 상태 검증 실패(lock 점유)에도 reset-pending marker 를 남긴다
  write_state auto
  mkdir -p "$REPO/docs/plans/lk"; echo t > "$REPO/docs/plans/lk/requirement-spec.md"
  exec 8>>"$STATE.lock"; flock -x 8
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/lk/requirement-spec.md")"
  flock -u 8 2>/dev/null || true; exec 8>&-
  assert_exit 0 tm-lock-exit
  [ -e "$STATE.reset-pending" ] || fail tm-lock-marker-created
  [ -s "$STATE.reset-pending" ] || fail tm-lock-marker-nonempty        # loop3 I2-a: 빈 marker 금지(새 작업 폴더 포함)
  grep -q "docs/plans/lk" "$STATE.reset-pending" || fail tm-lock-marker-content
  assert_stderr_match 'reset-pending' tm-lock-marker-msg
}

test_st_10() { # [loop3 I2 연계] reset-pending 존재 시 set-state 가 먼저 인계 — stale TASK_PATH 로 emergency 통과 금지
  write_state auto 0 0                                  # 직전 작업: SPEC=1·auto
  mkdir -p "$REPO/docs/plans/oldt"; echo l > "$REPO/docs/plans/oldt/log.md"
  echo "TASK_PATH=$REPO/docs/plans/oldt" >> "$STATE"     # stale TASK_PATH(구 작업, log 있음)
  mkdir -p "$REPO/docs/plans/newt"                       # 새 작업 폴더 — log.md 아직 없음
  printf '%s\n' "$REPO/docs/plans/newt" > "$STATE.reset-pending"
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" emergency "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 2 setstate-handoff-em-reject               # 인계 후 새 폴더 기준 log 부재 → 거부 (stale log 로 통과 금지)
  assert_state TASK_PATH "$REPO/docs/plans/newt" setstate-handoff-taskpath
  assert_state SPEC 0 setstate-handoff-spec-reset
  [ ! -e "$STATE.reset-pending" ] || fail setstate-handoff-marker-cleared
  # U6(설계 3.2 · 7.8 "뜻이 바뀌는 것"): 인계는 등록 — 앞 작업 oldt 의 합의(SPEC=1·auto·PENDING 0)는 보관 줄로 남는다
  grep -qxF "PARKED=1 auto 0 $REPO/docs/plans/oldt" "$STATE" || { echo "  [dbg] state=$(tr '\n' '|' < "$STATE")"; fail setstate-handoff-prev-parked; }
  # 새 폴더에 log.md 를 만들면(정당 경로) emergency 성공
  echo l > "$REPO/docs/plans/newt/log.md"
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" emergency "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 0 setstate-handoff-em-after-log
  assert_state DEBT 1 setstate-handoff-em-debt
}

test_st_06() { # [v4] 미지 명령 → 거부(usage)
  write_state UNSET
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" bogus "$STATE" >/dev/null 2>&1; HOOK_EXIT=$?; set -e
  assert_exit 2 setstate-badcmd-reject
}

# ═══ U6 · 설계 docs/plans/2026-12-18/record-keeping/design.md 3.2 (F4 · A6) — set-state 의 reset-pending 인계 ═══════════
#   set-state 차례 = 상태 검증(격리 직후면 기록 거부) → 인계 → 명령. 인계 규칙은 gate-guard 와 같다(gate-guard.sh test_gt_70~78).
#   명령은 debt-clear(DEBT 만 바꾼다 — 인계 결과의 MODE·SPEC·TASK_PATH·보관 줄을 그대로 볼 수 있다).
_st_rp_dir() { local d="$REPO/docs/plans/2026-12-18/$1"; mkdir -p "$d"; printf 'l\n' > "$d/log.md"; (cd "$d" && pwd -P); }
_st_rp_base() { # → ST_A ST_C ST_N — auto · SPEC=1 · DEBT=1 · TASK_PATH=a · 보관 줄 c
  ST_A=$(_st_rp_dir a); ST_C=$(_st_rp_dir c); ST_N=$(_st_rp_dir n)
  write_state auto 0 1 1
  printf 'TASK_PATH=%s\nPARKED=1 lazy 0 %s\n' "$ST_A" "$ST_C" >> "$STATE"
}
_st_run() { # <set-state 인자...> → HOOK_EXIT · HOOK_STDERR(stdout+stderr)
  set +e; HOOK_STDERR=$(env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" "$@" 2>&1); HOOK_EXIT=$?; set -e
}
_st_has_line() { grep -qxF -- "$1" "$STATE" || { echo "  [dbg] 줄 없음: $1 | state=$(tr '\n\r' '|~' < "$STATE" | head -c 400)"; fail "$2"; }; }
_st_parked_n() { grep -c '^PARKED=' "$STATE" 2>/dev/null || true; }

test_st_11() { # [U6 · 3.2] set-state: 한 줄 절대 경로 표지 → 등록(TASK_PATH=n·UNSET, a 는 PARKED=1 auto 0 a), 표지 삭제, 명령(debt-clear) 반영
  _st_rp_base
  printf '%s\n' "$ST_N" > "$STATE.reset-pending"
  _st_run debt-clear "$STATE"
  assert_exit 0 st-rp-one-exit
  assert_state TASK_PATH "$ST_N" st-rp-one-taskpath
  assert_state MODE UNSET st-rp-one-mode
  assert_state SPEC 0 st-rp-one-spec
  assert_state DEBT 0 st-rp-one-cmd-applied
  _st_has_line "PARKED=1 auto 0 $ST_A" st-rp-one-prev-parked
  _st_has_line "PARKED=1 lazy 0 $ST_C" st-rp-one-old-parked-kept
  [ "$(_st_parked_n)" = "2" ] || fail st-rp-one-parked-count
  [ ! -e "$STATE.reset-pending" ] || fail st-rp-one-marker-cleared
}

test_st_12() { # [U6 · F4 · 7.2] set-state: 두 줄 표지 → 첫 줄을 등록하지 않고 지금 작업만 리셋(TASK_PATH 그대로 · 보관 늘지 않음)
  _st_rp_base
  printf '%s\nPARKED=1 auto 0 %s\n' "$ST_N" "$ST_N" > "$STATE.reset-pending"
  _st_run debt-clear "$STATE"
  assert_exit 0 st-rp-multi-exit
  assert_state TASK_PATH "$ST_A" st-rp-multi-taskpath-kept
  assert_state MODE UNSET st-rp-multi-mode
  assert_state SPEC 0 st-rp-multi-spec
  [ "$(_st_parked_n)" = "1" ] || fail st-rp-multi-no-new-parked
  assert_file_not_contains "$STATE" "$ST_N" st-rp-multi-no-first-line
  [ ! -e "$STATE.reset-pending" ] || fail st-rp-multi-marker-cleared
}

test_st_13() { # [U6 · F4] set-state: 빈 표지 → 지금 작업만 리셋(TASK_PATH 그대로 · 보관 없음), 표지 삭제
  _st_rp_base
  : > "$STATE.reset-pending"
  _st_run debt-clear "$STATE"
  assert_exit 0 st-rp-empty-exit
  assert_state TASK_PATH "$ST_A" st-rp-empty-taskpath-kept
  assert_state MODE UNSET st-rp-empty-mode
  assert_state SPEC 0 st-rp-empty-spec
  [ "$(_st_parked_n)" = "1" ] || fail st-rp-empty-no-new-parked
  [ ! -e "$STATE.reset-pending" ] || fail st-rp-empty-marker-cleared
}

test_st_14() { # [U6 · A6 차례] set-state: SCHEMA=4 파일 + 표지 → 첫 호출은 격리 직후라 거부(exit 2, 표지 남음), 다음 호출이 새 SCHEMA=5 파일 위에 등록(보관 없음)
  local a n; a=$(_st_rp_dir a); n=$(_st_rp_dir n)
  printf 'SCHEMA=4\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=1\nTASK_PATH=%s\n' "$a" > "$STATE"
  printf '%s\n' "$n" > "$STATE.reset-pending"
  _st_run debt-clear "$STATE"
  assert_exit 2 st-rp-a6-first-reject
  [ "$(find "$STATE_DIR" -maxdepth 1 -name "$SID.corrupt-*" | wc -l | tr -d ' ')" = "1" ] || fail st-rp-a6-one-quarantine
  [ -e "$STATE.reset-pending" ] || fail st-rp-a6-marker-kept-after-reject
  _st_run debt-clear "$STATE"
  assert_exit 0 st-rp-a6-second-exit
  assert_state SCHEMA 5 st-rp-a6-schema
  assert_state TASK_PATH "$n" st-rp-a6-taskpath
  assert_state SPEC 0 st-rp-a6-spec
  assert_state MODE UNSET st-rp-a6-mode
  [ "$(_st_parked_n)" = "0" ] || fail st-rp-a6-no-parked
  [ ! -e "$STATE.reset-pending" ] || fail st-rp-a6-marker-cleared
}

test_st_15() { # [U6 · 3.2 rc 11] set-state: 표지 = 보관된 작업 c → 무변경(합의 a 그대로 — 자동 전환 없음), 표지 삭제
  _st_rp_base
  printf '%s\n' "$ST_C" > "$STATE.reset-pending"
  _st_run debt-clear "$STATE"
  assert_exit 0 st-rp-parked-exit
  assert_state TASK_PATH "$ST_A" st-rp-parked-taskpath
  assert_state SPEC 1 st-rp-parked-spec-kept
  assert_state MODE auto st-rp-parked-mode-kept
  _st_has_line "PARKED=1 lazy 0 $ST_C" st-rp-parked-line-kept
  [ "$(_st_parked_n)" = "1" ] || fail st-rp-parked-count
  [ ! -e "$STATE.reset-pending" ] || fail st-rp-parked-marker-cleared
}

# ═══ 작업마다 게이트 상태 — U5 · U7 · U11 · U12 · U15 (설계 docs/plans/2026-12-18/record-keeping/design.md 개정 3.1) ═══════
#   U5 = task-mode-guard 등록 분기(3.1 · 4.2) · U7 = task-switch(2.4 · 3.3) · U11 = task-close · spec-approved 거부(3.4 · 3.6)
#   U12 = tasks(3.5) · 재주입 [작업] 줄(4.6 · 5) · U15 = 마무리 장면(7.1 · 7.3 · 7.7 · 명세 5절).
#   훅은 실제 입력 JSON 으로 차례대로 돌린다(task-mode-guard PostToolUse Write → set-state → gate-guard PreToolUse Write).
#   set-state 의 task-switch 는 직접 실행한다(승인 창은 gate-guard 몫 — gate-guard.sh test_gt_80~87).
#   폴더가 있어야 하는 시험은 샌드박스에 실제 …/docs/plans/<날짜>/<이름>/log.md 를 만든다(F6 — 없는 경로라서 실패하는 그린 위장 막기).
_tk_dir() { # <이름> [날짜 — 기본 2026-12-18] → stdout: 실재 작업 폴더(canonical — pwd -P) · log.md 를 만든다
  local d="$REPO/docs/plans/${2:-2026-12-18}/$1"
  mkdir -p "$d"; printf 'l\n' > "$d/log.md"
  (cd "$d" && pwd -P)
}
_tk_run() { # <hook 파일명> <json> → HOOK_EXIT · HOOK_STDOUT · HOOK_STDERR (stdout 과 stderr 를 따로)
  local ef="$SANDBOX/.tk-run-err"
  set +e
  HOOK_STDOUT=$(printf '%s' "$2" | env HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    XDG_CONFIG_HOME="$XDG_DIR" bash "$HOOKS_DIR/$1" 2>"$ef")
  HOOK_EXIT=$?
  set -e
  HOOK_STDERR=$(cat "$ef" 2>/dev/null || true)
}
_tk_write() { _tk_run task-mode-guard.sh "$(json_file PostToolUse Write "$1/${2:-log.md}")"; }   # <폴더> [진입점 파일 — 기본 log.md]
_tk_l1() { mkdir -p "$REPO/src"; _tk_run gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"; }        # 메인 L1 쓰기 Pre
_tk_l1_post() { mkdir -p "$REPO/src"; _tk_run gate-guard.sh "$(json_file PostToolUse Write "$REPO/src/a.c")"; } # 메인 L1 쓰기 Post
_tk_ss() { # <set-state 인자...> → HOOK_EXIT · TK_OUT(stdout) · TK_ERR(stderr) · HOOK_STDERR(둘을 이은 것 — 문구 검사·dbg 용)
  local ef="$SANDBOX/.tk-ss-err"
  set +e
  TK_OUT=$(env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" "$@" 2>"$ef")
  HOOK_EXIT=$?
  set -e
  TK_ERR=$(cat "$ef" 2>/dev/null || true)
  HOOK_STDERR="$TK_OUT"$'\n'"$TK_ERR"
}
_tk_ss_in() { # <cwd> <set-state 인자...> — 그 cwd 에서 실행(상대 경로 인자 · 상태 파일 자동 선택 시험)
  local here="$PWD" d="$1"; shift
  cd "$d"; _tk_ss "$@"; cd "$here"
}
_tk_dbg() { echo "  [dbg] exit=$HOOK_EXIT out=$(printf '%s' "$HOOK_STDERR" | tr '\n' '~' | head -c 300) state=$(tr '\n\t' '|^' < "$STATE" 2>/dev/null | head -c 400)"; }
_tk_exit() { [ "$HOOK_EXIT" = "$1" ] || { _tk_dbg; fail "$2"; }; }                                       # <want> <assert-id>
_tk_out_has() { printf '%s' "$HOOK_STDERR" | grep -qF -- "$1" || { _tk_dbg; echo "  [dbg] want=$1"; fail "$2"; }; }   # <고정 문자열> <id>
_tk_stdout_has() { printf '%s' "$TK_OUT" | grep -qF -- "$1" || { _tk_dbg; echo "  [dbg] want-in-stdout=$1"; fail "$2"; }; }
_tk_stdout_lacks() { if printf '%s' "$TK_OUT" | grep -qF -- "$1"; then _tk_dbg; fail "$2"; fi; }
_tk_seed() { write_state UNSET 0 "${1:-0}" 0; }                       # [DEBT] — 지금 작업 없음(TASK_PATH 줄 없음) · UNSET · SPEC=0
_tk_agree() { # <auto|lazy> <assert-prefix> — 지금 작업에 사용자 합의를 기록(spec-approved → mode). 실패는 그 자리에서 실패.
  _tk_ss spec-approved "$STATE"; _tk_exit 0 "$2-spec-approved"
  _tk_ss mode "$1" "$STATE"; _tk_exit 0 "$2-mode"
}
_tk_snap() { cp "$STATE" "$SANDBOX/tk-before"; }
_tk_same() { cmp -s "$SANDBOX/tk-before" "$STATE" || { _tk_dbg; echo "  [dbg] before=$(tr '\n\t' '|^' < "$SANDBOX/tk-before" | head -c 300)"; fail "$1"; }; }   # <assert-id>
_tk_no_taskpath() { if grep -q '^TASK_PATH=' "$STATE"; then _tk_dbg; fail "$1"; fi; }
_tk_ctx_assert() { # <assert-id> — stdout 이 정확히 JSON 하나 {hookSpecificOutput:{hookEventName:"PostToolUse", additionalContext:비지 않은 글}} → TK_CTX
  printf '%s' "$HOOK_STDOUT" | jq -se 'length == 1 and (.[0] | type == "object")
      and .[0].hookSpecificOutput.hookEventName == "PostToolUse"
      and (.[0].hookSpecificOutput.additionalContext | type == "string" and length > 0)' >/dev/null 2>&1 \
    || { echo "  [dbg] stdout=$(printf '%s' "$HOOK_STDOUT" | head -c 240) stderr=$(printf '%s' "$HOOK_STDERR" | head -c 200)"; fail "$1-json"; }
  TK_CTX=$(printf '%s' "$HOOK_STDOUT" | jq -sr '.[0].hookSpecificOutput.additionalContext')
}
_tk_ctx_has() { printf '%s' "$TK_CTX" | grep -qF -- "$1" || { echo "  [dbg] ctx=$(printf '%s' "$TK_CTX" | head -c 400) want=$1"; fail "$2"; }; }
_tk_ctx_lacks() { if printf '%s' "$TK_CTX" | grep -qF -- "$1"; then echo "  [dbg] ctx=$(printf '%s' "$TK_CTX" | head -c 400)"; fail "$2"; fi; }
_tk_reqcheck_has() { grep -qxF -- "$1" "$STATE_DIR/$SID.req-check-paths" 2>/dev/null || { echo "  [dbg] req-check-paths=$(tr '\n' '|' < "$STATE_DIR/$SID.req-check-paths" 2>/dev/null)"; fail "$2"; }; }
_tk_reqcheck_lacks() { if grep -qxF -- "$1" "$STATE_DIR/$SID.req-check-paths" 2>/dev/null; then fail "$2"; fi; }
_tk_reinject() { # → HOOK_EXIT · TK_RI(stdout — 바이트 그대로는 $SANDBOX/tk-ri.out) · TK_WORK([작업] 줄들)
  set +e
  printf '%s' "$(json_prompt '계속')" | env HOME="$HOME_DIR" XDG_CONFIG_HOME="$XDG_DIR" bash "$HOOKS_DIR/reinject-mode.sh" > "$SANDBOX/tk-ri.out" 2>/dev/null
  HOOK_EXIT=$?
  set -e
  TK_RI=$(cat "$SANDBOX/tk-ri.out")
  TK_WORK=$(grep '^\[작업\] ' "$SANDBOX/tk-ri.out" || true)
}
_tk_work_one() { # <assert-id> — [작업] 줄이 정확히 하나
  [ -n "$TK_WORK" ] && [ "$(printf '%s\n' "$TK_WORK" | wc -l | tr -d ' ')" = "1" ] \
    || { echo "  [dbg] reinject=$(printf '%s' "$TK_RI" | tr '\n' '~' | head -c 400)"; fail "$1"; }
}
_tk_work_has() { printf '%s' "$TK_WORK" | grep -qF -- "$1" || { echo "  [dbg] work=$TK_WORK want=$1"; fail "$2"; }; }
_tk_work_lacks() { if printf '%s' "$TK_WORK" | grep -qF -- "$1"; then echo "  [dbg] work=$TK_WORK"; fail "$2"; fi; }
_tk_label() { local p="$1"; printf '%s/%s' "$(basename -- "$(dirname -- "$p")")" "$(basename -- "$p")"; }   # <…/docs/plans/YYYY-MM-DD/이름> → YYYY-MM-DD/이름(설계 2.4 state_task_label)

# ── U5 · task-mode-guard 등록 분기 (설계 3.1 · 4.2 · 7.1) ──────────────────────────────────────────────────────

test_tm_20() { # [U5 · 3.1 rc 11 · 7.1 R2] 보관된 작업 폴더에 Write(log · spec 둘 다) → 상태 바이트 그대로(자동 전환 없음) + 안내 JSON 에 task-switch · 지금 작업 이름
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed; _tk_write "$a"; _tk_agree auto tm20; _tk_write "$b"
  _st_has_line "PARKED=1 auto 0 $a" tm20-setup-a-parked
  _tk_snap
  _tk_write "$a"
  _tk_exit 0 tm20-log-exit
  _tk_same tm20-log-state-bytes
  _tk_ctx_assert tm20-log
  _tk_ctx_has 'task-switch' tm20-log-ctx-switch
  _tk_ctx_has "$(_tk_label "$b")" tm20-log-ctx-current-name
  printf 's\n' > "$a/requirement-spec.md"
  _tk_write "$a" requirement-spec.md
  _tk_exit 0 tm20-spec-exit
  _tk_same tm20-spec-state-bytes
  _tk_ctx_assert tm20-spec
  _tk_ctx_has 'task-switch' tm20-spec-ctx-switch
}

test_tm_21() { # [U5 · 4.2 rc 0 안내] 새 폴더 등록 안내 JSON 에 새 작업 · 앞 작업의 짧은 이름(YYYY-MM-DD/이름)과 task-switch, stderr 에는 안내 없음
  local a b; a=$(_tk_dir alpha); b=$(_tk_dir beta)
  _tk_seed; _tk_write "$a"; _tk_agree auto tm21
  _tk_write "$b"
  _tk_exit 0 tm21-exit
  _tk_ctx_assert tm21
  _tk_ctx_has '2026-12-18/beta' tm21-ctx-new-name
  _tk_ctx_has '2026-12-18/alpha' tm21-ctx-prev-name
  _tk_ctx_has 'task-switch' tm21-ctx-switch
  _tk_ctx_has 'spec-approved' tm21-ctx-spec
  if printf '%s' "$HOOK_STDERR" | grep -qE 'spec-approved|task-switch'; then echo "  [dbg] stderr=$HOOK_STDERR"; fail tm21-no-guide-in-stderr; fi
}

test_tm_22() { # [U5 · 4.2 · 6 (i)] 등록 때 세션 사이드카 <sid>.decisions 가 비어 있지 않으면 안내에 "옮겨지지 않은 질문·답" — 없거나 0바이트면 그 문장 없음(대조군)
  local a b c d; a=$(_tk_dir a); b=$(_tk_dir b); c=$(_tk_dir c); d=$(_tk_dir d)
  _tk_seed; _tk_write "$a"
  _tk_write "$b"                                                     # 사이드카 없음
  _tk_ctx_assert tm22-none; _tk_ctx_lacks '옮겨지지 않은 질문' tm22-none-no-line
  : > "$STATE_DIR/$SID.decisions"
  _tk_write "$c"                                                     # 0바이트
  _tk_ctx_assert tm22-empty; _tk_ctx_lacks '옮겨지지 않은 질문' tm22-empty-no-line
  printf '## 2026-12-18 10:00:00 (toolu_x)\n\n### 공개\n- 질문: q?\n- 답: A안\n' > "$STATE_DIR/$SID.decisions"
  cp "$STATE_DIR/$SID.decisions" "$SANDBOX/dec-before"
  _tk_write "$d"
  _tk_exit 0 tm22-block-exit
  _tk_ctx_assert tm22-block; _tk_ctx_has '옮겨지지 않은 질문' tm22-block-line
  cmp -s "$SANDBOX/dec-before" "$STATE_DIR/$SID.decisions" || fail tm22-sidecar-bytes-kept   # 알리기만 — 옮기거나 지우지 않는다
  assert_state TASK_PATH "$d" tm22-registered                                                  # 거부하지 않는다(지적 6)
}

test_tm_23() { # [U5 · 3.1 · 6 (f)] 심볼릭 링크 경로로 지금 작업(rc 10)·보관된 작업(rc 11)에 Write → 둘 다 상태 바이트 그대로 · 보관 줄 늘지 않음, rc 10 은 출력 없음
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  ln -s "$a" "$REPO/docs/plans/2026-12-18/link-a"; ln -s "$b" "$REPO/docs/plans/2026-12-18/link-b"
  _tk_seed; _tk_write "$a"; _tk_agree auto tm23; _tk_write "$b"
  _tk_snap
  _tk_write "$REPO/docs/plans/2026-12-18/link-b"                     # = 지금 작업 b
  _tk_exit 0 tm23-current-exit; _tk_same tm23-current-bytes
  [ -z "$HOOK_STDOUT" ] || { echo "  [dbg] stdout=$HOOK_STDOUT"; fail tm23-current-no-output; }
  _tk_write "$REPO/docs/plans/2026-12-18/link-a"                     # = 보관된 a
  _tk_exit 0 tm23-parked-exit; _tk_same tm23-parked-bytes
  [ "$(_st_parked_n)" = "1" ] || fail tm23-parked-count
}

test_tm_24() { # [U5 · 3.1 대조군] 같은 Write 라도 워커(agent_id)면 등록하지 않는다 — 상태 · 보관 줄 바이트 그대로, 안내 없음
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed; _tk_write "$a"; _tk_agree auto tm24
  _tk_snap
  _tk_run task-mode-guard.sh "$(json_file PostToolUse Write "$b/log.md" | jq -c '. + {agent_id:"w1", agent_type:"general-purpose"}')"
  _tk_exit 0 tm24-exit
  _tk_same tm24-state-bytes
  [ -z "$HOOK_STDOUT" ] || fail tm24-no-output
}

# ── U7 · task-switch (설계 2.4 · 3.3 · 7.1) ──────────────────────────────────────────────────────────────────
#   바탕(_tk_base): a 등록·합의(auto) → b 등록 → c 등록(지금 작업 c · UNSET). 보관: a(1 auto 0) · b(0 UNSET 0).
_tk_base() { # → TK_A TK_B TK_C
  TK_A=$(_tk_dir a); TK_B=$(_tk_dir b); TK_C=$(_tk_dir c)
  _tk_seed; _tk_write "$TK_A"; _tk_agree auto tk-base; _tk_write "$TK_B"; _tk_write "$TK_C"
  _st_has_line "PARKED=1 auto 0 $TK_A" tk-base-a-parked
  assert_state TASK_PATH "$TK_C" tk-base-current-c
}

test_st_20() { # [U7 · 3.3 실패 · 7.1 R5] 인자 없음 · 없는 디렉토리 · log/spec 없는 디렉토리 · 개행·CR 든 경로 → exit 2 · 상태 바이트 그대로, 등록 안 된 폴더면 등록된 작업 목록(전체 경로)
  _tk_base; _tk_snap
  _tk_ss task-switch
  _tk_exit 2 st20-noarg-exit; _tk_same st20-noarg-bytes
  _tk_ss task-switch "$REPO/docs/plans/2026-12-18/nothere" "$STATE"
  _tk_exit 2 st20-missing-exit; _tk_same st20-missing-bytes
  _tk_out_has "$TK_A" st20-missing-lists-registered
  mkdir -p "$REPO/docs/plans/2026-12-18/bare"
  _tk_ss task-switch "$REPO/docs/plans/2026-12-18/bare" "$STATE"
  _tk_exit 2 st20-bare-exit; _tk_same st20-bare-bytes
  _tk_ss task-switch "$TK_A"$'\n'"PARKED=1 auto 0 $TK_B" "$STATE"
  _tk_exit 2 st20-newline-exit; _tk_same st20-newline-bytes
  _tk_ss task-switch "$TK_A"$'\r' "$STATE"
  _tk_exit 2 st20-cr-exit; _tk_same st20-cr-bytes
  _tk_ss task-switch "$TK_A" "$STATE"                                  # 대조군: 등록된 a 는 바뀐다
  _tk_exit 0 st20-control-exit
  assert_state TASK_PATH "$TK_A" st20-control-switched
}

test_st_21() { # [U7 · A9 · 7.1] 등록 안 된 실재 폴더라도 docs/plans/ 아래가 아니면(…/notes/x) · docs/plans 자체면 exit 2 · 상태 바이트 그대로
  _tk_base; _tk_snap
  mkdir -p "$REPO/notes/x"; printf 'l\n' > "$REPO/notes/x/log.md"
  printf 'l\n' > "$REPO/docs/plans/log.md"
  _tk_ss task-switch "$REPO/notes/x" "$STATE"
  _tk_exit 2 st21-outside-exit; _tk_same st21-outside-bytes
  _tk_ss task-switch "$REPO/docs/plans" "$STATE"
  _tk_exit 2 st21-plans-root-exit; _tk_same st21-plans-root-bytes
}

test_st_22() { # [U7 · F8 · 7.1] 등록 안 된 실재 폴더 docs/plans/d/x(log.md) → exit 0 · 지금 작업 x(UNSET·SPEC=0), 앞 작업 보관, 요구 대조 사이드카에 x, L1 차단 / spec 만 있는 폴더도 등록
  _tk_base
  local x y; mkdir -p "$REPO/docs/plans/d/x" "$REPO/docs/plans/d/y"
  printf 'l\n' > "$REPO/docs/plans/d/x/log.md"; printf 's\n' > "$REPO/docs/plans/d/y/requirement-spec.md"
  x=$(cd "$REPO/docs/plans/d/x" && pwd -P); y=$(cd "$REPO/docs/plans/d/y" && pwd -P)
  _tk_ss task-switch "$x" "$STATE"
  _tk_exit 0 st22-exit
  assert_state TASK_PATH "$x" st22-taskpath
  assert_state SPEC 0 st22-spec0
  assert_state MODE UNSET st22-unset
  assert_state PENDING_GATE 0 st22-pending0
  _st_has_line "PARKED=0 UNSET 0 $TK_C" st22-prev-parked
  _st_has_line "PARKED=1 auto 0 $TK_A" st22-a-kept
  _tk_reqcheck_has "$x" st22-reqcheck-sidecar
  _tk_stdout_has "$x" st22-success-output-path
  _tk_l1; _tk_exit 2 st22-l1-blocked
  _tk_ss task-switch "$y" "$STATE"
  _tk_exit 0 st22-spec-only-exit
  assert_state TASK_PATH "$y" st22-spec-only-taskpath
  assert_state SPEC 0 st22-spec-only-spec0
}

test_st_23() { # [U7 · 2.4 rc 3 · 10.1 4] 이해 게이트 대기(lazy · PENDING_GATE=1) 중이면 등록된 작업으로도 전환 거부 → exit 2(gate-pass 안내) · 바이트 그대로
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed; _tk_write "$a"; _tk_agree auto st23; _tk_write "$b"; _tk_agree lazy st23b
  _tk_l1_post; assert_state PENDING_GATE 1 st23-setup-pending
  _tk_snap
  _tk_ss task-switch "$a" "$STATE"
  _tk_exit 2 st23-exit
  _tk_same st23-bytes
  _tk_out_has 'gate-pass' st23-gate-pass-hint
  _tk_ss gate-pass "$STATE"                                           # 대조군: 게이트를 통과하면 바뀐다
  _tk_ss task-switch "$a" "$STATE"
  _tk_exit 0 st23-after-gate-pass-exit
  assert_state TASK_PATH "$a" st23-after-gate-pass-switched
}

test_st_24() { # [U7 · 지적 2 · 3.3] 이해 게이트 대기 중이면 등록 안 된 실재 폴더 z 도 등록하지 않는다 → exit 2 · 바이트 그대로 · 요구 대조 사이드카에 z 없음
  local a z; a=$(_tk_dir a); z=$(_tk_dir z)
  _tk_seed; _tk_write "$a"; _tk_agree lazy st24
  _tk_l1_post; assert_state PENDING_GATE 1 st24-setup-pending
  _tk_snap
  _tk_ss task-switch "$z" "$STATE"
  _tk_exit 2 st24-exit
  _tk_same st24-bytes
  _tk_reqcheck_lacks "$z" st24-no-reqcheck-line
}

test_st_25() { # [U7 · 지적 6 · 7.1 사이드카 알림] <sid>.decisions 에 블록이 있으면 전환 성공 출력(stdout)에 "옮겨지지 않은 질문·답" 줄 · 사이드카 바이트 그대로 / 없거나 0바이트면 그 줄 없음
  _tk_base
  _tk_ss task-switch "$TK_B" "$STATE"                                  # 사이드카 없음
  _tk_exit 0 st25-none-exit; _tk_stdout_lacks '옮겨지지 않은 질문' st25-none-no-line
  : > "$STATE_DIR/$SID.decisions"
  _tk_ss task-switch "$TK_C" "$STATE"                                  # 0바이트
  _tk_exit 0 st25-empty-exit; _tk_stdout_lacks '옮겨지지 않은 질문' st25-empty-no-line
  printf '## 2026-12-18 10:00:00 (toolu_x)\n\n### 공개\n- 질문: q?\n- 답: A안\n' > "$STATE_DIR/$SID.decisions"
  cp "$STATE_DIR/$SID.decisions" "$SANDBOX/dec-before"
  _tk_ss task-switch "$TK_A" "$STATE"
  _tk_exit 0 st25-block-exit
  assert_state TASK_PATH "$TK_A" st25-block-switched
  _tk_stdout_has '옮겨지지 않은 질문' st25-block-line
  cmp -s "$SANDBOX/dec-before" "$STATE_DIR/$SID.decisions" || fail st25-sidecar-bytes-kept
}

test_st_26() { # [U7 · 2.4 rc 10 · 3.3] 이미 지금 작업이면 exit 0 + "이미 지금 작업" · 상태 바이트 그대로
  _tk_base; _tk_snap
  _tk_ss task-switch "$TK_C" "$STATE"
  _tk_exit 0 st26-exit
  _tk_same st26-bytes
  _tk_out_has '이미 지금 작업' st26-msg
}

test_st_27() { # [U7 · 3.3 · 4.3 인자 풀기 · 7.1 경로 차이] cwd 기준 상대 경로 · .. · 끝 / 인자 → canonical 로 풀려 전환, 상태 파일 인자를 빼면 자동 선택(첫 인자 = 폴더)
  _tk_base
  _tk_ss_in "$REPO" task-switch docs/plans/2026-12-18/a
  _tk_exit 0 st27-relative-noarg-exit
  assert_state TASK_PATH "$TK_A" st27-relative-switched
  _tk_ss_in "$REPO/docs" task-switch "../docs/plans/2026-12-18/b/" "$STATE"
  _tk_exit 0 st27-dotdot-slash-exit
  assert_state TASK_PATH "$TK_B" st27-dotdot-slash-switched
}

test_st_28() { # [U7 · 3.3 순서 · 3.2] 검증 → reset-pending 인계 → 전환: 표지(n)가 있으면 먼저 n 을 등록한 뒤 a 로 바꾼다 — 표지 삭제
  _tk_base
  local n; n=$(_tk_dir n)
  printf '%s\n' "$n" > "$STATE.reset-pending"
  _tk_ss task-switch "$TK_A" "$STATE"
  _tk_exit 0 st28-exit
  assert_state TASK_PATH "$TK_A" st28-switched
  assert_state SPEC 1 st28-a-agreement
  _st_has_line "PARKED=0 UNSET 0 $n" st28-marker-folder-registered-then-parked
  _st_has_line "PARKED=0 UNSET 0 $TK_C" st28-c-parked
  [ ! -e "$STATE.reset-pending" ] || fail st28-marker-cleared
}

test_st_29() { # [U7 · 3.3 "상태 검증 실패·격리 직후"] 손상 상태 → 격리 직후라 전환 거부(exit 2) · 등록하지 않음(TASK_PATH 줄 없음)
  local a; a=$(_tk_dir a)
  printf 'garbage\n' > "$STATE"
  _tk_ss task-switch "$a" "$STATE"
  _tk_exit 2 st29-exit
  ls -d "$STATE".corrupt-* >/dev/null 2>&1 || fail st29-quarantined
  _tk_no_taskpath st29-not-registered
  assert_state SPEC 0 st29-spec0
}

# ── U11 · task-close · spec-approved 거부 (설계 2.4 · 3.4 · 3.6 · 7.6) ─────────────────────────────────────────

test_st_40() { # [U11 · 3.4 · 7.6] 보관된 a 를 지우면 그 보관 줄만 없어진다 — 맨 위(지금 작업 c)·다른 보관 줄·DEBT 그대로, 출력에 지운 작업
  _tk_base
  grep -vE '^PARKED=1 auto 0 ' "$STATE" | LC_ALL=C sort > "$SANDBOX/st40-want"
  _tk_ss task-close "$TK_A" "$STATE"
  _tk_exit 0 st40-exit
  if grep -qxF "PARKED=1 auto 0 $TK_A" "$STATE"; then fail st40-a-line-gone; fi
  LC_ALL=C sort "$STATE" | cmp -s - "$SANDBOX/st40-want" || { _tk_dbg; fail st40-other-lines-same; }
  _tk_out_has '지운 작업' st40-msg
  _tk_out_has "$TK_A" st40-msg-path
}

test_st_41() { # [U11 · R12 · 3.4 · 7.6] 지금 작업을 지우면 TASK_PATH 줄 없음 · UNSET/0/0 · 보관 줄 그대로 → L1 차단, spec-approved 거부, 재주입 [작업] 지금: 없음
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed 1; _tk_write "$a"; _tk_write "$b"; _tk_agree auto st41
  grep '^PARKED=' "$STATE" > "$SANDBOX/st41-parked" || true
  [ -s "$SANDBOX/st41-parked" ] || { _tk_dbg; fail st41-setup-a-parked; }
  _tk_ss task-close "$b" "$STATE"
  _tk_exit 0 st41-exit
  _tk_no_taskpath st41-taskpath-gone
  assert_state MODE UNSET st41-mode
  assert_state SPEC 0 st41-spec
  assert_state PENDING_GATE 0 st41-pending
  assert_state DEBT 1 st41-debt-kept
  grep '^PARKED=' "$STATE" | cmp -s - "$SANDBOX/st41-parked" || fail st41-parked-same
  _tk_out_has '없음' st41-msg-no-current
  _tk_l1; _tk_exit 2 st41-l1-blocked
  _tk_snap
  _tk_ss spec-approved "$STATE"
  _tk_exit 2 st41-spec-approved-rejected
  _tk_same st41-spec-approved-bytes
  _tk_reinject
  _tk_work_one st41-reinject-one-line
  _tk_work_has '[작업] 지금: 없음' st41-reinject-none
  _tk_work_has '다른 작업 1' st41-reinject-others
}

test_st_42() { # [U11 · 3.4 실패 · 7.6] 등록 안 된 폴더(+목록) · 인자 없음 · 개행 경로 · 대상 PENDING_GATE=1(보관된 작업 · 지금 작업 둘 다) → exit 2 · 바이트 그대로
  local a b x; a=$(_tk_dir a); b=$(_tk_dir b); x=$(_tk_dir x)
  _tk_seed; _tk_write "$a"; _tk_agree lazy st42; _tk_write "$b"
  _tk_snap
  _tk_ss task-close "$x" "$STATE"
  _tk_exit 2 st42-unregistered-exit; _tk_same st42-unregistered-bytes
  _tk_out_has "$a" st42-unregistered-lists
  _tk_ss task-close
  _tk_exit 2 st42-noarg-exit; _tk_same st42-noarg-bytes
  _tk_ss task-close "$a"$'\n'"x" "$STATE"
  _tk_exit 2 st42-newline-exit; _tk_same st42-newline-bytes
  # 보관된 작업의 PENDING_GATE=1 (손으로 둔 보관 줄 — 검증을 통과하는 꼴)
  write_state auto 0 0 1; printf 'TASK_PATH=%s\n' "$b" >> "$STATE"; write_parked 1 lazy 1 "$a"
  _tk_snap
  _tk_ss task-close "$a" "$STATE"
  _tk_exit 2 st42-parked-pending-exit; _tk_same st42-parked-pending-bytes
  # 지금 작업의 PENDING_GATE=1
  write_state lazy 1 0 1; printf 'TASK_PATH=%s\n' "$b" >> "$STATE"
  _tk_snap
  _tk_ss task-close "$b" "$STATE"
  _tk_exit 2 st42-current-pending-exit; _tk_same st42-current-pending-bytes
  _tk_out_has 'gate-pass' st42-gate-pass-hint
}

test_st_43() { # [U11 · 3.4 · 7.6] 지운 폴더에 다시 Write → 새로 등록(UNSET·SPEC=0 — 합의는 되살아나지 않는다)
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed; _tk_write "$a"; _tk_agree auto st43; _tk_write "$b"; _tk_agree auto st43b
  _tk_ss task-close "$a" "$STATE"; _tk_exit 0 st43-close-exit
  _tk_write "$a"
  _tk_exit 0 st43-rewrite-exit
  assert_state TASK_PATH "$a" st43-registered
  assert_state SPEC 0 st43-spec0
  assert_state MODE UNSET st43-unset
  _st_has_line "PARKED=1 auto 0 $b" st43-b-parked
}

test_st_44() { # [U11 · 3.4 · 지적 6] 지금 작업을 지울 때 <sid>.decisions 가 비어 있지 않으면 성공 출력(stdout)에 알림 한 줄(거부 안 함) / 없으면 그 줄 없음
  local a b c; a=$(_tk_dir a); b=$(_tk_dir b); c=$(_tk_dir c)
  _tk_seed; _tk_write "$a"; _tk_write "$b"; _tk_write "$c"
  _tk_ss task-close "$c" "$STATE"
  _tk_exit 0 st44-none-exit; _tk_stdout_lacks '옮겨지지 않은 질문' st44-none-no-line
  _tk_ss task-switch "$b" "$STATE"; _tk_exit 0 st44-switch-b
  printf '## 2026-12-18 10:00:00 (toolu_x)\n\n- 답: A안\n' > "$STATE_DIR/$SID.decisions"
  _tk_ss task-close "$b" "$STATE"
  _tk_exit 0 st44-block-exit
  _tk_no_taskpath st44-block-closed
  _tk_stdout_has '옮겨지지 않은 질문' st44-block-line
}

test_st_45() { # [U11 · 3.6] spec-approved 는 지금 작업이 없으면(TASK_PATH 줄 없음 · 빈 값) 거부 exit 2 · 바이트 그대로 / 지금 작업이 있으면 기록(대조군)
  write_state UNSET 0 0 0; _tk_snap
  _tk_ss spec-approved "$STATE"
  _tk_exit 2 st45-no-line-exit; _tk_same st45-no-line-bytes
  write_state UNSET 0 0 0; echo 'TASK_PATH=' >> "$STATE"; _tk_snap
  _tk_ss spec-approved "$STATE"
  _tk_exit 2 st45-empty-exit; _tk_same st45-empty-bytes
  write_state UNSET 0 0 0; echo "TASK_PATH=$(_tk_dir a)" >> "$STATE"
  _tk_ss spec-approved "$STATE"
  _tk_exit 0 st45-control-exit
  assert_state SPEC 1 st45-control-recorded
}

# ── U12 · tasks (설계 3.5 · 7.6) ─────────────────────────────────────────────────────────────────────────────

test_st_50() { # [U12 · 3.5 · 7.6] tasks → 지금 작업 · 보관 작업의 전체 경로와 값(모드)이 나오고 상태 바이트 그대로 / 지금 작업이 없으면 "없음"
  local a b c; a=$(_tk_dir a); b=$(_tk_dir 'b sp'); c=$(_tk_dir c)
  write_state auto 0 0 1; printf 'TASK_PATH=%s\n' "$c" >> "$STATE"; write_parked 1 lazy 1 "$a"; write_parked 0 UNSET 0 "$b"
  _tk_snap
  _tk_ss tasks "$STATE"
  _tk_exit 0 st50-exit
  _tk_same st50-bytes
  _tk_out_has "$c" st50-current-path
  _tk_out_has "$a" st50-parked-a-path
  _tk_out_has "$b" st50-parked-b-path
  _tk_out_has 'lazy' st50-parked-a-mode
  _tk_out_has 'auto' st50-current-mode
  write_state UNSET 0 0 0; write_parked 1 auto 0 "$a"; _tk_snap
  _tk_ss tasks "$STATE"
  _tk_exit 0 st50-nocurrent-exit
  _tk_same st50-nocurrent-bytes
  _tk_out_has '없음' st50-nocurrent-none
  _tk_out_has "$a" st50-nocurrent-parked
}

test_st_51() { # [U12 · 지적 5 · 7.6] tasks 는 reset-pending 인계를 하지 않는다 — 상태·표지 바이트 그대로, 출력에 "reset-pending 인계 대기" / 같은 준비에서 spec-approved 는 인계(대조군)
  local a n; a=$(_tk_dir a); n=$(_tk_dir n)
  _tk_seed; _tk_write "$a"; _tk_agree auto st51
  printf '%s\n' "$n" > "$STATE.reset-pending"
  _tk_snap; cp "$STATE.reset-pending" "$SANDBOX/rp-before"
  _tk_ss tasks "$STATE"
  _tk_exit 0 st51-exit
  _tk_same st51-state-bytes
  cmp -s "$SANDBOX/rp-before" "$STATE.reset-pending" || fail st51-marker-bytes
  _tk_out_has 'reset-pending 인계 대기' st51-pending-line
  _tk_ss spec-approved "$STATE"
  _tk_exit 0 st51-control-exit
  [ ! -e "$STATE.reset-pending" ] || fail st51-control-handed-off
  assert_state TASK_PATH "$n" st51-control-registered
}

test_st_52() { # [U12 · 4.3 인자 풀기] tasks 의 첫 인자는 상태 파일 — 인자 없이 부르면 상태 디렉토리의 단일 파일을 자동 선택
  local a; a=$(_tk_dir a)
  _tk_seed; _tk_write "$a"
  _tk_ss_in "$REPO" tasks
  _tk_exit 0 st52-exit
  _tk_out_has "$a" st52-current-path
}

# ── U12 · 재주입 [작업] 줄 (설계 4.6 · 5 · 7.7) ─────────────────────────────────────────────────────────────

test_rm_20() { # [U12 · 5 · 7.7] 보관 줄 둘(하나 lazy·PENDING=1) → [작업] 지금: a(auto) · 다른 작업 2: b(미합의), c(lazy·게이트 대기) — 파일 차례
  local a b c; a=$(_tk_dir a); b=$(_tk_dir b); c=$(_tk_dir c)
  write_state auto 0 0 1; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"; write_parked 0 UNSET 0 "$b"; write_parked 1 lazy 1 "$c"
  _tk_reinject
  _tk_exit 0 rm20-exit
  _tk_work_one rm20-one-line
  _tk_work_has '[작업] 지금: 2026-12-18/a(auto)' rm20-current
  _tk_work_has '다른 작업 2' rm20-count
  _tk_work_has '2026-12-18/b(미합의)' rm20-b
  _tk_work_has '2026-12-18/c(lazy·게이트 대기)' rm20-c
  printf '%s' "$TK_WORK" | grep -q '2026-12-18/b(.*2026-12-18/c(' || fail rm20-file-order
}

test_rm_21() { # [U12 · 5 꼬리표] SPEC=1·MODE=UNSET → 모드 미선택 · lazy(PENDING=0) → lazy · 다른 작업이 없으면 "다른 작업" 없음
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  write_state UNSET 0 0 1; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"
  _tk_reinject; _tk_work_one rm21-unset-one
  _tk_work_has '[작업] 지금: 2026-12-18/a(모드 미선택)' rm21-mode-unselected
  _tk_work_lacks '다른 작업' rm21-no-others
  write_state lazy 0 0 1; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"; write_parked 1 lazy 0 "$b"
  _tk_reinject
  _tk_work_has '[작업] 지금: 2026-12-18/a(lazy)' rm21-lazy-current
  _tk_work_has '2026-12-18/b(lazy)' rm21-lazy-parked
  _tk_work_lacks '게이트 대기' rm21-lazy-no-pending
}

test_rm_22() { # [U12 · 5] 다른 작업은 다섯까지 — 여섯이면 다섯 이름 + " 외 1"(여섯째 이름 없음) / 다섯이면 " 외" 없음(경계)
  local a i; a=$(_tk_dir a)
  write_state auto 0 0 1; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"
  for i in 1 2 3 4 5; do write_parked 0 UNSET 0 "$(_tk_dir "p$i")"; done
  _tk_reinject
  _tk_work_has '다른 작업 5' rm22-five-count
  _tk_work_has '2026-12-18/p5(' rm22-five-p5
  _tk_work_lacks ' 외 ' rm22-five-no-rest
  write_parked 0 UNSET 0 "$(_tk_dir p6)"
  _tk_reinject
  _tk_work_has '다른 작업 6' rm22-six-count
  _tk_work_has '2026-12-18/p5(' rm22-six-p5
  _tk_work_lacks '2026-12-18/p6' rm22-six-p6-hidden
  _tk_work_has ' 외 1' rm22-six-rest
}

test_rm_23() { # [U12 · 4.6 · 5 · 7.7 위치] DEBT=1 이면 빚 줄 바로 다음이 [작업] · 모드 줄이 첫 줄 · 미독 줄은 [작업] 뒤 / TASK_PATH 만 있고 UNSET·DEBT=0 이어도 [작업] 줄(rm_09 와 다름)
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  write_state auto 0 1 1; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"; write_parked 0 UNSET 0 "$b"
  printf '%s\n' "$(( $(date +%s) - 100 ))" > "$STATE_DIR/$SID.compact"
  _tk_reinject
  local dn wn un
  case "$(head -1 "$SANDBOX/tk-ri.out")" in '[게이트] MODE=auto'*) ;; *) echo "  [dbg] l1=$(head -1 "$SANDBOX/tk-ri.out")"; fail rm23-mode-line-first ;; esac
  dn=$(grep -n '긴급 빚 미해소' "$SANDBOX/tk-ri.out" | head -1 | cut -d: -f1)
  wn=$(grep -n '^\[작업\] ' "$SANDBOX/tk-ri.out" | head -1 | cut -d: -f1)
  un=$(grep -n '압축 뒤 작업 기록 미독' "$SANDBOX/tk-ri.out" | head -1 | cut -d: -f1)
  { [ -n "$dn" ] && [ -n "$wn" ] && [ "$wn" = "$((dn + 1))" ]; } || { echo "  [dbg] debt=$dn work=$wn out=$(tr '\n' '~' < "$SANDBOX/tk-ri.out" | head -c 400)"; fail rm23-after-debt; }
  { [ -n "$un" ] && [ "$un" -gt "$wn" ]; } || { echo "  [dbg] unread=$un work=$wn"; fail rm23-before-unread; }
  write_state UNSET 0 0 0; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"
  _tk_reinject
  _tk_work_one rm23-unset-taskpath-line
  _tk_work_has '[작업] 지금: 2026-12-18/a(미합의)' rm23-unset-taskpath-content
}

# ── U15 · 장면 (명세 5절 · 설계 7.1 · 7.2 줄 주입 · 7.3 · 7.7) ────────────────────────────────────────────────

test_sc_01() { # [U15 · R1·R3 · 명세 5 "작업 둘을 오가도 합의가 살아 있음"] a 합의(auto) → b 등록(L1 막힘) → task-switch a → SPEC=1·auto·TASK_PATH=a, PARKED=0 UNSET 0 b, L1 통과
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed
  _tk_write "$a"; _tk_exit 0 sc01-write-a
  _tk_agree auto sc01
  _tk_l1; _tk_exit 0 sc01-a-l1-pass-before
  _tk_write "$b"; _tk_exit 0 sc01-write-b
  _tk_l1; _tk_exit 2 sc01-b-l1-blocked
  _tk_ss task-switch "$a" "$STATE"
  _tk_exit 0 sc01-switch-exit
  assert_state TASK_PATH "$a" sc01-taskpath
  assert_state SPEC 1 sc01-spec
  assert_state MODE auto sc01-mode
  assert_state PENDING_GATE 0 sc01-pending
  _st_has_line "PARKED=0 UNSET 0 $b" sc01-b-parked
  [ "$(_st_parked_n)" = "1" ] || fail sc01-parked-count
  _tk_l1; _tk_exit 0 sc01-a-l1-pass-after
}

test_sc_02() { # [U15 · R2 · 7.1] 합의된 a 에서 새 폴더 b 를 Write → PARKED=1 auto 0 a(값 그대로), 맨 위 UNSET/0/0·TASK_PATH=b, DEBT 그대로
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed 1; _tk_write "$a"; _tk_agree auto sc02
  _tk_write "$b"
  _tk_exit 0 sc02-exit
  _st_has_line "PARKED=1 auto 0 $a" sc02-a-parked-values
  [ "$(_st_parked_n)" = "1" ] || fail sc02-parked-count
  assert_state TASK_PATH "$b" sc02-taskpath
  assert_state MODE UNSET sc02-mode
  assert_state SPEC 0 sc02-spec
  assert_state PENDING_GATE 0 sc02-pending
  assert_state DEBT 1 sc02-debt-kept
}

test_sc_03() { # [U15 · U5+U7 · 7.2 줄 주입 · 6 (b)] 폴더 이름에 개행+꾸민 보관 줄 → 등록 거부(rc 4: 지금 작업 합의만 지움 · 꾸민 줄 없음) → task-switch y 는 SPEC=0 등록(합의 안 생김)
  local a y inj; a=$(_tk_dir a); y=$(_tk_dir y)
  _tk_seed; _tk_write "$a"; _tk_agree auto sc03
  inj="$REPO/docs/plans/2026-12-18/x"$'\n'"PARKED=1 auto 0 $y"
  _tk_run task-mode-guard.sh "$(json_file PostToolUse Write "$inj/log.md")"
  _tk_exit 0 sc03-inject-exit
  if grep -qE "^PARKED=1 auto 0 .*/y\$" "$STATE"; then _tk_dbg; fail sc03-no-forged-parked; fi
  assert_state SPEC 0 sc03-current-spec-cleared
  assert_state MODE UNSET sc03-current-mode-cleared
  assert_state TASK_PATH "$a" sc03-taskpath-kept
  [ "$(_st_parked_n)" = "0" ] || fail sc03-nothing-parked
  _tk_ctx_assert sc03-notice; _tk_ctx_has '개행' sc03-notice-newline
  _tk_ss task-switch "$y" "$STATE"
  _tk_exit 0 sc03-switch-exit
  assert_state TASK_PATH "$y" sc03-y-current
  assert_state SPEC 0 sc03-y-spec0
  _tk_l1; _tk_exit 2 sc03-y-l1-blocked
}

test_sc_04() { # [U15 · R5 · 명세 5 "합의 없는 작업으로 바꾸면 L1 차단"] 합의된 a 에서 task-switch b(미합의) → exit 0 · SPEC=0, L1 exit 2(SPEC=0 문구), a 는 PARKED=1 auto 0
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed; _tk_write "$a"; _tk_write "$b"
  _tk_ss task-switch "$a" "$STATE"; _tk_exit 0 sc04-to-a
  _tk_agree auto sc04
  _tk_l1; _tk_exit 0 sc04-a-pass
  _tk_ss task-switch "$b" "$STATE"
  _tk_exit 0 sc04-switch-exit
  assert_state SPEC 0 sc04-b-spec0
  assert_state MODE UNSET sc04-b-unset
  _st_has_line "PARKED=1 auto 0 $a" sc04-a-parked
  _tk_l1
  _tk_exit 2 sc04-l1-blocked
  printf '%s' "$HOOK_STDERR" | grep -qF 'SPEC=0' || { _tk_dbg; fail sc04-l1-spec0-msg; }
}

test_sc_05() { # [U15 · 지적 8 · 7.1 clear 뒤 되돌아가기 · 명세 5 "바꾸는 명령이 합의를 만들지 않음"] a 합의 → b 등록 → source=clear → task-switch a → SPEC=0·UNSET 등록, L1 exit 2
  local a b j; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed; _tk_write "$a"; _tk_agree auto sc05; _tk_write "$b"
  j=$(jq -cn --arg c "$REPO" --arg s "$SID" '{hook_event_name:"SessionStart", session_id:$s, cwd:$c, source:"clear"}')
  _tk_run session-mode-guard.sh "$j"
  [ "$(_st_parked_n)" = "0" ] || fail sc05-clear-dropped-parked
  _tk_ss task-switch "$a" "$STATE"
  _tk_exit 0 sc05-switch-exit
  assert_state TASK_PATH "$a" sc05-taskpath
  assert_state SPEC 0 sc05-spec0
  assert_state MODE UNSET sc05-unset
  _tk_l1; _tk_exit 2 sc05-l1-blocked
}

test_sc_06() { # [U15 · 지적 8 · 7.1 게이트 대기 작업으로 되돌아가기] a lazy·PENDING=1 → b Write 등록(Write 는 PENDING 을 보지 않음) → task-switch a → PENDING_GATE=1 그대로, L1 exit 2(게이트 문구)
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed; _tk_write "$a"; _tk_agree lazy sc06
  _tk_l1_post; assert_state PENDING_GATE 1 sc06-pending-set
  _tk_write "$b"
  _tk_exit 0 sc06-write-b
  assert_state TASK_PATH "$b" sc06-b-current
  assert_state PENDING_GATE 0 sc06-b-pending0
  _st_has_line "PARKED=1 lazy 1 $a" sc06-a-parked-pending
  _tk_ss task-switch "$a" "$STATE"
  _tk_exit 0 sc06-switch-exit
  assert_state PENDING_GATE 1 sc06-a-pending-restored
  assert_state MODE lazy sc06-a-lazy
  assert_state SPEC 1 sc06-a-spec
  _tk_l1
  _tk_exit 2 sc06-l1-blocked
  printf '%s' "$HOOK_STDERR" | grep -qF '이해 게이트가 미처리' || { _tk_dbg; fail sc06-gate-msg; }
}

test_sc_07() { # [U15 · 지적 8 · 7.1 경로 왕복 · 2.4 구현 주의] 끝 공백 · 탭 · = · 한글 폴더를 Write 로 등록 → 다른 폴더 등록 → task-switch 로 돌아오면 TASK_PATH 줄이 처음과 바이트 동일
  local name i=0 d o
  _tk_seed
  for name in 'a ' $'b\tc' 'k=v' '기록 정리'; do
    i=$((i + 1))
    d=$(_tk_dir "$name"); o=$(_tk_dir "other$i")
    _tk_write "$d"; _tk_exit 0 "sc07-$i-register"
    grep '^TASK_PATH=' "$STATE" > "$SANDBOX/tp-first-$i"
    [ "$(cat "$SANDBOX/tp-first-$i")" = "TASK_PATH=$d" ] || { _tk_dbg; fail "sc07-$i-registered-bytes"; }
    _tk_write "$o"; _tk_exit 0 "sc07-$i-other"
    _st_has_line "PARKED=0 UNSET 0 $d" "sc07-$i-parked-bytes"
    _tk_ss task-switch "$d" "$STATE"
    _tk_exit 0 "sc07-$i-switch-exit"
    grep '^TASK_PATH=' "$STATE" | cmp -s - "$SANDBOX/tp-first-$i" || { _tk_dbg; fail "sc07-$i-roundtrip-bytes"; }
  done
}

test_sc_08() { # [U15 · 6 (g) · 7.7 DEBT] emergency(a) → b 등록 → task-switch a → task-close a 각 단계에서 DEBT=1, 끝에 재주입 빚 줄 + [작업] 지금: 없음
  local a b; a=$(_tk_dir a); b=$(_tk_dir b)
  _tk_seed; _tk_write "$a"
  _tk_ss emergency "$STATE"; _tk_exit 0 sc08-emergency
  assert_state DEBT 1 sc08-debt-after-emergency
  _tk_write "$b"; assert_state DEBT 1 sc08-debt-after-register
  _tk_ss task-switch "$a" "$STATE"; _tk_exit 0 sc08-switch-exit
  assert_state DEBT 1 sc08-debt-after-switch
  assert_state SPEC 1 sc08-a-emergency-agreement
  _tk_ss task-close "$a" "$STATE"; _tk_exit 0 sc08-close-exit
  assert_state DEBT 1 sc08-debt-after-close
  _tk_reinject
  printf '%s' "$TK_RI" | grep -qF '긴급 빚 미해소' || fail sc08-reinject-debt-line
  _tk_work_has '[작업] 지금: 없음' sc08-reinject-none
}

test_sc_09() { # [U15 · 2.3 · 7.3 보관 줄 보존] 보관 줄 둘 → spec-approved · mode lazy · gate-guard lazy Post(set_pending) · gate-pass · emergency · debt-clear 를 차례로 — 매번 PARKED 줄 바이트 그대로
  local a b c step
  a=$(_tk_dir a); b=$(_tk_dir b); c=$(_tk_dir 'c sp')
  write_state UNSET 0 0 0; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"; write_parked 1 auto 0 "$b"; write_parked 0 UNSET 0 "$c"
  grep '^PARKED=' "$STATE" > "$SANDBOX/parked-before"
  for step in spec-approved mode-lazy lazy-post gate-pass emergency debt-clear; do
    case "$step" in
      spec-approved) _tk_ss spec-approved "$STATE" ;;
      mode-lazy)     _tk_ss mode lazy "$STATE" ;;
      lazy-post)     _tk_l1_post ;;
      gate-pass)     _tk_ss gate-pass "$STATE" ;;
      emergency)     _tk_ss emergency "$STATE" ;;
      debt-clear)    _tk_ss debt-clear "$STATE" ;;
    esac
    _tk_exit 0 "sc09-$step-exit"
    grep '^PARKED=' "$STATE" | cmp -s - "$SANDBOX/parked-before" || { _tk_dbg; fail "sc09-$step-parked-bytes"; }
  done
  assert_state PENDING_GATE 0 sc09-gate-passed
  assert_state DEBT 0 sc09-debt-cleared
}
