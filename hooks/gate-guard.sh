#!/bin/bash
# gate-guard.sh — 구현 모드 게이트의 *발생*을 강제하는 핵심 훅 (teeth).
# PreToolUse 와 PostToolUse(matcher: Edit|Write|MultiEdit) 양쪽 + PreToolUse:Bash 에 등록한다.
# stdin JSON: {hook_event_name, tool_name, tool_input:{file_path,command}, cwd, session_id, ...}
#
# 정책 (core v4 §1 — 게이트 상태 전이 SPEC→MODE):
#   상태: <project>/.claude/lazymode/<session_id> — SCHEMA=5 flat KEY=value(state-lib.sh 소유).
#   키: MODE ∈ {UNSET,auto,lazy,review} · SPEC(명세 합의) · PENDING_GATE(lazy) · DEBT(긴급 빚) · TASK_PATH.
#   - session_id 없음(빈·허용 외 문자 → sanitize 빈 문자열) → inert(exit 0). 롤아웃 안전(fail-open — 세션 식별 불가 시 강제 못 함).
#   - **L0/L1 분류를 상태검증보다 먼저** 한다: L0(문서 등)는 상태가 손상돼도 상태검증 없이 즉시 통과 —
#     docs 쓰기가 상태 손상으로 차단되면 안 된다. 상태 파일 확정(부재→시드/손상→격리)은 **L1일 때만**.
#   - 상태 파일 부재 → 같은 임계구역에서 UNSET 시드 + 게이트(fail-safe, init-if-absent — inert 아님).
#   - 손상(타입이상·미지/구 SCHEMA·구 모드값 pair/refactor/fast) → quarantine + UNSET 재생성(state-lib) → 아래 차단.
#   - C1 L0/L1 분류(classify_l0l1 — 불변식 반전: L1이 기본, L0은 명확·무조건 양성조건에서만): v3 task-03b 로직 그대로 유지.
#   - **SPEC≠1 → L1 차단**: 인터뷰→요구사항 명세서(requirement-spec.md) 사용자 합의가 선행 —
#     합의 답변을 받으면 `set-state.sh spec-approved` 로 기록. 긴급 수정은 새 작업 폴더에 log.md 생성(리셋 발동) 후
#     긴급 확인 답변을 받아 `set-state.sh emergency`(MODE=auto·SPEC=1·DEBT=1 원자 기록)로 진입 — 차단 우회 아님.
#     기록 실패 시 차단 유지(fail-open 금지 — C2 원칙②).
#   - MODE=UNSET(SPEC=1 이후) → 자율성 3택(auto/lazy/review) 질문 후 `set-state.sh mode <선택>` 기록.
#   - MODE=auto → 게이트 없음(명세 합의 후 자율 실행 — 검증·리뷰는 stakes 비례, 자율 ≠ 검증 생략).
#   - MODE=lazy:
#       · PostToolUse(Edit|Write) → PENDING_GATE=1 (diff 발생 = 게이트 빚짐)
#       · PreToolUse(Edit|Write)  → PENDING_GATE=1 이면 차단(직전 diff 게이트 먼저) — 통과 시 `set-state.sh gate-pass`
#   - MODE=review: auto 와 같은 자율 실행(요구 대조 → 테스트 목록이 먼저 돈다) + 그 뒤 task 경계의 함께 읽기 게이트(review_gate — 메인·워커). 지금 작업 log 의 요구 대조 표에서
#       줄이 모두 닫음인 task 의 지문으로 된 `REVIEWED=` 줄이 상태 파일에 없거나, 표를 판정할 수 없거나, 표가 없거나, 열림 줄이
#       하나도 없으면 PreToolUse L1 쓰기를 막는다. 통과 기록은 `set-state.sh review-pass <task>`(메인 — 승인 창). PostToolUse 는 아무것도 세우지 않는다.
#   - 압축 뒤 미독(v4.5): 위 판정을 모두 통과한 PreToolUse L1 쓰기(메인만)를 작업 기록 Read 전까지 차단(reread_gate).
#   - 요구 대조(v4.10): SPEC/MODE 를 통과한 PreToolUse L1 쓰기(메인·워커)를, 읽는 log 의 요구 대조 표에 닫음 빈 칸이나
#     판정 불가가 있으면 차단(req_check_gate — DEBT=1 이면 알림만). 표지 없는 log 는 대상 아님.
#   - 테스트 목록(v4.15): 요구 대조 다음, TASK_PATH 의 명세 ② 목록 칸이 비었거나 판정 불가면 PreToolUse L1 쓰기를 차단
#     (test_list_gate — DEBT=1 이면 알림만). 표지 없는 명세 · 명세 없음은 대상 아님.
#   - 워커 쓰기 알림: 판정을 통과한 워커 PreToolUse L1 쓰기에, 보관한 작업이 있으면 "지금 작업 <이름>의 합의로 판정됐다" 를
#     additionalContext 로(worker_task_notice — 막지 않음). 판정은 메인과 같은 맨 위 키다(워커를 작업에 묶는 것은 2단계).
#   - 상태파일(.claude/lazymode/*) Edit/Write/MultiEdit → classify 이전에 **하드 거부(exit 2, MODE 무관)**:
#       상태는 훅(state-lib)이 flock 원자쓰기로 소유 — Claude가 SPEC/MODE/DEBT 를 직접 써서 게이트를
#       우회하는 것을 차단. Bash 경로는 훅 bash 쓰기와 구분 불가라 소프트 리마인더만(§0.6 FP).
#   - Bash(상태 검증보다 앞 — 명령 글자만 본다): 상태파일 쓰기 꼴 조각은 set-state 실행 조각이 아니면 차단(exit 2) ·
#     워커(agent_id 비지 않음)의 set-state 기록 명령 차단(exit 2) · 메인의 task-switch·review-pass·글자로 읽을 수 없는 set-state
#     하위 명령은 승인 창(permissionDecision ask, exit 0).
#
# 종료 코드: 0 통과 / 2 차단(PreToolUse)

set -eu

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=state-lib.sh
. "$SCRIPT_DIR/state-lib.sh" 2>/dev/null || {
  echo "[gate-guard] state-lib.sh 로드 실패 — 게이트 비활성(fail-open). 배포 무결성을 확인하세요." >&2
  exit 0
}

HOOK_INPUT=$(cat)

# stdin JSON 파싱 가드 (C2 원칙①: 대상 여부 자체 판정 불가 → 통과+경고 1줄. set -e 하에서 jq 대입 실패로
# 훅이 죽어 전 도구가 마비되는 것 차단 — git-guard.sh 동일 패턴. 빈 입력 포함).
if [ -z "$HOOK_INPUT" ] || ! printf '%s' "$HOOK_INPUT" | jq -e 'type == "object"' >/dev/null 2>&1; then
  echo "[gate-guard] 경고: stdin JSON 파싱 실패(빈 입력 포함) — 게이트 대상 판정 불가, 통과 처리(C2 ①)." >&2
  exit 0
fi

EVENT=$(echo "$HOOK_INPUT" | jq -r '.hook_event_name // empty')
TOOL_NAME=$(echo "$HOOK_INPUT" | jq -r '.tool_name // empty')
IS_BASH=0
case "$TOOL_NAME" in
  Edit|Write|MultiEdit) ;;
  Bash) IS_BASH=1 ;;   # lazy 소프트 리마인더용 (PreToolUse:Bash)
  *) exit 0 ;;
esac

CWD=$(echo "$HOOK_INPUT" | jq -r '.cwd // empty')
CWD_VALID=1
if [ -z "$CWD" ] || [ ! -d "$CWD" ]; then
  CWD_VALID=0   # cwd 부재·비디렉토리 — STATE 경로엔 $PWD 폴백, 단 상대 file_path 분류는 아래에서 L1 차단(task-03b#3)
  CWD="$PWD"
fi

# session_id 로 상태 파일 키잉 (파일명 sanitize — [A-Za-z0-9-] 만, path traversal 방지)
SESSION_ID=$(state_sanitize_sid "$(echo "$HOOK_INPUT" | jq -r '(.session_id // "") | if type == "string" and test("^[A-Za-z0-9-]+\\z") then . else "" end' 2>/dev/null || true)")
if [ -z "$SESSION_ID" ]; then
  [ "$EVENT" = "PreToolUse" ] && echo "[gate-guard] session_id 없음 — 게이트 비활성(fail-open). 모드 강제 불가." >&2
  exit 0   # 세션 식별 불가 → inert (fail-open)
fi
STATE="$(state_resolve_dir "$CWD" "$SESSION_ID")/$SESSION_ID"   # 조상 탐색 — cwd 추종 오차단 수정(gate-cwd-resolution)

# ── 경로 분류 헬퍼 (canonical 경로 기준 — 문자열 glob 아님, C1 판별표) ────────────────
canon_file() { # echo canonical path | 실패 시 비-0
  local f="$1"
  case "$f" in /*) ;; *) f="$CWD/$f" ;; esac
  realpath -m -- "$f" 2>/dev/null && return 0
  realpath -- "$f" 2>/dev/null && return 0
  python3 -I -S -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$f" 2>/dev/null && return 0
  return 1
}
# ~/.claude 배포·정책 대상(deploy.sh MANIFEST + 직접수정 차단 대상) 판별 — repo 밖이라도 L1.
# canonical file 을 받아 rc: 0=배포/정책 대상(L1) · 1=명백히 아님(L0 면제) · 2=판별 불가(호출부 → L1 보수).
# HOME 부재·canon 실패·준비명령(tr) 실패·빈 결과는 rc 2(판별 불가 = 확신 못 하면 차단, task-03b#3).
# 비교 경로 전체를 case-fold — prefix·rel 모두 소문자화(대소문자 비구분 FS 의 ~/.CLAUDE 우회 차단, task-03b#4).
is_claude_deploy_path() { # <canonical file> → rc 0/1/2
  local f="$1" home_claude home_canon f_lc hc_lc rel_lc
  [ -n "${HOME:-}" ] || return 2                 # HOME 부재 → 판별 불가 (L1)
  # HOME 이 / 로 canon(루트 붕괴)되면 ~/.claude 접두 비교가 모든 절대경로를 삼켜 오분류 → 판별 불가 (task-03b#4)
  home_canon=$(canon_file "$HOME") || return 2
  case "$home_canon" in /*) ;; *) return 2 ;; esac  # 비절대 → 판별 불가
  [ "$home_canon" != "/" ] || return 2           # HOME=/ (루트 붕괴) → 판별 불가
  home_claude=$(canon_file "$HOME/.claude") || return 2   # canon 실패 → 판별 불가 (L1)
  case "$home_claude" in /*) ;; *) return 2 ;; esac  # home_claude 비절대 → 판별 불가 (task-03b#4)
  [ "$home_claude" != "/" ] || return 2          # home_claude=/ (경계 붕괴) → 판별 불가
  # 준비명령(tr) 실패·빈 결과 → 판별 불가(L1). ||/조건 컨텍스트라 함수 내 errexit 무시되므로 명시 감지.
  f_lc=$(printf '%s' "$f" | tr '[:upper:]' '[:lower:]') || return 2
  hc_lc=$(printf '%s' "$home_claude" | tr '[:upper:]' '[:lower:]') || return 2
  { [ -n "$f_lc" ] && [ -n "$hc_lc" ]; } || return 2
  case "$f_lc" in
    "$hc_lc"/*) rel_lc="${f_lc#"$hc_lc"/}" ;;
    *) return 1 ;;                               # ~/.claude 하위 아님 → 명백히 아님
  esac
  [ -n "$rel_lc" ] || return 2                   # 빈 rel → 판별 불가 (L1)
  case "$rel_lc" in
    core.md|history.md|claude.md) return 0 ;;    # 정책·부트스트랩 (최고 blast radius)
    settings.json|settings.local.json) return 0 ;;  # 훅 등록 — 직접수정 차단
    hooks/*|playbooks/*|templates/*|tools/*) return 0 ;;
  esac
  return 1
}
# repo 내 docs 면제 판정 (임의 깊이 */docs/** — 단 정책 파일(claude.md·core.md 등)은 제외 → L1).
# rc 0 = docs L0 면제 · rc 1 = 면제 아님/준비실패 안전측(L1).
# **docs/ 컴포넌트 판정은 리터럴(fold 금지)** — 재설계#1: fold 는 L0 부여 경로에 절대 쓰지 않는다
# (DOCS/→docs/ fold 가 대문자 디렉토리에 L0 를 잘못 부여한 회귀가 재설계를 유발). L0 부여의 docs/ 여부는
# 리터럴 소문자 `docs` 컴포넌트로만 인정하고, **정책/배포 배제(→L1)** 매칭만 fold 로 과게이트(안전).
# 준비명령(basename·tr) 실패·빈 결과는 안전측 L1(재설계#5).
# **docs-root 분기(2026-08-28)**: git 루트 basename 자체가 리터럴 소문자 `docs` 인 repo(예: jun-bank/docs —
# 문서 전용 독립 repo)는 rel 에 `docs/` 컴포넌트가 없어 전 파일이 L1 로 걸려 게이트 교착이 실측됐다.
# 이때는 repo 전체를 순수 문서로 보고 컴포넌트 검사를 건너뛴다(정책 파일 배제는 그대로 유지).
# **#6 정책 경로 앵커**: 정책 디렉토리(hooks/·playbooks/·templates/)는 canonical **$ROOT 직속**
# (repo 루트 직속)에만 존재한다 — 그런 경로는 rel 에 `docs/` 컴포넌트가 없어 애초에 이 함수에 도달하지 않고
# classify 의 "repo 내 비-docs → L1" 로 걸린다. 따라서 **docs 하위**의 hooks/playbooks/templates 이름
# 디렉토리(예: docs/foo/hooks/design.md)는 정책이 아니라 순수 문서이므로 L0 여야 한다. 과거의 `after`
# 컴포넌트 매칭은 이 순수 문서를 잘못 L1 로 앵커해 제거했다(#6). 정책 **파일**(base name) 배제는 유지.
is_docs_exempt() { # <canonical file> <repo root> → rc 0/1
  local cf="$1" root="$2" rel base base_lc root_base
  rel="${cf#"$root"/}"
  [ "$rel" != "$cf" ] || return 1                # repo 밖(방어 — 호출부에서 이미 걸러짐)
  [ -n "$rel" ] || return 1                       # 빈 rel(준비 실패) → 안전측 L1
  # 루트 basename 이 리터럴 소문자 `docs` 면 repo 전체가 문서 → 컴포넌트 검사 생략(docs-root 분기).
  #   **fold 금지**(위 재설계#1 과 동일 근거): `Docs`·`DOCS`·`x-docs` 는 비대상 → 종전 컴포넌트 판정.
  root_base=$(basename -- "$root") || return 1    # basename 실패 → 안전측 L1
  if [ "$root_base" != "docs" ]; then
    # docs/ 컴포넌트 필수 — **리터럴 소문자만**(fold 안 함). DOCS/·Docs/ 등 대문자는 docs 아님 → L1.
    case "/$rel" in */docs/*) ;; *) return 1 ;; esac
  fi
  # 이하 정책 파일 배제(→L1)는 fold 허용 — 과게이트는 안전측이라 대소문자 우회를 fold 로 닫는다.
  base=$(basename -- "$cf") || return 1           # basename 실패 → 안전측 L1
  base_lc=$(printf '%s' "$base" | tr '[:upper:]' '[:lower:]') || return 1
  [ -n "$base_lc" ] || return 1
  case "$base_lc" in
    claude.md|core.md|history.md) return 1 ;;  # 정책 파일 → L1
    settings.json|settings.local.json) return 1 ;;           # 정책(훅 등록) → L1
  esac
  return 0
}
# ── C1 L0/L1 분류 (task-03b 재설계 — 불변식 반전: **L1이 기본**, L0은 아래 두 양성경로가 완전히 성립할 때만) ──
# 반환: rc 0 = L0(면제) · rc 1 = L1(게이트). 인자: <canonical file>.
#   (A) repo 내부 순수 문서: git toplevel(ROOT) canon 성공 AND ROOT 가 CFILE 조상 AND rel 이 리터럴 `docs/`
#       컴포넌트 AND 정책 파일 아님(is_docs_exempt). 상태파일(ROOT/.claude/lazymode/*)도 L0(PENDING_GATE 내리기).
#   (B) 어떤 repo 에도 안 속함: .git 조상 전무(안전 순회) AND bare repo 아님 AND is_claude_deploy_path rc 1
#       (명백히 배포·정책 대상 아님 — ~/.claude 비배포 안전영역[projects/memory 등]과 repo-밖 스크래치패드 포함).
#   그 외 전부 = L1: canon/git/준비 실패 · bare repo · rc=0 빈/비조상 ROOT · realpath 실패 · 정책·배포 경로 · repo 내 비-docs.
# 함수 컨텍스트(if 조건 호출)이므로 내부 errexit 무시 — 각 실패는 명시 `return 1`(안전측 L1)로 강제.
classify_l0l1() { # <canonical file> → rc 0(L0) / 1(L1)
  local cf="$1" cdir seek root git_rc anc parent i is_bare dp
  # canonical 경로에 /.git/ 포함 = repo 내부/실행 훅 → 무조건 L1
  case "$cf" in */.git/*) return 1 ;; esac
  cdir=$(dirname -- "$cf") || return 1
  [ -n "$cdir" ] || return 1
  # FILE 의 실존 조상에서 git 판별 (GIT_DIR/GIT_WORK_TREE 상속 무시 — CWD 아닌 FILE 기준)
  seek="$cdir"; i=0
  while [ ! -d "$seek" ] && [ "$seek" != "/" ]; do
    seek=$(dirname -- "$seek") || return 1
    i=$((i+1)); [ "$i" -lt 4096 ] || return 1
  done
  set +e
  root=$(env -u GIT_DIR -u GIT_WORK_TREE git -C "$seek" rev-parse --show-toplevel 2>/dev/null)
  git_rc=$?
  set -e
  if [ "$git_rc" = "0" ]; then
    [ -n "$root" ] || return 1                     # rc=0 인데 빈 ROOT = 비정상(신뢰불가) → L1 (재설계#3)
    root=$(realpath -- "$root" 2>/dev/null) || return 1   # realpath 실패 → L1(원문 대체 금지, 재설계#3)
    [ -n "$root" ] || return 1
    case "$root" in /*) ;; *) return 1 ;; esac     # ROOT 가 절대경로 아님(빈·상대) = 신뢰불가 → L1 (task-03b#1)
    case "$cf" in
      "$root"|"$root"/*) ;;                        # ROOT 가 CFILE 조상(prefix) → 계속
      *) return 1 ;;                               # 비조상 = 판별 불가 → L1
    esac
    case "$cf" in
      "$root"/.claude/lazymode/*) return 0 ;;      # 상태파일 (PENDING_GATE 내리기 등)
    esac
    is_docs_exempt "$cf" "$root" && return 0       # docs 순수문서(정책·hooks 제외) → L0
    return 1                                       # repo 내 비-docs → L1
  fi
  # git rc≠0 — "repo 아님" 확정 불가(bare·dubious ownership·corrupt·권한·GIT_CEILING·로케일 모두 여기).
  # (1) bare repo 방어(재설계#4): .git 조상 순회가 못 잡는 bare(현 dir 자체가 GIT_DIR) → is-bare true 면 L1.
  set +e
  is_bare=$(env -u GIT_DIR -u GIT_WORK_TREE git -C "$seek" rev-parse --is-bare-repository 2>/dev/null)
  set -e
  [ "$is_bare" = "true" ] && return 1
  # (2) .git 조상 순회(안전화, 재설계#2): fixed-point 종료(/·// 커버) + dangling symlink(-L)도 발견 + 깊이 상한.
  anc="$cdir"; i=0
  while : ; do
    if [ -e "$anc/.git" ] || [ -L "$anc/.git" ]; then return 1; fi   # repo 컨텍스트(dangling 포함) = L1
    parent=$(dirname -- "$anc") || return 1
    [ "$parent" = "$anc" ] && break                # fixed-point — 루트 도달
    anc="$parent"
    i=$((i+1)); [ "$i" -lt 256 ] || return 1       # 병리적 경로 방어 → L1
  done
  # 진짜 repo-밖: is_claude_deploy_path rc 1(명백히 배포·정책 대상 아님)만 L0, rc 0(배포)·rc 2(판별불가) = L1.
  dp=0; is_claude_deploy_path "$cf" || dp=$?
  [ "$dp" = "1" ] && return 0
  return 1
}

# ── Bash 경로: file_path가 없어 산출물 분류가 안 맞는다 — L1 게이트는 걸지 않는다(lazy 소프트 리마인더만, §0.6) ──
# (테스트 실행·정당한 셸 사용의 FP가 커서 L1 판정으로 막지 않는다. 막는 것은 상태 파일 쓰기와 워커의 상태 기록 명령뿐이다.)
# Bash 분기 차례(설계 4.4): 명령 읽기 → ② 상태파일 Bash 쓰기 차단 → ③ 워커 상태 기록 차단 → ④ 메인 전환 승인 창 →
#   ⑤ 상태 검증 → ⑥ lazy 리마인더. ②~④ 는 상태 검증보다 앞이다 — 잠금 실패가 세 검사를 비켜 가지 못하게.
# 판정 도우미는 bash 매개변수 확장과 [[ =~ ]] 만 쓴다 — 모든 Bash 호출마다 돌므로 외부 명령·$(…) 서브셸을 더하지 않는다.
BC_NL=$'\n'
BC_LINECONT=$'\\\n'   # 줄 잇기(역슬래시+개행). 패턴을 변수에 담는다 — "${c//$'\\\n'/}" 는 /bin/bash 3.2 에서 아무것도 지우지 않는다.
# 판정 조각(설계 4.4 표). RECWORD·VERBMETA·GLOBAFTER 는 줄마다(bc_line_match), META·META 낱말·HAS 는 명령 전체에서 본다.
# 이름(HAS)은 정규화한 명령의 `set-state.sh` 글자 그대로다(대소문자만 무시 — 대소문자 무시 파일시스템의 SET-STATE.sh 가 같은 파일을 부른다.
#   바로 앞이 영문자면 다른 이름이다 — reset-state.sh).
# 단순화: 이 분기는 글자 그대로 부르는 것과 값싼 변형만 잡는다 — 이름을 변수·글롭·중괄호·ANSI-C 따옴표로 꾸민 꼴(set-st*.sh · se${x}t-state.sh ·
#   set-stat$'\x65'.sh)은 잡지 않는다(넓히면 다른 프로젝트의 --set-string · set-stage.sh 같은 명령을 막는다), 그런 꼴이 실제로 쓰이면 막는 쪽을 따로 설계한다.
BC_NAMERE='(^|[^[:alpha:]])[sS][eE][tT]-[sS][tT][aA][tT][eE]\.[sS][hH]'
BC_RECWORD='(spec-approved|emergency|debt-clear|gate-pass|task-switch|task-close|review-pass|mode([[:space:]].*)?[[:space:]](auto|lazy|review)([^[:alnum:]_-]|$))'   # 기록 하위 명령 — 이름과 같은 줄 어디든(mode 와 값 사이에 2>&1 등이 끼어도)
BC_META='[][$`{}*?]'   # 워커: 이름과 한 명령에 있으면 무엇을 부르는지 글자로 알 수 없는 메타
BC_REDIR='[0-9]*&?[<>]+&?[[:space:]]*[^[:space:];|&<>]+'   # 리디렉션 낱말(2>&1 · </dev/null · > /tmp/o) — 인자가 아니다
BC_VERBMETA="$BC_NAMERE([[:space:]]*$BC_REDIR)*[[:space:]]+[^[:space:];|&]*$BC_META"   # 메인: 이름 뒤 리디렉션을 건너뛴 첫 인자 낱말의 메타
BC_GLOBAFTER="$BC_NAMERE[[:space:]](.*[^\$])?[][{}*?]"         # 메인: 이름 뒤 낱말의 중괄호·글롭($? 같은 $ 바로 뒤 글자와 뒤 인자의 $ 만으로는 묻지 않는다)
BC_METAWORD='(^|[^[:alnum:]_])(xargs|eval)([^[:alnum:]_]|$)'
BC_LAZYDIR='\.[cC][lL][aA][uU][dD][eE]/[lL][aA][zZ][yY][mM][oO][dD][eE]'   # 상태 디렉토리 — 대소문자 무시 파일시스템의 .CLAUDE/LAZYMODE 도 같은 곳
BC_STATEWRITE="(sed([[:space:]]+-[a-zA-Z]+)*[[:space:]]+-i[^|;&]*$BC_LAZYDIR|(^|[|;&[:space:](\`])(tee|mv|cp|rm|truncate)[[:space:]][^|;&]*$BC_LAZYDIR|>[[:space:]]*[^|;&[:space:]]*$BC_LAZYDIR)"
BC_CLOBBER='>|'   # 덮어쓰기 리디렉션 — | 로 조각을 나누기 전에 > 로 바꾼다
# 실행 예외: 실행 파일 낱말에 = 없음(X=set-state.sh cp … 흉내), 인자 낱말에 ( · 백틱 없음(set-state.sh tasks $(cp …) 흉내).
BC_SETSTATE_RUN='^[[:space:]]*(([^[:space:]]*/)?(bash|sh|zsh)[[:space:]]+)?[^[:space:]<>=]*set-state\.sh([[:space:]]+[^[:space:]<>(`]+)*[[:space:]]*$'
bash_cmd_normalize() { # <명령> → BC_N: ① 줄 잇기를 지우고 ② " ' \ 를 모두 지운다(결과는 전역 — 서브셸을 띄우지 않으려고)
  local c="${1//"$BC_LINECONT"/}"
  c="${c//\"/}"; c="${c//\'/}"; BC_N="${c//\\/}"
}
bc_line_match() { # <정규식> <글자> — 개행으로 나뉜 줄 가운데 하나라도 걸리면 rc 0(grep 처럼 줄을 넘지 않는다)
  local re="$1" rest="$2" line
  while :; do
    line="${rest%%"$BC_NL"*}"
    [[ $line =~ $re ]] && return 0
    [ "$line" = "$rest" ] && return 1
    rest="${rest#*"$BC_NL"}"
  done
}
bc_name_recword() { # <N> — 이름(BC_NAMERE)과 기록 하위 명령 낱말(BC_RECWORD)이 같은 줄에 있으면 rc 0. 낱말의 자리는 보지 않는다 —
  #   2>&1 · </dev/null 뒤, find -exec bash {} 뒤, git alias 안에 있어도 set-state 의 인자가 될 수 있다.
  local rest="$1" line
  while :; do
    line="${rest%%"$BC_NL"*}"
    [[ $line =~ $BC_NAMERE ]] && [[ $line =~ $BC_RECWORD ]] && return 0
    [ "$line" = "$rest" ] && return 1
    rest="${rest#*"$BC_NL"}"
  done
}
bc_state_write_check() { # <정규화한 명령> — 조각(; | & 개행)마다 쓰기 꼴을 보고, 걸린 조각이 set-state 실행 조각이 아니면 exit 2
  local rest frag
  rest="${1//"$BC_CLOBBER"/>}"   # >| 의 | 로 조각이 갈려 > 뒤 경로를 잃지 않게
  rest="${rest//[;|&]/$BC_NL}"
  while :; do
    frag="${rest%%"$BC_NL"*}"
    if [[ $frag =~ $BC_STATEWRITE ]]; then
      if ! [[ $frag =~ $BC_SETSTATE_RUN ]]; then
        echo "[gate-guard] 상태파일은 훅 소유 — Bash 쓰기(sed -i·tee·redirect·mv·rm 등)로 SPEC/MODE/DEBT 를 직접 바꾸는 것은 차단됩니다. 상태 기록은 'bash ~/.claude/hooks/set-state.sh <명령>' 이 유일한 경로입니다." >&2
        exit 2
      fi
    fi
    [ "$frag" = "$rest" ] && return 0
    rest="${rest#*"$BC_NL"}"
  done
}

if [ "$IS_BASH" = "1" ]; then
  # agent_id 와 명령을 jq 한 번으로(첫 줄 = agent_id — 개행은 공백으로 바꿈, 나머지 = 명령). 빈 agent_id = 메인.
  B_IN=$(echo "$HOOK_INPUT" | jq -r '((.agent_id // "") | tostring | gsub("[\r\n]"; " ")) + "\n" + ((.tool_input.command // "") | tostring)' 2>/dev/null || true)
  B_AGENT="${B_IN%%"$BC_NL"*}"
  B_CMD="${B_IN#*"$BC_NL"}"
  # ② 상태파일 대상 Bash **쓰기** backstop 차단 (구현 리뷰 I1). 예외는 "set-state.sh 를 실행하는 조각"뿐(A7) —
  # 명령 어디든 set-state.sh 글자가 있으면 건너뛰던 옛 예외는 `… >> .claude/lazymode/<sid> # set-state.sh` 를 통과시켰다.
  # 조각을 ; | & 개행으로 나누므로 "rm /tmp/x; grep 상태읽기" 는 오탐하지 않는다(post-fix 교정과 같다).
  # **한계 명시(§0.6 — 수용 리스크)**: 결정론 backstop 이지 완전 차단이 아니다 — Bash 의미론은 훅이 관찰
  # 불가(perl -pi·dd·변수 간접 리다이렉트 등은 미탐). 유일 기록 경로 준수는 절차 규칙이고, 이 패턴은 흔한 실수·편의 우회만 잡는다.
  # .events 예외는 두지 않는다(regex 토큰 경계≠셸 word-splitting 으로 우회가 생김을 리뷰 loop1 이 실증 — detect-layer 는
  # 훅 서브프로세스라 이 가드 대상이 아니다).
  # 진입은 정규화한 명령에서 대소문자 무시로 본다 — 원래 글자로 보면 .claude/lazy''mode · .CLAUDE/LAZYMODE 가 검사를 비켜 갔다.
  bash_cmd_normalize "$B_CMD"
  case "$BC_N" in *[lL][aA][zZ][yY][mM][oO][dD][eE]*) bc_state_write_check "$BC_N" ;; esac
  B_HAS=0; [[ $BC_N =~ $BC_NAMERE ]] && B_HAS=1
  if [ "$B_HAS" = 1 ] && [ -n "$B_AGENT" ]; then
    # ③ 워커 차단(R11 · A2): 이름 그리고 (같은 줄의 기록 낱말 또는 명령 어디든 메타 또는 xargs·eval 낱말). 실행 꼴(env·bash·{ } 등)은 보지 않는다.
    if bc_name_recword "$BC_N" || [[ $BC_N =~ $BC_META ]] || [[ $BC_N =~ $BC_METAWORD ]]; then
      echo "[gate-guard] 상태 기록은 메인만 — 워커는 set-state.sh 기록 명령(spec-approved·mode·emergency·debt-clear·gate-pass·task-switch·task-close·review-pass)을 부르지 않는다. 조회는 \`set-state.sh tasks\`(변수 없이). set-state.sh 이름과 기록 하위 명령 낱말이 한 줄에 있거나, 이름과 \`\$\`·백틱·중괄호·글롭·xargs·eval이 한 명령에 있으면 무엇을 부르는지 글자로 알 수 없어 막는다 — 읽기·검색이 목적이면 경로를 글자 그대로 쓰고 변수를 빼거나, 명령을 둘로 나누거나, 검색 패턴을 \`set.state\`처럼 쓴다." >&2
      exit 2
    fi
  elif [ "$B_HAS" = 1 ] && { case "$BC_N" in *task-switch*|*review-pass*) true ;; *) false ;; esac \
       || bc_line_match "$BC_VERBMETA" "$BC_N" || bc_line_match "$BC_GLOBAFTER" "$BC_N" || [[ $BC_N =~ $BC_METAWORD ]]; }; then
    # ④ 메인 전환 승인 창(F2): 이름 그리고 (task-switch 또는 review-pass 또는 VERBMETA 또는 GLOBAFTER 또는 xargs·eval 낱말).
    #   "HAS 그리고 META" 로는 묻지 않는다 — 메인의 실제 기록 꼴은 거의 늘 $ 를 담는다(PATH="$HOME/…"·$S). 하위 명령이
    #   글자 그대로면 set-state 는 그 하위 명령만 돌므로 뒤 인자의 메타는 전환을 만들 수 없다.
    #   사유: review-pass 만 들고(task-switch 없음) 글자로 읽을 수 있는 명령이면 함께 읽기 통과 사유, 그 밖이면 종전 사유.
    B_REASON="[gate-guard] 지금 작업을 바꾸는 명령이거나, set-state 하위 명령을 글자 그대로 읽을 수 없는 명령 — 바꾼 뒤 메인과 돌고 있는 워커의 L1 쓰기는 그 작업의 합의로 판정된다. 명령: ${B_CMD:0:200}"
    case "$BC_N" in
      *task-switch*) ;;
      *review-pass*)
        if ! bc_line_match "$BC_VERBMETA" "$BC_N" && ! bc_line_match "$BC_GLOBAFTER" "$BC_N" && ! [[ $BC_N =~ $BC_METAWORD ]]; then
          B_REASON="[gate-guard] 함께 읽기 통과 기록(review-pass) — 사용자가 이 task 의 변경을 함께 읽고 명세 7절의 통과 기준대로 통과시켰을 때만 허용한다. 명령: ${B_CMD:0:200}"
        fi ;;
    esac
    jq -cn --arg r "$B_REASON" \
      '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"ask",permissionDecisionReason:$r}}' \
      2>/dev/null \
      || printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"[gate-guard] 지금 작업을 바꾸는 명령이거나, set-state 하위 명령을 글자 그대로 읽을 수 없는 명령 — 명령을 확인하세요."}}\n'
    exit 0
  fi
  if ! state_ensure_valid "$STATE"; then
    echo "[gate-guard] 경고: 상태 검증 실패 — 모드 리마인더를 적용 못 했습니다(Bash·비차단, 상태쓰기 차단은 위에서 이미 적용). .claude/lazymode/$SESSION_ID 확인." >&2
    exit 0
  fi
  B_MODE=$(state_get "$STATE" MODE)
  # lazy 의 Bash 파일쓰기(sed -i·tee·redirect·heredoc)는 per-diff 게이트를 우회한다 — 소프트 리마인더만.
  if [ "$B_MODE" = "lazy" ] && echo "$B_CMD" | grep -qE '(sed([[:space:]]+-[a-zA-Z]+)*[[:space:]]+-i|(^|[[:space:]|;&])tee[[:space:]]|<<[-]?[[:space:]]*["'"'"']?[A-Za-z_])'; then
    echo "[gate-guard] lazy 모드: Bash로 파일을 수정하면 per-diff 이해 게이트가 우회됩니다. 코드 변경은 Edit/Write로 해 게이트를 태우거나, 이 변경도 before/after 스니펫으로 설명·판정하세요. (implementation-lazymode.md §3 — 소프트 리마인더)" >&2
  fi
  exit 0
fi

# ── Edit/Write/MultiEdit 경로 ──
FILE_PATH=$(echo "$HOOK_INPUT" | jq -r '.tool_input.file_path // empty')
if [ -z "$FILE_PATH" ]; then
  # 유효 객체 JSON + 대상 도구(Write/Edit/MultiEdit) 판명됐는데 file_path 부재 → 보수 차단(C2 원칙②).
  if [ "$EVENT" = "PreToolUse" ]; then
    echo "[gate-guard] $TOOL_NAME 인데 file_path 없음 — 분류 불가로 안전 차단(fail-closed). 정상 도구 호출이면 file_path 를 포함하세요. (C2 ②)" >&2
    exit 2
  fi
  echo "[gate-guard] 경고: $TOOL_NAME 인데 file_path 없음(PostToolUse) — 분류 불가, 게이트 미적용." >&2
  exit 0
fi

# invalid cwd + 상대 file_path → 어느 디렉토리 기준인지 확정 불가 → 안전 차단 (task-03b#3).
# 절대 file_path 는 cwd 무관하므로 영향 없음. STATE 는 $PWD 폴백을 쓰지만 여기서 분류 전에 끊는다.
if [ "$CWD_VALID" = "0" ]; then
  case "$FILE_PATH" in
    /*) ;;   # 절대경로 — cwd 무관
    *)
      if [ "$EVENT" = "PreToolUse" ]; then
        echo "[gate-guard] cwd 부재·비디렉토리인데 상대경로($FILE_PATH) — 경로 의미 확정 불가로 안전 차단(fail-closed). (task-03b#3)" >&2
        exit 2
      fi
      echo "[gate-guard] 경고: cwd 무효 + 상대경로 — 분류 불가(PostToolUse), 게이트 미적용." >&2
      exit 0
      ;;
  esac
fi

# canon 이전 원본 file_path 의 .git 컴포넌트 방어 (task-03b#2): 심링크 canonicalization 이
# `/p/.git/hooks/x` → 실대상 으로 바꿔 .git 신호를 지우는 우회를 원문에서 차단. */.git 또는 */.git/*
# (basename .git — 미생성 gitdir 파일 쓰기 포함) → 무조건 L1(아래 classify 결과와 무관하게 게이트).
GIT_COMPONENT=0
case "/$FILE_PATH/" in */.git/*) GIT_COMPONENT=1 ;; esac

# 1) canonical 경로 (실패 = 판정 불가 → fail-closed 차단, C2)
CFILE=$(canon_file "$FILE_PATH") || {
  echo "[gate-guard] 경로 정규화 실패 — 안전을 위해 차단(fail-closed). 경로: $FILE_PATH" >&2
  exit 2
}
# canon rc=0 이라도 빈·비절대 출력은 신뢰불가(절대경로 아님) → 차단 (task-03b#1).
case "$CFILE" in
  /*) ;;
  *)
    echo "[gate-guard] 정규화 결과가 절대경로가 아님(빈·상대) — 안전 차단(fail-closed). 경로: $FILE_PATH" >&2
    exit 2
    ;;
esac

# #1) 상태파일(.claude/lazymode/*) Edit/Write/MultiEdit 하드 거부 (classify 이전, MODE 무관).
#    상태는 훅(state-lib)이 flock 원자쓰기로 소유한다 — Edit/Write 도구 경로엔 정당한 용도가 없다.
#    Claude가 MODE=auto 등을 직접 써서 모드 게이트·fast 빚을 우회하는 것을 차단(7/3 우회의 Edit/Write판).
#    Bash 경로(IS_BASH=1)는 위 IS_BASH 분기에서 이미 종료 — 훅 bash 쓰기와 구분 불가라 소프트 리마인더만(§0.6 FP).
case "$CFILE" in
  */.claude/lazymode/*)
    if [ "$EVENT" = "PreToolUse" ]; then
      echo "[gate-guard] 상태파일은 훅 소유(state-lib) — Claude 직접 편집(Edit/Write) 금지. 상태 기록은 사용자 답변 후 'bash ~/.claude/hooks/set-state.sh <명령> .claude/lazymode/$SESSION_ID' 가 유일한 경로입니다(spec-approved | mode <auto|lazy|review> | emergency | debt-clear | gate-pass | review-pass <task>)." >&2
      exit 2
    fi
    echo "[gate-guard] 경고: 상태파일 변경이 PostToolUse까지 도달($CFILE) — Claude 직접 편집은 금지입니다(state-lib 소유). Pre 훅 우회 여부를 확인하세요." >&2
    exit 0
    ;;
esac

# #1b) 고정 지시 파일(~/.claude/standing-instructions.md) 쓰기 → 네이티브 승인(ask) (v4.5 계약 보충 33).
#    모든 세션에 매 턴 주입되므로 SPEC/MODE·agent_id 와 무관하게 사용자 확인을 받는다. 양쪽 모두 canon_file 로
#    해소해 비교(아직 없는 파일·심링크 경유도 같다). HOME 이 비었거나 해소 실패면 이 판정은 건너뛴다(종전 흐름).
#    JSON 형식은 git-guard emit_ask 와 같다(stdout + exit 0). PostToolUse·Bash 는 대상 아님(Bash 는 한계).
if [ "$EVENT" = "PreToolUse" ] && [ -n "${HOME:-}" ] \
   && SI_CANON=$(canon_file "$HOME/.claude/standing-instructions.md") && [ -n "$SI_CANON" ] \
   && [ "$CFILE" = "$SI_CANON" ]; then
  jq -cn --arg r "[gate-guard] 고정 지시 파일은 모든 세션에 매 턴 주입됩니다 — 변경 내용을 확인하세요." \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"ask",permissionDecisionReason:$r}}' \
    2>/dev/null \
    || printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"[gate-guard] 고정 지시 파일은 모든 세션에 매 턴 주입됩니다 — 변경 내용을 확인하세요."}}\n'
  exit 0
fi

# 2) L0/L1 분류 (상태검증보다 먼저 — L0면 상태검증 없이 통과). **기본 L1 — 불변식 반전(task-03b 재설계)**:
#    classify_l0l1 이 두 양성경로(A repo내 순수문서 / B repo-밖 안전영역)에서만 rc 0(L0), 그 외 전부 rc 1(L1).
#    단 원본 .git 컴포넌트(GIT_COMPONENT=1)면 classify 결과를 무시하고 L1(#2).
if [ "$GIT_COMPONENT" != "1" ] && classify_l0l1 "$CFILE"; then
  exit 0   # L0 → 상태검증 없이 즉시 통과 (docs 등은 상태 손상과 무관)
fi
# 여기 도달 = L1 (GIT_COMPONENT=1 원본 .git 경로 포함)

# ── L1 전용: 상태 확정(부재→시드·손상→격리) → reset-pending 인계 → 게이트 ──
# 차례 = 검증 → 인계(set-state 와 같다): 인계가 부르는 state_task_register 는 SCHEMA≠5 면 쓰지 않으므로, 옛 꼴 파일은 먼저
#   격리돼 UNSET SCHEMA=5 가 된 뒤 그 위에 표지의 폴더가 등록된다(격리 직후의 등록은 합의를 만들지 않는다).
# rc 1 = 판정 불가(flock 획득 실패·재생성/격리 실패) → C2: Pre 차단, Post 경고+통과. 표지가 남아 있으면 문구에 알린다.
if ! state_ensure_valid "$STATE"; then
  RP_WAIT=""; [ -e "$STATE.reset-pending" ] && RP_WAIT=" · reset-pending 인계 대기"
  if [ "$EVENT" = "PreToolUse" ]; then
    echo "[gate-guard] 상태 검증 실패(flock 획득 불가 또는 재생성/격리 실패)${STATE_ENSURE_REASON:+ (원인: $STATE_ENSURE_REASON)}${RP_WAIT} — 안전을 위해 차단(fail-closed). .claude/lazymode/$SESSION_ID 를 확인하세요. (C2: flock 실패=차단)" >&2
    exit 2
  fi
  echo "[gate-guard] 경고: 상태 검증 실패${STATE_ENSURE_REASON:+ (원인: $STATE_ENSURE_REASON)}${RP_WAIT} — 모드 게이트를 적용 못 했습니다(상태 미갱신). .claude/lazymode/$SESSION_ID 확인." >&2
  exit 0
fi

# task-mode-guard 의 리셋이 실패했으면 표지가 남아 있다 — 여기서 대신 끝내고, 실패 시 차단(fail-closed).
#   표지를 **전체로** 읽는다(첫 줄만 읽으면 여러 줄 표지의 앞 조각을 새 폴더로 등록해 지금 작업의 합의가 보관 줄로 산다).
#   한 줄(끝 개행 하나는 있어도 없어도 됨)·비지 않은 절대 경로·CR 없음 → state_task_register: rc 0 등록 · 10 지금 작업 ·
#   11 보관된 작업(10·11 은 상태 무변경) 이면 표지 삭제. 그 밖(빈 표지·여러 줄·상대 경로·CR·읽기 실패) → 지금 작업만 리셋
#   (MODE UNSET SPEC 0 PENDING_GATE 0 — TASK_PATH 그대로·보관 없음). 실패(rc 1·6·state_set 실패)는 표지를 남기고 차단.
if [ -e "$STATE.reset-pending" ]; then
  RP_BODY=$(cat -- "$STATE.reset-pending" 2>/dev/null; printf x); RP_BODY="${RP_BODY%x}"   # 끝 개행까지 그대로
  RP_LINE="${RP_BODY%$'\n'}"
  RP_FAIL=0
  case "$RP_LINE" in
    *$'\n'*|*$'\r'*) state_set "$STATE" MODE UNSET SPEC 0 PENDING_GATE 0 || RP_FAIL=1 ;;
    /*) RP_RC=0; state_task_register "$STATE" "$RP_LINE" || RP_RC=$?
        case "$RP_RC" in 0|10|11) ;; *) RP_FAIL=1 ;; esac ;;
    *) state_set "$STATE" MODE UNSET SPEC 0 PENDING_GATE 0 || RP_FAIL=1 ;;
  esac
  # 2>/dev/null 금지(L3-03): state-lib 의 "보호 미보장" 경고까지 삼켜 원인이 사라진다.
  if [ "$RP_FAIL" = 0 ]; then
    rm -f "$STATE.reset-pending" 2>/dev/null || true   # 인계 성공 — 아래 정상 게이트로
  else
    if [ "$EVENT" = "PreToolUse" ]; then
      echo "[gate-guard] 새 작업 리셋 미완(reset-pending)${STATE_ENSURE_REASON:+ (원인: $STATE_ENSURE_REASON)} — 상태 갱신이 계속 실패해 안전 차단(fail-closed). .claude/lazymode/$SESSION_ID 권한·lock 을 확인하세요." >&2
      exit 2
    fi
    echo "[gate-guard] 경고: reset-pending 인계 실패(PostToolUse)${STATE_ENSURE_REASON:+ (원인: $STATE_ENSURE_REASON)} — 상태 미갱신." >&2
    exit 0
  fi
fi

MODE=$(state_get "$STATE" MODE)
SPEC=$(state_get "$STATE" SPEC)
PENDING=$(state_get "$STATE" PENDING_GATE)

# 압축 뒤 작업 기록 미독 차단(v4.5 I5②) — 종전 차단 사유를 모두 통과한 PreToolUse·메인(agent_id 없음) L1 쓰기만.
#   미독 = <sid>.compact 가 있고 TASK_PATH 의 대상(spec·log·있으면 decisions)을 그 뒤에 Read 하지 않음(state-lib).
#   판정 불가(state_reread_unread rc 1)면 새 차단을 걸지 않는다(I7 — 종전 판정만). 통과면 return 0.
reread_gate() {
  local unread
  [ "$EVENT" = "PreToolUse" ] || return 0
  [ -z "$(echo "$HOOK_INPUT" | jq -r '.agent_id // empty' 2>/dev/null || true)" ] || return 0
  unread=$(state_reread_unread "$(dirname -- "$STATE")" "$SESSION_ID" "$(state_get "$STATE" TASK_PATH)") || return 0
  [ -n "$unread" ] || return 0
  {
    echo "[gate-guard] 압축 뒤 작업 기록 미독 — 다음 파일을 Read 한 뒤 다시 시도:"
    printf '%s\n' "$unread" | sed 's/^/  /'
    echo "(offset·limit 없이 파일 전체를 Read 해야 인정)"
  } >&2
  exit 2
}

# 요구 대조 차단(v4.10 — 명세 6.1 ②): log.md 쓰기를 지켜보지 않고 판정할 때마다 지금 글자를 읽는다(Bash 로 쓴 log 도 같다).
#   읽는 log = TASK_PATH + 사이드카 <sid>.req-check-paths 의 폴더(state_reqcheck_findings — 폴더마다 파서 한 번).
#   PreToolUse L1 쓰기만 — 여기 닿은 것은 L0(log.md 자체 포함) · 상태파일 · 고정 지시 · SPEC · MODE 판정을 이미 통과했다.
#   메인 · 워커 구분 없음(내용 판정). 부르는 자리 = auto(reread_gate 앞) · review(review_gate 앞) · lazy Pre(PENDING 판정 앞).
#   위반(닫음 + 넷째 칸 빈 칸) 또는 판정 불가(C2 ② — 꼴 틀림 · 읽기 불가 · 사이드카 손상) → exit 2 + stderr(task · 행 · 경로 ·
#   까닭 · 푸는 길 · 머리 줄 까닭이면 기대 머리 줄 · 사이드카 판정 불가면 사용자에게 요청). DEBT=1(긴급) → 막지 않고 stderr 한 줄
#   (위반 · 판정 불가 수 · 생략한 검증) + stdout 에 additionalContext JSON 한 덩어리
#   (통과하며 낸 일반 출력은 모델에게 안 보인다 — worker_notice 와 같은 까닭. worker_notice 는 DEBT=1 에서 내지 않으니 겹치지
#   않는다). 찾은 것이 없으면(표지 없음 · 열린 빈 칸뿐) 아무것도 내지 않고 return 0 — 종전 흐름 · 출력 바이트 그대로.
#   검사를 끄는 환경 변수 · 플래그는 두지 않는다(자가 우회 금지 — 명세 6.1 ③). 오탐이면 표를 고친다(log.md 는 L0).
req_check_gate() {
  local findings kind where rest report="" howto context sidecar violations=0 undecidables=0
  [ "$EVENT" = "PreToolUse" ] || return 0
  sidecar="$(dirname -- "$STATE")/$SESSION_ID.req-check-paths"   # state_reqcheck_paths 와 같은 이름
  findings=$(state_reqcheck_findings "$(dirname -- "$STATE")" "$SESSION_ID" "$(state_get "$STATE" TASK_PATH)")
  while IFS=$'\t' read -r kind where rest; do
    case "$kind" in
      VIOLATION)   # rest = <task>\t<행> — 행은 수라 마지막 탭에서 가른다
        violations=$((violations + 1))
        report+="  ${rest%$'\t'*} — $where ${rest##*$'\t'}행: 상태가 닫음인데 '만든 곳 / 넘긴 곳'이 빈 칸"$'\n' ;;
      UNDECIDABLE)
        undecidables=$((undecidables + 1))
        report+="  판정 불가 — $where: $rest"$'\n'
        # 사이드카는 상태 디렉토리에 있어 모델이 Edit · Write(상태파일 거부) · Bash 로 고칠 수 없다 — 사용자에게 넘긴다.
        [ "$where" != "$sidecar" ] \
          || report+="    이 파일은 상태 디렉토리의 사이드카라 모델이 고칠 수 없다 — 사용자에게 이 파일($where)을 지우거나 고쳐 달라고 요청한다(줄마다 작업 폴더의 절대 경로 하나)."$'\n'
        case "$rest" in *'머리 줄'*) report+="    기대하는 머리 줄(글자 그대로): $REQCHECK_HEADER"$'\n' ;; esac ;;
    esac
  done <<< "$findings"
  [ -n "$report" ] || return 0
  howto="그 줄의 '만든 곳 / 넘긴 곳'을 채우거나(file:line · 커밋 · 넘기면 받는 task 와 합의 시각), 아직 닫지 않았으면 상태를 '열림'으로 되돌린다. 판정 불가면 표를 templates/log.md 의 '요구 대조' 절 꼴로 고친다(사이드카 판정 불가는 위 줄대로 사용자에게). log.md 쓰기는 막히지 않는다(L0). (core §4 · task-units.md §3)"
  if [ "$(state_get "$STATE" DEBT)" = "1" ]; then
    # 명세 6.1 ② — 막지 않고 stderr 한 줄 + additionalContext(stderr 는 통과 시 모델에게 안 보인다 — 사람 · 기록용).
    echo "[gate-guard] 요구 대조 — 긴급(DEBT=1)이라 막지 않는다: 닫음 빈 칸 ${violations}건 · 판정 불가 ${undecidables}건 — 작업 폴더 log.md 의 '생략한 검증'에 빚으로 적는다." >&2
    # 알림 JSON 을 먼저 만든다 — 생성이 실패하면 stdout 없이 경고 한 줄(통과 — 긴급은 막지 않는다).
    context=$(jq -cn --arg context "[gate-guard] 요구 대조 — 긴급(DEBT=1)이라 막지 않는다:"$'\n'"${report}이 빈 칸 · 판정 불가는 작업 폴더 log.md 의 '생략한 검증'에 빚으로 적고, 해소 전에는 task 를 닫지 않는다. 푸는 길: $howto" \
      '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$context}}' 2>/dev/null) && [ -n "$context" ] \
      || { echo "[gate-guard] 경고: 요구 대조 알림 JSON 생성 실패 — 알림 생략(긴급 — 통과)." >&2; return 0; }
    printf '%s\n' "$context"
    RQ_NOTICED=1   # stdout 에 JSON 을 냈다 — worker_task_notice 가 두 번째 덩어리를 내지 않게
    return 0
  fi
  {
    echo "[gate-guard] 요구 대조 — 상태가 닫음인 줄의 '만든 곳 / 넘긴 곳'이 비었거나 표를 판정할 수 없다. L1 쓰기를 막는다:"
    printf '%s' "$report"
    echo "푸는 길: $howto"
  } >&2
  exit 2
}

# 함께 읽기 차단(review 방식 — 설계 docs/plans/2026-12-19/review-with-user/design.md 2.2 · 3.5절): 지금 작업 log 의 요구 대조 표를
#   판정할 때마다 읽는다(state_review_waiting — rc 로만 가른다). rc 0(대기 없음 · 열림 줄 하나 이상)만 돌아오고, rc 1 판정 불가 ·
#   2 표지 없음 · 3 log 파일 없음 · 4 대기 · 5 열림 줄 없음 · 그 밖(예상 밖 — fail-closed)은 그 문구로 exit 2. 차례는 함수 안에서
#   정해진다(판정 불가 → 표 없음 → 대기 → 열림 줄 없음). TASK_PATH 가 비면 판정 불가로 막는다. 메인 · 워커를 가르지 않고 DEBT 를 보지 않는다.
#   부르는 자리 = review 분기의 test_list_gate 뒤 · reread_gate 앞(PreToolUse 만).
review_gate() {
  local tp out rc=0 t list=""
  [ "$EVENT" = "PreToolUse" ] || return 0
  tp=$(state_get "$STATE" TASK_PATH)
  out=$(state_review_waiting "$STATE" "$tp") || rc=$?
  case "$rc" in
    0) return 0 ;;
    4)
      while IFS= read -r t; do [ -z "$t" ] || list+="  $t — $tp/log.md"$'\n'; done <<< "$out"
      {
        echo "[gate-guard] review — 닫은 task의 변경을 아직 사용자와 함께 읽지 않았다. L1 쓰기를 막는다(메인·워커):"
        printf '%s' "$list"
        echo "푸는 길: 그 task의 커밋 범위로 읽기 페이지를 만들어 사용자와 한 덩어리씩 읽는다 → 사용자가 명세 7절의 통과 기준대로 통과시키면 메인이 set-state.sh review-pass <task>(승인 창). 워커는 쓰지 말고 메인에게 보고한다. 통과 뒤 그 task의 칸을 고치거나 줄을 더하거나 빼거나 차례를 바꿔도 다시 읽는다. (review-with-user.md)"
      } >&2 ;;
    3) echo "[gate-guard] review — 지금 작업의 log 파일이 없다: ${out:-$tp/log.md}. 작업 폴더가 없는 브랜치로 바꿨거나 폴더를 옮기거나 지운 경우다. L1 쓰기를 막는다. 푸는 길: 그 작업 폴더가 있는 브랜치로 되돌아가거나, 새 작업이면 새 작업 폴더에 log.md 를 Write 해 등록한다(지금 작업은 보관된다)." >&2 ;;
    2) echo "[gate-guard] review — 지금 작업 log 에 요구 대조 표가 없다. review 방식은 이 표로 task 끝을 안다. templates/log.md 의 '요구 대조' 절을 넣는다(log.md 쓰기는 막히지 않는다)." >&2 ;;
    5) echo "[gate-guard] review — 요구 대조 표에 열림 줄이 하나도 없다(지금 진행 중인 task 가 없다). L1 쓰기를 막는다. 푸는 길: 다음 task 를 시작하면 그 task 의 요구를 표에 열림으로 옮긴다 · 끝난 task 를 고치려면 그 task 의 줄을 열림으로 되돌린다(다시 닫으면 다시 함께 읽는다). log.md 쓰기는 막히지 않는다. 마감 문서(NEXT · 완료 요약)는 L0 라 이 차단과 무관하다. (task-units.md §3)" >&2 ;;
    1) echo "[gate-guard] review — 요구 대조 표를 판정할 수 없다: ${out%%$'\n'*}. 표를 templates/log.md 꼴로 고친다." >&2 ;;
    *) echo "[gate-guard] review — 요구 대조 표를 판정할 수 없다: 예상 밖 판정 결과(rc $rc). 표를 templates/log.md 꼴로 고친다." >&2 ;;
  esac
  exit 2
}

# 테스트 목록 차단(v4.15 — test-first-and-count 명세 H1 ~ H7): TASK_PATH 의 requirement-spec.md 하나를 판정할 때마다 읽는다
#   (state_testlist_scan — 사이드카 · 보관한 작업은 보지 않는다: 목록은 지금 작업의 합의에 딸린다).
#   PreToolUse L1 쓰기만 · 메인 · 워커 구분 없음. 부르는 자리 = req_check_gate 바로 다음(auto 는 reread_gate 앞 · review 는
#   review_gate 앞 · lazy Pre 는 PENDING 판정 앞) — 요구 대조가 막으면 여기 닿지 않아 요구 대조의 메시지만 나간다.
#   비었다(rc 3) · 판정 불가(rc 1) → exit 2 + stderr(명세 경로 · 까닭과 행 · 푸는 길 · 머리 줄 까닭이면 기대 머리 줄).
#   판정 불가의 메시지와 푸는 길에는 "비었다" 낱말을 쓰지 않는다(둘을 낱말로 가른다). DEBT=1(긴급) → 막지 않고 stderr 한 줄 +
#   stdout additionalContext JSON 하나 — 요구 대조가 이미 JSON 을 냈으면(RQ_NOTICED=1) stderr 한 줄만. JSON 을 내면 RQ_NOTICED=1.
#   찼다 · 보지 않음(rc 0 · 2 — 표지 없음 · 명세 없음 · TASK_PATH 없음)이면 아무것도 내지 않는다(종전 출력 바이트 그대로).
#   검사를 끄는 환경 변수 · 플래그는 두지 않는다(자가 우회 금지). 명세 쓰기(docs/**)는 L0 라 막히지 않는다.
test_list_gate() {
  local task_path spec out rc=0 kind howto context
  [ "$EVENT" = "PreToolUse" ] || return 0
  task_path=$(state_get "$STATE" TASK_PATH)
  [ -n "$task_path" ] || return 0
  spec="$task_path/requirement-spec.md"
  out=$(state_testlist_scan "$spec") || rc=$?
  case "$rc" in
    0|2) return 0 ;;
    3) kind="비었다"
       howto="명세 ②의 표지 줄 아래 표에 세 칸(불변식 · 지키는 테스트 · 층)이 모두 찬 줄을 하나 이상 적고 일부 칸만 찬 줄을 채우거나 지운다. 구역 안의 이유 없는 해당 없음 줄은 이유를 적거나 지운다. 테스트로 볼 실행물이 없는 작업(문서·설계)이면 표 대신 '해당 없음 — <이유>' 줄을 표지 줄 아래(다음 '## ' 줄 앞)에 따로 한 줄로 적는다 — 표지 위 안내 문장 안에 적은 것은 세지 않는다. 실행물을 바꾸는데 테스트를 쓰지 않으려면 먼저 사용자에게 묻는다(playbooks/testing.md §1). 명세 합의 뒤에 목록을 채우거나 바꿨으면 사용자에게 목록을 보이고 합의받은 뒤 진행한다(playbooks/testing.md §1 1)." ;;
    *) kind="판정 불가"
       howto="표지 줄을 하나만 두고 그 아래 첫 표를 templates/requirement-spec.md ②의 꼴(머리 줄 · 구분 줄 · 세 칸)로 고친다. 테스트로 볼 실행물이 없는 작업(문서·설계)이면 표 대신 '해당 없음 — <이유>' 줄을 표지 줄 아래(다음 '## ' 줄 앞)에 따로 한 줄로 적는다 — 표지 위 안내 문장 안에 적은 것은 세지 않는다. 실행물을 바꾸는데 테스트를 쓰지 않으려면 먼저 사용자에게 묻는다(playbooks/testing.md §1). 명세 합의 뒤에 목록을 채우거나 바꿨으면 사용자에게 목록을 보이고 합의받은 뒤 진행한다(playbooks/testing.md §1 1)." ;;
  esac
  howto+=" 명세 쓰기(docs/**)는 막히지 않는다(L0)."
  [ "$kind" = "비었다" ] || case "$out" in *'머리 줄'*) out+=$'\n'"  기대하는 머리 줄(글자 그대로): $TESTLIST_HEADER" ;; esac
  if [ "$(state_get "$STATE" DEBT)" = "1" ]; then
    echo "[gate-guard] 테스트 목록 — 긴급(DEBT=1)이라 막지 않는다: $kind — $spec — 작업 폴더 log.md 의 '생략한 검증'에 빚으로 적는다." >&2
    [ "$RQ_NOTICED" = 0 ] || return 0   # stdout 의 JSON 은 한 덩어리만 — 요구 대조가 이미 냈다
    context=$(jq -cn --arg context "[gate-guard] 테스트 목록 — 긴급(DEBT=1)이라 막지 않는다: $kind — $spec"$'\n'"  $out"$'\n'"작업 폴더 log.md 의 '생략한 검증'에 빚으로 적고, 해소 전에는 task 를 닫지 않는다. 푸는 길: $howto" \
      '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$context}}' 2>/dev/null) && [ -n "$context" ] \
      || { echo "[gate-guard] 경고: 테스트 목록 알림 JSON 생성 실패 — 알림 생략(긴급 — 통과)." >&2; return 0; }
    printf '%s\n' "$context"
    RQ_NOTICED=1   # worker_task_notice 가 두 번째 덩어리를 내지 않게
    return 0
  fi
  {
    echo "[gate-guard] 테스트 목록 — $kind: $spec 의 ② 목록 칸. L1 쓰기를 막는다:"
    printf '  %s\n' "$out"
    echo "푸는 길: $howto"
  } >&2
  exit 2
}

# PENDING_GATE 세팅 (state-lib 원자 writer 경유 — flock+temp+mv). 실패 = fail-closed.
set_pending() {
  if ! state_set "$STATE" PENDING_GATE 1; then
    echo "[gate-guard] 상태 갱신 실패(PENDING_GATE) — 게이트 빚을 세우지 못했습니다. 상태파일 권한을 확인하세요." >&2
    return 1
  fi
}

# 구현 주체 알림(implementation-by-workers task 03 — core §5): 메인이 L1 파일을 직접 쓰려 할 때 "구현은 워커에게"를
#   **세션·작업 폴더(TASK_PATH)마다 한 번** 알린다. **막지 않는다** — 호출부는 이 함수 뒤에 그대로 exit 0 한다.
#   부르는 자리 = auto 분기와 review 분기의 reread_gate 통과 뒤 둘이다: 그 앞의 차단·ask·L0·PostToolUse·Bash 경로는 모두 이미
#   종료했고 lazy 는 부르지 않는다. 여기서는 PreToolUse · 메인(agent_id 없음·빈 값·null — reread_gate 와 같은 기준) ·
#   긴급 아님(DEBT≠1) 만 더 본다.
#   왜 일반 echo 가 아니라 JSON 인가: 통과(exit 0)하면서 낸 일반 stdout·stderr 는 모델에게 보이지 않고
#     hookSpecificOutput.additionalContext 만 보인다(11-21 실제 세션 실증 — 명세 §8 가정 2). 그래서 stdout 에는 이 JSON
#     한 덩어리만 낸다. 정상 경로에서 stderr 에는 아무것도 더하지 않는다(기존 출력과 바이트까지 같게).
#   왜 실패하면 조용히 통과하는가: 알림은 안내일 뿐이라 통과가 우선이다 — 알림 때문에 통과하던 쓰기가 막히거나 비정상
#     종료하면 안 된다. 그래서 잠금·기록·JSON 생성이 실패하면 stdout 없이 돌아오고(실패를 드러내기 — core §4 — 위해
#     stderr 한 줄만 남긴다. 통과 시 stderr 는 모델에게 안 보여 판정에 영향이 없다), 그 호출은 "한 번"을 소비하지 않는다.
#     실패 방향(명세 실패 정책 11-22): 알림이 **빠지는 일은 없게**, 드물게 한 번 더 뜨는 것은 받아들인다 — 그래서 순서가
#     준비(임시 파일) → 출력 → 확정(이름 바꾸기)이고 되돌리기 단계가 없다. 경고는 실패한 단계 낱말 하나로 구분한다.
#   기억 = 상태 디렉토리의 사이드카 <sid>.worker-notice — 줄마다 이미 알린 TASK_PATH 값 하나(빈 줄 = "폴더 없음").
#     세션 ID 가 이름에 있으니 다른 세션은 따로 센다. 상태파일(SCHEMA=5·set-state 키)은 건드리지 않는다.
#     잠금 = <sidecar>.lock flock(-w 2 — 기존 사이드카 관례). 쓰기 = temp+mv(원자 — 부분 줄 잔재 없음).
#     잠금 파일은 **없을 때만 배타 생성**(noclobber `>` — 없는 경로엔 O_EXCL 이라 심링크를 따라 바깥에 만들지 않는다)하고
#     **읽기 전용으로 연다**(`9<` — flock 은 읽기 전용 fd 에도 걸린다. `>>` 로 열면 검사와 열기 사이에 심링크로 바뀐
#     자리의 바깥 파일을 만들거나 바꾼다). 연 뒤 그 자리가 심링크·비정규이거나 연 fd 와 다른 파일이면 실패로 친다.
#   이 함수는 `|| true` 문맥에서 불린다(set -e 무시) — 그래서 단계마다 실패를 명시 검사한다.
worker_notice() {
  local agent_id debt task_path state_dir notice_sidecar notice_json directory_rc
  [ "$EVENT" = "PreToolUse" ] || return 0
  agent_id=$(echo "$HOOK_INPUT" | jq -r '.agent_id // empty' 2>/dev/null) || return 0   # 판별 불가 → 내지 않음(워커일 수 있다)
  [ -z "$agent_id" ] || return 0
  debt=$(state_get "$STATE" DEBT)
  [ "$debt" != "1" ] || return 0                     # 긴급 수정(DEBT=1) — 메인이 직접 하는 것이 정식 경로
  task_path=$(state_get "$STATE" TASK_PATH)          # 줄 없음·빈 값 = 같은 "폴더 없음"
  state_dir=$(dirname -- "$STATE")
  notice_sidecar="$state_dir/$SESSION_ID.worker-notice"
  # JSON 을 잠금 전에 만든다 — 생성이 실패하면 기록도 하지 않아 "한 번"이 남는다.
  notice_json=$(jq -cn --arg context "[gate-guard] 구현(중간↑ stakes)은 Opus 워커에게 맡긴다 — 메인은 브리핑·회수·판정. 낮은 stakes·긴급 수정은 메인이 직접 해도 된다(core §5). 이 알림은 작업 폴더마다 한 번만 뜬다." \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$context}}' 2>/dev/null) && [ -n "$notice_json" ] || {
    ( trap '' PIPE; echo "[gate-guard] 경고: 구현 주체 알림 JSON 생성 실패 — 알림 생략(통과)." >&2 ) || true; return 0; }
  # 상태 디렉토리 보호(심링크·gitignore) 재확인 — rc 1·2 면 쓰지 않는다. rc 3(환경 실패)은 상태 writer 와 같이 진행.
  directory_rc=0; state_ensure_dir "$state_dir" || directory_rc=$?
  case "$directory_rc" in
    0|3) ;;
    *) ( trap '' PIPE; echo "[gate-guard] 경고: 구현 주체 알림 생략 — 상태 디렉토리 확보 실패 (원인: ${STATE_ENSURE_REASON:-unknown})." >&2 ) || true
       return 0 ;;
  esac
  # "이미 냈나 확인 → 준비 → 출력 → 확정"을 한 잠금 안에서(동시 호출 중 하나만 낸다). 서브셸 rc:
  #   0 = 이번에 냄 · 10 = 이미 냈음 · 1 = 잠금 실패 · 2 = 준비 실패 · 3 = 출력 실패 · 4 = 확정 실패.
  #   ① 준비: 임시 파일 = 기존 사이드카 + 이번 TASK_PATH 한 줄(사이드카는 아직 그대로).
  #   ② 출력: 알림 JSON. ①·② 가 실패하면 ③ 을 하지 않는다 — 임시 파일만 지우고 사이드카는 바이트까지 그대로라
  #      "한 번"을 소비하지 않는다(되돌릴 것이 없으니 되돌리기 실패도 없다).
  #   ③ 확정: mv 로 임시 파일을 사이드카로. 이것만 실패하면 알림은 이미 나갔고 기록이 없어 다음 호출에서 한 번 더 뜬다
  #      (빠지는 것보다 한 번 더가 낫다 — 명세). 확정을 출력 뒤에 두는 이유가 이것이다.
  #   확정까지 잠금 안이라 동시 호출은 확정된 기록을 보고 "이미 냄"으로 끝난다.
  #   서브셸 stderr 는 통째로 버린다(printf 자체의 "쓰기 오류" 줄 등) — 경고는 아래에서 rc 로 한 줄만 낸다.
  local record_rc=0 notice_lock="$notice_sidecar.lock"
  (
    # 닫힌 파이프로 출력해도 SIGPIPE 로 죽지 않고 printf 가 실패를 돌려주게 — 이 잠금 서브셸 안에만(훅의 다른 부분과 무관).
    trap '' PIPE
    if [ ! -e "$notice_lock" ] && [ ! -L "$notice_lock" ]; then
      ( set -C; : > "$notice_lock" ) 2>/dev/null || true   # 경합으로 다른 호출이 먼저 만들었으면 그것을 쓴다
    fi
    { [ -f "$notice_lock" ] && [ ! -L "$notice_lock" ]; } || exit 1   # 심링크·비정규 — 열지 않는다(FIFO 막힘도 피함)
    exec 9<"$notice_lock" || exit 1
    { [ -f "$notice_lock" ] && [ ! -L "$notice_lock" ]; } || exit 1   # 검사와 열기 사이에 바뀐 자리
    if [ -e /proc/self/fd/9 ]; then [ "$notice_lock" -ef /proc/self/fd/9 ] || exit 1; fi   # 연 fd = 그 자리의 파일
    flock -x -w 2 9 || exit 1
    # 확인 — 사이드카를 읽지 못하는 실패(심링크·디렉토리·FIFO·읽기 불가)는 준비 실패로 묶는다.
    if [ -e "$notice_sidecar" ] || [ -L "$notice_sidecar" ]; then
      { [ -f "$notice_sidecar" ] && [ ! -L "$notice_sidecar" ]; } || exit 2   # 심링크·비정규 — 그 너머로 읽거나 쓰지 않는다
      grep -qxF -- "$task_path" "$notice_sidecar"; seen_rc=$?
      [ "$seen_rc" = 0 ] && exit 10
      [ "$seen_rc" = 1 ] || exit 2                    # rc 2 = 읽기 실패("없음"으로 보지 않는다)
    fi
    # ① 준비
    temporary_file=$(mktemp "$state_dir/.worker-notice.XXXXXX") || exit 2
    if [ -e "$notice_sidecar" ]; then
      cat -- "$notice_sidecar" > "$temporary_file" || { rm -f -- "$temporary_file"; exit 2; }
      # 끝 개행이 없으면 먼저 보탠다 — 이번 줄이 기존 마지막 줄에 붙어 두 기록이 함께 깨지지 않게(줄 경계 보존).
      if [ -s "$notice_sidecar" ]; then
        last_byte=$(tail -c 1 -- "$notice_sidecar") || { rm -f -- "$temporary_file"; exit 2; }
        if [ -n "$last_byte" ]; then printf '\n' >> "$temporary_file" || { rm -f -- "$temporary_file"; exit 2; }; fi
      fi
    fi
    printf '%s\n' "$task_path" >> "$temporary_file" || { rm -f -- "$temporary_file"; exit 2; }
    # ② 출력
    printf '%s\n' "$notice_json" || { rm -f -- "$temporary_file"; exit 3; }
    # ③ 확정
    mv -fT -- "$temporary_file" "$notice_sidecar" || { rm -f -- "$temporary_file"; exit 4; }
  ) 2>/dev/null || record_rc=$?
  # 경고 출력만 SIGPIPE 를 견딘다 — stdout·stderr 가 함께 끊긴 파이프면 경고를 쓰다 죽어(exit 141) 통과가 깨진다.
  #   이 서브셸 안에만 trap 을 건다(함수·훅 전체로 번지지 않게). 경고를 2>/dev/null 로 버리지는 않는다 —
  #   stderr 가 살아 있는 정상 실패 경로의 경고 한 줄은 그대로 나가야 한다.
  (
    trap '' PIPE
    case "$record_rc" in
      0|10) ;;
      1) echo "[gate-guard] 경고: 구현 주체 알림 생략 — 잠금 실패($notice_lock). 다음 쓰기에서 다시 시도(통과)." >&2 ;;
      2) echo "[gate-guard] 경고: 구현 주체 알림 생략 — 준비 실패(사이드카 $notice_sidecar 읽기 또는 임시 파일). 기록은 그대로(통과)." >&2 ;;
      3) echo "[gate-guard] 경고: 구현 주체 알림 생략 — 출력 실패(stdout). 기록은 그대로라 다음 쓰기에서 다시 뜬다(통과)." >&2 ;;
      4) echo "[gate-guard] 경고: 구현 주체 알림은 나갔으나 확정 실패($notice_sidecar 이름 바꾸기) — 다음 쓰기에서 한 번 더 뜬다(통과)." >&2 ;;
      *) echo "[gate-guard] 경고: 구현 주체 알림 — 예상 밖 실패(rc $record_rc). 기록 여부 불명(통과)." >&2 ;;
    esac
  ) || true
  return 0
}

# 워커 쓰기 알림(작업마다 게이트 상태 1단계 — 설계 4.4 "Edit/Write L1 분기" · 6 (c)): 워커의 L1 쓰기는 메인의 **지금 작업** 합의로
#   판정된다. 보관한 작업이 하나 이상이면 워커가 다른 작업의 일을 하고 있을 수 있어, 판정을 통과한 워커 PreToolUse 에 한해
#   stdout 에 additionalContext JSON 하나를 낸다. **막지 않는다** — 부르는 자리는 auto 통과 · review 통과 · lazy Pre 통과 뒤. 메인은 대상 아님.
#   요구 대조가 긴급(DEBT=1) 알림 JSON 을 이미 냈으면(RQ_NOTICED) 내지 않는다 — stdout 에 JSON 두 덩어리를 두지 않게.
#   실패(jq 등)는 조용히 통과(worker_notice 와 같은 실패 정책 — 알림은 안내일 뿐).
RQ_NOTICED=0
worker_task_notice() {
  local parked_n ctx tp
  [ "$EVENT" = "PreToolUse" ] || return 0
  [ "$RQ_NOTICED" = 0 ] || return 0
  [ -n "$(echo "$HOOK_INPUT" | jq -r '.agent_id // empty' 2>/dev/null || true)" ] || return 0
  parked_n=$(grep -c '^PARKED=' "$STATE" 2>/dev/null || true)
  [ "${parked_n:-0}" -ge 1 ] 2>/dev/null || return 0
  tp=$(state_get "$STATE" TASK_PATH)
  ctx=$(jq -cn --arg c "[작업] 이 쓰기는 지금 작업 \`$(if [ -n "$tp" ]; then state_task_label "$tp"; else printf '없음'; fi)\`의 합의로 판정됐다(다른 작업 ${parked_n}개 보관 중). 네가 맡은 작업이 이것이 아니면 쓰지 말고 메인에게 보고한다." \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$c}}' 2>/dev/null) && [ -n "$ctx" ] || return 0
  printf '%s\n' "$ctx" 2>/dev/null || true
}

# 1) 명세 미합의(SPEC≠1) → L1 차단. 인터뷰→명세서 합의가 유일한 진입 게이트(core v4 §1).
if [ "$SPEC" != "1" ]; then
  if [ "$EVENT" = "PreToolUse" ]; then
    cat >&2 <<MSG
[gate-guard] 요구사항 명세 미합의(SPEC=0) — L1(실행물 변경) 진입 차단.
복구 순서: ① 새 작업 폴더에 log.md 생성(Write 도구로) → 전수 인터뷰 → requirement-spec.md 작성(필수 6칸 — 빈 칸 금지, templates/requirement-spec.md)
  → ② 사용자 합의 답변을 받으면: bash ~/.claude/hooks/set-state.sh spec-approved .claude/lazymode/$SESSION_ID
  → ③ 자율성 3택(auto/lazy/review)을 물어 기록 → ④ 이 도구 호출 재시도.
긴급 수정(장애 대응)은 유일 예외: 새 작업 폴더에 log.md 생성 → 사용자 긴급 확인(+불가역 데이터 턱) →
  bash ~/.claude/hooks/set-state.sh emergency .claude/lazymode/$SESSION_ID  (MODE=auto·SPEC=1·DEBT=1 — 스모크 즉시, 생략분은 log.md '생략한 검증'에)
MSG
    exit 2
  fi
  exit 0
fi

# 2) 자율성 미선택(MODE=UNSET) → 차단 + 3택 질문.
if [ "$MODE" = "UNSET" ] || [ -z "$MODE" ]; then
  if [ "$EVENT" = "PreToolUse" ]; then
    cat >&2 <<MSG
[gate-guard] 자율성 미선택(MODE=UNSET). 사용자에게 3택을 물어(AskUserQuestion 권장) 아래 명령으로 기록 후 재시도:
      bash ~/.claude/hooks/set-state.sh mode <auto|lazy|review> .claude/lazymode/$SESSION_ID
  • auto — 명세 합의 후 Claude 자율 실행 (기본 권장 — 검증·리뷰는 stakes 비례).
  • lazy — 매 diff 사용자 이해 게이트(주관식→판정 워커) — 학습·OSS 기여용. (implementation-lazymode.md)
  • review — auto 처럼 자율 실행하되 task 를 닫을 때마다 그 변경을 사용자와 함께 읽고 통과해야 다음 L1 — PR 리뷰와 같은 페이지 + 대화. (review-with-user.md)
MSG
    exit 2
  fi
  exit 0
fi

# 3) auto → 구현 게이트 없음 (명세 합의 후 자율 실행 — 검증·리뷰는 stakes 비례)
if [ "$MODE" = "auto" ]; then
  req_check_gate
  test_list_gate
  reread_gate
  worker_notice || true   # 차단 판정이 모두 끝난 뒤(통과 확정)에만 — 알림은 판정을 바꾸지 않는다
  worker_task_notice || true   # 워커 쪽 짝(worker_notice 는 워커에서 곧장 돌아오므로 stdout 이 겹치지 않는다)
  exit 0
fi

# 3b) review → auto 와 같은 자율 실행 + task 경계의 함께 읽기 게이트(명세 M2·M3)
if [ "$MODE" = "review" ]; then
  [ "$EVENT" = "PreToolUse" ] || exit 0   # PostToolUse 는 아무것도 세우지 않는다(PENDING_GATE 는 lazy 전용)
  req_check_gate        # 닫음 빈 칸 · 판정 불가 먼저(종전 함수 그대로)
  test_list_gate        # 목록 비었다 · 판정 불가 — auto 와 같은 자리(함께 읽기 게이트 앞)
  review_gate           # 판정 불가 · 표 없음(log 파일 없음 · 표지 없음) · 대기 · 열림 줄 없음이면 exit 2
  reread_gate
  worker_notice || true
  worker_task_notice || true
  exit 0
fi

# 4) lazy → per-diff 게이트 (docs/plans는 위에서 이미 면제)
if [ "$MODE" = "lazy" ]; then
  if [ "$EVENT" = "PostToolUse" ]; then
    if ! set_pending; then exit 2; fi   # 갱신 실패 = fail-closed (은폐 금지)
    echo "[gate-guard] diff 발생 → 이해 게이트 대기(PENDING_GATE=1). before/after 스니펫을 작업 문서에 기록하고, 사용자에게 이 변경을 주관식으로 설명받아 판정 워커로 검증한 뒤 'bash ~/.claude/hooks/set-state.sh gate-pass' 로 내리세요. (implementation-lazymode.md §3·§4)" >&2
    exit 0
  fi
  if [ "$EVENT" = "PreToolUse" ]; then
    req_check_gate   # PENDING 판정 앞 — 막힌 쓰기는 PENDING_GATE 를 세우지 않는다(Post 가 오지 않는다)
    test_list_gate   # 같은 까닭으로 PENDING 판정 앞
    if [ "$PENDING" = "1" ]; then
      echo "[gate-guard] 직전 diff의 이해 게이트가 미처리(PENDING_GATE=1)입니다. 먼저 (1) before/after 스니펫 기록 → (2) 사용자 주관식 설명 → (3) 판정 워커 verdict=pass 를 거치고, 통과하면 'bash ~/.claude/hooks/set-state.sh gate-pass .claude/lazymode/$SESSION_ID' 로 내린 뒤 다시 시도하세요. (implementation-lazymode.md §1·§4)" >&2
      exit 2
    fi
    reread_gate
    worker_task_notice || true
    exit 0
  fi
fi

# 여기 도달 = 예상 밖 MODE. state_ensure_valid가 enum 밖을 이미 UNSET로 격리하므로 정상 경로에선 불가하나,
# 방어적으로 fail-closed(게이트를 조용히 끄지 않는다).
if [ "$EVENT" = "PreToolUse" ]; then
  echo "[gate-guard] 예상 밖 MODE='$MODE' (.claude/lazymode/$SESSION_ID 확인). auto | lazy | review 중 하나를 set-state.sh 로 기록한 뒤 다시 시도하세요." >&2
  exit 2
fi
echo "[gate-guard] 경고: 예상 밖 MODE='$MODE' — 게이트를 적용 못 했습니다(PostToolUse). 상태파일을 확인하세요." >&2
exit 0
