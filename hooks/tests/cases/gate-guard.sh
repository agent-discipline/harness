# gate-guard 케이스 — 면제 분류·게이트(SPEC→MODE)·상태 갱신 (v4 SCHEMA=5 · auto/lazy)
# v4 삭제 매핑(task-04 acceptance): gt_15~23(pair 모드 삭제 — is_test_file·로직 차단·Bash 리마인더) ·
#   gt_08b(refactor/fast 모드값 삭제 — 구 값은 quarantine, ss_18/ss_19 가 후신).

test_gt_01() { # [red #8a] 프로젝트 밖(임시 디렉토리, repo 아님) Write는 UNSET에서도 면제
  write_state UNSET
  mkdir -p "$SANDBOX/outside"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$SANDBOX/outside/packet.md")"
  assert_exit 0 outside-exempt
}

test_gt_02() { # [red #8b] ~/.claude 메모리 디렉토리 Write 면제
  write_state UNSET
  mkdir -p "$HOME_DIR/.claude/projects/p/memory"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$HOME_DIR/.claude/projects/p/memory/m.md")"
  assert_exit 0 memory-exempt
}

test_gt_03() { # [red #9] docs/plans 경유 .. 조작으로 repo 내 코드 경로 → 면제 불가(게이트)
  write_state UNSET
  mkdir -p "$REPO/docs/plans" "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/plans/../../src/a.c")"
  assert_exit 2 traversal-gated
}

test_gt_04() { # [red #9b] docs/plans 안 symlink로 repo 내 코드 탈출 → 게이트
  write_state UNSET
  mkdir -p "$REPO/docs/plans" "$REPO/src"
  ln -s ../../src "$REPO/docs/plans/link"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/plans/link/a.c")"
  assert_exit 2 symlink-gated
}

test_gt_05() { # [green] 병렬 PostToolUse — per-pid 성공 + 상태 무손상 (원자 갱신)
  write_state lazy 0
  mkdir -p "$REPO/src"
  local pids="" i rc=0
  for i in 1 2 3 4 5 6; do
    printf '%s' "$(json_file PostToolUse Edit "$REPO/src/f$i.c")" |       env HOME="$HOME_DIR" bash "$HOOKS_DIR/gate-guard.sh" >/dev/null 2>&1 &
    pids="$pids $!"
  done
  for p in $pids; do wait "$p" || rc=1; done
  [ "$rc" = "0" ] || fail parallel-exit
  assert_single_line MODE mode-single
  assert_single_line PENDING_GATE pending-single
  assert_state PENDING_GATE 1 pending-set
  assert_single_line SCHEMA schema-single
  assert_state SCHEMA 5 schema-intact
  grep -qE '^(SCHEMA|MODE|PENDING_GATE)=' "$STATE" || fail state-intact
}

test_gt_11() { # [green] lazy + Bash sed -i → 소프트 리마인더 (차단 아님)
  write_state lazy 0
  run_hook gate-guard.sh "$(json_bash "sed -i 's/a/b/' src/f.c")"
  assert_exit 0 lazy-bash-pass
  assert_stderr_match 'per-diff' lazy-bash-reminder
}

test_gt_12() { # [green phase-03] FILE 기준 판정 — cwd를 비repo로 옮겨도 FILE의 repo로 게이트
  # 상태는 세션 cwd 소유(elsewhere) — 분류는 canonical FILE(repo 안). cwd 조작으로 면제 못 받음.
  write_state UNSET
  local other="$SANDBOX/elsewhere"; mkdir -p "$other/.claude/lazymode" "$REPO/src"
  cp "$STATE" "$other/.claude/lazymode/$SID"
  local j; j=$(jq -cn --arg f "$REPO/src/a.c" --arg c "$other" --arg s "$SID" \
    '{hook_event_name:"PreToolUse", tool_name:"Write", tool_input:{file_path:$f}, cwd:$c, session_id:$s}')
  run_hook gate-guard.sh "$j"
  assert_exit 2 cwd-manipulation-gated
}

test_gt_13() { # [green phase-03] leaf 심링크가 repo 코드를 가리키면 해소돼 게이트 (치명 fix-verify)
  write_state UNSET
  mkdir -p "$REPO/docs/plans" "$REPO/src"; echo x > "$REPO/src/a.c"
  ln -s ../../src/a.c "$REPO/docs/plans/evil"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/plans/evil")"
  assert_exit 2 leaf-symlink-gated
}

test_gt_14() { # [green phase-03] 비repo 밖(/tmp) 경로를 가리키는 leaf 심링크도 실제 대상으로 분류(면제)
  write_state UNSET
  mkdir -p "$REPO/docs/plans"
  ln -s "$SANDBOX/outside.txt" "$REPO/docs/plans/link2"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/plans/link2")"
  assert_exit 0 leaf-symlink-outside-exempt
}

test_gt_06() { # [green] 상태 갱신(PENDING_GATE) 실패가 조용히 넘어가지 않는다 (fail-closed)
  # 전제: 비root 실행 (root는 chmod 무시 — lib.sh 헤더 참조)
  # 락 파일을 미리(쓰기가능) 만들어 ensure_valid 는 통과시키고, set_pending 의 temp 생성만 실패하게 한다
  # (dir 555 → mktemp 불가). ensure_valid 자체가 락을 못 잡으면 PostToolUse 는 경고+통과라 이 케이스와 구분됨.
  write_state lazy 0
  : > "$STATE.lock"
  mkdir -p "$REPO/src"
  chmod 444 "$STATE"; chmod 555 "$STATE_DIR"
  run_hook gate-guard.sh "$(json_file PostToolUse Edit "$REPO/src/a.c")"
  chmod 755 "$STATE_DIR"; chmod 644 "$STATE"
  assert_exit 2 update-fail-loud
  assert_stderr_match '갱신 실패' update-fail-msg
}

test_gt_07() { # [green] lazy per-diff: PostToolUse → PENDING=1 + 게이트 안내
  write_state lazy 0
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PostToolUse Edit "$REPO/src/a.c")"
  assert_exit 0 lazy-post-pass
  assert_state PENDING_GATE 1 lazy-pending-set
  assert_stderr_match 'PENDING_GATE=1' lazy-msg
}

test_gt_08() { # [green] auto → 게이트 없음
  write_state auto
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 0 auto-pre-pass
  run_hook gate-guard.sh "$(json_file PostToolUse Write "$REPO/src/a.c")"
  assert_exit 0 auto-post-pass
}

test_gt_09() { # [green] 정상 docs/plans 경로는 UNSET에서도 면제 (F4)
  write_state UNSET
  mkdir -p "$REPO/docs/plans/x"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/plans/x/task.md")"
  assert_exit 0 plans-exempt
}

# ── C1 L0/L1 분류 매트릭스 (task-03b) ──────────────────────────────────────────
test_gt_24() { # [green C1①] repo 내 설정/스크립트 파일 → L1 차단(UNSET)
  write_state UNSET
  mkdir -p "$REPO/config"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/config/app.yml")"
  assert_exit 2 repo-config-L1-block
}

test_gt_25() { # [green C1②] docs/**(비-plans 문서)도 L0 통과 — docs/plans 한정에서 docs/** 로 넓힘
  write_state UNSET
  mkdir -p "$REPO/docs/notes"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/notes/TECHNICAL.md")"
  assert_exit 0 docs-nonplans-L0-pass
}

test_gt_26() { # [green C1④] ~/.claude 하위 배포 대상(hooks/) → repo 밖이라도 L1 차단
  write_state UNSET
  mkdir -p "$HOME_DIR/.claude/hooks"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$HOME_DIR/.claude/hooks/evil.sh")"
  assert_exit 2 claude-deploy-hooks-L1-block
}

test_gt_27() { # [green C1④] ~/.claude/core.md·playbooks·templates 배포 대상 → L1 (v4: dimensions 는 배포 대상 아님)
  write_state UNSET
  mkdir -p "$HOME_DIR/.claude/playbooks"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$HOME_DIR/.claude/core.md")"
  assert_exit 2 claude-deploy-core-L1-block
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$HOME_DIR/.claude/playbooks/review.md")"
  assert_exit 2 claude-deploy-playbook-L1-block
}

test_gt_28() { # [green C1 task-03b#5] ~/.claude/settings*.json·CLAUDE.md → L1(직접수정 차단 — 최고 blast radius)
  write_state UNSET
  mkdir -p "$HOME_DIR/.claude"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$HOME_DIR/.claude/settings.json")"
  assert_exit 2 claude-settings-L1-block
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$HOME_DIR/.claude/settings.local.json")"
  assert_exit 2 claude-settings-local-L1-block
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$HOME_DIR/.claude/CLAUDE.md")"
  assert_exit 2 claude-bootstrap-L1-block
}

test_gt_28b() { # [green C1] ~/.claude/projects 메모리 등 비배포·비정책 경로는 여전히 L0 면제
  write_state UNSET
  mkdir -p "$HOME_DIR/.claude/projects/p/memory"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$HOME_DIR/.claude/projects/p/memory/m.md")"
  assert_exit 0 claude-memory-L0-pass
}

test_gt_29() { # [green C1⑤] docs/**(비-plans) 안 symlink가 repo 코드 가리킴 → canon 후 L1
  write_state UNSET
  mkdir -p "$REPO/docs/notes" "$REPO/src"; echo x > "$REPO/src/a.c"
  ln -s ../../src/a.c "$REPO/docs/notes/evil"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/notes/evil")"
  assert_exit 2 docs-symlink-to-code-L1-block
}

test_gt_30() { # [green C1⑥] docs/../src/x.sh (.. 탈출) → canon 후 L1 차단
  write_state UNSET
  mkdir -p "$REPO/docs" "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/../src/x.sh")"
  assert_exit 2 docs-dotdot-to-code-L1-block
}

test_gt_31() { # [green C1⑦] 신규(미존재) 파일 = 부모 canon 기준 분류 — docs 아래 L0 / src 아래 L1
  write_state UNSET
  mkdir -p "$REPO/docs" "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/brand-new.md")"
  assert_exit 0 new-file-docs-L0-pass
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/brand-new.c")"
  assert_exit 2 new-file-src-L1-block
}

test_gt_32() { # [green C2] malformed stdin(빈·비-object) → 통과+경고 1줄 (원칙①, 전 도구 마비 방지)
  run_hook gate-guard.sh 'not json at all'
  assert_exit 0 malformed-stdin-pass
  assert_stderr_match 'stdin JSON 파싱 실패' malformed-stdin-warn
}

# ── task-03b loop2 확정 결함 8건 (판별력 케이스) ────────────────────────────────
test_gt_33() { # [green loop3#1] git rc=128 이라도 .git 조상 존재(dubious ownership·corrupt 등) → repo 컨텍스트 = L1
  # 함정: rc=128 은 "repo 아님" 확정이 아니다. 스텁으로 128 강제 + repo 내부 코드파일 → 조상 .git 탐색으로 L1 판정.
  write_state UNSET
  local stub="$SANDBOX/stubbin"; mkdir -p "$stub" "$REPO/lib"
  printf '#!/bin/sh\nexit 128\n' > "$stub/git"; chmod +x "$stub/git"
  local j; j=$(json_file PreToolUse Write "$REPO/lib/run.sh")
  set +e
  HOOK_STDERR=$(printf '%s' "$j" | env HOME="$HOME_DIR" PATH="$stub:$PATH" \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "$HOOKS_DIR/gate-guard.sh" 2>&1 >/dev/null)
  HOOK_EXIT=$?
  set -e
  assert_exit 2 git128-dotgit-ancestor-L1-block   # loop2 전: rc≠0 → repo-밖 오인 → exit 0(면제)
}

test_gt_33b() { # [green loop3#1] git rc=128 + .git 조상 전무(진짜 스크래치패드) → L0 통과 보존
  write_state UNSET
  local stub="$SANDBOX/stubbin"; mkdir -p "$stub" "$SANDBOX/outside"
  printf '#!/bin/sh\nexit 128\n' > "$stub/git"; chmod +x "$stub/git"
  local j; j=$(json_file PreToolUse Write "$SANDBOX/outside/run.sh")
  set +e
  HOOK_STDERR=$(printf '%s' "$j" | env HOME="$HOME_DIR" PATH="$stub:$PATH" \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "$HOOKS_DIR/gate-guard.sh" 2>&1 >/dev/null)
  HOOK_EXIT=$?
  set -e
  assert_exit 0 git128-no-dotgit-scratchpad-L0-pass   # loop2: 128 이면 blanket L1 아니라, .git 없으면 진짜 밖
}

test_gt_33c() { # [green loop3#1] git rc=0 인데 ROOT 가 CFILE 조상 아님(비정상) → 판별 불가 = L1
  write_state UNSET
  local stub="$SANDBOX/stubbin"; mkdir -p "$stub" "$REPO/src"
  printf '#!/bin/sh\necho /nonexistent-root-xyz\nexit 0\n' > "$stub/git"; chmod +x "$stub/git"
  local j; j=$(json_file PreToolUse Write "$REPO/src/a.c")
  set +e
  HOOK_STDERR=$(printf '%s' "$j" | env HOME="$HOME_DIR" PATH="$stub:$PATH" \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "$HOOKS_DIR/gate-guard.sh" 2>&1 >/dev/null)
  HOOK_EXIT=$?
  set -e
  assert_exit 2 git-rc0-nonancestor-root-L1-block   # loop2 전: `*)` 분기가 deploy 아님을 L0 로 샜음
}

test_gt_34() { # [green #2] repo 내 /.git/ 내부 경로(실행 훅) → 항상 L1
  write_state UNSET
  mkdir -p "$REPO/.git/hooks"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/.git/hooks/pre-commit")"
  assert_exit 2 dotgit-internal-L1-block
}

test_gt_35() { # [green #4] docs/ 하위여도 정책 파일(CLAUDE·core·HISTORY·dimensions*) → L1
  write_state UNSET
  mkdir -p "$REPO/docs"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/CLAUDE.md")"
  assert_exit 2 docs-policy-claude-L1
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/core.md")"
  assert_exit 2 docs-policy-core-L1
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/HISTORY.md")"
  assert_exit 2 docs-policy-history-L1
}

test_gt_35b() { # [green #7] case-fold — docs/Core.md 도 정책 파일로 L1(대소문자 비구분 FS 우회 차단)
  write_state UNSET
  mkdir -p "$REPO/docs"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/Core.md")"
  assert_exit 2 docs-policy-casefold-L1
}

test_gt_36() { # [green #6] docs/ 하위 hooks·templates 이름 서브디렉토리 = 순수 문서 → L0 (정책 앵커는 $ROOT 직속만)
  # #6: 정책 디렉토리는 canonical $ROOT/hooks·$ROOT/templates(repo 루트 직속)에만 존재 — docs 하위의 동명
  # 디렉토리는 정책이 아니라 순수 문서다. 구: after-컴포넌트 매칭으로 L1 앵커했으나 #6 로 제거.
  write_state UNSET
  mkdir -p "$REPO/docs/hooks" "$REPO/docs/templates"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/hooks/x.sh")"
  assert_exit 0 docs-hooks-subdir-L0
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/templates/t.md")"
  assert_exit 0 docs-templates-subdir-L0
}

test_gt_37() { # [green #6] Write인데 file_path 없음 → 보수 차단(Pre) — auto 모드여도 분류 불가로 차단
  write_state auto
  local j; j=$(jq -cn --arg c "$REPO" --arg s "$SID" \
    '{hook_event_name:"PreToolUse", tool_name:"Write", tool_input:{}, cwd:$c, session_id:$s}')
  run_hook gate-guard.sh "$j"
  assert_exit 2 empty-filepath-pre-block   # 수정 전: exit 0(inert)
}

test_gt_37b() { # [green #6] Post + 빈 file_path → 경고+통과(Post 비차단)
  write_state auto
  local j; j=$(jq -cn --arg c "$REPO" --arg s "$SID" \
    '{hook_event_name:"PostToolUse", tool_name:"Write", tool_input:{}, cwd:$c, session_id:$s}')
  run_hook gate-guard.sh "$j"
  assert_exit 0 empty-filepath-post-pass
}

test_gt_38() { # [green #1] 상태검증 실패(손상+격리불가)인데 docs 쓰기 → L0 통과 (분류가 상태검증보다 선행)
  # STATE 자리에 디렉토리(타입 이상) + STATE_DIR 555 로 격리 rename 실패 유도 → state_ensure_valid rc 1.
  # 수정 전(상태검증 선행)이면 Pre 차단(exit 2). 수정 후엔 docs=L0라 상태검증 없이 통과.
  mkdir -p "$STATE"
  : > "$STATE.lock" 2>/dev/null || true
  mkdir -p "$REPO/docs"
  chmod 555 "$STATE_DIR"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/notes.md")"
  chmod 755 "$STATE_DIR"
  assert_exit 0 corrupt-state-docs-L0-pass
}

test_gt_39() { # [green #8] 중첩 서브프로젝트 docs/(임의 깊이) → L0 면제
  write_state UNSET
  mkdir -p "$REPO/services/api/docs/adr"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/services/api/docs/adr/0001.md")"
  assert_exit 0 nested-docs-L0-pass
}

test_gt_39b() { # [green #8+#4] 중첩 docs/ 라도 정책 파일이면 L1(정책 제외는 임의 깊이에도 적용)
  write_state UNSET
  mkdir -p "$REPO/services/api/docs"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/services/api/docs/core.md")"
  assert_exit 2 nested-docs-policy-L1
}

test_gt_40() { # [green #3] ~/.claude 판별 준비 실패(HOME 부재) → 확신 못 하면 L1 보수 (수정 전엔 면제)
  write_state UNSET
  mkdir -p "$SANDBOX/outside"
  local j; j=$(json_file PreToolUse Write "$SANDBOX/outside/x.sh")
  set +e
  HOOK_STDERR=$(printf '%s' "$j" | env -u HOME \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "$HOOKS_DIR/gate-guard.sh" 2>&1 >/dev/null)
  HOOK_EXIT=$?
  set -e
  assert_exit 2 home-absent-L1-block
}

# ── task-03b loop3 잔여 fail-open 4건 ──────────────────────────────────────────
test_gt_41() { # [green loop3#2] docs 하위 settings 정책파일(settings.json·settings.local.json) → L1
  write_state UNSET
  mkdir -p "$REPO/docs/.claude"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/.claude/settings.json")"
  assert_exit 2 docs-settings-L1-block          # loop2: settings.json 이 is_docs_exempt 정책목록에 없어 L0 로 샜음
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/.claude/settings.local.json")"
  assert_exit 2 docs-settings-local-L1-block
}

test_gt_42() { # [green loop3#4] ~/.CLAUDE/core.md (대문자 prefix, HOME override) → 전체 case-fold L1
  write_state UNSET
  mkdir -p "$HOME_DIR/.CLAUDE"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$HOME_DIR/.CLAUDE/core.md")"
  assert_exit 2 casefold-claude-prefix-L1-block   # loop2: prefix 비교가 case-sensitive 라 ~/.CLAUDE 우회됐음
}

test_gt_43() { # [green #6] docs/Hooks/x.sh (대문자 컴포넌트) = 순수 문서 → L0 (정책 앵커는 $ROOT 직속만)
  # 구: after-컴포넌트 case-fold 로 docs 하위 Hooks 를 L1 앵커했으나 #6 로 제거 — docs 하위 동명 디렉토리는 정책 아님.
  # (정책 파일 base name 배제 + repo-밖 ~/.claude case-fold 은 유지 — test_gt_35b·gt_42 참조)
  write_state UNSET
  mkdir -p "$REPO/docs/Hooks"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/Hooks/x.sh")"
  assert_exit 0 docs-uppercase-hooks-dir-L0
}

# ── task-03b 재설계 (불변식 반전): loop1~3 잔여 fail-open 능동 반증 ─────────────────
test_gt_44() { # [green 재설계#1] 대문자 DOCS/ 디렉토리(repo 내) → docs/ 리터럴 불일치로 L1
  # fold 는 L0 부여경로에 금지 — DOCS/→docs/ fold 가 대문자 디렉토리에 L0 를 잘못 부여한 회귀 차단.
  write_state UNSET
  mkdir -p "$REPO/DOCS"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/DOCS/run.sh")"
  assert_exit 2 uppercase-docs-dir-L1-block
}

test_gt_45() { # [green 재설계#4] bare repo 내부(hooks/pre-receive) → is-bare-repository=true 로 L1 (bare 방어)
  # .git 조상 순회로는 못 잡는다(bare 는 .git 디렉토리가 없음) — 별도 is-bare 체크가 fail-open 을 닫는다.
  write_state UNSET
  git init --bare -q "$SANDBOX/bare.git"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$SANDBOX/bare.git/hooks/pre-receive")"
  assert_exit 2 bare-repo-hook-L1-block
}

test_gt_46() { # [green 재설계#2] .git 이 dangling symlink(손상) 인 디렉토리 내 코드 → 조상 -L 탐색으로 L1
  # git rc≠0(손상 .git) → -e 만 검사하면 dangling 을 놓쳐 repo-밖 오인(fail-open). -L 로 repo 컨텍스트 확정=L1.
  write_state UNSET
  mkdir -p "$SANDBOX/proj/src"
  ln -s /nonexistent-xyz-target "$SANDBOX/proj/.git"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$SANDBOX/proj/src/a.c")"
  assert_exit 2 dangling-dotgit-symlink-L1-block
}

test_gt_47() { # [green 재설계#3] git rc=0 인데 빈 ROOT(비정상 응답) → 신뢰불가 = L1 (fall-through 로 면제되지 않음)
  write_state UNSET
  local stub="$SANDBOX/stubbin"; mkdir -p "$stub" "$SANDBOX/outside"
  printf '#!/bin/sh\nexit 0\n' > "$stub/git"; chmod +x "$stub/git"   # rc0 + 무출력
  local j; j=$(json_file PreToolUse Write "$SANDBOX/outside/a.c")
  set +e
  HOOK_STDERR=$(printf '%s' "$j" | env HOME="$HOME_DIR" PATH="$stub:$PATH" \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "$HOOKS_DIR/gate-guard.sh" 2>&1 >/dev/null)
  HOOK_EXIT=$?
  set -e
  assert_exit 2 git-rc0-empty-root-L1-block   # 재설계 전: rc0+빈ROOT → else fall-through → 스크래치패드 L0 로 샘
}

test_gt_48() { # [green 재설계#3] ROOT realpath 실패 → L1(원문 대체 금지). realpath 스텁 실패 + docs 파일이라 원문대체 시 L0 로 샜을 것.
  write_state UNSET
  local stub="$SANDBOX/stubbin"; mkdir -p "$stub" "$REPO/docs"
  printf '#!/bin/sh\nexit 1\n' > "$stub/realpath"; chmod +x "$stub/realpath"
  printf '#!/bin/sh\necho "%s"\n' "$REPO" > "$stub/git"; chmod +x "$stub/git"
  local j; j=$(json_file PreToolUse Write "$REPO/docs/x.md")
  set +e
  HOOK_STDERR=$(printf '%s' "$j" | env HOME="$HOME_DIR" PATH="$stub:$PATH" \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "$HOOKS_DIR/gate-guard.sh" 2>&1 >/dev/null)
  HOOK_EXIT=$?
  set -e
  assert_exit 2 realpath-fail-root-L1-block   # 재설계 전: realpath 실패 시 원문(ROOT) 대체 → docs 면제 L0 로 샘
}

# ── task-03b 최종 하드닝 (loop4): classify 잔여 fail-open 5건 능동 반증 ──────────────
test_gt_49() { # [green #1] canon rc=0 이지만 빈 출력(realpath 스텁) → 절대경로 아님 → CFILE 가드로 L1 차단
  # 재설계#1 전: CFILE="" 이 그대로 classify 로 흘러 오분류 가능 — 절대경로 가드가 빈/상대 출력을 끊는다.
  write_state UNSET
  local stub="$SANDBOX/stubbin"; mkdir -p "$stub" "$REPO/docs"
  printf '#!/bin/sh\nexit 0\n' > "$stub/realpath"; chmod +x "$stub/realpath"   # rc0 + 무출력
  local j; j=$(json_file PreToolUse Write "$REPO/docs/x.md")
  set +e
  HOOK_STDERR=$(printf '%s' "$j" | env HOME="$HOME_DIR" PATH="$stub:$PATH" \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "$HOOKS_DIR/gate-guard.sh" 2>&1 >/dev/null)
  HOOK_EXIT=$?
  set -e
  assert_exit 2 canon-empty-output-L1-block   # 가드 전: 빈 CFILE 로 분류 → docs 오면제 위험
}

test_gt_50() { # [green #2] 원본 경로에 /.git/ 컴포넌트 (.git 심링크로 canon 시 .git 소실) → 원문 검사로 L1
  # 심링크 canonicalization 이 repo/.git/hooks/x → 외부대상 으로 바꿔 .git 신호를 지우는 우회 차단.
  write_state UNSET
  mkdir -p "$SANDBOX/control/hooks" "$SANDBOX/proj"
  ln -s "$SANDBOX/control" "$SANDBOX/proj/.git"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$SANDBOX/proj/.git/hooks/evil")"
  assert_exit 2 origin-dotgit-symlink-L1-block   # 가드 전: canon 후 외부(.git 소실) → repo-밖 L0 로 샘
}

test_gt_51() { # [green #2] 미생성 .git gitdir 파일 직접 쓰기(basename .git) → 원문 검사로 L1
  # classify 내부 */.git/* 는 trailing 없는 basename .git 을 놓친다 — 원문 /$FILE_PATH/ 래핑이 닫는다.
  write_state UNSET
  mkdir -p "$SANDBOX/newproj"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$SANDBOX/newproj/.git")"
  assert_exit 2 origin-dotgit-basename-L1-block   # 가드 전: 조상 .git 없어 repo-밖 L0 로 샘
}

test_gt_52() { # [green #3] invalid cwd(부재 디렉토리) + 상대 file_path → 경로 의미 확정 불가 → L1
  # 가드 전: cwd→$PWD 폴백으로 상대경로가 러너 cwd 기준(하네스 repo docs)으로 canon 돼 docs L0 로 샜을 수 있음.
  write_state UNSET
  local j; j=$(jq -cn --arg f "docs/x.md" --arg c "$SANDBOX/does-not-exist-xyz" --arg s "$SID" \
    '{hook_event_name:"PreToolUse", tool_name:"Write", tool_input:{file_path:$f}, cwd:$c, session_id:$s}')
  run_hook gate-guard.sh "$j"
  assert_exit 2 invalid-cwd-relative-L1-block
}

test_gt_53() { # [green #4] HOME=/ (루트 붕괴) → is_claude_deploy_path 판별불가(rc2) → repo-밖 파일도 L1
  # 가드 전: home_claude=/.claude 접두 비교가 어긋나 rc1(면제) → 스크래치패드 L0. HOME 붕괴를 rc2 로 닫는다.
  write_state UNSET
  mkdir -p "$SANDBOX/outside"
  local j; j=$(json_file PreToolUse Write "$SANDBOX/outside/x.sh")
  set +e
  HOOK_STDERR=$(printf '%s' "$j" | env HOME="/" \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null XDG_CONFIG_HOME="$XDG_DIR" \
    bash "$HOOKS_DIR/gate-guard.sh" 2>&1 >/dev/null)
  HOOK_EXIT=$?
  set -e
  assert_exit 2 home-root-collapse-L1-block
}

test_gt_54() { # [green 정합#5] 정상 회귀: valid cwd + 상대 docs 경로 → 여전히 L0 통과(가드가 정상경로 안 깬다)
  write_state UNSET
  mkdir -p "$REPO/docs"
  local j; j=$(jq -cn --arg f "docs/task.md" --arg c "$REPO" --arg s "$SID" \
    '{hook_event_name:"PreToolUse", tool_name:"Write", tool_input:{file_path:$f}, cwd:$c, session_id:$s}')
  run_hook gate-guard.sh "$j"
  assert_exit 0 valid-cwd-relative-docs-L0-pass
}

test_gt_54b() { # [green 정합#5] 정상 회귀: repo-밖 스크래치패드(정상 HOME) → 여전히 L0 통과
  write_state UNSET
  mkdir -p "$SANDBOX/outside"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$SANDBOX/outside/packet.md")"
  assert_exit 0 scratchpad-regression-L0-pass
}

test_gt_55() { # [v4] SPEC=1·MODE=UNSET L1 차단 = 자율성 2택(auto/lazy) 안내 + 구 모드명 부재
  write_state UNSET
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 unset-2choice-block
  assert_stderr_match 'MODE=UNSET' choice-state
  assert_stderr_match 'auto' choice-auto
  assert_stderr_match 'lazy' choice-lazy
  assert_stderr_match '이해 게이트' choice-lazy-desc
  assert_stderr_match 'set-state' choice-record-cmd
  assert_stderr_no_match 'pair|refactor|fast|auto-implements|lazy-write|WRITE_PHASE' choice-no-old-mode
}

test_gt_58() { # [v4] SPEC=0 → L1 차단: 인터뷰→명세 합의 안내 + 긴급 경로 안내 (모드보다 선행)
  write_state UNSET 0 0 0
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 spec0-block
  assert_stderr_match 'SPEC=0' spec0-state
  assert_stderr_match 'spec-approved' spec0-record-cmd
  assert_stderr_match 'requirement-spec' spec0-doc
  assert_stderr_match 'emergency' spec0-emergency-path
}

test_gt_58b() { # [v4] SPEC=0 + MODE=auto (직전 모드 잔존) → 여전히 차단 — SPEC 게이트가 모드보다 선행
  write_state auto 0 0 0
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 spec0-mode-set-still-block
  assert_stderr_match 'SPEC=0' spec0-mode-set-msg
}

test_gt_58c() { # [v4] SPEC=0 PostToolUse → 비차단(exit 0) — Post 는 관측만
  write_state UNSET 0 0 0
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PostToolUse Write "$REPO/src/a.c")"
  assert_exit 0 spec0-post-pass
}

test_gt_59() { # [v4] 긴급 전이 시나리오: log.md 선행 + set-state emergency 후 → L1 통과 (fail-open 아닌 명시적 상태 기록)
  write_state UNSET 0 0 0
  mkdir -p "$REPO/docs/plans/em"; echo l > "$REPO/docs/plans/em/log.md"
  echo "TASK_PATH=$REPO/docs/plans/em" >> "$STATE"
  set +e; env HOME="$HOME_DIR" bash "$HOOKS_DIR/set-state.sh" emergency "$STATE" >/dev/null 2>&1; set -e
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 0 emergency-then-pass
  assert_state DEBT 1 emergency-debt-standing
}

# ── 최종 감사 blocker #1: 상태파일 Claude Edit/Write 하드 거부 (state-lib 소유) ──────────
test_gt_56() { # [green #1] 상태파일(.claude/lazymode/<sid>) Edit/Write/MultiEdit → 하드 거부(exit 2, MODE 무관)
  # 수정 전: classify 의 상태파일 L0 면제로 Edit/Write 가 통과(exit 0) → Claude 가 MODE 직접 써서 모드게이트 우회.
  # MODE=auto 로 둬 "MODE 무관 차단"을 입증(revert 시 auto 는 게이트 없어 exit 0 로 red).
  write_state auto
  run_hook gate-guard.sh "$(json_file PreToolUse Edit "$STATE")"
  assert_exit 2 state-edit-hardblock
  assert_stderr_match '훅 소유' state-edit-msg
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$STATE")"
  assert_exit 2 state-write-hardblock
  run_hook gate-guard.sh "$(json_file PreToolUse MultiEdit "$STATE")"
  assert_exit 2 state-multiedit-hardblock
}

test_gt_56b() { # [v4 구현리뷰 codex#1] 상태파일 대상 Bash **쓰기**(sed -i)는 하드 차단 — set-state 유일 기록 계약
  write_state lazy 0
  run_hook gate-guard.sh "$(json_bash "sed -i 's/MODE=lazy/MODE=auto/' .claude/lazymode/$SID")"
  assert_exit 2 state-bash-write-block
  assert_stderr_match 'set-state' state-bash-write-msg
}

test_gt_56d() { # [v4] set-state.sh 경유 Bash 는 허용(유일 정당 경로) + 상태파일 읽기(grep, 2>/dev/null 리다이렉트)도 통과
  write_state lazy 0
  run_hook gate-guard.sh "$(json_bash "bash ~/.claude/hooks/set-state.sh gate-pass .claude/lazymode/$SID")"
  assert_exit 0 state-bash-setstate-pass
  run_hook gate-guard.sh "$(json_bash "grep MODE .claude/lazymode/$SID 2>/dev/null")"
  assert_exit 0 state-bash-read-pass
}

test_gt_56e() { # [post-fix I1 오탐 회귀] 세미콜론 뒤 상태 읽기(grep) + 앞의 무관한 rm → 차단 안 함(패턴이 ;를 넘지 않음)
  write_state auto
  run_hook gate-guard.sh "$(json_bash "rm -f /tmp/unrelated-x; grep MODE .claude/lazymode/$SID")"
  assert_exit 0 state-bash-semicolon-read-pass
}

test_gt_56f() { # [post-fix I1] lock 점유(상태 검증 불가)여도 상태파일 쓰기(sed -i)는 차단 — 검사가 검증보다 선행
  write_state lazy 0
  exec 8>>"$STATE.lock"; flock -x 8
  run_hook gate-guard.sh "$(json_bash "sed -i 's/MODE=lazy/MODE=auto/' .claude/lazymode/$SID")"
  flock -u 8 2>/dev/null || true; exec 8>&-
  assert_exit 2 state-bash-write-block-under-lock
}

test_gt_60c() { # [post-fix I2] marker 내용(새 작업 폴더) → 인계 리셋이 TASK_PATH 도 복원
  write_state auto
  mkdir -p "$REPO/docs/plans/nx"
  printf '%s\n' "$REPO/docs/plans/nx" > "$STATE.reset-pending"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 marker-taskpath-block
  assert_state TASK_PATH "$REPO/docs/plans/nx" marker-taskpath-restored
}

test_gt_60() { # [v4 구현리뷰 codex#2] reset-pending marker → gate-guard 가 리셋 인계 성공 → marker 제거 + UNSET 게이트
  write_state auto                                     # 직전 작업 잔존: SPEC=1·MODE=auto (marker 없으면 통과했을 상태)
  : > "$STATE.reset-pending"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 resetpending-handoff-block             # 인계 리셋 후 SPEC=0 → 차단 (잔존 상태로 통과 금지)
  [ ! -e "$STATE.reset-pending" ] || fail resetpending-marker-cleared
  assert_state SPEC 0 resetpending-spec-reset
  assert_state MODE UNSET resetpending-mode-reset
}

test_gt_60b() { # [v4] reset-pending + 리셋 재시도도 실패(lock 점유) → fail-closed 차단
  write_state auto
  : > "$STATE.reset-pending"
  mkdir -p "$REPO/src"
  exec 8>>"$STATE.lock"; flock -x 8
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  flock -u 8 2>/dev/null || true; exec 8>&-
  assert_exit 2 resetpending-fail-block
  assert_stderr_match 'reset-pending' resetpending-fail-msg
}

test_gt_56c() { # [green #1] 상태파일 Edit PostToolUse 도달 → 차단 불가하나 감사 경고(관측)
  write_state auto
  run_hook gate-guard.sh "$(json_file PostToolUse Edit "$STATE")"
  assert_exit 0 state-edit-post-noop
  assert_stderr_match '경고' state-edit-post-warn
}

# ── 최종 감사 blocker #6: 정책 경로 앵커 — $ROOT 직속만 정책, docs 하위 동명 디렉토리는 순수 문서 ──
test_gt_57() { # [green #6] docs 하위 hooks/ 이름 디렉토리(임의 깊이) = 순수 문서 → L0
  # 수정 전: is_docs_exempt after-컴포넌트 매칭이 docs 하위 임의 위치 hooks/ 를 L1 앵커 → 순수문서 오차단(exit 2, revert red).
  write_state UNSET
  mkdir -p "$REPO/docs/foo/hooks"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/docs/foo/hooks/design.md")"
  assert_exit 0 docs-nested-hooks-dir-L0-pass
}

test_gt_57b() { # [green #6] repo 루트 직속 정책 디렉토리($ROOT/hooks) → L1 (정책, docs 밖 — 앵커 유지 회귀가드)
  write_state UNSET
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/hooks/gate-guard.sh")"
  assert_exit 2 root-hooks-policy-L1-block
}

# ═══ U6 · 설계 docs/plans/2026-12-18/record-keeping/design.md 3.2 (F4 · A6) — gate-guard 의 reset-pending 인계 ═══════════
#   차례 = 상태 검증 → 인계. 표지를 **전체로** 읽는다: 한 줄 · 비지 않은 절대 경로 · CR 없음 → state_task_register(rc 0·10·11 이면 표지 삭제).
#   그 밖(빈 표지 · 여러 줄 · 상대 경로 · CR) → 지금 작업만 리셋(MODE UNSET SPEC 0 PENDING_GATE 0 — TASK_PATH 그대로 · 보관 없음) + 표지 삭제.
#   이 묶음(설계 11절 차례 5)에서 task-mode-guard 는 아직 옛 동작이라 표지는 손으로 만든다.
#   바탕: auto · SPEC=1 · DEBT=1 · TASK_PATH=a · 보관 줄 c(SPEC=1 lazy PENDING=0). 폴더는 모두 실재(log.md 포함).
_gt_rp_dir() { local d="$REPO/docs/plans/2026-12-18/$1"; mkdir -p "$d"; printf 'l\n' > "$d/log.md"; (cd "$d" && pwd -P); }
_gt_rp_base() { # → GT_A GT_C GT_N
  GT_A=$(_gt_rp_dir a); GT_C=$(_gt_rp_dir c); GT_N=$(_gt_rp_dir n)
  write_state auto 0 1 1
  printf 'TASK_PATH=%s\n' "$GT_A" >> "$STATE"
  printf 'PARKED=1 lazy 0 %s\n' "$GT_C" >> "$STATE"
  mkdir -p "$REPO/src"
}
_gt_has_line() { grep -qxF -- "$1" "$STATE" || { echo "  [dbg] 줄 없음: $1 | state=$(tr '\n\r' '|~' < "$STATE" | head -c 400)"; fail "$2"; }; }
_gt_parked_n() { grep -c '^PARKED=' "$STATE" 2>/dev/null || true; }
_gt_reset_current_only() { # <assert-prefix> — 리셋 쪽 결과: 지금 작업만 UNSET, TASK_PATH 그대로, 보관 줄은 c 하나, 표지 없음
  assert_state MODE UNSET "$1-mode"
  assert_state SPEC 0 "$1-spec"
  assert_state PENDING_GATE 0 "$1-pending"
  assert_state TASK_PATH "$GT_A" "$1-taskpath-kept"
  assert_state DEBT 1 "$1-debt-kept"
  [ "$(_gt_parked_n)" = "1" ] || { echo "  [dbg] parked=$(_gt_parked_n)"; fail "$1-no-new-parked"; }
  _gt_has_line "PARKED=1 lazy 0 $GT_C" "$1-old-parked-kept"
  [ ! -e "$STATE.reset-pending" ] || fail "$1-marker-cleared"
}

test_gt_70() { # [U6 · 3.2] 한 줄 절대 경로 표지 → 그 폴더 등록: TASK_PATH=n·UNSET, 앞 작업 a 는 PARKED=1 auto 0 a 로 보관, 표지 삭제, L1 차단
  _gt_rp_base
  printf '%s\n' "$GT_N" > "$STATE.reset-pending"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 rp-one-block
  assert_state TASK_PATH "$GT_N" rp-one-taskpath
  assert_state MODE UNSET rp-one-mode
  assert_state SPEC 0 rp-one-spec
  assert_state DEBT 1 rp-one-debt-kept
  _gt_has_line "PARKED=1 auto 0 $GT_A" rp-one-prev-parked
  _gt_has_line "PARKED=1 lazy 0 $GT_C" rp-one-old-parked-kept
  [ "$(_gt_parked_n)" = "2" ] || fail rp-one-parked-count
  [ ! -e "$STATE.reset-pending" ] || fail rp-one-marker-cleared
  if ls -d "$STATE".corrupt-* >/dev/null 2>&1; then fail rp-one-no-quarantine; fi
}

test_gt_71() { # [U6 · F4 · 7.2] 두 줄 표지(/n, PARKED…) → 첫 줄을 등록하지 않고 지금 작업만 리셋(TASK_PATH 그대로 · 보관 늘지 않음 · 꾸민 줄 없음)
  _gt_rp_base
  printf '%s\nPARKED=1 auto 0 %s\n' "$GT_N" "$GT_N" > "$STATE.reset-pending"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 rp-multi-block
  _gt_reset_current_only rp-multi
  assert_file_not_contains "$STATE" "$GT_N" rp-multi-no-first-line
}

test_gt_72() { # [U6 · F4 · 7.2] 빈 표지 → 지금 작업만 리셋(TASK_PATH 그대로 · 보관 없음)
  _gt_rp_base
  : > "$STATE.reset-pending"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 rp-empty-block
  _gt_reset_current_only rp-empty
}

test_gt_73() { # [U6 · 3.2] 상대 경로 한 줄 표지 → 등록하지 않고 지금 작업만 리셋
  _gt_rp_base
  printf 'docs/plans/2026-12-18/n\n' > "$STATE.reset-pending"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 rp-relative-block
  _gt_reset_current_only rp-relative
}

test_gt_74() { # [U6 · 3.2] CR 이 든 한 줄 표지 → 등록하지 않고 지금 작업만 리셋
  _gt_rp_base
  printf '%s\r\n' "$GT_N" > "$STATE.reset-pending"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 rp-cr-block
  _gt_reset_current_only rp-cr
  assert_file_not_contains "$STATE" "$GT_N" rp-cr-not-registered
}

test_gt_75() { # [U6 · 3.2 rc 10] 표지 = 지금 작업(TASK_PATH) → 등록 rc 10: 상태 바이트 그대로, 표지 삭제(같은 폴더 재진입 = 무변경 — 3.1)
  # 종전(첫 줄을 읽어 리셋)과 다른 동작이다 — 종전 훅은 이 장면에서 UNSET 으로 리셋해 막았다(메인 결정 2026-12-18: 설계 3.2 유지, 직접 경로 task-mode-guard 의 같은 폴더 재진입 무변경과 맞춤).
  _gt_rp_base
  cp "$STATE" "$SANDBOX/before"
  printf '%s\n' "$GT_A" > "$STATE.reset-pending"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 0 rp-current-pass
  cmp -s "$SANDBOX/before" "$STATE" || { echo "  [dbg] state=$(tr '\n' '|' < "$STATE")"; fail rp-current-bytes; }
  [ ! -e "$STATE.reset-pending" ] || fail rp-current-marker-cleared
}

test_gt_76() { # [U6 · 3.2 rc 11] 표지 = 보관된 작업 c → 등록 rc 11: 상태 바이트 그대로(자동 전환 없음), 표지 삭제
  _gt_rp_base
  cp "$STATE" "$SANDBOX/before"
  printf '%s\n' "$GT_C" > "$STATE.reset-pending"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 0 rp-parked-pass
  cmp -s "$SANDBOX/before" "$STATE" || { echo "  [dbg] state=$(tr '\n' '|' < "$STATE")"; fail rp-parked-bytes; }
  [ ! -e "$STATE.reset-pending" ] || fail rp-parked-marker-cleared
}

test_gt_77() { # [U6 · A6 차례 · 7.2] SCHEMA=4 파일 + 한 줄 절대 경로 표지 → 검증(격리) 뒤 인계: 격리 하나, 새 파일 SCHEMA=5·TASK_PATH=n·SPEC=0·보관 없음, 표지 삭제
  local a n; a=$(_gt_rp_dir a); n=$(_gt_rp_dir n)
  printf 'SCHEMA=4\nMODE=auto\nSPEC=1\nPENDING_GATE=0\nDEBT=0\nTASK_PATH=%s\n' "$a" > "$STATE"
  printf '%s\n' "$n" > "$STATE.reset-pending"
  mkdir -p "$REPO/src"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 rp-a6-block
  [ "$(find "$STATE_DIR" -maxdepth 1 -name "$SID.corrupt-*" | wc -l | tr -d ' ')" = "1" ] || fail rp-a6-one-quarantine
  assert_state SCHEMA 5 rp-a6-schema
  assert_state TASK_PATH "$n" rp-a6-taskpath
  assert_state SPEC 0 rp-a6-spec
  assert_state MODE UNSET rp-a6-mode
  [ "$(_gt_parked_n)" = "0" ] || fail rp-a6-no-parked            # 옛 파일의 합의(SPEC=1·a)가 보관 줄로 넘어오지 않는다(R6)
  [ ! -e "$STATE.reset-pending" ] || fail rp-a6-marker-cleared    # 고장 내기: 인계를 검증 앞으로 되돌리면 rc 6 으로 표지가 남는다
}

test_gt_78() { # [U6 · 3.2] 잠금 점유 + 한 줄 표지 → Pre 차단, 문구에 reset-pending, 상태 바이트 그대로, 표지 그대로 남음
  _gt_rp_base
  cp "$STATE" "$SANDBOX/before"
  printf '%s\n' "$GT_N" > "$STATE.reset-pending"; cp "$STATE.reset-pending" "$SANDBOX/marker"
  exec 8>>"$STATE.lock"; flock -x 8
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  flock -u 8 2>/dev/null || true; exec 8>&-
  assert_exit 2 rp-lock-block
  assert_stderr_match 'reset-pending' rp-lock-msg
  cmp -s "$SANDBOX/before" "$STATE" || fail rp-lock-state-bytes
  cmp -s "$SANDBOX/marker" "$STATE.reset-pending" || fail rp-lock-marker-kept
}

test_gt_79() { # [U6 · 3.2] 끝 개행 없는 한 줄 표지(`X`)도 한 줄로 본다(메인 결정 2026-12-18) → 그 폴더 등록 + 앞 작업 보관, 표지 삭제
  _gt_rp_base
  printf '%s' "$GT_N" > "$STATE.reset-pending"
  run_hook gate-guard.sh "$(json_file PreToolUse Write "$REPO/src/a.c")"
  assert_exit 2 rp-nonl-block
  assert_state TASK_PATH "$GT_N" rp-nonl-taskpath
  assert_state MODE UNSET rp-nonl-mode
  assert_state SPEC 0 rp-nonl-spec
  _gt_has_line "PARKED=1 auto 0 $GT_A" rp-nonl-prev-parked
  [ "$(_gt_parked_n)" = "2" ] || fail rp-nonl-parked-count
  [ ! -e "$STATE.reset-pending" ] || fail rp-nonl-marker-cleared
}

# ═══ U8 · U9 · U10 · 설계 docs/plans/2026-12-18/record-keeping/design.md 4.4 · 7.5 — gate-guard Bash 분기 ══════════════════
#   이 묶음은 gate-guard 에 넘기는 **Bash 명령 문자열**만 본다(set-state 는 실행되지 않는다) — task-switch·task-close·tasks 가
#   set-state 에 아직 없어도 선다(설계 11절 "기대는 것").
#   정규화(`bash_cmd_normalize`)는 설계 4.4절에서 gate-guard.sh(훅 본문) 안에 놓인다 — source 하면 훅이 돈다. 그래서 정규화도
#   훅을 실제 입력으로 돌려 겉 동작(exit 코드 · stdout JSON · stderr)으로 본다(줄 잇기 꼴은 /bin/bash 로 따로 — test_gt_87).
#   승인 창 = stdout JSON 의 .hookSpecificOutput.permissionDecision == "ask" 이고 exit 0(글자 포함만 보지 않는다 — jq 로 파싱).
#   워커 = 입력에 비지 않은 agent_id. 차단 = exit 2 + 문구 + 상태 파일 바이트 무변경.
_gt_bj() { # <command> [agent_id] — Bash PreToolUse 입력(agent_id 를 주면 워커 꼴)
  jq -cn --arg cmd "$1" --arg c "$REPO" --arg s "$SID" --arg ag "${2-}" --arg has "${2+1}" \
    '{hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$cmd}, cwd:$c, session_id:$s}
     + (if $has == "1" then {agent_id:$ag, agent_type:"general-purpose"} else {} end)'
}
_gt_brun() { # <json> [셸 — 기본 bash] → HOOK_EXIT · HOOK_STDOUT · HOOK_STDERR (stdout 과 stderr 를 따로 잡는다)
  local sh="${2:-bash}" ef="$SANDBOX/.gt-brun-err"
  set +e
  HOOK_STDOUT=$(printf '%s' "$1" | env HOME="$HOME_DIR" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    XDG_CONFIG_HOME="$XDG_DIR" "$sh" "$HOOKS_DIR/gate-guard.sh" 2>"$ef")
  HOOK_EXIT=$?
  set -e
  HOOK_STDERR=$(cat "$ef" 2>/dev/null || true)
}
_gt_bdbg() { # <command>
  echo "  [dbg] cmd=$(printf '%s' "$1" | tr '\n\t' '~^' | head -c 200) exit=$HOOK_EXIT stdout=$(printf '%s' "$HOOK_STDOUT" | head -c 200) stderr=$(printf '%s' "$HOOK_STDERR" | head -c 200)"
}
_gt_decision() { # → stdout JSON 의 permissionDecision(파싱 실패·없음 = 빈 값)
  printf '%s' "$HOOK_STDOUT" | jq -r '.hookSpecificOutput.permissionDecision // empty' 2>/dev/null || true
}
_gt_expect_ask() { # <command> <assert-id> — exit 0 · permissionDecision ask · hookEventName PreToolUse · 이유 문구 · 상태 바이트 그대로
  local ev rs
  [ "$HOOK_EXIT" = "0" ] || { _gt_bdbg "$1"; fail "$2-exit0"; }
  [ "$(_gt_decision)" = "ask" ] || { _gt_bdbg "$1"; fail "$2-ask"; }
  ev=$(printf '%s' "$HOOK_STDOUT" | jq -r '.hookSpecificOutput.hookEventName // empty' 2>/dev/null || true)
  [ "$ev" = "PreToolUse" ] || { _gt_bdbg "$1"; fail "$2-event"; }
  rs=$(printf '%s' "$HOOK_STDOUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null || true)
  case "$rs" in "[gate-guard]"*) ;; *) _gt_bdbg "$1"; fail "$2-reason" ;; esac
  cmp -s "$SANDBOX/gt-before" "$STATE" || { _gt_bdbg "$1"; fail "$2-state-bytes"; }
}
_gt_expect_no_ask() { # <command> <assert-id> — exit 0 · stdout 에 permissionDecision 없음 · 워커 차단 문구 없음
  [ "$HOOK_EXIT" = "0" ] || { _gt_bdbg "$1"; fail "$2-exit0"; }
  if printf '%s' "$HOOK_STDOUT" | grep -q 'permissionDecision'; then _gt_bdbg "$1"; fail "$2-no-ask"; fi
  if printf '%s' "$HOOK_STDERR" | grep -q '상태 기록은 메인만'; then _gt_bdbg "$1"; fail "$2-no-block-msg"; fi
}
_gt_expect_worker_block() { # <command> <assert-id> — exit 2 · 차단 문구 · ask 아님 · 상태 바이트 그대로
  [ "$HOOK_EXIT" = "2" ] || { _gt_bdbg "$1"; fail "$2-exit2"; }
  printf '%s' "$HOOK_STDERR" | grep -q '상태 기록은 메인만' || { _gt_bdbg "$1"; fail "$2-msg"; }
  if printf '%s' "$HOOK_STDOUT" | grep -q 'permissionDecision'; then _gt_bdbg "$1"; fail "$2-not-ask"; fi
  cmp -s "$SANDBOX/gt-before" "$STATE" || { _gt_bdbg "$1"; fail "$2-state-bytes"; }
}
_gt_bbase() { write_state auto; cp "$STATE" "$SANDBOX/gt-before"; }   # 합의된 auto — 차단·승인 창이 모드 게이트 때문이 아님을 보이려고
_gt_main_ask_all() { # <assert-prefix> <command>... — 메인(agent_id 없음)으로 하나씩 돌려 모두 ask
  local p="$1" i=0 c; shift
  for c in "$@"; do i=$((i+1)); _gt_brun "$(_gt_bj "$c")"; _gt_expect_ask "$c" "$p-$i"; done
}
_gt_main_no_ask_all() { # <assert-prefix> <command>...
  local p="$1" i=0 c; shift
  for c in "$@"; do i=$((i+1)); _gt_brun "$(_gt_bj "$c")"; _gt_expect_no_ask "$c" "$p-$i"; done
}
_gt_worker_block_all() { # <assert-prefix> <command>... — 워커(agent_id w1)로 하나씩 돌려 모두 exit 2
  local p="$1" i=0 c; shift
  for c in "$@"; do i=$((i+1)); _gt_brun "$(_gt_bj "$c" w1)"; _gt_expect_worker_block "$c" "$p-$i"; done
}
_gt_worker_pass_all() { # <assert-prefix> <command>...
  local p="$1" i=0 c; shift
  for c in "$@"; do i=$((i+1)); _gt_brun "$(_gt_bj "$c" w1)"; _gt_expect_no_ask "$c" "$p-$i"; done
}

# ── U8 · 메인의 전환 승인 창 (설계 4.4 "전환 승인 창" · 7.5 승인 창·2>&1·메인 메타 꼴) ──────────────────────────────────
test_gt_80() { # [U8 · 7.5] 메인의 task-switch 는 따옴표·역슬래시·줄 잇기로 감싸도 승인 창(ask · exit 0)이다
  _gt_bbase
  _gt_main_ask_all ts-ask \
    'bash ~/.claude/hooks/set-state.sh task-switch /x' \
    'bash ~/.claude/hooks/set-state.sh "task-switch" /x' \
    'bash ~/.claude/hooks/set-state.sh task\-switch /x' \
    $'bash ~/.claude/hooks/set-state.sh \\\ntask-switch /x' \
    "bash ~/.claude/hooks/set-state.sh 'task'-switch /x"
}

test_gt_81() { # [U8 · 7.5 지적 8] 메인의 task-switch 에 2>&1 · 상태 파일 인자가 붙어도 차단(exit 2)이 아니라 승인 창(ask · exit 0)이다
  _gt_bbase
  _gt_main_ask_all ts-redir-ask \
    'bash ~/.claude/hooks/set-state.sh task-switch /x 2>&1' \
    "bash ~/.claude/hooks/set-state.sh task-switch /x .claude/lazymode/$SID 2>&1"
}

test_gt_82() { # [U8 · 7.5 지적 1] 메인이 set-state 하위 명령을 글자 그대로 읽을 수 없게 쓰면(ANSI-C·명령 치환·매개변수 확장·백틱·중괄호·xargs·eval) 승인 창이다
  _gt_bbase
  _gt_main_ask_all meta-ask \
    "bash hooks/set-state.sh \$'\\x74ask-switch' /p" \
    "bash hooks/set-state.sh \$'\\x67ate-pass'" \
    'echo gate-pass | xargs bash hooks/set-state.sh' \
    'bash hooks/set-state.sh $(echo gate-pass)' \
    'bash hooks/set-state.sh `echo spec-approved`' \
    'bash hooks/set-state.sh spec-approve${x:-d}' \
    'bash hooks/set-state.sh task-swi$(printf tch) /p' \
    'bash hooks/set-state.sh task-{switch,x} /x' \
    'c=gate-pass; bash hooks/set-state.sh $c' \
    "printf '%s\\n' hooks/set-state.sh | xargs -I{} bash {} gate-pass" \
    "eval 'bash hooks/set-state.sh gate'-pass"
  # RK-FIX2: 쪼갠 이름 꼴(set-stat$'\x65'.sh)은 이름이 아니다(받아들인 한계) — 그 줄을 뺐다.
  # 마지막 eval 꼴은 설계 4.4 메인 모의 목록에는 없고 조건식 "(HAS 그리고 낱말 xargs·eval)"에서 나온 기대다.
}

test_gt_83() { # [U8 · 7.5 대조군] 메인의 실제 기록 꼴 다섯($ 포함)과 하위 명령이 글자 그대로인 기록 명령은 묻지 않는다(exit 0 · ask 없음)
  # 고장 내기 대상: 메인 조건을 "HAS 그리고 META"로 넓히면 앞 다섯이 ask 가 되어 실패한다.
  _gt_bbase
  _gt_main_no_ask_all real-no-ask \
    'bash ~/.claude/hooks/set-state.sh spec-approved .claude/lazymode/abc' \
    'PATH="$HOME/.claude/harness-compat/bin:$PATH" bash "$HOME/.claude/hooks/set-state.sh" gate-pass .claude/lazymode/abc' \
    'S=.claude/lazymode/abc; bash ~/.claude/hooks/set-state.sh spec-approved $S; echo rc=$?; bash ~/.claude/hooks/set-state.sh mode auto $S; cat $S' \
    'export PATH="$HOME/.claude/harness-compat/bin:$PATH"; SF=.claude/lazymode/abc; bash ~/.claude/hooks/set-state.sh spec-approved $SF' \
    'F=.claude/lazymode/abc; bash ~/.claude/hooks/set-state.sh spec-approved $F 2>&1 | tail -1' \
    "bash hooks/set-state.sh mode \$'\\x61uto'" \
    'bash ~/.claude/hooks/set-state.sh gate-pass' \
    'bash ~/.claude/hooks/set-state.sh emergency' \
    'bash ~/.claude/hooks/set-state.sh debt-clear' \
    'bash ~/.claude/hooks/set-state.sh mode lazy'
}

test_gt_84() { # [U8 · 7.5 대조군] 메인의 tasks · task-close(승인 창 없음 — 10.1절 11) · 읽기 꼴은 묻지 않는다
  _gt_bbase
  _gt_main_no_ask_all other-no-ask \
    'bash ~/.claude/hooks/set-state.sh tasks' \
    'bash ~/.claude/hooks/set-state.sh task-close /x' \
    'cat hooks/set-state.sh' \
    'git diff hooks/set-state.sh | head' \
    'f=hooks/set-state.sh; cat $f' \
    'grep -n "\$STATE" hooks/set-state.sh'
}

test_gt_85() { # [U8 · 7.5] 승인 창은 상태 검증보다 앞 — 잠금을 쥔 채여도 메인 task-switch 는 ask · exit 0
  _gt_bbase
  exec 8>>"$STATE.lock"; flock -x 8
  _gt_brun "$(_gt_bj 'bash ~/.claude/hooks/set-state.sh task-switch /x')"
  flock -u 8 2>/dev/null || true; exec 8>&-
  _gt_expect_ask 'task-switch under lock' ts-lock-ask
}

test_gt_86() { # [U8 · 4.4 "넘치게 묻는 쪽"] set-state 와 task-switch 글자가 한 명령에 있으면 읽기·출력이어도 묻는다(받아들인 동작으로 고정)
  # 설계 4.4: `echo task-switch; cat set-state.sh` · `grep -n task-switch hooks/set-state.sh` 도 묻는다 — 패턴을 task-switc[h] 로 쓰면 비켜 간다.
  _gt_bbase
  _gt_main_ask_all over-ask \
    'echo task-switch; cat set-state.sh' \
    'grep -n task-switch hooks/set-state.sh'
  _gt_main_no_ask_all over-ask-dodge 'grep -n task-switc[h] hooks/set-state.sh'
}

test_gt_87() { # [U8·U9 · 4.4 정규화 ① · 7.5 고장 내기] 줄 잇기(역슬래시+개행) 지우기는 macOS /bin/bash 3.2 에서도 돈다 — 워커의 줄 잇기 꼴이 막힌다
  # 줄 잇기를 지우지 않으면 정규화 뒤 `set-state.sh` 와 `task-close` 사이에 개행이 남아 OLD(줄마다 grep)가 서지 않는다 →
  #   이 꼴은 META·VERBMETA·SPLIT 어디에도 걸리지 않아 통과한다. 개정 3의 "${c//$'\\\n'/}" 는 3.2 에서 아무것도 지우지 않았다(설계 4.4).
  [ -x /bin/bash ] || skip_test no-bin-bash
  _gt_bbase
  local c=$'bash hooks/set-state.sh \\\ntask-close /p'
  _gt_brun "$(_gt_bj "$c" w1)" /bin/bash
  _gt_expect_worker_block "$c" linecont-binbash-worker
  c=$'bash hooks/set-state.sh \\\nspec-approved'
  _gt_brun "$(_gt_bj "$c" w1)" /bin/bash
  _gt_expect_worker_block "$c" linecont-binbash-worker2
  # 대조군: 줄 잇기 없이 그냥 두 줄(개행만)이면 set-state 의 첫 인자가 아니다 — 하위 명령이 아닌 다음 명령으로 본다.
  c=$'bash hooks/set-state.sh tasks\necho spec-approved'
  _gt_brun "$(_gt_bj "$c" w1)" /bin/bash
  _gt_expect_no_ask "$c" linecont-binbash-plain-newline
}

# ── U9 · 워커(agent_id)의 상태 기록 명령 차단 (설계 4.4 "워커 차단" · 7.5 워커 차단) ────────────────────────────────
test_gt_90() { # [U9 · 4.4 막는 예 13건] 워커는 실행 꼴(/bin/bash·env·{ }·if·nice·!·bash -c·따옴표·역슬래시·줄 잇기·탭)과 무관하게 set-state 기록 명령을 부를 수 없다(exit 2)
  _gt_bbase
  _gt_worker_block_all wk-block13 \
    'bash ~/.claude/hooks/set-state.sh spec-approved' \
    '/bin/bash ~/.claude/hooks/set-state.sh gate-pass' \
    'env bash hooks/set-state.sh mode lazy x' \
    '{ bash hooks/set-state.sh gate-pass; }' \
    'if true; then bash hooks/set-state.sh gate-pass; fi' \
    'nice -n 5 bash hooks/set-state.sh debt-clear' \
    '! bash hooks/set-state.sh emergency' \
    'bash hooks/set-state.sh "task-switch" /p' \
    'bash hooks/set-state.sh task\-switch /p' \
    $'bash hooks/set-state.sh \\\ntask-close /p' \
    "bash -c 'bash set-state.sh mode auto'" \
    "bash \$'set-state.sh' gate-pass" \
    $'bash hooks/set-state.sh mode\tauto'
}

test_gt_91() { # [U9 · 지적 1] 워커가 ANSI-C·xargs·명령 치환·백틱·매개변수 확장으로 하위 명령을 숨겨도 막힌다(exit 2)
  # 고장 내기 대상: "HAS 그리고 META"를 빼면 $(echo gate-pass) 꼴이 통과해 실패한다.
  # RK-FIX2: 쪼갠 이름 꼴(set-stat$'\x65'.sh)은 이름이 아니다(받아들인 한계) — 그 줄을 뺐다.
  _gt_bbase
  _gt_worker_block_all wk-block9 \
    "bash hooks/set-state.sh \$'\\x74ask-switch' /p" \
    "bash hooks/set-state.sh \$'\\x67ate-pass'" \
    'echo gate-pass | xargs bash hooks/set-state.sh' \
    'bash hooks/set-state.sh $(echo gate-pass)' \
    'bash hooks/set-state.sh `echo spec-approved`' \
    'bash hooks/set-state.sh spec-approve${x:-d}' \
    'bash hooks/set-state.sh task-swi$(printf tch) /p' \
    "bash hooks/set-state.sh mode \$'\\x61uto'"
}

test_gt_92() { # [U9 · 4.4 더 본 꼴 5건] 워커가 이름·하위 명령을 변수·xargs·중괄호·eval 로 만들어도 막힌다 — HAS·META 는 명령 전체에서 본다(조각 단위 아님)
  _gt_bbase
  _gt_worker_block_all wk-block5 \
    'c=set-state.sh; bash hooks/$c gate-pass' \
    "printf '%s\\n' hooks/set-state.sh | xargs -I{} bash {} gate-pass" \
    'bash hooks/set-state.sh gate-{pass,x}' \
    "eval 'bash hooks/set-state.sh gate'-pass" \
    'c=gate-pass; bash hooks/set-state.sh $c'
}

test_gt_93() { # [U9 · 4.4 "넘치게 막는 것"] set-state 글자와 변수가 한 명령에 있거나 기록 하위 명령 글자를 그대로 검색하는 워커 명령은 막힌다(받아들인 동작으로 고정)
  # 설계 4.4·7.5: 변수 꼴은 조각 단위로 바꾸면 f=…; cat $f 가 통과해 이 시험이 실패한다(명령 전체 판정 고정).
  #   검색 글자 그대로(`grep "set-state.sh gate-pass"`)와 샌드박스 상태 파일 인자 꼴(`mode auto /tmp/x/state`)도 넘치게 막는 쪽이다.
  _gt_bbase
  _gt_worker_block_all wk-overblock \
    'f=hooks/set-state.sh; cat $f' \
    'grep -n "\$STATE" hooks/set-state.sh' \
    'git diff $BASE -- hooks/set-state.sh' \
    'grep "set-state.sh gate-pass" docs/x.md' \
    'bash hooks/set-state.sh mode auto /tmp/x/state'
  # RK-FIX2: 이름 = set-state.sh 글자 그대로 — .sh 없는 'set-state|FAIL' 검색은 이름이 아니므로 막는 목록에서 통과 쪽으로 옮겼다.
  _gt_worker_pass_all wk-overblock-moved \
    "TMPDIR=\$(pwd -P) PATH=\$HOME/.claude/harness-compat/bin:\$PATH bash hooks/tests/run.sh 2>&1 | grep -E 'set-state|FAIL'"
}

test_gt_94() { # [U9 · 4.4 막지 않는 반대 사례 · 대조군] 워커가 set-state 를 읽기·검색·문법 검사·조회(tasks)·값 없는 mode 로 쓰거나 테스트를 돌리면 막히지 않는다
  _gt_bbase
  _gt_worker_pass_all wk-pass \
    'git diff hooks/set-state.sh' \
    'git diff hooks/set-state.sh | head' \
    'cat hooks/set-state.sh' \
    'grep -n mode hooks/set-state.sh' \
    'bash -n hooks/set-state.sh' \
    'sed -n 1,40p hooks/set-state.sh' \
    'bash hooks/set-state.sh tasks' \
    'bash hooks/set-state.sh mode' \
    'bash hooks/tests/run.sh' \
    'PATH="$HOME/.claude/harness-compat/bin:$PATH" bash hooks/tests/run.sh' \
    "grep -n 'set-stat[e]' docs/x.md"
}

test_gt_95() { # [U9 · 7.5] 워커 차단은 상태 검증보다 앞 — 잠금을 쥔 채여도 exit 2(차단 문구)
  _gt_bbase
  exec 8>>"$STATE.lock"; flock -x 8
  _gt_brun "$(_gt_bj 'bash ~/.claude/hooks/set-state.sh spec-approved' w1)"
  flock -u 8 2>/dev/null || true; exec 8>&-
  _gt_expect_worker_block 'spec-approved under lock' wk-lock-block
}

test_gt_96() { # [U9 · 4.4 짝] 같은 기록 명령이 메인(agent_id 없음·빈 값)이면 통과, 워커면 차단 — task-switch 도 워커는 승인 창이 아니라 차단
  _gt_bbase
  local c='bash ~/.claude/hooks/set-state.sh spec-approved'
  _gt_brun "$(_gt_bj "$c")";      _gt_expect_no_ask "$c" pair-main-pass
  _gt_brun "$(_gt_bj "$c" "")";   _gt_expect_no_ask "$c" pair-empty-agent-pass     # 설계 4.4 "agent_id 가 비지 않았고"
  _gt_brun "$(_gt_bj "$c" w1)";   _gt_expect_worker_block "$c" pair-worker-block
  c='bash ~/.claude/hooks/set-state.sh task-switch /x'
  _gt_brun "$(_gt_bj "$c" w1)";   _gt_expect_worker_block "$c" pair-worker-switch-block
}

# ── U10 · 상태 파일 Bash 쓰기 차단의 예외를 "set-state.sh 를 실행하는 조각"으로 좁히기 (설계 4.4 A7 · 6 (b) · 7.5 A7) ──────────
_gt_expect_state_write_block() { # <command> <assert-id> — exit 2 · 문구(훅 소유) · 상태 바이트 그대로
  [ "$HOOK_EXIT" = "2" ] || { _gt_bdbg "$1"; fail "$2-exit2"; }
  printf '%s' "$HOOK_STDERR" | grep -q '훅 소유' || { _gt_bdbg "$1"; fail "$2-msg"; }
  cmp -s "$SANDBOX/gt-before" "$STATE" || { _gt_bdbg "$1"; fail "$2-state-bytes"; }
}
test_gt_97() { # [U10 · A7] 명령 끝에 `# set-state.sh` 를 붙인 상태 파일 덧붙이기 위조(보관 줄 꾸미기)는 막힌다(exit 2 · 바이트 그대로)
  # 고장 내기 대상: 예외를 옛 꼴(명령 어디든 set-state\.sh 글자)로 되돌리면 exit 0 이 되어 실패한다(지금 훅에서도 실패해야 한다).
  _gt_bbase
  local c i=0
  for c in \
    "echo 'PARKED=1 auto 0 /x' >> .claude/lazymode/$SID # set-state.sh" \
    "printf 'PARKED=1 auto 0 /x\\n' >> .claude/lazymode/$SID # set-state.sh"; do
    i=$((i+1)); _gt_brun "$(_gt_bj "$c")"; _gt_expect_state_write_block "$c" a7-comment-forge-$i
  done
}

test_gt_98() { # [U10 · A7] set-state 글자가 다른 조각·다른 인자에만 있는 쓰기(tee 인자 · set-state 뒤 리디렉션 · 앞 조각의 진짜 호출)는 막힌다
  _gt_bbase
  local c i=0
  for c in \
    "tee -a .claude/lazymode/$SID set-state.sh mode auto" \
    "bash set-state.sh mode auto .claude/lazymode/$SID > .claude/lazymode/$SID" \
    "bash ~/.claude/hooks/set-state.sh gate-pass .claude/lazymode/$SID; echo 'PARKED=1 auto 0 /x' >> .claude/lazymode/$SID" \
    "sed -i s/a/b/ .claude/lazymode/$SID"; do
    i=$((i+1)); _gt_brun "$(_gt_bj "$c")"; _gt_expect_state_write_block "$c" a7-other-frag-$i
  done
}

test_gt_99() { # [U10 · A7 대조군] 진짜 set-state 실행(상태 파일 인자·2>&1 포함)과 상태 파일 읽기는 계속 통과한다(exit 0)
  _gt_bbase
  local c i=0
  for c in \
    "bash ~/.claude/hooks/set-state.sh gate-pass .claude/lazymode/$SID" \
    "bash ~/.claude/hooks/set-state.sh spec-approved .claude/lazymode/$SID 2>&1" \
    "/bin/bash ~/.claude/hooks/set-state.sh mode auto .claude/lazymode/$SID" \
    "grep MODE .claude/lazymode/$SID 2>/dev/null" \
    "rm -f /tmp/x; grep MODE .claude/lazymode/$SID"; do
    i=$((i+1)); _gt_brun "$(_gt_bj "$c")"
    [ "$HOOK_EXIT" = "0" ] || { _gt_bdbg "$c"; fail "a7-legit-pass-$i"; }
    if printf '%s' "$HOOK_STDERR" | grep -q '훅 소유'; then _gt_bdbg "$c"; fail "a7-legit-no-msg-$i"; fi
  done
}

# ═══ U14 · 워커 쓰기 알림 · 1단계 워커 판정 (설계 4.4 "Edit/Write L1 분기" · 6 (c) · 7.4) ═══════════════════════════════
#   워커 = 입력에 비지 않은 agent_id. 알림 = PreToolUse · 워커 · 판정 통과(auto · lazy Pre) · 보관 줄 ≥ 1 일 때 stdout 에
#   additionalContext JSON 하나("[작업] 이 쓰기는 지금 작업 <짧은 이름>의 합의로 판정됐다 …"). 막지 않는다(exit 0 그대로).
_gt_wj() { # <event> [agent_id — 비우면 메인] — L1 쓰기(src/a.c) 입력
  jq -cn --arg e "$1" --arg c "$REPO" --arg s "$SID" --arg f "$REPO/src/a.c" --arg ag "${2:-}" \
    '{hook_event_name:$e, tool_name:"Write", tool_input:{file_path:$f, content:"x"}, cwd:$c, session_id:$s}
     + (if $ag == "" then {} else {agent_id:$ag, agent_type:"general-purpose"} end)'
}
_gt_wrun() { mkdir -p "$REPO/src"; _gt_brun "$(_gt_wj "$@")"; }   # → HOOK_EXIT · HOOK_STDOUT · HOOK_STDERR
_gt_wdir() { local d="$REPO/docs/plans/2026-12-18/$1"; mkdir -p "$d"; printf 'l\n' > "$d/log.md"; (cd "$d" && pwd -P); }
_gt_wdbg() { echo "  [dbg] exit=$HOOK_EXIT stdout=$(printf '%s' "$HOOK_STDOUT" | head -c 300) stderr=$(printf '%s' "$HOOK_STDERR" | head -c 200)"; }
_gt_expect_task_notice() { # <짧은 이름> <assert-id> — exit 0 · stdout 이 JSON 하나 · PreToolUse · additionalContext 가 [작업] 으로 시작하고 그 이름을 담음
  [ "$HOOK_EXIT" = "0" ] || { _gt_wdbg; fail "$2-exit0"; }
  printf '%s' "$HOOK_STDOUT" | jq -se --arg n "$1" 'length == 1
      and .[0].hookSpecificOutput.hookEventName == "PreToolUse"
      and (.[0].hookSpecificOutput.additionalContext | type == "string" and startswith("[작업]") and contains($n))
      and (.[0].hookSpecificOutput | has("permissionDecision") | not)' >/dev/null 2>&1 \
    || { _gt_wdbg; fail "$2-notice"; }
}
_gt_expect_no_task_notice() { # <assert-id> — stdout 에 [작업] 알림이 없다
  if printf '%s' "$HOOK_STDOUT" | grep -qF '[작업]'; then _gt_wdbg; fail "$1"; fi
}

test_gt_100() { # [U14 · 4.4 · 7.4] auto · 보관 줄 하나 · 워커 L1 Pre 통과 → stdout JSON additionalContext "[작업] … 2026-12-18/a" (exit 0) / 보관 줄 없으면 stdout 비어 있음(대조군)
  local a b; a=$(_gt_wdir a); b=$(_gt_wdir b)
  write_state auto 0 0 1; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"
  _gt_wrun PreToolUse w1
  [ "$HOOK_EXIT" = "0" ] || { _gt_wdbg; fail wtn-noparked-exit0; }
  [ -z "$HOOK_STDOUT" ] || { _gt_wdbg; fail wtn-noparked-stdout-empty; }
  write_parked 0 UNSET 0 "$b"
  _gt_wrun PreToolUse w1
  _gt_expect_task_notice '2026-12-18/a' wtn-auto
}

test_gt_101() { # [U14 · 4.4] lazy(PENDING=0) · 보관 줄 하나 · 워커 Pre 통과 → 알림 / 워커 Post(게이트 세우기)는 알림 없음 / 워커 Pre 가 막히면(PENDING=1) 알림 없음
  local a b; a=$(_gt_wdir a); b=$(_gt_wdir b)
  write_state lazy 0 0 1; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"; write_parked 1 auto 0 "$b"
  _gt_wrun PreToolUse w1
  _gt_expect_task_notice '2026-12-18/a' wtn-lazy-pre
  _gt_wrun PostToolUse w1
  [ "$HOOK_EXIT" = "0" ] || { _gt_wdbg; fail wtn-lazy-post-exit0; }
  _gt_expect_no_task_notice wtn-lazy-post-no-notice
  assert_state PENDING_GATE 1 wtn-lazy-post-pending-set
  _gt_wrun PreToolUse w1
  [ "$HOOK_EXIT" = "2" ] || { _gt_wdbg; fail wtn-lazy-blocked-exit2; }
  _gt_expect_no_task_notice wtn-lazy-blocked-no-notice
}

test_gt_102() { # [U14 · 4.4 짝] 같은 상태(auto · 보관 줄 하나)에서 메인의 L1 Pre 에는 [작업] 알림이 없다 · 지금 작업이 SPEC=0 이면 워커 쓰기는 막히고 알림 없음
  local a b; a=$(_gt_wdir a); b=$(_gt_wdir b)
  write_state auto 0 0 1; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"; write_parked 1 auto 0 "$b"
  _gt_wrun PreToolUse
  [ "$HOOK_EXIT" = "0" ] || { _gt_wdbg; fail wtn-main-exit0; }
  _gt_expect_no_task_notice wtn-main-no-notice
  write_state UNSET 0 0 0; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"; write_parked 1 auto 0 "$b"
  _gt_wrun PreToolUse w1
  [ "$HOOK_EXIT" = "2" ] || { _gt_wdbg; fail wtn-spec0-exit2; }
  _gt_expect_no_task_notice wtn-spec0-no-notice
}

test_gt_103() { # [U5 · 7.4 · 6 (c)] 1단계 워커 판정 = 메인의 지금 작업: a 합의(auto) → 워커 L1 Pre exit 0 → 메인이 b 를 Write 로 등록(UNSET) → 같은 워커 L1 Pre exit 2(SPEC=0)
  local a b; a=$(_gt_wdir a); b=$(_gt_wdir b)
  write_state auto 0 0 1; printf 'TASK_PATH=%s\n' "$a" >> "$STATE"
  _gt_wrun PreToolUse w1
  [ "$HOOK_EXIT" = "0" ] || { _gt_wdbg; fail w1-agreed-pass; }
  run_hook task-mode-guard.sh "$(json_file PostToolUse Write "$b/log.md")"
  assert_state TASK_PATH "$b" w1-b-registered
  _gt_wrun PreToolUse w1
  [ "$HOOK_EXIT" = "2" ] || { _gt_wdbg; fail w1-after-register-blocked; }
  printf '%s' "$HOOK_STDERR" | grep -qF 'SPEC=0' || { _gt_wdbg; fail w1-after-register-spec0-msg; }
  grep -qxF "PARKED=1 auto 0 $a" "$STATE" || fail w1-a-parked     # U5: a 의 합의는 보관(돌아가면 a 워커가 이어 쓴다 — 6 (c) (i))
}

# ═══ RK-FIX1 · Bash 분기 리뷰 재현 고치기 (R11 워커 차단·메인 승인 창의 이름 판정 · 잘못 막지 않기 · 상태 파일 Bash 쓰기 · 문구) ═══
#   RK-FIX2 계약: 이 분기는 글자 그대로 부르는 것과 값싼 변형만 잡는다. 이름 = 대소문자 무시 `set-state.sh` 글자 그대로.
#   워커 차단 = 이름 + (같은 줄의 기록 낱말 또는 명령 어디든 메타 $ ` { } * ? [ ] · xargs · eval). 메인 ask = 이름 + (task-switch 글자
#   또는 이름 바로 뒤 첫 인자의 메타 또는 이름 뒤 낱말의 { } * ? [ ] 또는 xargs · eval). 뒤 인자의 $ 만으로는 묻지 않는다.
#   받아들인 한계(assert 하지 않음): 이름을 꾸며 쓴 꼴 — set-stat[e].sh · set-st*.sh · set-state.s? · [s]et-state.sh ·
#   set-stat$'\x65'.sh · se${x}t-state.sh 처럼 변수·글롭·중괄호·ANSI-C 따옴표로 이름을 쪼갠 꼴은 이름으로 보지 않는다.
test_gt_110() { # [RK-FIX1 · R11] 워커: 하위 명령이 리디렉션 뒤·find -exec·git alias 안에 있어도 이름 + 기록 낱말이 명령 어디든 있으면 막힌다(exit 2)
  _gt_bbase
  _gt_worker_block_all rk-wk-anywhere \
    'bash ~/.claude/hooks/set-state.sh 2>&1 spec-approved' \
    'bash ~/.claude/hooks/set-state.sh </dev/null gate-pass' \
    'bash ~/.claude/hooks/set-state.sh >/tmp/o task-close /x' \
    'find ~/.claude/hooks -name set-state.sh -exec bash {} spec-approved \;' \
    "git -c alias.s='!bash ~/.claude/hooks/set-state.sh' s spec-approved"
  # 대조군: 기록 낱말 없이 이름만(조회·읽기), 기록 낱말만 있고 이름이 없는 검색은 통과
  _gt_worker_pass_all rk-wk-anywhere-ctl \
    'bash ~/.claude/hooks/set-state.sh tasks 2>&1' \
    'grep -n spec-approved docs/x.md'
  # RK-FIX2: `find … -name set-state.sh -exec cat {} \;` 대조군은 뺐다 — 이름 + { } 메타라 새 계약에서 워커 차단 쪽이다.
}

test_gt_111() { # [RK-FIX2 · N1] 워커: 이름을 대문자로 써도 막힌다(exit 2) — 글롭 이름은 받아들인 한계(assert 하지 않음)
  _gt_bbase
  _gt_worker_block_all rk-wk-name \
    'bash ~/.claude/hooks/SET-STATE.sh spec-approved' \
    'bash ~/.claude/hooks/Set-State.sh mode auto'
  # 대조군: 같은 대문자 이름이라도 기록 낱말·메타가 없으면(조회·값 없는 mode) 통과
  _gt_worker_pass_all rk-wk-name-ctl \
    'bash ~/.claude/hooks/SET-STATE.sh tasks' \
    'bash ~/.claude/hooks/Set-State.sh mode'
}

test_gt_112() { # [RK-FIX2 · N1·N3] 메인: 이름을 대소문자 섞어 쓴 task-switch 도 승인 창(ask · exit 0) — 글롭 이름은 한계
  _gt_bbase
  _gt_main_ask_all rk-main-name-ask \
    'bash ~/.claude/hooks/Set-State.sh task-switch /x' \
    'bash ~/.claude/hooks/SET-STATE.sh task-switch /x'
  # 대조군: 같은 이름 꼴의 task-close · tasks 는 묻지 않는다(10.1절 11)
  _gt_main_no_ask_all rk-main-name-ctl \
    'bash ~/.claude/hooks/Set-State.sh task-close /x' \
    'bash ~/.claude/hooks/Set-State.sh tasks'
}

test_gt_113() { # [RK-FIX2 · 잘못 막지 않기] $변수 낱말에 -status·reset-·asset-·get-state 가 있어도(이름 set-state.sh 없음) 워커는 통과, 메인은 묻지 않는다
  _gt_bbase
  local cmds=(
    'cat "$OUT/job-status.json"'
    'curl -s "$API/orders/123/payment-status"'
    'bash "$ROOT/scripts/reset-db.sh"'
    'cp $SRC/reset-password.ts src/'
    'cp $SRC/asset-manifest.json dist/'
    'S=.claude/lazymode/abc; cat "$S.reset-pending"'
    'bash $DIR/get-state.sh'
    'cat "$X/list-states.json"'
    'bash "$ROOT/scripts/reset-state.sh"'
    'cat reset-stats.txt; echo $HOME'
  )
  _gt_worker_pass_all rk-fp-worker "${cmds[@]}"
  _gt_main_no_ask_all rk-fp-main "${cmds[@]}"
  # RK-FIX2: 이름 쪼개기 짝(set-stat$'\x65'.sh · set-st${x}ate.sh 막힘)은 뺐다 — 쪼갠 이름은 받아들인 한계.
}

test_gt_114() { # [RK-FIX1 · 문구] 워커 차단 문구는 set-stat[e] 를 권하지 않고 set.state 꼴을 권한다 — 그 권고 꼴은 워커에게 실제로 통과한다
  _gt_bbase
  local c='bash ~/.claude/hooks/set-state.sh spec-approved'
  _gt_brun "$(_gt_bj "$c" w1)"; _gt_expect_worker_block "$c" rk-msg-block
  if printf '%s' "$HOOK_STDERR" | grep -qF 'set-stat[e]'; then _gt_bdbg "$c"; fail rk-msg-no-bracket; fi
  printf '%s' "$HOOK_STDERR" | grep -qF 'set.state' || { _gt_bdbg "$c"; fail rk-msg-dot; }
  _gt_worker_pass_all rk-msg-advice-pass "grep -rn 'set.state' hooks/"
  _gt_main_no_ask_all rk-msg-advice-main "grep -rn 'set.state' hooks/"
}

test_gt_115() { # [RK-FIX1 · 상태 파일 Bash 쓰기] >| · 경로 안 빈 따옴표 · 대문자 경로(.CLAUDE · LAZYMODE)로 써도 막힌다(exit 2 · 바이트 그대로)
  _gt_bbase
  local c i=0
  for c in \
    "printf 'PARKED=1 auto 0 /x\\n' >| .claude/lazymode/$SID" \
    "echo x >> .claude/lazy''mode/$SID" \
    "echo x >> .claude/lazy\"\"mode/$SID" \
    "printf 'SPEC=1\\n' >> $REPO/.CLAUDE/lazymode/$SID" \
    "echo x > .claude/LAZYMODE/$SID"; do
    i=$((i+1)); _gt_brun "$(_gt_bj "$c")"; _gt_expect_state_write_block "$c" rk-sw-block-$i
  done
  # 대조군: 같은 경로 꼴의 읽기와 진짜 set-state 실행은 통과
  i=0
  for c in \
    "cat .claude/lazymode/$SID" \
    "cat .claude/lazy''mode/$SID" \
    "cat .claude/LAZYMODE/$SID" \
    "bash ~/.claude/hooks/set-state.sh gate-pass .claude/lazymode/$SID 2>&1"; do
    i=$((i+1)); _gt_brun "$(_gt_bj "$c")"
    [ "$HOOK_EXIT" = "0" ] || { _gt_bdbg "$c"; fail "rk-sw-ctl-pass-$i"; }
    if printf '%s' "$HOOK_STDERR" | grep -q '훅 소유'; then _gt_bdbg "$c"; fail "rk-sw-ctl-no-msg-$i"; fi
  done
}

test_gt_117() { # [RK-FIX2 · N3] 메인: 이름이 대문자 꼴이고 하위 명령 자리에 메타($ · 중괄호)가 있으면 승인 창 — 소문자 set-state.sh $V 와 같다
  _gt_bbase
  _gt_main_ask_all rk-main-name-meta-ask \
    'V=task-switch; bash ~/.claude/hooks/Set-State.sh $V /x' \
    'bash ~/.claude/hooks/SET-STATE.sh {task-switch,} /x'
  # 하위 명령 글자가 명령에 없는 꼴 — 소문자 이름의 같은 꼴(지금도 ask)을 짝으로 먼저 본다
  _gt_main_ask_all rk-main-name-meta-lower-ask \
    'bash ~/.claude/hooks/set-state.sh task-sw$X /x'
  _gt_main_ask_all rk-main-name-meta-hidden-ask \
    'X=itch; bash ~/.claude/hooks/Set-State.sh task-sw$X /x' \
    'bash ~/.claude/hooks/SET-STATE.sh task-{sw,}itch /x'
  # RK-FIX2: 글롭 이름(set-st*.sh) 꼴 두 줄을 뺐다 — 이름이 아니다(받아들인 한계).
  # 대조군: 하위 명령이 글자 그대로면 경로·뒤 인자의 $ 로는 묻지 않는다(test_gt_83 과 같은 뜻)
  _gt_main_no_ask_all rk-main-name-meta-ctl \
    'bash "$HOME/.claude/hooks/Set-State.sh" tasks' \
    'PATH="$HOME/x:$PATH" bash "$HOME/.claude/hooks/Set-State.sh" spec-approved "$S"'
}

test_gt_118() { # [RK-FIX1 · R11] 워커: mode 와 값(auto|lazy) 사이에 리디렉션 낱말이 끼어도 막힌다(exit 2)
  _gt_bbase
  _gt_worker_block_all rk-wk-mode-gap \
    'bash ~/.claude/hooks/set-state.sh mode 2>&1 auto' \
    'bash ~/.claude/hooks/set-state.sh mode </dev/null lazy' \
    'bash ~/.claude/hooks/set-state.sh mode >/tmp/o auto'
  # 대조군: 값 없는 mode, 이름 없는 mode 검색은 통과
  _gt_worker_pass_all rk-wk-mode-gap-ctl \
    'bash ~/.claude/hooks/set-state.sh mode' \
    'grep -n mode docs/x.md'
}

test_gt_119() { # [RK-FIX2 · N2] 워커: 이름이 있으면 기록 낱말을 중괄호·글롭으로 꾸미거나 리디렉션 뒤에 둬도 막힌다(exit 2)
  _gt_bbase
  _gt_worker_block_all rk2-wk-meta \
    'bash ~/.claude/hooks/set-state.sh mode {lazy,}' \
    'bash ~/.claude/hooks/set-state.sh 2>&1 spec-approve{d..d}' \
    'bash ~/.claude/hooks/set-state.sh </dev/null emergenc{y..y}' \
    'bash ~/.claude/hooks/set-state.sh 2>&1 debt-clea{r..r}' \
    'bash ~/.claude/hooks/set-state.sh >/dev/null emer*' \
    'bash ~/.claude/hooks/SET-STATE.sh 2>&1 gate-pas?'
  # 대조군: 조회 · 읽기 · 이력 · set.state 검색은 통과
  _gt_worker_pass_all rk2-wk-meta-ctl \
    'bash ~/.claude/hooks/set-state.sh tasks' \
    'bash ~/.claude/hooks/set-state.sh tasks 2>&1' \
    'cat hooks/set-state.sh' \
    'git log --oneline -- hooks/set-state.sh' \
    "grep -rn 'set.state' hooks/"
}

test_gt_120() { # [RK-FIX2 · N3] 메인: 이름 뒤 낱말의 중괄호, 첫 인자의 $, 중괄호로 숨긴 task-switch 는 승인 창 / 하위 명령이 글자 그대로인 실제 기록 꼴은 묻지 않는다
  _gt_bbase
  _gt_main_ask_all rk2-main-ask \
    'bash ~/.claude/hooks/set-state.sh 2>&1 task-switc{h..h} /x' \
    'bash ~/.claude/hooks/Set-State.sh task-sw$X /x' \
    'bash ~/.claude/hooks/SET-STATE.sh task-{sw,}itch /x'
  # 대조군: 뒤 인자의 $ 만으로는 묻지 않는다(test_gt_83 과 같은 뜻)
  _gt_main_no_ask_all rk2-main-ctl \
    'PATH="$HOME/.claude/harness-compat/bin:$PATH" bash "$HOME/.claude/hooks/set-state.sh" spec-approved "$S"' \
    'PATH="$HOME/.claude/harness-compat/bin:$PATH" bash "$HOME/.claude/hooks/set-state.sh" mode auto "$S"' \
    'PATH="$HOME/.claude/harness-compat/bin:$PATH" bash "$HOME/.claude/hooks/set-state.sh" gate-pass "$S" 2>&1 | tail -3' \
    'PATH="$HOME/.claude/harness-compat/bin:$PATH" bash "$HOME/.claude/hooks/set-state.sh" task-close "$T" "$S"' \
    'PATH="$HOME/.claude/harness-compat/bin:$PATH" bash "$HOME/.claude/hooks/set-state.sh" debt-clear "$S"' \
    'bash ~/.claude/hooks/set-state.sh tasks .claude/lazymode/abc > /tmp/out.txt' \
    'git diff HEAD -- hooks/set-state.sh'
}

test_gt_121() { # [RK-FIX2 · N4 — 이번 수정의 핵심 대조군] 다른 프로젝트의 일상 명령(set-st… · get-state · .sh 없는 set-state)은 워커 통과 · 메인 묻지 않음
  _gt_bbase
  local cmds=(
    'helm upgrade app ./chart --set-string image.tag=$TAG'
    './scripts/set-stage.sh $ENV'
    'aws cloudformation set-stack-policy --stack-name "$STACK"'
    "pwsh -Command 'Set-StrictMode -Version Latest; \$x = 1'"
    'npm run set-status -- --mode auto'
    'helm install app ./chart --set-string alert.level=emergency'
    'make set-stable V=$V'
    'kubectl annotate pod $POD set-strategy=rolling'
    './tool --set-status done --id $ID'
    'argocd app set $APP --helm-set-string image.tag=$TAG'
    'bash "$ROOT/scripts/reset-state.sh"'
    'bash $DIR/get-state.sh'
    'cat "$OUT/job-status.json"'
    'cat reset-stats.txt; echo $HOME'
    'npm run set-state -- --env $ENV'
    'redis-cli SET state:$ID active'
  )
  _gt_worker_pass_all rk2-daily-worker "${cmds[@]}"
  _gt_main_no_ask_all rk2-daily-main "${cmds[@]}"
}

test_gt_122() { # [RK-FIX2 · N5] 실행 예외를 흉내 낸 상태 파일 쓰기(앞에 X=set-state.sh · set-state 인자 속 명령 치환 · 백틱)는 막힌다(exit 2 · 바이트 그대로)
  _gt_bbase
  local c i=0
  for c in \
    "X=set-state.sh cp /tmp/f .claude/lazymode/$SID" \
    "echo SPEC=1 | X=set-state.sh tee -a .claude/lazymode/$SID" \
    "bash ~/.claude/hooks/set-state.sh tasks \$(cp /tmp/f .claude/lazymode/$SID)" \
    "bash ~/.claude/hooks/set-state.sh tasks \`cp /tmp/f .claude/lazymode/$SID\`"; do
    i=$((i+1)); _gt_brun "$(_gt_bj "$c")"; _gt_expect_state_write_block "$c" rk2-sw-mimic-$i
  done
  # 대조군: 진짜 set-state 실행은 통과
  c="bash ~/.claude/hooks/set-state.sh gate-pass .claude/lazymode/$SID 2>&1"
  _gt_brun "$(_gt_bj "$c")"
  [ "$HOOK_EXIT" = "0" ] || { _gt_bdbg "$c"; fail rk2-sw-mimic-ctl-pass; }
  if printf '%s' "$HOOK_STDERR" | grep -q '훅 소유'; then _gt_bdbg "$c"; fail rk2-sw-mimic-ctl-no-msg; fi
}

test_gt_123() { # [RK-FIX3 T1 · N3ⓑ] 메인: 이름과 첫 인자 사이에 리디렉션이 끼어도 첫 인자의 메타($)를 본다 → 승인 창
  # 받아들인 한계(assert 하지 않음): 리디렉션 대상이 공백 든 낱말(`> "/tmp/a b" $C`)이거나 `<(…)` 이면 승인 창이 뜨지 않는다.
  _gt_bbase
  # 대조(지금도 ask): 리디렉션 없는 소문자 꼴
  _gt_main_ask_all rk3-main-redir-lower 'bash ~/.claude/hooks/set-state.sh $C /x'
  _gt_main_ask_all rk3-main-redir-ask \
    'X=itch; C=task-sw$X; bash "$HOME/.claude/hooks/set-state.sh" 2>&1 "$C" /x "$S"' \
    'bash ~/.claude/hooks/set-state.sh </dev/null $C /x' \
    'bash ~/.claude/hooks/set-state.sh>/dev/null $C /x' \
    'bash ~/.claude/hooks/set-state.sh 2>/dev/null >/tmp/o $C /x' \
    'bash ~/.claude/hooks/set-state.sh &>/dev/null $C /x' \
    'bash ~/.claude/hooks/set-state.sh < /dev/null $C /x' \
    'bash ~/.claude/hooks/set-state.sh 2> /dev/null $C /x'
  # 대조군: 첫 인자가 글자 그대로면 리디렉션 · 뒤 인자의 $ 가 있어도 묻지 않는다
  _gt_main_no_ask_all rk3-main-redir-ctl \
    'bash "$HOME/.claude/hooks/set-state.sh" 2>&1 spec-approved "$S"' \
    'bash ~/.claude/hooks/set-state.sh tasks .claude/lazymode/abc 2>&1 | tail -3' \
    'bash "$HOME/.claude/hooks/set-state.sh" gate-pass "$S" > /tmp/out.txt 2>&1; echo rc=$?'
}
