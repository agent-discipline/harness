# task-mode-guard · reinject/session 파싱 가드 · set-state CLI 케이스 (v4 SCHEMA=5)
# v4 삭제 매핑(task-04 acceptance): tp_*(template-guard 훅 삭제) · sc_*(scope-guard 훅 삭제) ·
#   tm_11(task.md 트리거 삭제 — spec 내 표로 대체) · setmode_*(set-mode → set-state 대체, 아래 st_* 가 후신).
# 2026-11-20 삭제 매핑: cp_01~03(capture-prompt 훅 삭제 — 프롬프트 기록·turn 헤더는 그 훅 고유 동작).

test_tm_01() { # [v4] 새 requirement-spec.md 첫 Write → SPEC=0·MODE=UNSET 리셋
  write_state auto
  mkdir -p "$REPO/docs/plans/a"; echo t > "$REPO/docs/plans/a/requirement-spec.md"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/a/requirement-spec.md")"
  assert_exit 0 first-reset-exit
  assert_state MODE UNSET first-reset
  assert_state SPEC 0 first-reset-spec
  assert_state SCHEMA 5 first-reset-schema
  assert_stderr_match '새 작업 폴더' reset-msg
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

test_tm_03() { # [v4] 다른 작업 폴더 spec → 새 작업 리셋
  write_state auto
  mkdir -p "$REPO/docs/plans/a" "$REPO/docs/plans/b"
  echo t > "$REPO/docs/plans/a/requirement-spec.md"; echo t > "$REPO/docs/plans/b/requirement-spec.md"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/a/requirement-spec.md")"
  sed -i 's/^MODE=.*/MODE=auto/; s/^SPEC=.*/SPEC=1/' "$STATE"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/b/requirement-spec.md")"
  assert_exit 0 new-task-exit
  assert_state MODE UNSET new-task-reset
  assert_state SPEC 0 new-task-reset-spec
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
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/em/log.md")"
  assert_exit 0 log-reset-exit
  assert_state MODE UNSET log-reset-mode
  assert_state SPEC 0 log-reset-spec                   # 잔존 SPEC=1 을 타고 긴급 확인 우회 불가
  assert_state DEBT 1 log-reset-debt-kept              # 빚은 리셋되지 않는다
  assert_stderr_match '긴급' log-reset-emergency-guide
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

test_tm_06() { # [v4] 리셋 메시지 = 정상 경로(spec-approved→mode 2택) + 긴급 경로 안내, 구 모드명 부재
  write_state auto
  mkdir -p "$REPO/docs/plans/z"; echo t > "$REPO/docs/plans/z/requirement-spec.md"
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$REPO/docs/plans/z/requirement-spec.md")"
  assert_stderr_match 'spec-approved' tm-guide-spec
  assert_stderr_match 'auto' tm-choice-auto
  assert_stderr_match 'lazy' tm-choice-lazy
  assert_stderr_match 'emergency' tm-guide-emergency
  assert_stderr_no_match 'pair|refactor|fast|auto-implements|lazy-write|WRITE_PHASE' tm-no-old-mode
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

test_st_03() { # [v4] spec-approved → SPEC=1 (다른 키 무변경)
  write_state UNSET 0 0 0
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
