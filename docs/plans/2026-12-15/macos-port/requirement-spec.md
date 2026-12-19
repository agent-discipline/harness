# 요구사항 명세 — 하네스 macOS 이식 (mac-local)

> 사후 작성(작업 당시 하네스 미배포 상태 — 게이트 밖에서 진행). 근거는 log.md.

## ① 원문 요구
"우리 클로드에 https://github.com/agent-discipline/harness 이거 하네스 추가하자" · 하네스 수정은 "로컬 브랜치로 관리 (추천)" 선택 · 이슈 아카이브는 study-note 대신 `~/workspace/work-notes`(비공개, junhyeong9812).

## ② 동작
- 이 Mac(macOS 27, bash 3.2, BSD userland, sudo·Homebrew 없음)의 `~/.claude` 에 하네스를 배포하고 훅 9종을 등록, 글로벌 CLAUDE.md 로 core.md 주입.
- 원본 저장소는 건드리지 않는다 — `~/workspace/harness` 의 `mac-local` 브랜치에서 관리·배포.

## ③ 범위 밖
원본 저장소 PR · Linux 동작 변경 · 테스트 파일(tests.lock 고정) 수정.

## ④ 완료 조건
`deploy.sh` 성공(smoke 통과) · 새 세션에서 게이트 동작(L1 차단 / docs 허용).

## ⑤ 검증
`hooks/tests/run.sh` 568건 · 배포 훅 canned 입력 smoke.

## ⑥ 위험
GNU shim 이 의미를 잘못 흉내 내면 잠금·경로 판정이 조용히 틀린다 → 지원 밖 형태는 오류로 끝내고, 전체 테스트로 확인.
