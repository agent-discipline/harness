# state-lib.sh — 게이트 상태 계층 공용 라이브러리 (SCHEMA=5 — 작업마다 게이트 상태 2026-12-18 · MODE review 2026-12-19 · 처음 SCHEMA=4 v4 2026-07-21).
# 소유: harness-v4-slimdown task-04 (게이트 상태 전이 — core v4 §1). 상태를 읽거나 쓰는 훅이 source 한다:
#   session-mode-guard / gate-guard / task-mode-guard / reinject-mode / set-state(CLI).
# 이 파일은 실행 훅이 아니라 라이브러리다(settings.json 등록 금지 — 함수 정의만, source 시 부작용 없음).
#
# 계약 (core.md §1 C2·C3 · master-plan §2 C3):
#   위치 <project>/.claude/lazymode/<session_id> — flat KEY=value, **1행 SCHEMA=5**.
#   키: MODE ∈ {UNSET,auto,lazy,review} · SPEC ∈ {0,1}(명세 합의) · PENDING_GATE ∈ {0,1}(lazy) · DEBT ∈ {0,1}(긴급 빚) · TASK_PATH.
#   맨 위 MODE·SPEC·PENDING_GATE·TASK_PATH = 지금 작업. 보관한 다른 작업은 줄마다
#     `PARKED=<SPEC> <MODE> <PENDING_GATE> <작업 폴더>`(넷째 칸부터 줄 끝까지가 경로 — 공백·탭·= 그대로). DEBT 는 세션 공통 한 줄.
#   쓰기 = temp + mv 원자 교체 + **전 writer 동일 flock(-w 2 재시도)**. 읽기 = grep 파서(source·eval 금지).
#   session_id = **[A-Za-z0-9-] 만**(경로 traversal·구분자 차단). 허용 외 문자가 있으면 그 세션은 **stateless**
#     로 간주 — sanitize 가 빈 문자열을 반환하고 호출부의 'sid 없음' 조기 경로(inert/스킵)를 탄다(cksum 변환 없음).
#   손상(파싱불가·타입이상(파일 자리 디렉토리/심링크)·미지/구 SCHEMA(=3·=4 포함)·구 모드값(pair/refactor/fast 포함)·비트 enum 위반/유실·키 중복
#     ·CR·PARKED 줄 꼴 틀림/경로 중복/경로 = TASK_PATH)
#     → quarantine(<path>.corrupt-<epoch> rename) → UNSET 재생성 → 게이트가 모드 재질문. **자동 변환 금지.**
#   flock 획득 실패(재시도 후)·재생성 실패 = **판정 불가** → 함수 rc 1 (호출부 fail-closed: Pre 차단 / Post·Prompt 경고+통과).

STATE_SCHEMA=5

# session_id sanitize — 파일명 안전 문자만. 계약: [A-Za-z0-9-] (underscore·슬래시·점 등 제거).
# 허용 외 문자가 하나라도 있으면(제거 발생) 그 세션은 **stateless** 로 간주해 **빈 문자열**을 반환한다 —
# 정제 변형(cksum suffix)으로 상태 파일을 만들지 않는다(경로 안전·예측성). 호출부는 'sid 없음' 조기 경로로 inert.
state_sanitize_sid() {
  local raw="${1:-}" clean
  clean=$(printf '%s' "$raw" | tr -cd 'A-Za-z0-9-')
  if [ "$clean" = "$raw" ]; then
    printf '%s' "$clean"                        # 정제 무손실(빈 입력 포함) — 원형 그대로
  else
    # 허용 외 문자 포함 → stateless. 빈 문자열 반환 + 경고 1줄(stderr — 값 캡처는 stdout이라 무오염).
    echo "[state-lib] 경고: session_id 에 허용 외 문자([A-Za-z0-9-] 밖) — 이 세션은 stateless(모드 게이트 비활성)." >&2
    printf ''
  fi
}

# 상태 디렉토리를 그 자리에 만들 수 있나(폴백 채택 전 선판정 — L2-09, loop3 F1 로 범위 축소). rc 0 = 만들 수 있다.
#   판정 = **가장 가까운 실존 조상 디렉토리가 쓰기 가능([ -w ])한가** — 그것뿐이다. 읽기전용 루트(권한·마운트)
#   에서 루트를 채택하면 mkdir 이 매번 실패해 상태 확정 불가 → L1 전면 차단으로 회귀하므로, **환경 때문에
#   쓸 수 없는 경우만** 종전 cwd 폴백으로 물러난다.
#   ⚠️ **심링크는 여기서 보지 않는다**(loop3 F1): 심링크 상태 디렉토리는 *사용자가 고쳐야 하는* 원인이지
#   환경 제약이 아니다. 여기서 걸러 cwd 로 조용히 갈아타면 유출 위험을 숨긴 채 위치만 흩어진다 — 루트를 그대로
#   반환해 state_ensure_dir 가 rc 1 + 조치 안내로 fail-closed 하게 두는 것이 옳다.
#   판정 불가·실패는 rc 1(채택하지 않음 = 종전 cwd 폴백, 안전측).
_state_dir_seedable() { # <dir> → rc 0/1
  local d="${1:-}" p i=0
  [ -n "$d" ] || return 1
  while [ ! -e "$d" ] && [ "$d" != "/" ] && [ "$i" -lt 256 ]; do
    p=$(dirname -- "$d" 2>/dev/null) || return 1
    [ "$p" != "$d" ] || break
    d="$p"; i=$((i+1))
  done
  [ -d "$d" ] && [ -w "$d" ]
}

# 상태 디렉토리 해소 — cwd 원시 사용의 추종 오차단 수정 (gate-cwd-resolution 2026-07-23 실측:
#   Bash persistent cd 가 훅 입력 cwd 를 추종시켜 하위 디렉토리에 UNSET 시드 → SPEC=0 거짓 차단).
# 계약: <cwd>부터 조상으로 올라가며 <dir>/.claude/lazymode/<sid> 가 **실존 정규 파일**(심링크 제외)인
#   디렉토리를 찾아 <dir>/.claude/lazymode 반환. 없으면 **cwd 가 속한 git 워크트리 루트**/.claude/lazymode
#   (2026-08-28 — 아래 폴백 블록의 채택 조건 참조), 그마저 불가하면 <cwd>/.claude/lazymode (종전 seed 지점).
#   같은 sid 파일만 앵커로 채택 — 타 세션·타 프로젝트 상태 오채택 불가(게이트 강도 불변).
#   $HOME/.claude/lazymode 는 채택 제외(글로벌 배포 경로 — 프로젝트 상태 아님). 성분 상한 64(루프 가드).
#   비절대·비정규 cwd 는 <cwd>/.claude/lazymode 즉시 반환(현행 동등). sid 빈 값은 조상 탐색만 생략하고
#   아래 폴백(git 워크트리 루트 → cwd)을 탄다 — set-state 인자 없음 경로가 이 규칙으로 루트 상태를 찾는다
#   (stateless/차단 판단은 호출부 소관).
# 사용: dir=$(state_resolve_dir "$CWD" "$SESSION_ID"); STATE="$dir/$SESSION_ID"
state_resolve_dir() {
  local cwd="${1:-}" sid="${2:-}" d cand i=0 home home_lz
  case "$cwd" in /*) ;; *) printf '%s/.claude/lazymode' "$cwd"; return 0 ;; esac
  # 입력 도메인 제한 = 재슬라이스(리뷰 loop3): lexical dirname 조상 탐색은 **정규 절대경로**에서만
  # well-defined 다. 비정규 성분(`..`·`.`·중복 `/`)이 있으면 dirname 상향이 `..` 를 해소하지 못해
  # 형제 디렉토리 상태를 오채택할 수 있으므로(codex P0 실증: a/../b 가 형제 a 상태 채택), 조상 탐색을
  # 하지 않고 종전 seed 동작으로 폴백한다(안전 기본값 — 커널이 접근 시 정규화하니 실위치에 seed).
  case "$cwd" in *//*|*/./*|*/../*|*/.|*/..) printf '%s/.claude/lazymode' "$cwd"; return 0 ;; esac
  # realpath 는 쓰지 않는다(loop2): 심링크 추종이 외부 상태를 오히려 채택하고, 실질 외부 오채택은 sid
  # 가 세션 난수라 선행조건이 없다(loop1 Opus N-A). HOME 제외 비교용 후행 슬래시만 전량 제거(loop3 Opus).
  home="${HOME:-}"
  while [ "$home" != "/" ] && [ "$home" != "${home%/}" ]; do home="${home%/}"; done
  home_lz="${home:+$home/.claude/lazymode}"
  if [ -n "$sid" ]; then
    d="$cwd"
    while [ -n "$d" ] && [ "$i" -lt 64 ]; do
      cand="$d/.claude/lazymode/$sid"
      if [ "$d/.claude/lazymode" != "$home_lz" ] && [ -f "$cand" ] && [ ! -L "$cand" ]; then
        printf '%s/.claude/lazymode' "$d"; return 0
      fi
      [ "$d" = "/" ] && break
      d=$(dirname -- "$d")
      i=$((i+1))
    done
  fi
  # 폴백(조상 앵커 없음) = **cwd 가 속한 git 워크트리 루트** (2026-08-28 review-context-and-sidecar-fix A):
  #   하위 디렉토리 cwd 마다 상태·사이드카가 흩어져 프로젝트 트리를 오염시키던 유출을 차단한다.
  #   판정 = cwd 기준 `rev-parse --show-toplevel`(GIT_DIR/GIT_WORK_TREE 상속 무시 — gate-guard 동일 규약).
  #   채택 조건: rc 0 · 비공백 · 절대경로 · cwd 가 root 자체이거나 `$root/` 접두(**문자열 prefix** — realpath
  #   는 쓰지 않는다, 위 loop2 근거 동일) · `$root/.claude/lazymode` 가 $HOME 글로벌 배포 경로가 아님.
  #   + **seedable**(L2-09): 루트 상태 디렉토리를 실제로 만들 수 있어야 한다(_state_dir_seedable).
  #   읽기전용 루트 체크아웃(권한·마운트)에서 루트를 채택하면 mkdir 이 매번 실패해 **L1 이 전면 차단**되는
  #   회귀가 생긴다 — 그 경우 쓰기 가능한 cwd 폴백으로 돌아가는 편이 안전하다(I3 안전측).
  #   비-repo·bare(--show-toplevel rc≠0)·판정 불가·조건 불일치 = 종전 폴백(cwd 기준 .claude/lazymode, 안전측).
  #   워크트리는 그 워크트리 루트가 폴백된다(per-worktree 상태 모델 불변).
  local root grc=1
  if root=$(env -u GIT_DIR -u GIT_WORK_TREE git -C "$cwd" rev-parse --show-toplevel 2>/dev/null); then grc=0; fi
  if [ "$grc" = 0 ] && [ -n "$root" ]; then
    case "$root" in
      /*)
        case "$cwd" in
          "$root"|"$root"/*)
            if [ "$root/.claude/lazymode" != "$home_lz" ] \
               && _state_dir_seedable "$root/.claude/lazymode"; then
              printf '%s/.claude/lazymode' "$root"; return 0
            fi
            ;;
        esac
        ;;
    esac
  fi
  printf '%s/.claude/lazymode' "$cwd"
}

# 상태 디렉토리 보장 — mkdir -p + **자기무시 `.gitignore`(내용 `*`)** 생성 (2026-08-28
#   review-context-and-sidecar-fix I1: 상태파일·사이드카가 프로젝트 `git status` 에 뜨지 않게 한다).
# 계약 (codex 종합 감사 A-01·A-02 — rc 4분류: **누가 고쳐야 하는가**로 나눈다):
#   rc 0 = 보장됨: 디렉토리 실존 AND `<dir>/.gitignore` 가 **정규 파일(심링크 아님)**이고 `*` 행을 포함하며
#          **`!` 로 시작하는 재포함 행이 하나도 없음**(`!` 가 있으면 `*` 가 무력화돼 보호가 성립하지 않는다).
#   rc 1 = **디렉토리 확보 실패**(빈 인자·`<dir>` 또는 부모(.claude) 심링크·mkdir 실패) = 판정 불가.
#          심링크면 검사 전 **아무것도 쓰지 않는다** — 심링크 경유 쓰기는 상태·사이드카를 트리 밖으로
#          내보내 .gitignore 보호를 무력화한다.
#   rc 2 = **사용자가 고쳐야 하는 미보장**(gitignore-mismatch·gitignore-symlink·gitignore-not-regular). 우리가 손댈 수 없고
#          (기존 파일 무수정) 방치하면 상태·사이드카가 계속 git 에 노출되므로 **상태 writer 는 fail-closed** —
#          REASON 에 조치 안내를 담아 사용자가 고치게 만든다.
#   rc 3 = **환경 실패**(gitignore-create-failed·gitignore-missing — 읽기전용 디렉토리 등). 사용자 설정 문제가
#          아니고 새 파일 자체를 못 써 유출도 못 일어난다 → writer 는 **진행 + 경고**. 여기서 fail-closed 하면
#          '갱신 실패'의 loud 한 exit 2 신호가 '경고+통과'로 수렴해 사라진다(gate-guard test_gt_06).
#   기존 `.gitignore` 는 **절대 덮어쓰지 않는다**(사용자 파일 무수정 — 불일치는 rc 2 로 알린다).
#   전역 `STATE_ENSURE_REASON` = 실패 사유 + 조치 1줄(호출부 메시지에 노출). 쓰기는 temp+mv 원자.
state_ensure_dir() { # <dir> → rc 0(보장) / 1(디렉토리 확보 실패) / 2(사용자 조치 필요) / 3(환경 실패)
  local dir="${1:-}" parent gi tmp
  STATE_ENSURE_REASON=""
  [ -n "$dir" ] || { STATE_ENSURE_REASON="empty-dir"; return 1; }
  parent=$(dirname -- "$dir" 2>/dev/null) || { STATE_ENSURE_REASON="dirname-failed: $dir"; return 1; }
  # 심링크 방어 — <dir> 자신 또는 부모(.claude). 검사 전 어떤 쓰기도 하지 않는다.
  if [ -L "$dir" ];    then STATE_ENSURE_REASON="$(_state_dir_symlink_reason "$dir")";    return 1; fi
  if [ -L "$parent" ]; then STATE_ENSURE_REASON="$(_state_dir_symlink_reason "$parent")"; return 1; fi
  mkdir -p "$dir" 2>/dev/null || true
  [ -d "$dir" ] || { STATE_ENSURE_REASON="mkdir-failed: $dir"; return 1; }
  gi="$dir/.gitignore"
  # 심링크(dangling 포함)는 -e 로 안 잡히므로 **-L 을 먼저** 본다 — 그 위에 쓰지 않는다.
  if [ -L "$gi" ]; then STATE_ENSURE_REASON="$(_state_gi_symlink_reason "$gi")"; return 2; fi
  if [ ! -e "$gi" ]; then
    tmp=$(mktemp "$dir/.gitignore.XXXXXX" 2>/dev/null) \
      || { STATE_ENSURE_REASON="gitignore-create-failed: $gi (디렉토리 쓰기 권한 확인)"; return 3; }
    if printf '*\n' > "$tmp" 2>/dev/null; then
      mv -n "$tmp" "$gi" 2>/dev/null || true    # -n: 경합으로 이미 생겼으면 기존 파일 보존
    fi
    rm -f "$tmp" 2>/dev/null || true            # mv 성공 시 no-op / 실패·경합 시 temp 잔재 정리
  fi
  if [ -L "$gi" ]; then STATE_ENSURE_REASON="$(_state_gi_symlink_reason "$gi")"; return 2; fi  # 경합 재확인
  # 자리를 디렉토리·fifo 등이 차지하고 있으면 우리가 고칠 수 없다 → 사용자 조치(rc 2). '부재'(rc 3)와 구분.
  if [ -e "$gi" ] && [ ! -f "$gi" ]; then
    STATE_ENSURE_REASON="$(_state_gi_not_regular_reason "$gi")"; return 2
  fi
  [ -f "$gi" ] || { STATE_ENSURE_REASON="gitignore-missing: $gi (생성 직후 부재 — 경합·권한 확인)"; return 3; }
  # 보호 성립 = `*` 행이 있고 **`!` 재포함 행이 없음**. 둘 중 하나라도 어긋나면 무수정 + rc 2(사용자 조치).
  if ! grep -qxF '*' "$gi" 2>/dev/null || grep -q '^!' "$gi" 2>/dev/null; then
    STATE_ENSURE_REASON="$(_state_gi_mismatch_reason "$gi")"; return 2
  fi
  return 0
}

# rc 2 사유 문자열(조치 안내 포함) — 메시지 단일 출처.
_state_gi_mismatch_reason() { printf "gitignore-mismatch: %s — 그 파일에 '*' 한 줄을 넣고 '!' 행을 제거하세요" "$1"; }
_state_gi_symlink_reason()  { printf "gitignore-symlink: %s — 심링크를 지우고 '*' 한 줄짜리 정규 파일로 바꾸세요" "$1"; }
_state_gi_not_regular_reason() { printf "gitignore-not-regular: %s — 지우고 '*' 한 줄짜리 정규 파일로 바꾸세요" "$1"; }
# rc 1(디렉토리 확보 실패 — 심링크) 사유: 무엇을 어떻게 고쳐야 하는지까지 준다(L2-05).
_state_dir_symlink_reason() { printf "symlink: %s — 상태 디렉토리는 실디렉토리여야 합니다. 심링크를 지우거나 실디렉토리로 바꾸세요" "$1"; }

# rc 3(환경 실패) 공통 경고 — 상태 조작은 계속하되 유출 가능성을 소리 내어 알린다(무음 금지).
_state_warn_unprotected() {
  echo "[state-lib] 경고: 상태 디렉토리 보호 미보장(${STATE_ENSURE_REASON:-unknown}) — 상태파일이 git status에 노출될 수 있습니다." >&2
}

# MODE enum 검증 — auto|lazy|review + UNSET. 구 모드값(pair·refactor·fast 및 v2 계열)은 여기서 탈락 → 손상 처리(quarantine).
state_valid_mode() {
  case "${1:-}" in
    UNSET|auto|lazy|review) return 0 ;;
    *) return 1 ;;
  esac
}

# 비트 enum 검증 — SPEC·PENDING_GATE·DEBT ∈ {0,1}.
state_valid_bit() {
  case "${1:-}" in
    0|1) return 0 ;;
    *) return 1 ;;
  esac
}

# grep 기반 읽기 (source·eval 금지). 사용: state_get <path> <key>
state_get() {
  grep -E "^$2=" "$1" 2>/dev/null | head -1 | cut -d= -f2- || true
}

# UNSET 기본 상태를 temp+mv로 쓴다. **호출자가 이미 flock 보유**(여기서 락 재획득 안 함). rc!=0 = 실패.
# state_ensure_valid 의 부재-시드·격리후-재생성 공통 경로(중첩 flock 회피 — 단일 임계구역 유지).
#   둘째 인자 = DEBT 값(기본 0 — 격리가 옛 파일의 빚을 옮길 때만 1).
_state_seed_unset() {
  local p="$1" debt="${2:-0}" tmp
  tmp=$(mktemp "$(dirname -- "$p")/.state.XXXXXX" 2>/dev/null) || return 1
  printf 'SCHEMA=%s\nMODE=UNSET\nSPEC=0\nPENDING_GATE=0\nDEBT=%s\n' "$STATE_SCHEMA" "$debt" > "$tmp" 2>/dev/null \
    || { rm -f "$tmp"; return 1; }
  mv -f "$tmp" "$p" 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# 원자 초기화: SCHEMA=3 + UNSET 기본값으로 파일을 새로 쓴다(기존 정규 파일 덮어쓰기). flock(-w 2) + temp + mv.
# 반환 비-0 = 실패. 주의: <path>가 디렉토리/심링크면 mv 가 안전하지 않으므로 호출 전 state_ensure_valid 로 정리한다.
state_init() {
  local p="$1" dir lock _ed_rc
  dir=$(dirname -- "$p"); lock="$p.lock"
  _ed_rc=0; state_ensure_dir "$dir" || _ed_rc=$?
  case "$_ed_rc" in
    0) ;;
    3) _state_warn_unprotected ;;            # 환경 실패 — 진행하되 경고(gt_06: 갱신 실패의 loud 신호 보존)
    *) return 1 ;;                           # rc 1(디렉토리 확보 실패)·rc 2(사용자 조치 필요) = fail-closed
  esac
  (
    exec 9>>"$lock" 2>/dev/null || exit 1
    flock -x -w 2 9 2>/dev/null || exit 1
    _state_seed_unset "$p" || exit 1
  )
}

# 원자 KV 설정(다중 KEY=V 지원): state_set <path> <key1> <val1> [<key2> <val2> ...]. flock(-w 2) + temp + mv.
#   - 다중 쌍은 **한 flock 안 원자 1회**로 반영(태스크 리셋 등 트랜잭션 갱신 — 부분갱신 창 없음).
#   - SCHEMA 라인은 항상 1행으로 유지(재구성 시 선두 고정). 파일 없으면 SCHEMA+UNSET 기본값 시드 후 키 반영.
#   - 파서/쓰기 모두 sed 치환 대신 grep -v 재구성(값의 특수문자·구분자 escape 문제 회피 — 예: TASK_PATH 경로).
#   - 키·값에 개행(\n)·CR(\r)이 하나라도 있으면 아무것도 쓰지 않고 rc 2(값에 줄을 실어 상태 파일에 꾸민 줄을 끼워 넣는 길을 막는다).
# 반환 비-0 = 갱신 실패(호출측 fail-closed 판단 근거). 인자 홀수(쌍 불일치)면 비-0.
state_set() {
  local p="$1"; shift
  local dir lock keyre="SCHEMA" i n _ed_rc _arg
  n=$#
  [ "$n" -ge 2 ] && [ $((n % 2)) -eq 0 ] || return 2   # 최소 한 쌍 + 짝수 인자
  for _arg in "$@"; do
    case "$_arg" in *$'\n'*|*$'\r'*) return 2 ;; esac  # 디렉토리·잠금·임시 파일보다 앞 — 거부 시 아무것도 만들지 않는다
  done
  dir=$(dirname -- "$p"); lock="$p.lock"
  local -a pairs=("$@")
  # 제외 regex = SCHEMA + 모든 대상 key (짝수 인덱스)
  i=0
  while [ "$i" -lt "$n" ]; do keyre="$keyre|${pairs[$i]}"; i=$((i+2)); done
  _ed_rc=0; state_ensure_dir "$dir" || _ed_rc=$?
  case "$_ed_rc" in
    0) ;;
    3) _state_warn_unprotected ;;            # 환경 실패 — 진행하되 경고(gt_06: 갱신 실패의 loud 신호 보존)
    *) return 1 ;;                           # rc 1(디렉토리 확보 실패)·rc 2(사용자 조치 필요) = fail-closed
  esac
  (
    exec 9>>"$lock" 2>/dev/null || exit 1
    flock -x -w 2 9 2>/dev/null || exit 1
    tmp=$(mktemp "$dir/.state.XXXXXX" 2>/dev/null) || exit 1
    {
      # SCHEMA 선두 고정
      if [ -f "$p" ] && grep -qE '^SCHEMA=' "$p" 2>/dev/null; then
        grep -E '^SCHEMA=' "$p" 2>/dev/null | head -1
      else
        printf 'SCHEMA=%s\n' "$STATE_SCHEMA"
      fi
      # 기존 파일이면 SCHEMA·대상 key 제외한 나머지 보존, 없으면 UNSET 기본값 시드(대상 key 제외)
      if [ -f "$p" ]; then
        grep -vE "^($keyre)=" "$p" 2>/dev/null || true
      else
        printf 'MODE=UNSET\nSPEC=0\nPENDING_GATE=0\nDEBT=0\n' | grep -vE "^($keyre)=" || true
      fi
      # 대상 key 들 반영(말미) — 원자 1회
      i=0
      while [ "$i" -lt "$n" ]; do printf '%s=%s\n' "${pairs[$i]}" "${pairs[$((i+1))]}"; i=$((i+2)); done
    } > "$tmp" 2>/dev/null || { rm -f "$tmp"; exit 1; }
    mv -f "$tmp" "$p" 2>/dev/null || { rm -f "$tmp"; exit 1; }
  )
}

# 손상 검사 + 격리·재생성 + 부재-시드. state_ensure_valid <path>
#   판정: ① 타입 이상(존재하나 정규 파일 아님 = 디렉토리/fifo, 또는 심링크) ② 1행 SCHEMA≠5(미지·구 스키마 — =3·=4 포함)
#         ③ MODE 값이 enum 밖(구 모드값 포함) ④ SPEC/PENDING_GATE/DEBT 가 **정확히 1회** 존재하지 않음(유실=0회 또는
#            중복=2회+) 또는 값 enum 위반 ⑤ 알려진 키 중복(2회+) ⑥ 파일 안 CR ⑦ PARKED 줄 꼴 틀림·경로 중복·경로 = TASK_PATH
#            → 손상 → <path>.corrupt-<epoch> rename → UNSET 새 파일(보관 줄도 함께 — fail-closed. 옛 파일의 `DEBT=1` 줄만 옮긴다).
#   부재: 같은 flock 안에서 UNSET 재생성(init-if-absent — rename→재생성 TOCTOU 공백 창 제거).
#   전 과정 flock(-w 2, quarantine·재생성이 원자적으로 보이도록) — 동시 훅의 이중 격리 방지.
# 종료: rc 0 = 유효/재생성 완료(전역 STATE_QUARANTINED ∈ {0,1}로 격리 여부 노출),
#       rc 1 = 판정 불가(flock 획득 실패·open 실패·재생성/격리 rename 실패) → 호출부 fail-closed.
#   격리 rename 실패 시 원본을 **보존**하고 rc 1(포렌식 증거 삭제 금지 — rm 안 함).
state_ensure_valid() {
  local p="$1" lock="$1.lock" r _ed_rc
  STATE_QUARANTINED=0
  # lock open 전 상태 디렉토리 보장 — 디렉토리 부재가 open 실패(fail-closed 차단)로 새지 않게.
  # rc 구분(A-01b/A-02): rc 1(디렉토리 확보 실패)·rc 2(사용자 조치 필요 = mismatch/symlink)는 판정 불가로
  #   전파하고, rc 3(환경 실패 — 읽기전용 등)만 진행 + 경고한다. rc 3 에서 fail-closed 하면 PostToolUse 가
  #   '경고+통과'로 수렴해 갱신 실패의 exit 2 신호가 사라진다(silent failure — test_gt_06 이 고정).
  _ed_rc=0; state_ensure_dir "$(dirname -- "$p")" || _ed_rc=$?
  case "$_ed_rc" in
    0) ;;
    3) _state_warn_unprotected ;;
    *) return 1 ;;
  esac
  r=$(
    exec 9>>"$lock" 2>/dev/null || { printf 'E'; exit 0; }
    flock -x -w 2 9 2>/dev/null || { printf 'E'; exit 0; }
    corrupt=0
    if [ ! -e "$p" ] && [ ! -L "$p" ]; then
      # 부재 → init-if-absent (같은 임계구역 — 공백 창 없음)
      _state_seed_unset "$p" || { printf 'E'; exit 0; }
      printf 'I'; exit 0
    elif { [ -e "$p" ] && [ ! -f "$p" ]; } || [ -L "$p" ]; then
      corrupt=1                                   # 타입 이상(디렉토리/fifo/심링크)
    else
      schema=$(head -1 "$p" 2>/dev/null || true)
      mode=$(grep -E '^MODE=' "$p" 2>/dev/null | head -1 | cut -d= -f2- || true)
      if [ "$schema" != "SCHEMA=$STATE_SCHEMA" ] || ! state_valid_mode "$mode"; then corrupt=1; fi
      # 알려진 키 중복(2회+) = 손상
      if [ "$corrupt" = 0 ]; then
        for k in SCHEMA MODE SPEC PENDING_GATE DEBT TASK_PATH; do
          c=$(grep -cE "^$k=" "$p" 2>/dev/null || true)
          if [ "${c:-0}" -gt 1 ]; then corrupt=1; break; fi
        done
      fi
      # SPEC·PENDING_GATE·DEBT: **정확히 1회 존재 필수** — 중복(2회+)은 위 루프가, 유실(0회)은 여기서 잡는다.
      #   grep -c 로 정확히 1을 요구하고, 값이 bit enum(0/1)인지 검증. 유실=손상(손상된 부분 갱신·수기 편집 방어).
      for k in SPEC PENDING_GATE DEBT; do
        [ "$corrupt" = 0 ] || break
        c=$(grep -cE "^$k=" "$p" 2>/dev/null || true)
        if [ "${c:-0}" != 1 ]; then corrupt=1; break; fi
        state_valid_bit "$(grep -E "^$k=" "$p" 2>/dev/null | head -1 | cut -d= -f2-)" || corrupt=1
      done
      # CR 이 파일 어디든 있으면 손상(줄 끝 CR 로 꼴 검사를 비켜 가는 길 차단).
      if [ "$corrupt" = 0 ] && grep -q "$(printf '\r')" "$p" 2>/dev/null; then corrupt=1; fi
      # PARKED 줄: 꼴 `PARKED=[01] (UNSET|auto|lazy|review) [01] /.+` · 경로(넷째 칸부터 줄 끝)끼리 중복 없음 · 경로 ≠ TASK_PATH.
      #   PARKED 는 여러 줄이 정상이라 위 중복 키 목록에 넣지 않는다. 바이트로 비교(LC_ALL=C). awk 실패(읽기 등)도 손상으로 본다.
      if [ "$corrupt" = 0 ]; then
        LC_ALL=C awk '
          /^TASK_PATH=/ { if (!tps) { tp = substr($0, 11); tps = 1 }; next }
          /^PARKED=/ { path = $0
                       if (!sub(/^PARKED=[01] (UNSET|auto|lazy|review) [01] \//, "/", path) || path == "/") { bad = 1; exit }
                       if (path in seen) { bad = 1; exit }
                       seen[path] = 1; order[++n] = path }
          END { if (bad) exit 1
                if (tps) for (i = 1; i <= n; i++) if (order[i] == tp) exit 1 }
        ' "$p" >/dev/null 2>&1 || corrupt=1
      fi
    fi
    [ "$corrupt" = 0 ] && { printf 'V'; exit 0; }
    # 긴급 빚은 격리를 넘어 옮긴다(DEBT 는 세션 공통 — 조용히 사라지면 안 된다). 이름 바꾸기 전, 잠금 안에서 읽는다.
    #   정규 파일에 줄 전체가 정확히 `DEBT=1` 인 줄이 하나라도 있으면 1. 읽기 실패(grep rc 2+)도 1(없다고 보지 않는다).
    #   타입 이상(디렉토리·fifo·심링크)은 읽지 않는다 → 0. 합의·PENDING_GATE·TASK_PATH·보관 줄은 옮기지 않는다.
    debt=0
    if [ -f "$p" ] && [ ! -L "$p" ]; then
      grc=0; grep -qx 'DEBT=1' -- "$p" 2>/dev/null || grc=$?
      [ "$grc" = 1 ] || debt=1
    fi
    # 격리: <path>.corrupt-<epoch> (충돌 시 -N suffix). rename 실패 = 원본 보존 + E(rm 금지).
    ts=$(date +%s 2>/dev/null || echo 0); dest="$p.corrupt-$ts"; n=0
    while [ -e "$dest" ] || [ -L "$dest" ]; do n=$((n+1)); dest="$p.corrupt-$ts-$n"; done
    mv -f -- "$p" "$dest" 2>/dev/null || { printf 'E'; exit 0; }
    _state_seed_unset "$p" "$debt" || { printf 'E'; exit 0; }
    printf 'Q'
  )
  case "$r" in
    Q) STATE_QUARANTINED=1; return 0 ;;
    V|I) return 0 ;;
    *)  return 1 ;;                                # E 또는 예상 밖 → 판정 불가
  esac
}

# 작업 폴더 canonical 경로 — 상대 경로는 <base> 기준. 실재하는 부분의 심볼릭 링크를 풀고 `..`·끝 `/` 를 정리한다(없는 경로도 받는다).
#   task-mode-guard 의 canon 을 옮긴 것(동작 무변경). 실패 = 비-0(출력 없음).
state_canon_dir() { # <dir> <base> → stdout canonical 경로
  local d="${1:-}"
  case "$d" in /*) ;; *) d="${2:-}/$d" ;; esac
  realpath -m -- "$d" 2>/dev/null || realpath -- "$d" 2>/dev/null \
    || python3 -I -S -c 'import os,sys;print(os.path.realpath(sys.argv[1]))' "$d" 2>/dev/null
}

# 작업 상태 다시 쓰기의 공통 뼈대(state_task_* 쓰기 함수 — 내부용): 디렉토리 보장 → 잠금 → 1행이 정확히 SCHEMA=5 인지 →
#   awk 프로그램으로 새 파일(임시) → mv. awk 는 바이트로(LC_ALL=C) 돌고 폴더는 ENVIRON["_ST_F"] 로 받는다(-v 는 역슬래시를 해석한다).
#   rc: 0 바꿈 · 10/11 awk 가 낸 무변경(임시 파일만 지움) · 2/3 awk 가 12/13 으로 낸 무변경(awk 자신의 오류 rc 2 와 섞이지 않게
#   12·13 으로 받아 옮긴다) · 6 SCHEMA≠5(파일 없음 포함 — 쓰지 않는다, 옛 꼴의 합의를 새 꼴로 옮기지 않게: 설계 A6)
#   · 1 디렉토리·잠금·임시 파일·awk·mv 실패. 상태 파일은 0 일 때만 바뀐다.
_state_task_rewrite() { # <state> <awk 프로그램> [폴더]
  local p="$1" prog="$2" folder="${3:-}" dir lock _ed_rc
  dir=$(dirname -- "$p"); lock="$p.lock"
  _ed_rc=0; state_ensure_dir "$dir" || _ed_rc=$?
  case "$_ed_rc" in
    0) ;;
    3) _state_warn_unprotected ;;
    *) return 1 ;;
  esac
  (
    exec 9>>"$lock" 2>/dev/null || exit 1
    flock -x -w 2 9 2>/dev/null || exit 1
    { [ -f "$p" ] && [ ! -L "$p" ] && [ "$(head -n 1 -- "$p" 2>/dev/null)" = "SCHEMA=$STATE_SCHEMA" ]; } || exit 6
    tmp=$(mktemp "$dir/.state.XXXXXX" 2>/dev/null) || exit 1
    arc=0
    _ST_F="$folder" LC_ALL=C awk -v schema="SCHEMA=$STATE_SCHEMA" "$prog" "$p" > "$tmp" 2>/dev/null || arc=$?
    case "$arc" in
      0) mv -f "$tmp" "$p" 2>/dev/null || { rm -f "$tmp"; exit 1; } ;;
      10|11) rm -f "$tmp"; exit "$arc" ;;
      12|13) rm -f "$tmp"; exit $((arc - 10)) ;;
      *) rm -f "$tmp"; exit 1 ;;
    esac
  )
}

# 작업 폴더 등록 — 처음 보는 폴더를 지금 작업(UNSET·SPEC=0·PENDING_GATE=0)으로 만들고 앞 지금 작업은 값 그대로 보관 줄로.
#   rc 0 새로 등록 · 10 이미 지금 작업(무변경) · 11 보관된 작업(무변경 — 자동 전환 없음) · 4 폴더 꼴 거부(절대 경로 아님·빈 값·
#   개행·CR — 잠금 전, 아무것도 만들지 않음) · 6 SCHEMA≠5(쓰지 않음) · 1 잠금·쓰기 실패.
#   새 파일 = SCHEMA=5 + (SCHEMA·MODE·SPEC·PENDING_GATE·TASK_PATH 를 뺀 나머지 줄 — DEBT·PARKED·모르는 키, 차례 그대로)
#     + (지금 TASK_PATH 가 절대 경로이고 세 값이 enum 안이면 PARKED=<SPEC> <MODE> <PENDING> <TASK_PATH>) + MODE=UNSET SPEC=0
#     PENDING_GATE=0 TASK_PATH=<폴더>. 경로 칸은 바이트 그대로 옮긴다(read 로 가르지 않는다 — 끝 공백·탭이 잘린다).
#   호출부는 state_ensure_valid 뒤에 부른다 — rc 6 은 그 사이에 파일이 바뀐 것이라 rc 1 과 같이 다룬다.
state_task_register() { # <state> <folder> → rc 0/10/11/4/6/1
  local folder="${2:-}"
  case "$folder" in /*) ;; *) return 4 ;; esac
  case "$folder" in *$'\n'*|*$'\r'*) return 4 ;; esac
  _state_task_rewrite "${1:-}" '
    BEGIN { f = ENVIRON["_ST_F"] }
    /^SCHEMA=/ { next }
    /^TASK_PATH=/    { if (!tps) { tp = substr($0, 11); tps = 1 }; next }
    /^MODE=/         { if (!ms) { m = substr($0, 6); ms = 1 }; next }
    /^SPEC=/         { if (!ss) { s = substr($0, 6); ss = 1 }; next }
    /^PENDING_GATE=/ { if (!ps) { pg = substr($0, 14); ps = 1 }; next }
    /^PARKED=/ { path = $0; if (sub(/^PARKED=[01] (UNSET|auto|lazy|review) [01] /, "", path) && path == f) parked = 1 }
    { keep[++k] = $0 }
    END {
      if (tps && tp == f) exit 10
      if (parked) exit 11
      print schema
      for (i = 1; i <= k; i++) print keep[i]
      if (tps && substr(tp, 1, 1) == "/" && m ~ /^(UNSET|auto|lazy|review)$/ && s ~ /^[01]$/ && pg ~ /^[01]$/)
        print "PARKED=" s " " m " " pg " " tp
      print "MODE=UNSET"; print "SPEC=0"; print "PENDING_GATE=0"; print "TASK_PATH=" f
    }' "$folder"
}

# 등록된 작업으로 돌아가기 — 대상의 보관 줄을 맨 위로 올리고 지금 작업은 값 그대로 보관 줄로(register 와 같은 조건).
#   rc 0 바꿈 · 10 이미 지금 작업 · 3 지금 작업의 PENDING_GATE=1(이해 게이트 대기 — 등록 안 된 대상이어도) · 2 등록 안 됨
#   · 6 SCHEMA≠5 · 1 잠금·쓰기 실패. 판정 차례 = SCHEMA → 10 → 3 → 2(set-state 의 등록 분기는 rc 2 에서만 가므로 게이트 대기 중엔
#   등록도 하지 않는다). **대상의 세 값은 그 보관 줄에서만 온다** — 인자로 값을 받지 않는다(합의를 만들지 않는다).
#   경로 칸은 바이트 그대로(read 로 가르지 않는다).
state_task_switch() { # <state> <folder> → rc 0/10/3/2/6/1
  _state_task_rewrite "${1:-}" '
    BEGIN { f = ENVIRON["_ST_F"] }
    /^SCHEMA=/ { next }
    /^TASK_PATH=/    { if (!tps) { tp = substr($0, 11); tps = 1 }; next }
    /^MODE=/         { if (!ms) { m = substr($0, 6); ms = 1 }; next }
    /^SPEC=/         { if (!ss) { s = substr($0, 6); ss = 1 }; next }
    /^PENDING_GATE=/ { if (!ps) { pg = substr($0, 14); ps = 1 }; next }
    /^PARKED=/ { path = $0
                 if (!found && sub(/^PARKED=[01] (UNSET|auto|lazy|review) [01] /, "", path) && path == f) {
                   found = 1; ts = substr($0, 8, 1); r = substr($0, 10); i = index(r, " ")
                   tm = substr(r, 1, i - 1); tpg = substr(r, i + 1, 1); next } }
    { keep[++k] = $0 }
    END {
      if (tps && tp == f) exit 10
      if (pg == "1") exit 13
      if (!found) exit 12
      print schema
      for (i = 1; i <= k; i++) print keep[i]
      if (tps && substr(tp, 1, 1) == "/" && m ~ /^(UNSET|auto|lazy|review)$/ && s ~ /^[01]$/ && pg ~ /^[01]$/)
        print "PARKED=" s " " m " " pg " " tp
      print "MODE=" tm; print "SPEC=" ts; print "PENDING_GATE=" tpg; print "TASK_PATH=" f
    }' "${2:-}"
}

# 끝난 작업 지우기 — 보관된 작업이면 그 보관 줄만 지우고(나머지 줄 차례 그대로), 지금 작업이면 TASK_PATH 줄을 지우고
#   MODE·SPEC·PENDING_GATE = UNSET/0/0(지금 작업 없음 — L1 막힘). DEBT·다른 보관 줄·모르는 키는 그대로. 폴더·문서는 건드리지 않는다.
#   rc 0 지움 · 2 등록 안 됨 · 3 대상의 PENDING_GATE=1(설명하지 않은 diff 를 둔 채 합의를 지우지 않는다) · 6 SCHEMA≠5 · 1 실패.
state_task_close() { # <state> <folder> → rc 0/2/3/6/1
  _state_task_rewrite "${1:-}" '
    BEGIN { f = ENVIRON["_ST_F"] }
    /^SCHEMA=/ { next }
    { line[++k] = $0 }
    /^TASK_PATH=/    { if (!tps) { tp = substr($0, 11); tps = 1 } }
    /^PENDING_GATE=/ { if (!ps) { pg = substr($0, 14); ps = 1 } }
    /^PARKED=/ { path = $0
                 if (!hit && sub(/^PARKED=[01] (UNSET|auto|lazy|review) [01] /, "", path) && path == f) {
                   hit = k; r = substr($0, 10); hpg = substr(r, index(r, " ") + 1, 1) } }
    END {
      if (tps && tp == f) {
        if (pg == "1") exit 13
        print schema
        for (i = 1; i <= k; i++) if (line[i] !~ /^(TASK_PATH|MODE|SPEC|PENDING_GATE)=/) print line[i]
        print "MODE=UNSET"; print "SPEC=0"; print "PENDING_GATE=0"
        exit 0
      }
      if (!hit) exit 12
      if (hpg == "1") exit 13
      print schema
      for (i = 1; i <= k; i++) if (i != hit) print line[i]
    }' "${2:-}"
}

# source=clear 리셋 — 지금 작업 MODE·SPEC·PENDING_GATE = UNSET/0/0, PARKED 줄 전부 삭제, DEBT·TASK_PATH·모르는 키 유지. 한 잠금 1회.
#   rc 0 · 6 SCHEMA≠5(쓰지 않음) · 1 잠금·쓰기 실패.
state_task_reset_all() { # <state> → rc 0/6/1
  _state_task_rewrite "${1:-}" '
    /^(SCHEMA|MODE|SPEC|PENDING_GATE|PARKED)=/ { next }
    { keep[++k] = $0 }
    END { print schema; for (i = 1; i <= k; i++) print keep[i]; print "MODE=UNSET"; print "SPEC=0"; print "PENDING_GATE=0" }'
}

# 보관한 작업 목록 — stdout 줄마다 `<SPEC> <MODE> <PENDING> <경로>`(보관 줄만, 파일 차례, 경로 바이트 그대로). 잠금 없이 읽는다
#   (state_get 과 같은 규약 — 쓰기가 원자 mv 라 반쯤 쓴 파일은 보이지 않는다). 호출부는 state_ensure_valid 뒤에 부른다.
state_task_list() { # <state>
  LC_ALL=C awk '/^PARKED=/ { print substr($0, 8) }' "${1:-}" 2>/dev/null
}

# 표시용 짧은 이름 — …/docs/plans/YYYY-MM-DD/<이름> 이면 `YYYY-MM-DD/<이름>`, 아니면 basename. 명령 인자로는 받지 않는다(전체 경로만).
state_task_label() { # <경로>
  local p="${1:-}" name parent date
  name="${p##*/}"; parent="${p%/*}"; date="${parent##*/}"
  case "${parent%/*}" in
    */docs/plans)
      case "$date" in
        [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) printf '%s/%s' "$date" "$name"; return 0 ;;
      esac ;;
  esac
  printf '%s' "$name"
}

# 작업 상태 꼬리표(재주입 [작업] 줄 · set-state tasks 공통) — SPEC=0 미합의 · SPEC=1·UNSET 모드 미선택 · lazy·PENDING=1 lazy·게이트 대기
#   · 그 밖은 MODE 그대로(auto 는 PENDING 과 무관하게 auto).
state_task_tag() { # <SPEC> <MODE> <PENDING>
  if [ "${1:-}" != "1" ]; then printf '미합의'
  elif [ "${2:-}" = "UNSET" ] || [ -z "${2:-}" ]; then printf '모드 미선택'
  elif [ "$2" = "lazy" ] && [ "${3:-}" = "1" ]; then printf 'lazy·게이트 대기'
  else printf '%s' "$2"; fi
}

# ── v4.5 압축 뒤 재독 · 고정 지시 (decision-archive-compact-reread §10) ─────────────────
# 사이드카(상태 디렉토리, 상태파일 SCHEMA·키와 별개): <sid>.compact = 압축 시각 한 줄(epoch) — session-mode-guard 가 씀.
#   <sid>.reread = 줄마다 `<epoch>\t<canonical 경로>` — reread-track 이 씀. 시각 비교는 수(awk) — 소수 초도 읽는다.

# 재독 대상(canonical) — spec · log · decisions 순. 존재 여부는 보지 않는다(판정은 state_reread_unread).
state_reread_targets() { # <task_path> → stdout 줄마다 경로
  local tp="${1:-}" f
  [ -n "$tp" ] || return 0
  for f in requirement-spec.md log.md decisions.md; do
    realpath -m -- "$tp/$f" 2>/dev/null || return 1
  done
}

# 미독 대상 — 압축 시각 이상으로 .reread 에 기록되지 않은 **존재하는** 대상 경로를 줄마다 출력.
#   출력 없음 + rc 0 = 미독 아님(.compact 없음 · TASK_PATH 없음 · 전부 읽음).
#   rc 1 = 판정 불가(.compact 가 정규 파일이 아님·숫자 아님·비었음, .reread 가 비정규·읽기 실패) — 이때 stdout 은
#   **확인할 사이드카 경로 한 줄**이다. 호출부는 새 차단을 걸지 않는다(I7 — reinject 는 판정 불가 알림만).
#   .reread 부재는 판정 불가가 아니라 "아무것도 읽지 않음". .reread 줄은 **첫 탭**에서만 시각·경로로 나눈다.
state_reread_unread() { # <state_dir> <sid> <task_path>
  local dir="${1:-}" sid="${2:-}" tp="${3:-}" c r cts targets f out
  [ -n "$sid" ] && [ -n "$tp" ] || return 0
  c="$dir/$sid.compact"; r="$dir/$sid.reread"
  if [ ! -e "$c" ] && [ ! -L "$c" ]; then return 0; fi
  { [ -f "$c" ] && [ ! -L "$c" ]; } || { printf '%s\n' "$c"; return 1; }
  cts=$(head -n 1 -- "$c" 2>/dev/null) || { printf '%s\n' "$c"; return 1; }
  printf '%s' "$cts" | grep -qE '^[0-9]+(\.[0-9]+)?$' || { printf '%s\n' "$c"; return 1; }
  targets=$(state_reread_targets "$tp") || { printf '%s\n' "$c"; return 1; }
  local -a exist=()
  while IFS= read -r f; do
    [ -n "$f" ] && [ -e "$f" ] && exist+=("$f")   # 존재하지 않는 대상은 읽은 것으로 본다
  done <<< "$targets"
  [ "${#exist[@]}" -gt 0 ] || return 0
  if [ ! -e "$r" ] && [ ! -L "$r" ]; then printf '%s\n' "${exist[@]}"; return 0; fi
  { [ -f "$r" ] && [ ! -L "$r" ] && [ -r "$r" ]; } || { printf '%s\n' "$r"; return 1; }
  # 대상 목록·압축 시각은 ENVIRON 으로(-v 는 역슬래시를 해석해 경로를 바꾼다). 같은 경로가 여러 줄이면 최댓값.
  #   awk 는 읽기 실패에도 END 를 돌리므로 출력은 성공했을 때만 내보낸다.
  out=$(_RR_T="$(printf '%s\n' "${exist[@]}")" _RR_C="$cts" awk '
    { i = index($0, "\t"); if (i < 2) next
      ts = substr($0, 1, i - 1); p = substr($0, i + 1)
      if (ts !~ /^[0-9]+(\.[0-9]+)?$/) next
      if (!(p in t) || ts + 0 > t[p] + 0) t[p] = ts }
    END { c = ENVIRON["_RR_C"] + 0; n = split(ENVIRON["_RR_T"], order, "\n")
          for (i = 1; i <= n; i++) { p = order[i]; if (p != "" && (!(p in t) || t[p] + 0 < c)) print p } }
  ' "$r" 2>/dev/null) || { printf '%s\n' "$r"; return 1; }
  [ -z "$out" ] || printf '%s\n' "$out"
}

# 고정 지시 — $HOME/.claude/standing-instructions.md 의 유효 줄(# 시작·빈 줄 제외)을 줄마다 `[고정 지시] ` 접두로 출력.
#   본문(접두 제외, 줄바꿈 포함) 1,500자 초과 시 1,500자에서 자르고 마지막 줄 끝에 `…(잘림)`. 글자 수는 jq(코드포인트)
#   로 센다 — 훅 로케일이 C 여도 한글을 바이트로 세지 않게. 파일은 앞 64KB 까지만 읽는다.
#   파일 없음·유효 줄 없음 = 출력 없음(종전과 바이트 동일). 심링크·비정규·읽기 불가 = 주입 안 함 + stderr 경고 1줄.
state_standing_print() {
  local f="${HOME:-}/.claude/standing-instructions.md"
  [ -n "${HOME:-}" ] || return 0
  if [ ! -e "$f" ] && [ ! -L "$f" ]; then return 0; fi
  if [ -L "$f" ] || [ ! -f "$f" ] || [ ! -r "$f" ]; then
    echo "[고정 지시] 경고: $f 가 심링크·정규 파일 아님·읽기 불가 — 주입하지 않습니다." >&2
    return 0
  fi
  head -c 65536 -- "$f" 2>/dev/null | jq -Rrs '
    [ split("\n")[] | sub("\r$"; "") | select(test("^\\s*$") | not) | select(startswith("#") | not) ]
    | if length == 0 then empty else
        join("\n") | (if length > 1500 then .[0:1500] + "…(잘림)" else . end)
        | split("\n")[] | "[고정 지시] " + .
      end
  ' 2>/dev/null || true
}

# ── v4.10 요구 대조 (close-out-requirement-check — 표의 꼴 정본 = templates/log.md "요구 대조" 절) ─────────
# 표지 줄 다음의 첫 표 하나만 읽는다. log.md 는 **끝까지** 읽는다(줄 · 크기 상한 없음 — 절단이 이 방어선을 낳은 사고의 원인).
#   줄마다 앞뒤 공백(줄 끝 \r 포함)을 무시하고 본다: 표지 줄 · 머리 줄은 글자 그대로, 표지와 머리 줄 사이 빈 줄은 건너뛴다,
#   표의 줄 = `|` 로 시작하는 줄(들여씀 무관) — 빈 줄 · `|` 없는 줄에서 표가 끝난다(`|` 를 담았는데 `|` 로 시작하지 않으면
#   판정 불가). 구분 줄은 칸마다 `-` 하나 이상(`:` 정렬 표기 허용). 칸은 다섯, 칸 안의 `\|` 는 경계가 아니다.
#   상태 ∈ {열림, 닫음}(칸의 앞뒤 공백만 무시). 빈 칸 = 비었거나 공백뿐이거나 `-` · `—` · `?` 하나뿐.
#   stdout(rc 0): `VIOLATION\t<task>\t<행>`(닫음 + 넷째 칸 빈 칸, 파일 차례) 다음 `OPEN\t<task>\t<빈 칸 수>\t<그 task 의 줄 수>`
#     (열림 빈 칸이 있는 task 만, 처음 나온 차례).
#   표지 줄 = 줄 전체(앞뒤 공백 · 탭 · \r 무시)가 표지인 줄 — 문장 안 인용(백틱 · `>`)은 표지가 아니다. 코드 펜스는 세지 않는다
#   (펜스 짝 세기가 검사를 조용히 끄는 길을 냈다). 표지 줄이 둘 이상이면 판정 불가 — 그래서 꼴이 틀려도 파일 끝까지 센다.
#   rc 1 = 판정 불가(심링크 · 비정규 · 읽기 불가 · 표지 줄 둘 이상 · 꼴 틀림 · 표지 뒤에 표 없음) — stdout = 까닭 한 줄
#     (행 번호가 있으면 함께 — 표지 줄 둘 이상이면 첫째 · 둘째 표지 줄의 행). 표지 줄 둘 이상이 꼴 틀림보다 앞선다.
#   rc 2 = 표지 없음 · 파일 없음(검사 대상 아님) — 출력 없음.
#   awk 는 바이트로 비교한다 — 로캘(C 포함)과 mawk · gawk 에 관계없이 같은 결과.
REQCHECK_MARKER='<!-- req-check:v1 -->'
REQCHECK_HEADER='| task | 원문 위치 | 요구 | 만든 곳 / 넘긴 곳 | 상태 |'
state_reqcheck_scan() { # <log.md> → rc 0 / 1 / 2
  local f="${1:-}" out rc=0
  [ -n "$f" ] || return 2
  if [ ! -e "$f" ] && [ ! -L "$f" ]; then return 2; fi
  { [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ]; } \
    || { printf '%s\n' "log.md 를 읽을 수 없음(심링크 · 정규 파일 아님 · 권한): $f"; return 1; }
  # awk 종료 코드: 0 판정함 · 1 판정 불가(까닭 출력) · 3 표지 없음 · 그 밖 = 읽기 실패(판정 불가).
  out=$(_RQ_M="$REQCHECK_MARKER" _RQ_H="$REQCHECK_HEADER" awk '
    function trim(s) { sub(/^[ \t\r]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
    function blank(s) { s = trim(s); return (s == "" || s == "-" || s == "—" || s == "?") }
    function die(m)  { if (!bad) why = m " (" NR "행)"; bad = 1; st = 4 }   # exit 하지 않는다 — 뒤의 표지 줄도 센다(부른 곳은 바로 next)
    { line = trim($0); if (line == ENVIRON["_RQ_M"] && ++marks <= 2) mark_nr[marks] = NR }
    st == 0 { if (line == ENVIRON["_RQ_M"]) st = 1; next }
    st == 1 { if (line == "") next
              if (line != ENVIRON["_RQ_H"]) { die("요구 대조 표의 머리 줄이 꼴과 다름"); next }; st = 2; next }
    st == 2 { if (trim($0) !~ /^\|[ :]*-[ :-]*\|[ :]*-[ :-]*\|[ :]*-[ :-]*\|[ :]*-[ :-]*\|[ :]*-[ :-]*\|$/) { die("요구 대조 표의 구분 줄이 꼴과 다름"); next }; st = 3; next }
    st == 3 { line = trim($0)
              if (substr(line, 1, 1) != "|") {                 # 빈 줄 · | 없는 글에서 표가 끝난다
                if (index(line, "|")) { die("요구 대조 표의 줄이 | 로 시작하지 않음"); next }
                st = 4; next }
              gsub(/\\\|/, "\001", line)                     # 칸 안의 \| 는 경계가 아니다
              if (length(line) < 2 || substr(line, length(line)) != "|") { die("요구 대조 표의 줄이 | 로 끝나지 않음"); next }
              n = split(substr(line, 2, length(line) - 2), c, "|")
              if (n != 5) { die("요구 대조 표의 칸 수가 5가 아님: " n); next }
              t = trim(c[1]); s = trim(c[5])
              if (t == "") { die("요구 대조 표의 task 칸이 빔"); next }
              if (s != "열림" && s != "닫음") { die("요구 대조 표의 상태가 열림 · 닫음이 아님: " s); next }
              if (!(t in total)) order[++k] = t
              total[t]++
              if (blank(c[4])) { if (s == "닫음") viol[++v] = t "\t" NR; else open_n[t]++ }
              next }
    END { if (marks >= 2) { print "요구 대조 표지 줄이 둘 이상 — log 에 하나만 둔다 (" mark_nr[1] "행 · " mark_nr[2] "행)"; exit 1 }
          if (bad) { print why; exit 1 }
          if (st == 0) exit 3
          if (st < 3) { print "요구 대조 표지 뒤에 표가 없음"; exit 1 }
          for (i = 1; i <= v; i++) print "VIOLATION\t" viol[i]
          for (i = 1; i <= k; i++) if (open_n[order[i]] > 0) print "OPEN\t" order[i] "\t" open_n[order[i]] "\t" total[order[i]] }
  ' "$f" 2>/dev/null) || rc=$?
  case "$rc" in
    0) [ -z "$out" ] || printf '%s\n' "$out"; return 0 ;;
    1) printf '%s\n' "${out:-요구 대조 표 판정 불가: $f}"; return 1 ;;
    3) return 2 ;;
    *) printf '%s\n' "log.md 읽기 실패(awk rc $rc): $f"; return 1 ;;
  esac
}

# 요구 대조가 읽을 log.md 목록 — TASK_PATH 먼저, 그다음 사이드카 <sid>.req-check-paths 의 줄(작업 폴더 하나씩)의 차례대로.
#   stdout(rc 0): 줄마다 `<작업 폴더>/log.md`. 같은 폴더(글자 그대로 같은 줄)는 처음 것만 · 빈 줄은 건너뛴다 · 끝 개행 없는
#   마지막 줄도 읽는다. task_path 가 비고 사이드카가 없으면 출력 없음. 폴더 · log 가 있는지는 보지 않는다(판정은 scan — rc 2).
#   rc 1 = 사이드카 판정 불가(심링크 · 정규 파일 아님 · 읽기 불가 · 절대 경로가 아닌 줄 — 손상을 조용히 건너뛰지 않는다)
#     — stdout = 사이드카 경로 한 줄. 호출부는 판정 불가로 다루되 TASK_PATH 의 log 는 따로 읽는다.
#   사이드카에 쓰는 쪽은 task-mode-guard(메인이 Write 로 만든 작업 폴더). 경로는 ENVIRON 으로(-v 는 역슬래시를 해석한다).
state_reqcheck_paths() { # <state_dir> <sid> <task_path> → rc 0 / 1
  local dir="${1:-}" sid="${2:-}" tp="${3:-}" sidecar out
  sidecar="$dir/$sid.req-check-paths"
  if [ -z "$sid" ] || { [ ! -e "$sidecar" ] && [ ! -L "$sidecar" ]; }; then
    [ -z "$tp" ] || printf '%s/log.md\n' "$tp"
    return 0
  fi
  { [ -f "$sidecar" ] && [ ! -L "$sidecar" ] && [ -r "$sidecar" ]; } || { printf '%s\n' "$sidecar"; return 1; }
  # awk 는 main 의 exit 뒤에도 END 를 돈다 — 손상이면 END 에서 1. 출력은 성공했을 때만 내보낸다.
  out=$(_RP_T="$tp" awk '
    BEGIN { tp = ENVIRON["_RP_T"]; if (tp != "") { seen[tp] = 1; print tp "/log.md" } }
    $0 == "" { next }
    substr($0, 1, 1) != "/" { bad = 1; exit }
    !($0 in seen) { seen[$0] = 1; print $0 "/log.md" }
    END { if (bad) exit 1 }
  ' "$sidecar" 2>/dev/null) || { printf '%s\n' "$sidecar"; return 1; }
  [ -z "$out" ] || printf '%s\n' "$out"
}

# 위 사이드카에 쓰는 쪽(task-mode-guard — 메인이 Write 로 쓴 작업 폴더) — 이름 · 줄의 꼴(절대 경로 폴더 한 줄)을 읽는 쪽과 여기서 맞춘다.
#   이미 있는 줄(글자 그대로)이면 무변경. 잠금 · 임시 파일 → mv · 심링크 · 비정규 거부 = gate-guard worker_notice 사이드카 관례
#   (잠금 파일은 없을 때만 배타 생성 · 읽기 전용으로 연다). 끝 개행 없는 기존 파일에는 개행을 먼저 보탠다(두 줄이 붙지 않게).
#   rc 0 = 더함 또는 이미 있음 · 1 = 잠금 실패 · 2 = 사이드카 판정 불가(심링크 · 비정규 · 읽기 불가) 또는 준비 실패 · 3 = 확정(mv) 실패
#      · 4 = 줄이 될 수 없는 폴더(빈 값 · 상대 경로 · 개행 포함) 또는 빈 sid · 5 = 상태 디렉토리 확보 실패(STATE_ENSURE_REASON).
#   출력 없음(경고는 호출부). `||` 문맥에서 불린다(set -e 무시) — 단계마다 실패를 명시 검사한다.
state_reqcheck_remember() { # <state_dir> <sid> <작업 폴더> → rc 0~5
  local dir="${1:-}" sid="${2:-}" folder="${3:-}" sidecar directory_rc=0
  case "$folder" in /*) ;; *) return 4 ;; esac
  case "$folder" in *$'\n'*) return 4 ;; esac
  [ -n "$sid" ] || return 4
  sidecar="$dir/$sid.req-check-paths"
  state_ensure_dir "$dir" || directory_rc=$?
  case "$directory_rc" in 0|3) ;; *) return 5 ;; esac
  (
    lock="$sidecar.lock"
    if [ ! -e "$lock" ] && [ ! -L "$lock" ]; then ( set -C; : > "$lock" ) 2>/dev/null || true; fi
    { [ -f "$lock" ] && [ ! -L "$lock" ]; } || exit 1
    exec 9<"$lock" || exit 1
    { [ -f "$lock" ] && [ ! -L "$lock" ]; } || exit 1
    if [ -e /proc/self/fd/9 ]; then [ "$lock" -ef /proc/self/fd/9 ] || exit 1; fi
    flock -x -w 2 9 || exit 1
    if [ -e "$sidecar" ] || [ -L "$sidecar" ]; then
      { [ -f "$sidecar" ] && [ ! -L "$sidecar" ] && [ -r "$sidecar" ]; } || exit 2   # 그 너머로 읽거나 쓰지 않는다
      seen_rc=0; grep -qxF -- "$folder" "$sidecar" || seen_rc=$?
      [ "$seen_rc" = 0 ] && exit 0
      [ "$seen_rc" = 1 ] || exit 2                    # rc 2 = 읽기 실패("없음"으로 보지 않는다)
    fi
    temporary_file=$(mktemp "$dir/.req-check-paths.XXXXXX") || exit 2
    if [ -e "$sidecar" ]; then
      cat -- "$sidecar" > "$temporary_file" || { rm -f -- "$temporary_file"; exit 2; }
      if [ -s "$sidecar" ]; then
        last_byte=$(tail -c 1 -- "$sidecar") || { rm -f -- "$temporary_file"; exit 2; }
        if [ -n "$last_byte" ]; then printf '\n' >> "$temporary_file" || { rm -f -- "$temporary_file"; exit 2; }; fi
      fi
    fi
    printf '%s\n' "$folder" >> "$temporary_file" || { rm -f -- "$temporary_file"; exit 2; }
    mv -fT -- "$temporary_file" "$sidecar" || { rm -f -- "$temporary_file"; exit 3; }
  ) 2>/dev/null
}

# 요구 대조의 찾은 것 — gate-guard(차단) · reinject-mode(알림)가 함께 쓴다. 읽을 log 마다 파서를 **한 번만** 부른다
#   (매 L1 쓰기 · 매 턴 도는 길 — 폴더가 여럿이고 log 가 커도 파일을 두 번 읽지 않는다).
#   stdout(늘 rc 0 — 판정 불가도 줄로 낸다): 탭으로 가른 줄. 찾은 것이 없으면(표지 없음 · 위반도 열린 빈 칸도 없음) 출력 없음.
#     `VIOLATION\t<log>\t<task>\t<행>` · `OPEN\t<log>\t<task>\t<빈 칸 수>\t<줄 수>` · `UNDECIDABLE\t<log 또는 사이드카>\t<까닭>`
#   사이드카 판정 불가(paths rc 1)면 그 줄을 내고 TASK_PATH 의 log 는 그대로 읽는다(사이드카 손상이 TASK_PATH 위반을 가리지 않게).
#   파서 rc 2(표지 없음 · 파일 없음 — 사라진 폴더 포함)는 건너뛴다.
state_reqcheck_findings() { # <state_dir> <sid> <task_path>
  local paths paths_rc=0 log_file out scan_rc line
  paths=$(state_reqcheck_paths "${1:-}" "${2:-}" "${3:-}") || paths_rc=$?
  if [ "$paths_rc" != 0 ]; then
    printf 'UNDECIDABLE\t%s\t%s\n' "$paths" "요구 대조 사이드카를 읽을 수 없음(심링크 · 정규 파일 아님 · 권한 · 절대 경로가 아닌 줄)"
    paths=""; [ -z "${3:-}" ] || paths="$3/log.md"
  fi
  while IFS= read -r log_file; do
    [ -n "$log_file" ] || continue
    scan_rc=0; out=$(state_reqcheck_scan "$log_file") || scan_rc=$?
    case "$scan_rc" in
      0) while IFS= read -r line; do   # `<종류>\t<나머지>` → 종류 뒤에 log 경로를 끼운다
           [ -z "$line" ] || printf '%s\t%s\t%s\n' "${line%%$'\t'*}" "$log_file" "${line#*$'\t'}"
         done <<< "$out" ;;
      1) printf 'UNDECIDABLE\t%s\t%s\n' "$log_file" "$out" ;;
    esac
  done <<< "$paths"
  return 0
}

# ── review 방식 — task 를 닫을 때마다 함께 읽기 (설계 docs/plans/2026-12-19/review-with-user/design.md 2.2 · 3.8절) ──────────
# 통과 기록 = 상태 파일의 `REVIEWED=<지문> <작업 폴더>` 줄(모르는 키라 등록 · 전환 · 지우기 · clear · state_set 이 그대로 남긴다 —
#   격리 때만 사라진다). 쓰는 길은 state_review_pass(set-state review-pass) 하나. 대기는 상태에 두지 않고 판정할 때마다 표에서 다시 센다.
#   요구 대조 파서(state_reqcheck_scan)와 표 형식은 바꾸지 않는다 — 꼴 검사는 파서에 맡기고 같은 파일을 다시 읽어 줄만 뽑는다.

# 요구 대조 표의 줄 — rc 0: stdout 줄마다 `<task>\t<상태>\t<원문 위치>\t<요구>\t<만든 곳>`(표 차례).
#   칸 다루기(지문 재료의 유일한 규칙): ① 줄 앞뒤 공백 · 탭 · CR 을 뗀다 ② 뗀 줄에 제어 바이트(0x01–0x08 · 0x0B–0x1F · 0x7F —
#   줄 가운데 CR 포함)가 있으면 rc 1 ③ `\|` 를 0x01 로 바꿔 `|` 로 다섯 칸을 가르고 칸마다 앞뒤 공백 · 탭 · CR 을 뗀 뒤 0x01 을
#   `\|` 두 글자로 되돌린다(그 밖은 바이트 그대로) ④ task · 원문 위치 · 요구 · 만든 곳 칸 안에 탭이 남으면 rc 1(바꾸지 않는다).
#   rc 1 = 판정 불가(stdout 까닭 한 줄 — 파서의 까닭 그대로 · 칸 검사 까닭 · 줄 뽑기 실패 · 파일 어디든 NUL 바이트 — 표지 없음보다 앞선다)
#   · rc 2 = 표지 없음(파일은 있다)
#   · rc 3 = log 파일 없음(파서를 부르기 전에 본다 — 심링크는 "있음"으로 보고 파서가 rc 1).
#   두 읽기 사이에 파일이 바뀌어 표를 못 찾거나 줄 수가 파서와 어긋나면 rc 1. 줄은 성공했을 때만 낸다.
state_review_rows() { # <log.md> → rc 0/1/2/3
  local f="${1:-}" scan scan_rc=0 nul out arc=0 line rest total got
  [ -n "$f" ] || { printf '%s\n' "log 경로가 비었음"; return 1; }
  if [ ! -e "$f" ] && [ ! -L "$f" ]; then return 3; fi
  scan=$(state_reqcheck_scan "$f") || scan_rc=$?
  case "$scan_rc" in
    0|2) ;;
    1) printf '%s\n' "${scan:-요구 대조 표 판정 불가: $f}"; return 1 ;;
    *) printf '%s\n' "요구 대조 표 판정 불가(파서 rc $scan_rc): $f"; return 1 ;;
  esac
  # NUL 바이트 — macOS awk 는 NUL 에서 줄을 잘라 뒤 글자를 조용히 버린다(파서 · 아래 awk 모두). 파서가 정규 파일임을 본 뒤
  #   파일 전체를 센다. 하나라도 있거나 세기가 실패하면 판정 불가.
  nul=$(set -o pipefail; LC_ALL=C tr -cd '\000' < "$f" 2>/dev/null | wc -c) || nul=""
  nul="${nul//[[:space:]]/}"
  case "$nul" in
    0) ;;
    ''|*[!0-9]*) printf '%s\n' "log.md NUL 검사 실패(읽기): $f"; return 1 ;;
    *) printf '%s\n' "log.md 에 NUL 바이트 ${nul}개 — awk 가 NUL 뒤를 버려 표를 끝까지 읽을 수 없음: $f"; return 1 ;;
  esac
  [ "$scan_rc" = 0 ] || return 2
  # awk: 표지 줄 = 줄 전체(앞뒤 공백 · 탭 · CR 무시)가 표지인 줄 · 표지와 머리 줄 사이 빈 줄 건너뛰기 · 머리 줄 · 구분 줄 다음
  #   `|` 로 시작하는 줄까지가 표 — 파서와 같은 규칙. 표지 줄은 파일 끝까지 센다(하나가 아니면 그 사이 바뀐 것).
  out=$(_RQ_M="$REQCHECK_MARKER" _RQ_H="$REQCHECK_HEADER" LC_ALL=C awk '
    function trim(s) { sub(/^[ \t\r]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
    function unesc(s,   o, i) { o = ""; while ((i = index(s, "\001")) > 0) { o = o substr(s, 1, i - 1) "\\|"; s = substr(s, i + 1) }; return o s }
    function die(m) { if (!bad) why = m; bad = 1 }
    { line = trim($0); if (line == ENVIRON["_RQ_M"]) marks++ }
    bad { next }
    st == 0 { if (line == ENVIRON["_RQ_M"]) st = 1; next }
    st == 1 { if (line == "") next
              if (line != ENVIRON["_RQ_H"]) { die("줄 뽑기 실패 — 머리 줄이 다름 (" NR "행)"); next }; st = 2; next }
    st == 2 { if (substr(line, 1, 1) != "|") { die("줄 뽑기 실패 — 구분 줄이 다름 (" NR "행)"); next }; st = 3; next }
    st == 3 { if (substr(line, 1, 1) != "|") { st = 4; next }
              if (line ~ /[\001-\010\013-\037\177]/) { die("요구 대조 표의 칸에 탭 · 제어 문자 (" NR "행) — review 방식은 칸 글자로 지문을 만든다"); next }
              gsub(/\\\|/, "\001", line)
              if (length(line) < 2 || substr(line, length(line)) != "|") { die("줄 뽑기 실패 — 줄이 | 로 끝나지 않음 (" NR "행)"); next }
              n = split(substr(line, 2, length(line) - 2), c, "|")
              if (n != 5) { die("줄 뽑기 실패 — 칸 수가 5가 아님 (" NR "행)"); next }
              for (i = 1; i <= 5; i++) c[i] = trim(c[i])
              for (i = 1; i <= 4; i++) if (index(c[i], "\t")) { die("요구 대조 표의 칸에 탭 · 제어 문자 (" NR "행) — review 방식은 칸 글자로 지문을 만든다"); next }
              if (c[1] == "" || (c[5] != "열림" && c[5] != "닫음")) { die("줄 뽑기 실패 — task · 상태 칸 (" NR "행)"); next }
              row[++k] = unesc(c[1]) "\t" c[5] "\t" unesc(c[2]) "\t" unesc(c[3]) "\t" unesc(c[4])
              next }
    END { if (bad) { print why; exit 1 }
          if (marks != 1 || st < 3) { print "줄 뽑기 실패 — 표지 · 표를 다시 찾지 못함(읽는 사이 log 가 바뀜)"; exit 1 }
          for (i = 1; i <= k; i++) print row[i] }
  ' "$f" 2>/dev/null) || arc=$?
  if [ "$arc" != 0 ]; then
    case "$out" in ''|*$'\t'*) out="줄 뽑기 실패(awk rc $arc): $f" ;; esac
    printf '%s\n' "${out%%$'\n'*}"; return 1
  fi
  # 파서가 센 task 별 줄 수(OPEN 줄의 넷째 값)와 뽑은 줄 수가 같은지 — 파서의 task 는 `\|` 를 0x01 로 둔 글자다.
  while IFS= read -r line; do
    case "$line" in OPEN$'\t'*) ;; *) continue ;; esac
    rest="${line#OPEN$'\t'}"; total="${rest##*$'\t'}"; rest="${rest%$'\t'*}"; rest="${rest%$'\t'*}"
    got=$(printf '%s\n' "$out" | _RV_T="$rest" LC_ALL=C awk -F '\t' '{ t = $1; gsub(/\\\|/, "\001", t); if ((t "") == (ENVIRON["_RV_T"] "")) n++ } END { print n + 0 }') || got=""
    [ "$got" = "$total" ] || { printf '%s\n' "줄 뽑기 실패 — 파서와 줄 수가 어긋남(읽는 사이 log 가 바뀜): $f"; return 1; }
  done <<< "$scan"
  [ -z "$out" ] || printf '%s\n' "$out"
  return 0
}

# 지문 — 재료 바이트 = <task> "\n" 다음 그 task 의 줄마다(표 차례) <원문 위치> "\t" <요구> "\t" <만든 곳> "\n".
#   둘째 인자 = 그 줄들(줄마다 `<원문 위치>\t<요구>\t<만든 곳>` — 끝 개행은 있어도 없어도 같다). stdout `<CRC>-<바이트 수>`(POSIX cksum).
#   실패 = rc 1(출력 없음). 골든: 설계 2.4절 표의 T01 → 2725721981-110.
state_review_fingerprint() { # <task> <재료 줄들> → rc 0/1
  local task="${1:-}" m="${2:-}" ck crc bytes
  [ -n "$task" ] && [ -n "$m" ] || return 1
  while [ "${m%$'\n'}" != "$m" ]; do m="${m%$'\n'}"; done
  ck=$(printf '%s\n%s\n' "$task" "$m" | LC_ALL=C cksum 2>/dev/null) || return 1
  read -r crc bytes _ <<< "$ck" || true
  case "$crc" in ''|*[!0-9]*) return 1 ;; esac
  case "$bytes" in ''|*[!0-9]*) return 1 ;; esac
  printf '%s-%s\n' "$crc" "$bytes"
}

# 함께 읽기 판정 — <작업 폴더>/log.md 를 state_review_rows 로 읽어 줄이 모두 닫음인 task 마다 지문을 만들고, 상태 파일에
#   `REVIEWED=<지문> <작업 폴더>` 줄이 글자 그대로(grep -qxF) 없으면 그 task 는 대기. 잠금 없이 읽는다(state_get 과 같은 규약).
#   rc(차례대로 — 처음 걸린 것): 1 판정 불가(stdout 까닭 한 줄 — 폴더가 빈 값 · 상태 파일 읽기 실패 포함) · 3 log 파일 없음
#   (stdout log 경로) · 2 표지 없음 · 4 대기(stdout 대기 task 줄마다, 처음 나온 차례) · 5 열림 줄 없음(대기 없음 — 줄이 없는 표
#   포함) · 0 통과(대기 없음 · 열림 줄 하나 이상). rc 0 · 2 · 5 는 stdout 없음. 부르는 쪽은 rc 로만 가르고 예상 밖 rc 는 판정 불가로 다룬다.
state_review_waiting() { # <state> <작업 폴더> → rc 0/1/2/3/4/5
  local st="${1:-}" dir="${2:-}" f rows rrc=0 summary opens closed task mat fp grc waiting=""
  [ -n "$dir" ] || { printf '%s\n' "지금 작업 없음(TASK_PATH 빈 값)"; return 1; }
  f="$dir/log.md"
  rows=$(state_review_rows "$f") || rrc=$?
  case "$rrc" in
    0) ;;
    1) printf '%s\n' "${rows:-요구 대조 표 판정 불가: $f}"; return 1 ;;
    2) return 2 ;;
    3) printf '%s\n' "$f"; return 3 ;;
    *) printf '%s\n' "요구 대조 표 판정 불가(rc $rrc): $f"; return 1 ;;
  esac
  # 첫 줄 = 열림 줄 수, 다음 줄부터 = 줄이 모두 닫음인 task(처음 나온 차례). 닫음과 열림이 섞인 task 는 끝나지 않은 것.
  summary=$(printf '%s\n' "$rows" | LC_ALL=C awk -F '\t' '
    $0 == "" { next }
    !($1 in seen) { seen[$1] = 1; order[++k] = $1 }
    $2 == "열림" { open[$1] = 1; opens++ }
    END { print opens + 0; for (i = 1; i <= k; i++) if (!(order[i] in open)) print order[i] }') \
    || { printf '%s\n' "줄 세기 실패: $f"; return 1; }
  opens="${summary%%$'\n'*}"
  case "$opens" in ''|*[!0-9]*) printf '%s\n' "줄 세기 실패: $f"; return 1 ;; esac
  closed=""; case "$summary" in *$'\n'*) closed="${summary#*$'\n'}" ;; esac   # 둘째 줄부터(외부 명령 없이 — 실패가 "대기 없음"으로 새지 않게)
  while IFS= read -r task; do
    [ -n "$task" ] || continue
    mat=$(printf '%s\n' "$rows" | _RV_T="$task" LC_ALL=C awk -F '\t' '($1 "") == (ENVIRON["_RV_T"] "") { print $3 "\t" $4 "\t" $5 }') \
      || { printf '%s\n' "줄 뽑기 실패: $task"; return 1; }
    fp=$(state_review_fingerprint "$task" "$mat") || { printf '%s\n' "지문 계산 실패: $task"; return 1; }
    grc=0; grep -qxF -- "REVIEWED=$fp $dir" "$st" 2>/dev/null || grc=$?
    case "$grc" in
      0) ;;
      1) waiting+="$task"$'\n' ;;
      *) printf '%s\n' "상태 파일을 읽을 수 없음: $st"; return 1 ;;
    esac
  done <<< "$closed"
  if [ -n "$waiting" ]; then printf '%s' "$waiting"; return 4; fi
  [ "$opens" -gt 0 ] || return 5
  return 0
}

# 통과 기록 — _state_task_rewrite 위에서: TASK_PATH 줄 ≠ 작업 폴더 → rc 2(무변경) · 같은 REVIEWED 줄이 있음 → rc 10(무변경)
#   · 그 밖 → 모든 줄 그대로 + 끝에 `REVIEWED=<지문> <작업 폴더>`(rc 0). rc 6 SCHEMA≠5 · rc 1 실패.
#   지문 · 폴더가 비었거나 개행 · CR 이 들면(지문은 공백도) 잠금 전에 rc 4. 지문과 폴더는 _ST_F 하나에 `<지문> <폴더>` 로 넘긴다.
state_review_pass() { # <state> <작업 폴더> <지문> → rc 0/2/10/4/6/1
  local folder="${2:-}" fp="${3:-}"
  [ -n "$folder" ] && [ -n "$fp" ] || return 4
  case "$folder$fp" in *$'\n'*|*$'\r'*) return 4 ;; esac
  case "$fp" in *[[:space:]]*) return 4 ;; esac
  _state_task_rewrite "${1:-}" '
    BEGIN { f = ENVIRON["_ST_F"]; i = index(f, " "); dir = substr(f, i + 1); want = "REVIEWED=" substr(f, 1, i - 1) " " dir }
    /^TASK_PATH=/ { if (!tps) { tp = substr($0, 11); tps = 1 } }
    $0 == want { have = 1 }
    { line[++k] = $0 }
    END {
      if (!tps || tp != dir) exit 12
      if (have) exit 10
      for (i = 1; i <= k; i++) print line[i]
      print want
    }' "$fp $folder"
}

# ── v4.15 테스트 목록 칸 (test-first-and-count — 칸의 꼴 정본 = templates/requirement-spec.md ② "불변식 → 지키는 테스트") ──
# 명세 ②의 목록 칸이 찼는지만 본다(무엇을 적었는지는 보지 않는다). 읽는 방식은 위 요구 대조(state_reqcheck_scan)와 같다 —
#   명세를 끝까지 읽고, 줄마다 앞뒤 공백(줄 끝 \r 포함)을 무시하고, awk 는 글자열을 그대로 견주며(`==` — 요구 대조 파서처럼 LC_ALL=C 는 주지 않는다), 표지 줄 = 줄 전체가 표지인 줄
#   (문장 안 인용은 표지가 아니다 · 코드 펜스는 세지 않는다 · 표지 줄이 둘 이상이면 판정 불가 — 그래서 파일 끝까지 센다).
#   다른 점: 구역 = 표지 다음 줄부터 처음으로 `## `(샵 둘 + 공백 — `### ` 는 끝이 아니다)로 시작하는 줄 앞까지(없으면 파일 끝).
#   구역 안의 **첫 표** 하나만 읽는다 — 표지와 머리 줄 사이에 글이 있어도 된다. 표의 줄 = `|` 로 시작하는 줄 — 빈 줄 · `|` 없는
#   줄에서 표가 끝난다(`|` 를 담았는데 `|` 로 시작하지 않으면 판정 불가). 구분 줄은 칸마다 `-` 하나 이상(`:` 허용). 칸은 셋,
#   칸 안의 `\|` 는 경계가 아니다. 찬 칸 = 요구 대조의 빈 칸이 아닌 칸(앞뒤 공백을 떼고 비지 않았고 `-` · `—` · `?` 하나뿐이 아님).
#   해당 없음 줄 = 앞뒤 공백과 앞의 불릿(`- ` · `* `)을 뗀 줄이 `해당 없음` 으로 시작하는 줄(표의 줄은 아니다). 그 뒤가
#   공백 · 줄표(`—` · `–` · `-`) · 공백 · 비지 않은 이유이면 "이유 있는" 줄, 아니면 "이유 없는" 줄이다.
#   판정 차례: 표지 줄 둘 이상(판정 불가) → 표지 없음(보지 않음) → 이유 있는 해당 없음 줄(찼다 — 표는 보지 않는다) →
#     이유 없는 해당 없음 줄(비었다) → 표의 꼴 틀림 · 구역에 표 없음(판정 불가) → 일부 칸만 찬 줄 · 찬 줄 없음(비었다) → 찼다.
#   rc 0 = 찼다(출력 없음) · rc 1 = 판정 불가(심링크 · 비정규 · 읽기 불가 · 표지 줄 둘 이상 · 꼴 틀림 · 구역에 표 없음) —
#     stdout = 까닭 한 줄(행 번호가 있으면 함께) · rc 2 = 표지 없음 · 파일 없음(보지 않음) — 출력 없음 ·
#     rc 3 = 비었다(찬 줄 없음 · 일부 칸만 찬 줄 · 이유 없는 해당 없음 줄) — stdout = 까닭 한 줄과 행 번호.
#   머리 줄이 까닭인 판정 불가는 까닭에 `머리 줄` 낱말을 담는다(gate-guard 가 그때 기대 머리 줄을 덧붙인다).
TESTLIST_MARKER='<!-- test-list:v1 -->'
TESTLIST_HEADER='| 불변식 | 지키는 테스트(이름 = 규칙 문장) | 층 |'
state_testlist_scan() { # <requirement-spec.md> → rc 0 / 1 / 2 / 3
  local f="${1:-}" out rc=0
  [ -n "$f" ] || return 2
  if [ ! -e "$f" ] && [ ! -L "$f" ]; then return 2; fi
  { [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ]; } \
    || { printf '%s\n' "명세를 읽을 수 없음(심링크 · 정규 파일 아님 · 권한): $f"; return 1; }
  # awk 종료 코드: 0 찼다 · 1 판정 불가(까닭 출력) · 3 표지 없음 · 4 비었다(까닭 출력) · 그 밖 = 읽기 실패(판정 불가).
  out=$(_TL_M="$TESTLIST_MARKER" _TL_H="$TESTLIST_HEADER" _TL_N="해당 없음" awk '
    function trim(s) { sub(/^[ \t\r]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
    function blank(s) { s = trim(s); return (s == "" || s == "-" || s == "—" || s == "?") }
    function die(m)  { if (!bad) why = m " (" NR "행)"; bad = 1; st = 4 }   # 표만 끝낸다 — 구역의 해당 없음 줄과 뒤의 표지 줄은 계속 센다
    function not_applicable(s,   r) {   # 0 해당 없음 줄 아님 · 1 이유 있음 · 2 이유 없음
      if (substr(s, 1, 2) == "- " || substr(s, 1, 2) == "* ") s = substr(s, 3)
      if (index(s, ENVIRON["_TL_N"]) != 1) return 0
      r = substr(s, length(ENVIRON["_TL_N"]) + 1)
      if (substr(r, 1, 1) != " ") return 2
      r = substr(r, 2)
      if (index(r, "— ") == 1) r = substr(r, length("— ") + 1)
      else if (index(r, "– ") == 1) r = substr(r, length("– ") + 1)
      else if (index(r, "- ") == 1) r = substr(r, 3)
      else return 2                       # 줄표가 없거나 줄표 뒤가 빈 줄(줄 끝 공백은 trim 이 이미 뗐다 — 그래서 "— " 뒤는 늘 비지 않는다)
      return 1
    }
    { line = trim($0); if (line == ENVIRON["_TL_M"] && ++marks <= 2) mark_nr[marks] = NR }
    st == 0 { if (line == ENVIRON["_TL_M"]) { st = 1; mark_at = NR }; next }
    st == 5 { next }                                         # 구역이 끝났다 — 표지 줄만 센다(위)
    substr($0, 1, 3) == "## " { st = 5; next }
    { k = not_applicable(line)
      if (k == 1) reasoned = 1
      else if (k == 2 && !reasonless) reasonless = NR }
    st == 1 { if (substr(line, 1, 1) != "|") next             # 표지와 머리 줄 사이의 글
              if (line != ENVIRON["_TL_H"]) { die("테스트 목록 표의 머리 줄이 꼴과 다름"); next }
              head_at = NR; st = 2; next }
    st == 2 { if (line !~ /^\|[ :]*-[ :-]*\|[ :]*-[ :-]*\|[ :]*-[ :-]*\|$/) { die("테스트 목록 표의 구분 줄이 꼴과 다름"); next }
              sep_at = NR; st = 3; next }
    st == 3 { if (substr(line, 1, 1) != "|") {                 # 빈 줄 · | 없는 글에서 표가 끝난다
                if (index(line, "|")) { die("테스트 목록 표의 줄이 | 로 시작하지 않음"); next }
                st = 4; next }
              gsub(/\\\|/, "\001", line)                     # 칸 안의 \| 는 경계가 아니다
              if (length(line) < 2 || substr(line, length(line)) != "|") { die("테스트 목록 표의 줄이 | 로 끝나지 않음"); next }
              n = split(substr(line, 2, length(line) - 2), c, "|")
              if (n != 3) { die("테스트 목록 표의 칸 수가 3이 아님: " n); next }
              filled = !blank(c[1]) + !blank(c[2]) + !blank(c[3])
              if (filled == 3) full++
              else if (filled > 0 && !partial) partial = NR
              next }
    END { if (marks >= 2) { print "테스트 목록 표지 줄이 둘 이상 — 명세에 하나만 둔다 (" mark_nr[1] "행 · " mark_nr[2] "행)"; exit 1 }
          if (marks == 0) exit 3
          if (reasoned) exit 0
          if (reasonless) { print "해당 없음 줄에 이유가 없음 — `해당 없음 — <이유>` 꼴이어야 한다 (" reasonless "행)"; exit 4 }
          if (bad) { print why; exit 1 }
          if (!head_at) { print "테스트 목록 표지 아래 구역에 표(머리 줄)가 없음 (표지 " mark_at "행)"; exit 1 }
          if (!sep_at) { print "테스트 목록 표의 구분 줄이 없음 (" head_at "행 다음 줄)"; exit 1 }
          if (partial) { print "세 칸 가운데 일부만 찬 줄이 있음 (" partial "행)"; exit 4 }
          if (!full) { print "세 칸이 모두 찬 줄이 없음 (머리 줄 " head_at "행)"; exit 4 }
          exit 0 }
  ' "$f" 2>/dev/null) || rc=$?
  case "$rc" in
    0) return 0 ;;
    1) printf '%s\n' "${out:-테스트 목록 판정 불가: $f}"; return 1 ;;
    3) return 2 ;;
    4) printf '%s\n' "${out:-테스트 목록이 비었음: $f}"; return 3 ;;
    *) printf '%s\n' "명세 읽기 실패(awk rc $rc): $f"; return 1 ;;
  esac
}
