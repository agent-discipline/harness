# log — 하네스 macOS 이식 (mac-local)

> 사후 작성. 시각은 대략.

## 타임라인

| 시각 | 사건 | 처리 |
|---|---|---|
| 15:30 | 시험 폴더에서 훅 실행: `flock` 없음 → gate-guard fail-closed, 모든 쓰기 차단 | 배포 중단. Homebrew·conda 불가(sudo 없음, conda 설치는 자동 모드 분류기가 거부 — 우회하지 않음) |
| 15:45 | `~/.claude/harness-compat/bin` 에 python/perl 기반 GNU 호환 shim: flock·realpath·stat·timeout | 훅 실행 PATH 에만 둔다(전역 PATH 오염 방지) |
| 16:00 | run.sh 455/568 | 실패 원인 분류 |
| 16:10 | mv -T · wc 앞 공백 · `$TMPDIR` 끝 `/`·`/var`→`/private/var` | mv·wc shim, 테스트 시 TMPDIR realpath → 537 |
| 16:30 | touch -d · date -d · sed -i/`\t` · find -printf | shim → 552 |
| 16:55 | **실제 훅 결함**: session-mode-guard 직전 세션 알림이 `find -regextype posix-extended … -printf '%f'` 실패를 `2>/dev/null` 이 삼켜 조용히 꺼짐 | find shim 에 -regextype(→`-E`)·%f, touch -h → 559 |
| 17:20 | 남은 9건 전수 원인 확인 — 전부 테스트 장치의 Linux 전제(아래) | deploy.sh smoke 에 macOS 전용 알려진 실패 목록. 목록 밖 실패 1건이라도 있으면 종전대로 복원 |
| 17:35 | `deploy.sh` 성공(smoke: 9건 알려진 실패로 판정) · settings.json 훅 9종 13등록(PATH 접두) · `~/.claude/CLAUDE.md` = `@core.md` | canned smoke: session-mode-guard 상태 seed, gate-guard src 차단(2)·docs 허용(0) |
| 17:40 | 등록 직후 같은 세션에서 git-guard 가 커밋 trailer 차단(§6.4) — 훅 실가동 확인 | trailer 없이 커밋. 이전 커밋(claude-workbench PR #100 2건, work-notes, mac-local 720315b)은 배포 전이라 trailer/무 trailer 혼재 |

## 알려진 실패 9건 (훅 결함 아님 — 확인 방법 포함)

| 테스트 | 원인 | 확인 |
|---|---|---|
| dr_ad_23 · 24 · 24b · 26, wn_13b · 14b | 실패 주입용 가짜 flock 이 대상 파일을 `/proc/$$/fd/N` 으로 판별 — macOS 에 /proc 없음 → 주입 자체가 안 됨 | 래퍼 소스(decision-reread.sh:1549, worker-notice.sh:574·705) |
| dc_06 | bash 3.2: 임시 `PATH=… command -v` 가 hash 를 비우지 않아 "python3 없는 PATH" 가 성립 안 함 | 같은 셸에서 `PATH="$bin" command -v python3` → /usr/bin/python3 |
| sd_13 | APFS 대소문자 무시 — `case-Docs` 와 `case-DOCS` 가 같은 폴더 → 두 번째 초기 커밋 실패(nothing to commit) | 단계별 수동 실행에서 첫 사례만 통과 |
| dr_rr_17 | BSD awk `-v` 가 `\x` 를 `x` 로 → 비교 헬퍼가 경로를 틀리게 받음 | 헬퍼를 `ENVIRON` 로 바꾼 사본에서 통과 |

## 생략한 검증
듀얼 리뷰·mutation 없음(로컬 브랜치). shim 은 개별 동작 시험 + 전체 테스트로만 확인.

## 아카이브
`~/workspace/work-notes` issue/portability/gnu-vs-bsd-userland-silent-fallback.md (0d29264)
