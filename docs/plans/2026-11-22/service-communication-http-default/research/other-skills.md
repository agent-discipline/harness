# 다른 스킬·규칙 모음에서 하네스에 더할 만한 규칙 — 후보 목록

> 조사일 2026-11-22. 하네스 기준 상태: `harness` 저장소 `ddf616c`(작업 트리에 `docs/plans/2026-11-22/` 미커밋). 파일:줄은 이 상태에서 다시 확인한 값이다.
> 내려받은 원문: 같은 폴더 `src/`. 인용은 원문 그대로(영어), 설명은 한국어. "추측"이라고 적은 것은 확인하지 못한 판단이다.

## 1. 결론

실제로 열어 읽은 출처는 47개다(5절 목록). 거기서 하네스에 없거나 약한 것으로 **후보 17개**, 하네스의 기준이나 규칙과 부딪히지만 받아들일 만한 것 **6개**를 골랐다. 출처가 권하지만 하네스가 이미 하거나 더 세게 하는 것은 3절에 30줄로 따로 모았다. 가장 값진 다섯은 다음과 같다. ① **규칙 문서는 대조군을 두고 먼저 실패를 본 뒤 쓴다**(후보 1). 하네스는 "읽기 시험"을 네 작업에서 실제로 돌렸지만 규칙으로는 적혀 있지 않다. ② **문서끼리 맞는지는 스크립트로 검사한다**(후보 2). 문서 리뷰 지적의 약 60%가 이 유형이라는 하네스 자신의 실측이 있다. ③ **새 테스트는 고치기 전 코드에서 한 번 실패하는 것을 본다**(후보 4). 사전 작성 테스트 76개가 즉시 통과한 기록, 효과가 없던 테스트, 수정을 검증하지 못한 테스트가 하네스 측정 로그에 있다. ④ **리뷰 지적 가운데 "리뷰어에게 준 입력이 불명확해서 생긴 오판"을 따로 가른다**(후보 3). 하네스의 오탐 세 건이 모두 이 원인이었다. ⑤ **두 번째 루프부터 재리뷰를 고친 diff로 좁힌다**(부딪히는 것 C1). 하네스 리뷰가 루프 상한 안에서 끝나지 않은 일이 네 번 기록돼 있고, 출처는 그 원인을 재리뷰 범위로 본다.

## 2. 후보 목록 (값진 순서)

### 후보 1. 규칙 문서는 대조군을 두고 먼저 실패를 본 뒤 쓴다

- **내용**: 규칙을 새로 쓰거나 고치기 전에 규칙이 없는 상태(고칠 때는 옛 판)로 같은 과제를 돌려 실패를 먼저 본다. 대조군에서 실패가 나오지 않으면 규칙을 쓰지 않는다. 판마다 새 맥락으로 5회 이상 돌리고, 결과가 회차마다 다르면(분산) 문구가 아직 구속력이 없다고 본다. 맞았다고 세는 것은 사람이 하나씩 읽어 확인한다.
- **출처**: obra/superpowers `writing-skills` — "If you didn't watch an agent fail without the skill, you don't know if the skill teaches the right thing." / "Always include a no-guidance control. If the control doesn't exhibit the failure, there is nothing to fix — stop, don't author the guidance." / "5+ reps per variant. Single samples lie." / "Variance is a metric." · Anthropic `skill-creator` — "Improving an existing skill: the old version. Before editing, snapshot the skill … then point the baseline subagent at the snapshot." 그리고 어떤 판에서도 통과하는 검사(non-discriminating assertions)를 걸러 내라고 한다.
- **하네스 현황**: 규칙으로는 없음. 실제로는 하고 있다 — `docs/measurement-log.md:54-57`(review-triage, task-units, decisions, review-reproduction 작업이 "읽기 시험"·"대어 보기"를 돌림). 규칙 문서에는 `playbooks/review.md:83`과 `playbooks/review-reproduction.md:17`에 "읽기 시험을 돌렸으면 실행으로 적는다"는 기록 방법만 있고, 언제 돌리나·대조군·반복 수는 없다. 찾아본 곳: `playbooks/writing/ROUTING.md:35-41`(규칙 문서의 형식 — 네 칸뿐), `src/core.md` 0절·4절, `playbooks/task-units.md`.
- **나아지는 것**: `docs/plans/NEXT.md:99` "재시험 뒤 고친 문장은 다음 실제 작업에서 확인(A)"과 측정 로그 55~56행 "읽기 시험 뒤 고친 줄은 다시 시험하지 않음"이 두 번 남은 구멍이다. 대조군이 없어서, 시험에서 잡힌 것이 새 규칙 덕인지 원래 모델이 하던 것인지 가를 수 없다. README "핵심 철학 4"(규칙 증감은 측정 근거로만)를 규칙 문서 한 장 단위로 집행하는 방법이 된다.
- **출처의 근거**: superpowers는 "head-to-head wording tests"를 했다고 적지만 데이터는 공개하지 않았다(주장). skill-creator는 절차이고 실측 결과는 없다.
- **넣을 곳과 대가**: `playbooks/writing/ROUTING.md` "규칙 문서의 형식"에 한 절(또는 `playbooks/writing/`에 새 문서 ≤80줄). 정책 문서 작업마다 워커 실행이 판당 5회 이상 늘어난다 — 측정 로그상 읽기 시험 1회가 약 55k~74k 토큰이므로 대조군까지 넣으면 작업당 수십만 토큰. stakes에 따라 반복 수를 다르게 두는 것이 현실적이다(추측). 훅으로는 강제할 수 없다(시험을 돌렸는지는 log에서만 보인다).

### 후보 2. 문서끼리 맞는지는 스크립트로 검사한다

- **내용**: 문서 사이의 참조(파일 경로·절 번호·`§n`), 조건부 문서 줄 수 상한(≤80), core 8절 표의 파일이 실제로 있는지, ledger 필드가 `review.md` §2와 `templates/log.md`에서 같은지 같은 기계적 정합을 테스트 스크립트로 검사하고, 리뷰는 판단만 본다.
- **출처**: HumanLayer "Writing a good CLAUDE.md" — "Never send an LLM to do a linter's job." · mattpocock/skills `retro` — "a **mechanical** one … gets a deterministic check, full stop … Default to building the check over writing the rule." · Claude Code best practices — "If you keep adding emphasis to a `CLAUDE.md` line and Claude still misses it, that's a sign the line belongs in a hook."
- **하네스 현황**: 원칙은 있다 — `playbooks/review.md:4` "동기화·표기·색인·버전 정합은 지적 대상이 아니다 … 검산 도구·구현 소관". 그런데 그 **검산 도구가 없다**. `hooks/tests/run.sh`는 훅만 검사한다. 찾아본 곳: `hooks/tests/`, `hooks/deploy.sh` smoke 설명(README 186행), `docs/plans/NEXT.md`.
- **나아지는 것**: `playbooks/review.md:4` "실측: 문서 리뷰 지적의 ~60%가 이 유형에 소모됐다". `docs/plans/NEXT.md:50` "또 3루프 모두 신규 채택 … 대부분 규칙 문서끼리의 표기 · 연결". `NEXT.md:119` `review.md`(131줄)·`open-source.md`(173줄)가 ≤80줄 상한을 넘은 것을 사람이 대조해서 찾았다. 리뷰 루프가 끝나지 않는 원인 하나를 없앤다.
- **출처의 근거**: 의견. 하네스 쪽 실측(60%)이 더 강한 근거다.
- **넣을 곳과 대가**: `hooks/tests/`에 문서 검사 하나 + `deploy.sh` smoke에서 실행. 새 스크립트를 유지해야 하고, 검사 규칙이 문서 규칙과 어긋나면 규칙이 두 곳이 된다(core §0.1 단일 출처) — 스크립트가 규칙의 출처가 아니라 "검사"임을 주석으로 못 박아야 한다. 훅·테스트로 강제할 수 있다.

### 후보 3. 리뷰 지적 가운데 "입력이 불명확해서 생긴 오판"을 따로 가른다

- **내용**: 리뷰어가 잘못 지적한 원인이 우리가 준 입력(명세 축약, 발췌한 packet, 불명확한 계약)이면, 그 지적을 기각하는 것으로 끝내지 않고 입력을 먼저 고친 뒤 다음 루프에서 다시 가른다. 기각할 때마다 "그 맥락을 입력에 넣었으면 이 오판을 막았나"를 묻는다.
- **출처**: addyosmani/agent-skills `doubt-driven-development` — "1. **Contract misread** — reviewer flagged something specifically because the CONTRACT you provided was unclear or incomplete. Fix the contract first, re-classify on the next cycle." / "4. **Noise** — … Note it, move on, and ask: would adding that context to the contract have prevented the false flag?"
- **하네스 현황**: 없음. `playbooks/review-triage.md:12-29`의 (1)~(4)는 지적의 사실 여부와 범위만 가르고, 오판의 원인이 입력이었는지는 묻지 않는다. packet 규칙(`review.md:14` "spec 원문")은 같은 사고를 막으려고 생긴 것이지만, 갈래로는 없다.
- **나아지는 것**: 측정 로그의 오탐이 모두 이 유형이다 — 16행 "gate.md 미정의 지적 — 발췌 입력이 원인", 17행 "입력에 '발췌 밖 기정의 단정 금지' 단서 추가 — 직전 작업 오탐 교훈 적용", 31행 "loop2 패킷 SPEC 축약이 부른 오탐, 기각. 교훈: 재리뷰 패킷에 불변식 원문 유지". 지금은 교훈이 측정 로그에만 남고 절차로 돌아오지 않는다.
- **출처의 근거**: 의견. 하네스 쪽 실측 3건.
- **넣을 곳과 대가**: `playbooks/review-triage.md` §2 "기각" 행에 한 줄, 또는 §5. 규칙 한 줄. 감사(③)가 이 판정도 보게 하면 감사 입력이 늘지 않는다. 훅으로 강제할 수 없다.

### 후보 4. 새 테스트는 고치기 전 코드에서 한 번 실패하는 것을 본다

- **내용**: 버그를 고치거나 동작을 더할 때, 그 동작을 확인하는 새 테스트를 고치기 전 코드(또는 수정을 되돌린 코드)에서 돌려 실패하는 것을 확인하고, 그 실패 출력을 log에 남긴다. 실패하지 않는 테스트는 그 변경을 검증하지 못한다.
- **출처**: superpowers `test-driven-development` — "If you didn't watch the test fail, you don't know if it tests the right thing." / `verification-before-completion` 표 — "Regression test works | Red-green cycle verified | Test passes once". Kiro Bugfix Specs — "Current implementation produces incorrect behavior (validates the bug exists)".
- **하네스 현황**: 부분만 있다. 리뷰 지적을 채택할 때만 "리뷰한 SHA에서 실패"를 요구한다(`playbooks/review-reproduction.md:13-14`). 구현 중 새로 쓰는 테스트에는 없다. `src/core.md:77` 그린 위장 점검은 "테스트가 계약을 실검증하나"를 묻지만 방법(실패를 먼저 보기)은 없다. 리팩토링은 반대로 baseline green을 요구한다(`playbooks/refactoring.md:20-27`, 맞는 요구).
- **나아지는 것**: `docs/measurement-log.md:36` "0 (사전 작성 즉시 76개 통과 — 개발 중 실패한 test 없음)" — 이 테스트들이 무엇을 막는지 확인되지 않은 채 통과했다. 58행 "테스트 워커가 효과 없던 사례 1 발견". `playbooks/review-reproduction.md:23` "'지금 순서에서 통과하는 테스트'로 확인했다가 재점검에서 그 테스트가 수정을 검증하지 못한다는 지적을 받았다". `playbooks/refactoring.md:22` 그린 위장 = "2개월 실측 최대 결함군".
- **출처의 근거**: TDD의 오래된 실무 주장(의견). Kiro는 벤더 설명.
- **넣을 곳과 대가**: `src/core.md` 4절 그린 위장 점검에 한 구(상시 문서 증가 — 후보 14와 부딪힘), 또는 `playbooks/task-units.md` §3 검증 줄. 실패를 보려면 수정 전 상태를 만들어야 해 task마다 실행이 한 번 는다. 문서 변경이나 새 기능의 골격처럼 "고치기 전"이 없는 경우는 예외로 둬야 한다. 훅으로는 강제하기 어렵다(테스트 실행 순서는 보이지만 그 테스트가 새 테스트인지 가를 수 없다 — 추측).

### 후보 5. diff에서 "기준이 느슨해진 것"을 기계로 찾는다

- **내용**: 커밋 전 diff에서 테스트 건너뛰기 추가(`.skip`·`@Disabled`), 테스트 파일 삭제, 남은 테스트에서 assert 제거, 검사 억제 주석(`@ts-ignore`·`eslint-disable`·`# noqa`), `|| true`·`| tail` 같은 종료 코드 가리기, 임계값 낮추기를 찾아 알린다. "조이는 것은 조용히, 느슨하게 하는 것은 시끄럽게."
- **출처**: addyosmani/agent-skills `constraint-driven-development` — "Agents don't craft clever loopholes. They hit a red check and take the cheapest road to green." / "None of this needs tooling beyond `git diff`. Tightening the bar should be silent; loosening it should be loud." (다섯 가지: threshold moved · test got easier · checker silenced · work unfinished · exception appeared)
- **하네스 현황**: 절차로만 있다 — `src/core.md:77` "fail-open 골든 · exit 마스킹(`| tail` 류) 없나", `playbooks/refactoring.md:22-26`. 기계 검사는 없다(찾아본 곳: `hooks/` 목록, `hooks/git-guard.sh` 역할 — README 181행 — attribution만 본다).
- **나아지는 것**: 그린 위장이 하네스의 "2개월 실측 최대 결함군"(`refactoring.md:22`)이고, core §4는 이것을 사람(메인)의 점검에 맡긴다. 후보 4와 짝이 된다.
- **출처의 근거**: 의견(참조 구현 `references/floor-guard.md`가 있다고 하나 열어 보지 않았다).
- **넣을 곳과 대가**: `hooks/git-guard.sh`의 commit 경로에 경고(차단 아님) 또는 별도 훅. 언어마다 패턴이 달라 오탐이 난다(Spring의 `@Disabled`, Python `pytest.mark.skip` 등). 경고만 내면 통과 시 출력이 모델에게 안 보이는 문제가 있다 — `docs/plans/NEXT.md:115` "통과(exit 0)하면서 낸 일반 stdout·stderr 는 모델에게 안 보인다". `additionalContext`로 내야 한다.

### 후보 6. 무엇을 묻고 무엇을 알아서 할지를 작업 시작 때 고르고, 프로젝트에 남긴다

- **내용**: 합의 때 커밋·push 허가 범위만이 아니라 "멈추고 물을 결정의 종류"도 고른다(예: 새 의존성, 저장 형식, 공개되는 이름, 파일 삭제, 리뷰 반영으로 범위가 느는 것, 테스트 전략). 고른 것을 프로젝트에 기록해 다음 작업의 기본값으로 쓰고, 작업마다 바꿀 수 있게 한다. 메인이 알아서 정한 것은 "메인이 정함"으로 표시해 사용자가 합의한 것처럼 적지 않는다.
- **출처**: Anthropic "Measuring AI agent autonomy in practice"(2026-02-18) — Claude Code가 스스로 멈춘 이유 1위가 "To present the user with a choice between proposed approaches"(35%), 사람이 끼어든 이유 1위가 "To provide missing technical context or corrections"(32%). 매 동작 승인 의무는 "will create friction without necessarily producing safety benefits". · superpowers `brainstorming` — "Read from how they talk which of those choices they want to make. … Any choice you make goes in the design as your call, never as something they agreed to." · Claude Code best practices — "a preference between two reasonable approaches: Claude can't read that from the code, so if you care which one it picks, say so up front."
- **하네스 현황**: 부분만 있다. `playbooks/task-units.md:53-65` "진행 중 결정"은 멈출 경우 넷을 하네스가 고정해 두었고, 사용자가 고르지 않는다. `task-units.md:67-78` 허가 범위는 커밋·push·PR·병합만이고 "범위는 그 작업에만 쓴다. 다음 작업에서 다시 고른다"(77행) — 프로젝트에 남지 않는다. 새 기술은 `playbooks/decisions/ROUTING.md:52-56` 전환 기준이 늘 묻게 한다.
- **나아지는 것**: `docs/measurement-log.md:55` "대어 보기에서 오늘의 결정 3건이 '물었어야 함'", 58행 "재합의 4(리뷰 역할 문면 · lazy 예외 · 정책 파일 포함 · 알림 실패 방향)" — 묻지 않고 정한 것이 뒤에서 재합의로 돌아왔다. 사용자마다·프로젝트마다 묻기를 원하는 종류가 다르다는 것은 위 Anthropic 자료의 "experienced users … auto-approve more … interrupt more" 관찰과도 맞는다.
- **출처의 근거**: Anthropic 자료는 대규모 사용 기록 분석(실측). superpowers·문서는 의견.
- **넣을 곳과 대가**: `playbooks/task-units.md` §4·§5를 "고르는 질문 범위"로 넓히고, `templates/requirement-spec.md` 7절에 칸 하나, 프로젝트 기본값은 프로젝트 `docs/plans/` 아래 파일 하나(위치는 사용자 결정). 합의 질문이 하나 는다. §4의 넷 가운데 "되돌릴 수 없다"·"합의한 것을 바꾼다"는 사용자가 빼지 못하게 해야 한다(core §6 불변 정책). 훅으로는 강제할 수 없다(결정의 종류를 훅이 모른다).

### 후보 7. 리뷰어·감사·메인 판정이 갈릴 때의 처리를 정한다

- **내용**: 감사(③)가 메인의 기각·후보 판정을 틀렸다고 하면, 그 판정은 open question으로 되돌리고 실행 재현이나 실문구 대조로 다시 가른다. 그래도 갈리면 투표하지 않고 사용자에게 양쪽 근거를 보인다. 어떤 판정이든 ledger에 남기고 조용히 버리지 않는다. 새 맥락의 리뷰어라고 해서 따르지도 않는다.
- **출처**: superpowers `subagent-driven-development/references/fix-loop.md` — "Every adjudication is a ledger entry — a silent discard is forbidden." · `doubt-driven-development` — "The reviewer's output is data, not verdict. … rubber-stamping the reviewer is the same failure mode as ignoring it." / "A fresh reviewer can be wrong because it lacks context. Don't defer just because it's 'fresh.'" · Anthropic "Harness design for long-running application development" — 평가자가 "identify legitimate issues, then talk itself into deciding they weren't a big deal and approve the work anyway".
- **하네스 현황**: 원칙만 있다 — `playbooks/review.md:5` "최종 판정은 투표가 아니라 근거 품질 재평가다", `review.md:64` 감사는 "추가 왕복 금지". 감사 지적이 나온 뒤 메인이 무엇을 하나는 적혀 있지 않다(`review-triage.md:72-77` §5는 "감사는 후보로 미룬 것도 본다"까지).
- **나아지는 것**: `docs/measurement-log.md:44` "codex loop2 realpath 정반대 판정 … (두 리뷰어 정반대 판정=중립 신호)", 50행 "감사가 메인 종합의 계약 위반 2건 지적", 32행 "리뷰어 불일치(Opus 비finding vs codex 채택) → 메인 종합이 §4 실문구 대조로 codex 채택". 지금은 매번 그때 정한다.
- **출처의 근거**: 의견. Anthropic 글은 한 사람의 실험 관찰.
- **넣을 곳과 대가**: `playbooks/review-triage.md` §5에 서너 줄. 감사 뒤 재현 실행이 늘 수 있다. "추가 왕복 금지"(감사를 다시 부르지 않는다)와는 부딪히지 않는다 — 다시 가르는 주체는 메인이다.

### 후보 8. 코드 변경 중의 새 의존성도 전환 기준을 따르고, 명세에 "더 단순한 안을 버린 이유"를 적는다

- **내용**: 구현 중 라이브러리·도구를 새로 더해야 하면 `decisions/ROUTING.md`의 전환 기준(선택지와 대가를 보이고 승인)을 따른다. 명세에 "더하는 것 · 왜 필요한가 · 더 단순한 안(지금 있는 것, 표준 라이브러리, 직접 쓰는 몇 줄)을 버린 이유" 표를 둔다. 버전을 고를 때는 게시된 지 일정 기간이 지난 판을 고르고, 게시 시각을 패키지 저장소의 메타데이터로 확인하며, 확인하지 못하면 추측하지 않고 보고한다.
- **출처**: github/spec-kit `plan-template.md` "Complexity Tracking" — 표 머리 "| Violation | Why Needed | Simpler Alternative Rejected Because |". `commands/plan.md` research.md 형식 "Decision / Rationale / Alternatives considered". · OpenHands `AGENTS.md` — "Wait at least seven days after publication before adding or updating a third-party npm or PyPI version" / "If age cannot be established, report the missing evidence rather than guess." / "Agents must not grant themselves an exception." · Armin Ronacher "Agentic Coding Recommendations" — "I strongly prefer more code generation over using more dependencies."
- **하네스 현황**: 둘로 나뉘어 있다. `src/core.md:75` 사다리 ⑤ "설치된 의존성(새 의존성은 최후 …)" — 승인 요구 없음. `playbooks/decisions/ROUTING.md:52-56` 전환 기준은 승인과 "작은 실험"까지 요구하지만, 트리거가 core §8 표의 "설계하다 갈림을 만났을 때(서비스 간 통신, 외부 연계, 백엔드·프런트엔드 구조)"(`src/core.md:133`)라 구현 도중 라이브러리 하나를 더하는 경우에 걸리는지 문면으로 갈리지 않는다. 버전 나이 규칙은 없음.
- **나아지는 것**: 사용자가 지금 관심을 두는 "지금 가진 것을 최대한, 새 의존성은 선택지와 승인"을 구현 단계까지 잇는다. 하네스 실측 근거는 없음.
- **출처의 근거**: spec-kit·OpenHands는 운영 규칙(의견). 버전 나이 규칙은 공급망 사고 대응으로 널리 쓰이나 이 조사에서 사고 자료는 읽지 않았다.
- **넣을 곳과 대가**: `src/core.md:75` ⑤에 "→ `decisions/ROUTING.md` 전환 기준" 한 구, `templates/requirement-spec.md`에 선택 칸(있을 때만). 버전 나이는 프로젝트마다 다를 수 있어 기본값만 두고 프로젝트가 바꾸게(추측). 의존성 파일(`package.json`·`build.gradle` 등) Edit을 훅이 알아볼 수는 있다 — 알림 정도는 강제 가능.

### 후보 9. 작업을 시작할 때 기존 테스트를 한 번 돌려 출발점을 적는다

- **내용**: 구현 첫 커밋 전에 프로젝트의 기존 테스트(또는 스모크)를 돌려 통과·실패·건너뜀 수를 log에 적는다. 출발점이 이미 깨져 있으면 새 기능을 쌓기 전에 알린다.
- **출처**: Anthropic "Effective harnesses for long-running agents" — "run through a basic end-to-end test before implementing a new feature … This ensured that Claude could quickly identify if the app had been left in a broken state, and immediately fix any existing bugs. If the agent had instead started implementing a new feature, it would likely make the problem worse."
- **하네스 현황**: 리팩토링에만 있다(`playbooks/refactoring.md:20-21`). 일반 작업은 없음 — `src/core.md:76` 안전선 ②는 머지 전 실행이다. `playbooks/review-reproduction.md:14`는 "task base에서 통과하는지는 (3) '이번 변경이 만들었나'의 보조"라고만 한다.
- **나아지는 것**: `review-triage.md:23-24` (3) "이번 변경이 만들었거나 악화시켰는가"를 가를 때 출발점 기록이 있으면 실행 한 번이 준다. `docs/measurement-log.md:48`·51행 "테스트 중 메인 편집 → 무결성 위반", `NEXT.md:116` "테스트 실행 중 다른 세션이 `deploy.sh` 를 돌리면 무결성 위반으로 실패" — 실패 원인이 변경인지 환경인지 헷갈린 일이 있었다.
- **출처의 근거**: Anthropic 내부 실험의 관찰(정량 수치 없음).
- **넣을 곳과 대가**: `playbooks/task-units.md` §3 첫 줄 또는 `templates/log.md` 타임라인 첫 행 안내. 긴 테스트 묶음이면 시간이 든다. 훅으로는 강제하지 않는 편이 낫다(추측 — 테스트 명령이 프로젝트마다 다름).

### 후보 10. 구현 워커의 보고에 상태 네 가지를 두고, 같은 워커에게 바꾼 것 없이 다시 시키지 않는다

- **내용**: 워커 보고 첫 줄에 `DONE` · `DONE_WITH_CONCERNS`(했지만 의심이 있음) · `NEEDS_CONTEXT`(정보 부족) · `BLOCKED` 중 하나를 쓰게 하고, 상태마다 메인이 할 일을 정한다. 막혔다는 워커에게는 맥락을 더하거나, 더 강한 모델로 바꾸거나, task를 쪼개거나, 명세를 고친다 — 같은 것을 그대로 다시 시키지 않는다. 같은 지적을 세 번 고치지 못한 워커 대신 새 워커가 보고 파일을 읽고 이어받는다.
- **출처**: superpowers `references/handling-reports.md` — "**Never** ignore an escalation or force the same model to retry without changes. If the implementer said it's stuck, something needs to change." · `references/fix-loop.md` — "A loop that survives three resumes usually means the implementer cannot see its own problem — fresh eyes and a capability bump in one move."
- **하네스 현황**: `src/core.md:100` packet 필수 항목에 "미완료 항목"은 있고 상태 구분은 없다. 회수 규칙(`core.md:99`)은 테스트 재실행과 diff 범위 대조뿐이다. 같은 접근 2회 실패 규칙(`core.md:80`)은 메인 기준이다.
- **나아지는 것**: `docs/plans/NEXT.md:42` "W4·W7 하위 위임 거부"처럼 워커가 못 한 것을 보고하는 형식이 일정하지 않았다(관측 1건). 그 밖의 하네스 실측 근거는 없음.
- **출처의 근거**: 의견(superpowers 저자의 운영 경험).
- **넣을 곳과 대가**: `src/core.md:100` packet 항목에 한 낱말(상태) + 처리는 조건부 문서로(상시 문서 증가를 피하려면). 워커 브리핑이 조금 길어진다. 훅으로 강제할 수 없다(SubagentStop 이벤트로 보고 첫 줄을 검사하는 것은 가능할 수 있음 — 추측, 확인하지 않음).

### 후보 11. 버그 명세의 ② 칸은 지금 동작 · 기대 동작 · 바뀌지 않아야 할 동작 셋으로 적는다

- **내용**: 버그 수정의 불변식 칸을 "WHEN 조건 THEN 지금 이렇게 틀린다 / 이렇게 되어야 한다 / 이것은 그대로여야 한다" 셋으로 나눠 적고, 테스트도 셋(버그가 재현된다, 고쳐졌다, 바뀌지 않았다)으로 짠다.
- **출처**: Kiro Bugfix Specs — "Unchanged Behavior (Regression Prevention) WHEN [condition] THEN the system SHALL CONTINUE TO [existing behavior]" / "This explicit structure ensures Kiro understands not just what's broken, but what must remain working."
- **하네스 현황**: `templates/requirement-spec.md:24` "버그=깨진 불변식" 한 구와 25행 "가로지르는 계약". "바뀌지 않아야 할 동작"을 따로 적는 칸은 없다.
- **나아지는 것**: "가로지르는 계약"이 생긴 사고(`templates/requirement-spec.md:25` 2026-11-21 실측, `review-reproduction.md:45` 같은 계약을 네 경로에서 어김)와 같은 결의 것을 버그 수정에서 앞에 막는다(추측 — 버그 작업에서 이 유형이 났다는 기록은 찾지 못함).
- **출처의 근거**: 벤더 설명(의견).
- **넣을 곳과 대가**: `templates/requirement-spec.md` ② 칸 안내 한 줄. 비용이 작다. 훅 강제 불가.

### 후보 12. 절차 문서는 루프마다, 그리고 압축 뒤에 다시 읽는다

- **내용**: 리뷰 루프를 시작할 때마다(그리고 맥락 압축 뒤) 그 루프의 절차 문서(`review.md`·`review-triage.md`)를 다시 읽는다. 기억한 절차는 압축을 넘지 못한다.
- **출처**: superpowers `subagent-driven-development` — "read references/fix-loop.md and follow it. Read it again before every round, even if you read it earlier in this session: it holds the round cap, the breaker, and the ledger line each round writes, and your memory of it does not survive compaction."
- **하네스 현황**: 압축 뒤 재독은 명세·log·decisions.md만 강제한다(`src/core.md:116`, README 193행). 진행 중인 절차 문서는 대상이 아니다.
- **나아지는 것**: `docs/plans/NEXT.md:69` 압축 분석 — "요약 끝부분이 직전 수십~수백 줄을 반영 못 함", "빠진 사용자 결정 17건". 리뷰 절차는 하네스에서 가장 긴 조건부 문서다(`review.md` 131줄). 리뷰 도중 압축 피해를 직접 관측한 기록은 찾지 못했다(근거는 간접).
- **출처의 근거**: 의견.
- **넣을 곳과 대가**: `playbooks/review.md` §1 루프 절차 첫 줄. 루프마다 약 30k 토큰 읽기가 는다(131줄, 추측치). 훅으로는 `reread-track`을 확장해 ledger가 열린 작업에서 압축 뒤 `review.md` Read를 요구할 수 있다 — 단 README 194행 한계 ① "긴 파일은 전체 Read도 앞부분만 읽힌다".

### 후보 13. 상시 문서의 크기를 기록하고 늘 때마다 이유를 적는다(래칫)

- **내용**: `src/core.md`의 줄 수·낱말 수(가능하면 지시 문장 수)를 측정 로그나 테스트에 기록하고, 판이 바뀔 때 늘면 이유를 적는다. 정해 둔 상한 수치가 없을 때는 "지금 값보다 나빠지지 않기"를 기준으로 삼는다.
- **출처**: HumanLayer "Writing a good CLAUDE.md" — "Frontier thinking LLMs can follow ~ 150-200 instructions with reasonable consistency." / "As instruction count increases, instruction-following quality decreases uniformly." · addyosmani `constraint-driven-development` Step 7 — "record where you are, then refuse to get worse." · Claude Code best practices — "every line in it takes a little of Claude's attention on *every* task, whether it's relevant or not."
- **하네스 현황**: 원칙은 있다(`src/core.md:9` §0.2, README 32행 "core.md(≤150줄)"). 기록·검사는 없다. 지금 core는 147줄·3,009낱말이고, 굵은 글씨 쌍이 204개다(이번 조사에서 센 값). v4에서 273→127줄로 줄였다가(`docs/measurement-log.md:41`) 지금 147줄이다.
- **나아지는 것**: `measurement-log.md:41` 교훈 "상시 규칙은 주의 희석 — 덜어낼수록 남은 규칙 구속력↑"을 판마다 확인할 수 있다. 줄 수 상한(150)만 보면 한 줄이 길어지는 것을 못 잡는다 — core의 줄은 대부분 한 줄에 지시 여러 개다.
- **출처의 근거**: HumanLayer는 IFScale 류의 지시 수 연구를 근거로 든다(그 논문은 열어 보지 않았다). 래칫은 의견.
- **넣을 곳과 대가**: `hooks/tests/`나 `deploy.sh` smoke(후보 2와 같은 스크립트). 비용 작음. 테스트로 강제 가능(늘면 이유 없이 통과하지 않게).

### 후보 14. 마감 때 이번 작업에서 사용자가 바로잡은 것을 모아 규칙·검사 후보로 올린다

- **내용**: 작업을 마칠 때 대화에서 사용자가 교정한 것을 목록으로 뽑고, 같은 교정이 두 번째면 규칙이나 결정론 검사 후보로 NEXT에 올린다. 기계적인 것(고정 패턴)은 규칙 대신 검사로.
- **출처**: Cline `self-improving-cline` — "Synthesize all feedback provided by the user throughout the entire conversation history for the task. Analyze how this feedback relates to the active `.clinerules`". · Claude Code best practices — CLAUDE.md에 둘 것 "Anything you've had to correct twice already". · mattpocock `retro`.
- **하네스 현황**: 부분만 있다. 측정 로그 "재작업" 칸과 교훈(`docs/measurement-log.md` 13열), 고정 지시 올리기(`src/core.md:118`), 낱말 표 덧붙이기(`core.md:132`). "사용자 교정 목록"을 뽑는 절차는 없다(찾아본 곳: `templates/log.md` 완료 요약, `templates/next.md`, `playbooks/issue-archive.md`).
- **나아지는 것**: 측정 로그 28행 "사용자 질의로 교정" 3건, 9행 "learned 과축소 → 사용자 교정으로 복원" 같은 교정이 교훈 칸에 산문으로만 남는다. 효과 크기는 실측 근거 없음.
- **출처의 근거**: 의견.
- **넣을 곳과 대가**: `templates/log.md` 완료 요약에 한 줄. 마감이 조금 길어진다. 훅 강제 불가.

### 후보 15. 구현 쓰기 뒤 검증 명령 없이 턴을 끝내려 하면 Stop 훅이 한 번 되돌려 보낸다

- **내용**: 이번 턴에 L1 쓰기가 있었는데 그 뒤 명세 ⑤의 검증 명령(테스트·빌드)이 실행되지 않았으면, Stop 훅이 이유를 적어 한 번 돌려보낸다(되풀이 상한 있음).
- **출처**: Claude Code best practices — "a `Stop` hook runs your script whenever Claude tries to end its turn, and sends Claude back to work if the script exits with code 2." / "Claude said it was done and it wasn't quite, usually because it had no way to check its own work." · Anthropic "Effective harnesses…" — "Claude's tendency to mark a feature as complete without proper testing".
- **하네스 현황**: Stop 훅 없음(`settings.json`에 `"Stop"` 없음, `src/core.md:110` 활성 훅 목록). 안전선 ①②는 절차 규칙(`core.md:76`).
- **나아지는 것**: 하네스 실측 근거 없음 — 측정 로그에서 "테스트 없이 완료 선언"이 사고로 기록된 행은 찾지 못했다. 듀얼 리뷰가 늦게 잡는 것을 앞당길 뿐일 수 있다.
- **출처의 근거**: 벤더 문서의 기능 설명.
- **넣을 곳과 대가**: 새 훅 + `core.md:110` 목록. 검증 명령을 훅이 알아야 해 명세 ⑤를 기계가 읽는 형식으로 적어야 한다(새 부담). 문서만 고치는 L1(정책 파일)에서는 검증 명령이 없으니 예외가 필요하다. 오차단 시 사용자가 막힌다 — core §1 C2 원칙(판정 불가면 차단)과 맞춰 판정 불가면 통과시켜야 할 것(추측).

### 후보 16. 공개 계약·스키마를 바꾸는 순서: 새 것을 더하고 → 옮기고 → 옛 것을 지운다

- **내용**: 이름·컬럼·API를 바꿀 때 한 번에 바꾸지 않고, 새 것을 옛 것 옆에 두고, 쓰는 쪽을 하나씩 옮기며 확인하고, 다 옮긴 뒤에 옛 것을 지운다. 이 세 단계를 각각 task로 둔다.
- **출처**: addyosmani `deprecation-and-migration` 설명 — "Use when migrating a database schema in production, such as renaming or dropping a column without downtime (expand/contract)." / Step 3 — "Migrate consumers one at a time, not all at once." / Step 4 — "Only after all consumers have migrated".
- **하네스 현황**: `playbooks/task-units.md:19` "컬럼 형식을 바꾸는 것과 기존 데이터를 옮기는 것"은 한 task — 순서는 없다. `src/core.md:66` 높음 stakes(마이그레이션), `core.md:108` 불가역 확인. 리팩토링 순서(`refactoring.md`)는 동작 보존이 전제라 계약을 바꾸는 이관에는 쓰지 않는다(`refactoring.md:41` "계약 표면에 diff가 생겼다면 … 기능 변경").
- **나아지는 것**: 하네스 실측 근거 없음. 사용자가 관심을 둔 "리팩토링의 순서"에서 계약이 바뀌는 쪽을 채운다.
- **출처의 근거**: 널리 쓰이는 실무 관례(의견).
- **넣을 곳과 대가**: `playbooks/task-units.md` §1 "자르지 않는 경우" 옆에 한 줄, 또는 `refactoring.md` §4. task-units의 "하나만 들어가면 틀린 상태로 남는 변경은 한 task"(19행)와 부딪히지 않게 "단계마다 맞는 상태로 남는" 경우로 한정해야 한다.

### 후보 17. 비교 실험의 산출물 규칙

- **내용**: "작은 실험으로 견준 뒤 정한다"를 골랐을 때의 산출물 규칙 — 실험 코드는 버리는 코드로 표시하고 기본 브랜치 밖(실험 저장소나 별도 브랜치)에 두며, 실험이 답한 질문과 판정을 기록하고, 기본 브랜치에는 검증된 결정만 들인다. 실험에는 테스트·예외 처리·추상화를 넣지 않되, 판정에 필요한 상태는 보이게 한다.
- **출처**: mattpocock/skills `prototype` — "A prototype is **throwaway code that answers a question**. The question decides the shape." / "Capture the answer too (the verdict and the question it settled) in the issue or a commit. The main branch keeps only the validated decision."
- **하네스 현황**: 실험을 고르는 길은 있다 — `playbooks/decisions/ROUTING.md:55` "별도의 작은 실험 프로젝트를 만들어 선택지를 구현하고 견주며, 그 결과를 근거로 다시 보이고 승인받는다". 실험 자체를 어떻게 만들고 남기나는 없다. 실측 수치를 줄에 넣는 절차는 강하다(`ROUTING.md:43-44`).
- **나아지는 것**: `docs/plans/NEXT.md:104-107` lab 저장소 실험(http-grpc-lab의 "README와 결과 문서의 어긋남 15건", "HTTP/1.1+JSON 대 HTTP/2+Protobuf가 묶여 있음")은 실험이 무엇을 답하는지가 흐려진 사례로 읽힌다(추측).
- **출처의 근거**: 의견.
- **넣을 곳과 대가**: `ROUTING.md` 전환 기준 셋째 줄에 두세 구. 비용 작음. 훅 강제 불가.

## 3. 이미 하네스에 있는 것 (출처가 권하지만 하네스가 이미 하거나 더 세게 한다)

- 완료 주장 전에 새로 돌린 검증 출력 — superpowers `verification-before-completion` → `src/core.md:76` 안전선 6항, `core.md:119` 완료 요약은 실파일에서 복사.
- 워커의 "성공" 보고를 믿지 않는다("Agent completed | VCS diff shows changes") → `core.md:99` 구현 워커 회수(테스트 재실행, 건너뜀 계수, diff 범위 대조).
- 같은 것을 3회 넘게 고치면 구조를 의심(superpowers `systematic-debugging` "If ≥ 3: STOP and question the architecture") → `core.md:69` 정지 규칙은 2회로 더 세다.
- 교정 두 번 실패하면 새로 시작(Claude Code "after two failed corrections run `/clear`") → `core.md:80` 같은 접근 2회 실패 시 3번째 전 사용자 확인.
- 만든 쪽과 검증하는 쪽을 가른다(Anthropic harness design "Separating the agent doing the work from the agent judging it proves to be a strong lever") → `core.md:11` §0.4, 강도표 테스트 설계 행.
- 리뷰를 명세에 대어 본다(Claude Code "review the rate limiter diff against SPEC.md") → `review.md:60` ⓪′ spec 기준 판정.
- 리뷰어에게 판정을 미리 주지 않는다(superpowers "Do not pre-judge findings for the reviewer") → `review.md:61` "가설 목록·'특히 …가 의심된다' 류는 쓰지 않는다".
- 다른 모델로 교차 리뷰(Osmani `doubt-driven` cross-model escalation) → `core.md:87` 듀얼 리뷰(Opus ∥ codex), `review.md:5`.
- 리뷰 루프 상한(Osmani "3 cycles completed (escalate to user …)") → `review.md:68` 최대 3루프 → `review unresolved`.
- 리뷰어가 제안한 "제대로 된 구현"에 YAGNI 확인(superpowers `receiving-code-review`) → `review-triage.md:67` "지적의 채택과 제안된 해법의 채택은 별개", 덧붙임은 후보.
- "크게 문제 아니니 넘어간다"를 막는다(Anthropic 평가자 관찰) → `review-reproduction.md:40` "'크리티컬하지 않으니 남겨도 된다'고 말하지 않는다".
- 꼭 지켜야 하는 것은 훅으로(Claude Code "If something has to happen every time, make it a hook") → `core.md:12` §0.5.
- 상시 문서는 짧게, 나머지는 필요할 때(HumanLayer progressive disclosure, Claude Code "Keep CLAUDE.md short") → `core.md:9` §0.2, §8 표.
- 같은 실수가 반복될 때만 규칙을 더한다(Cursor "Add rules only when you notice Agent making the same mistake repeatedly") → README 35행 "규칙 증감은 측정(`measurement-log`) 근거로만".
- 과잉 구현 금지(Anthropic prompting "Avoid over-engineering", Ronacher "the dumbest possible thing that will work") → `core.md:75` 구현 사다리, `review.md:107` 과잉 구현 렌즈.
- 테스트를 구현에 맞추지 않는다(OpenHands "Report a mismatch … instead of changing the specification to match the implementation", Anthropic "if any of the tests are incorrect, please inform me rather than working around them") → `core.md:74` "테스트를 구현에 맞추지 않고 구현을 고친다".
- 만들기 전에 인터뷰로 명세(Claude Code "Interview me until you could write the spec") → `core.md:21-22` 전수 인터뷰와 필수 6칸.
- 모르는 것을 지어내지 않고 표시(spec-kit `[NEEDS CLARIFICATION]`) → `task-units.md:34` "앞의 task를 해 봐야 답할 수 있는 분기는 지어내지 않는다", `review.md:92` open question.
- 선택지마다 권장을 표시(spec-kit clarify "**Recommended:**") → `task-units.md:29` 분기 칸 "권장을 표시".
- 작은 단계로 나눠 단계마다 확인(Anthropic long-running "work on only one feature at a time", Böckeler "small, iterative steps") → `task-units.md` 전체.
- 작은 작업에 무거운 절차를 씌우지 않는다(Böckeler "like using a sledgehammer to crack a nut") → `core.md:23` "자명한 작업은 칸당 1행 축약", 강도표 낮음 = 셀프체크.
- 진행 기록과 git으로 세션을 잇는다(Anthropic `claude-progress.txt` + git log) → `core.md:114-115` log.md·세션 재개 절차, task마다 커밋.
- 이미 판정한 것을 다시 다투지 않는다(Pocock "ADRs … record decisions this command should not re-litigate") → `review-triage.md:12-14` (1).
- 찾히는 이름(Pocock "AI-navigability") → `design-taste.md:50-57` §6.
- 탐색 워커는 읽기 전용 도구만(Claude Code "Give a custom subagent … only `tools: Read, Grep, Glob`") → `agents/explorer.md:5`.
- 재지 않은 수치를 쓰지 않는다(Anthropic "find the simplest solution possible, and only increase complexity when needed"는 방향만) → `decisions/ROUTING.md:43` "재지 않은 수치와 경계값은 줄에 쓰지 않는다".
- 새 기술은 선택지·대가·승인·작은 실험(사용자 관심사, spec-kit research.md) → `decisions/ROUTING.md:52-56`(2026-11-22 판).
- 파괴적 조작은 묻는다(Anthropic prompting "Balancing autonomy and safety") → `core.md:108`.
- 자격 증명을 파일에서 찾지 않는다(Willison "provide credentials to test or staging environments") → `core.md:104`.
- 재현은 격리된 작업 트리에서(superpowers `using-git-worktrees`는 제목만 보았다) → `review-reproduction.md:14` scratchpad 임시 worktree.

## 4. 부딪히지만 받아들일 만한 것

### C1. 두 번째 루프부터 재리뷰를 고친 diff로 좁히고, 그 밖의 새 지적은 루프를 늘리지 않는다

- **내용과 출처**: superpowers `fix-loop.md` — "**The re-review is scoped.** … The re-reviewer verdicts each finding ADDRESSED or NOT ADDRESSED and flags new breakage in the fix diff only. … Out-of-scope observations go to the ledger as deferred minors — they never extend the loop." 같은 스킬 본문 — "Scoped re-reviews verify fixes; they cannot wander. New findings on untouched code go to the ledger, not the loop." 넓은 리뷰는 마지막에 한 번 — "The broad review happens once, at the final whole-branch review."
- **부딪히는 곳**: `playbooks/review.md:66` "⑤ 재리뷰: ①로 복귀. 입력은 갱신된 누적 diff packet." · `review.md:68` 종료 조건 "`이번 루프 신규 채택 finding 0`" · `review.md:14` ⑤ "마지막 수정만 보면 전체 일관성 문제를 놓친다".
- **왜 받아들일 만한가**: 하네스 실측이 반복해서 이 지점을 가리킨다. `docs/measurement-log.md:47` "문서 정책은 루프마다 '신규' 지적이 계속 나옴(수렴은 심각도 하락으로만 관측)", 50행 "3루프 상한 도달·루프 3 신규 채택으로 종료 조건 미충족", 57행 "리뷰 3루프 상한 뒤 user override", `NEXT.md:48-50` N3 "4루프 모두 신규 채택 finding이 나와 종료식(신규 0)을 한 번도 만족하지 못함". 전체 packet을 매번 새로 주면 리뷰어는 처음 보는 코드처럼 다시 훑으므로 새 지적이 마르지 않는다는 것이 출처의 설명이다(출처 쪽은 의견, 하네스 쪽은 실측 4건).
- **고치는 안**: 루프 1은 지금처럼 전체 packet. 루프 2·3은 "직전 루프 채택 지적 목록 + 고친 diff + 인접 호출부"만 주고, 리뷰어는 지적마다 고쳐졌나/아니나와 고친 diff 안의 새 결함만 낸다. 고친 diff 밖의 새 지적은 `review-triage.md`로 가르되 종료식의 "신규 채택"에 세지 않고, task의 "마지막 확인"(`task-units.md:51`)에서 한 번에 처리한다. 종료식은 "직전 지적 전부 고쳐짐 + 고친 diff에서 새 채택 0"으로 바뀐다.
- **대가**: `review.md:14`가 지키던 "전체 일관성" — 고친 곳이 멀리 떨어진 곳과 어긋나는 것을 루프 안에서 잡는 힘이 약해진다. 마지막 확인의 비중이 커진다(지금 마지막 확인은 "리뷰를 다시 하는 것이 아니다" — `task-units.md:51`). 높음 stakes 실행물에서 루프 2·3이 놓친 것은 마지막 확인이 다른 모델을 한 번 쓰는 것으로 메워야 한다(그 조건은 지금도 있음).

### C2. 루프 상한에 닿으면 기본 권고는 "한 번 더"가 아니라 "쪼개기"

- **내용과 출처**: Osmani `doubt-driven-development` — "If 3 cycles is 'obviously insufficient' because the artifact is large: the artifact is too big — return to Step 2 and decompose. Do not lift the bound." superpowers — "\"One more round will converge\" | Past the cap, rounds don't converge — the failure is structural. Adjudicate and route."
- **부딪히는 곳**: `review.md:68` 상한 초과 시 `review unresolved` → 사용자 결정. 하네스는 사용자에게 "한 번 더"를 고를 길을 열어 두고, 실제로 그렇게 했다 — `measurement-log.md:47` "3루프 상한 후 사용자 '1회 더' → loop4", 48행 "review unresolved(3루프 상한) → user override", 57행.
- **왜 받아들일 만한가**: loop4를 돈 09-24 작업도 "loop4 4+PF2" 신규 채택이 나왔다(47행) — 한 번 더가 수렴을 만들지 않았다. `task-units.md`가 생긴 이유(4행 "task 여섯을 한 명세에 적고 전체 diff를 리뷰해 3회가 돎")와 같은 방향이다.
- **고치는 안**: `review.md:68`의 보고 항목에 "메인의 기본 권고 = 남은 지적을 새 task나 새 작업으로 떼어 내기"를 넣는다. 사용자가 고를 수 있는 길은 그대로 둔다.
- **대가**: 쪼개면 작업이 길어지고 명세 재합의가 생긴다. 사용자 결정권을 줄이지는 않는다(권고만 바뀜).

### C3. 모델이 바뀌면 구성요소를 하나씩 빼 보고 잰다 — §0.3 "방어선 삭제 금지"에 조건을 단다

- **내용과 출처**: Anthropic "Harness design for long-running application development" — "every component in a harness encodes an assumption about what the model can't do on its own, and those assumptions are worth stress testing, both because they may be incorrect, and because they can quickly go stale as models improve." / "I moved to a more methodical approach, removing one component at a time and reviewing what impact it had on the final result." / "when a new model lands, it is generally good practice to re-examine a harness, stripping away pieces that are no longer load-bearing". Claude Code best practices "What you can stop doing" 표 — "Most were workarounds for something the model couldn't reliably do yet, and the models have since caught up."
- **부딪히는 곳**: 설계 기준 `src/core.md:10` §0.3 "**실측 사고 유형(silent failure·상태 오인·날조·churn)에서 나온 방어선은 삭제 금지.**" — 기준 자체를 고치는 제안이다.
- **왜 받아들일 만한가**: 하네스의 메인 모델은 Fable 5 → Opus 4.8 → Opus 5.5로 바뀌었다(`HISTORY.md` 모델 칸, `measurement-log.md` 37·47행). 방어선 가운데는 특정 모델의 약점에서 나온 것이 있다 — 예: `review.md:131` codex 샌드박스 페널티, 07-21 v4 교훈 "이중주입은 CLI 재현 불가(런타임 특이)". 한 번에 크게 덜어낸 v4는 효과를 가르지 못했다(`measurement-log.md:41` — 여러 변경이 한 작업). 출처도 "cut the harness back radically … It also became difficult to tell which pieces of the harness design were actually load-bearing"이라고 같은 경험을 적는다(실험 관찰).
- **고치는 안**: §0.3 끝에 "삭제는 그 방어선 하나만 뺀 측정에서 그 사고가 재발하지 않았을 때만"을 단다. 규칙마다 "막는 사고·관측한 모델"을 기록해 두는 칸(HISTORY 또는 README 실측 절)을 둔다.
- **대가**: §0.3이 지키던 것은 "말로 그럴듯한 이유로 방어선을 지우는 것"(README 35행 "설명만 그럴듯 + 측정 효과 없음 = 삭제"의 반대쪽 위험)이다. 측정 조건을 붙여도 표본이 작으면(하네스 실험은 대개 n=3) 재발하지 않았다는 판정이 약하다 — 문턱을 "재발 0 + 최소 반복 수"로 정해야 하고, 그 수치는 아직 재지 않았다. 측정 비용이 크다.

### C4. 예외 조항과 강조를 줄이고, 실패의 모양에 맞는 형식으로 규칙을 쓴다

- **내용과 출처**: superpowers `writing-skills` "Match the Form to the Failure" 표 — 압박에서 어기는 실패는 금지 + 핑계 표, 모양이 틀린 실패는 "Positive recipe or contract", 빠뜨리는 실패는 "Structural: REQUIRED field or slot in the template", 조건에 따른 행동은 "Conditional keyed to an observable predicate". 그리고 "**No nuance clauses.** 'Don't X unless it matters' reopens the negotiation" / "**Exemption clauses don't scope.**" Claude Code best practices — "piling on emphasis mostly makes Claude over-apply the rule. … If the line is getting lost in a long file, the file needs to be shorter."
- **부딪히는 곳**: 하네스의 문체 — `src/core.md`는 굵은 글씨 204쌍(이번에 센 값), 거의 모든 줄에 "단 …"·괄호 예외가 붙는다(예: `core.md:12` §0.5 "(예외 — 조건부: …)", `core.md:39` C1의 "단 `agents/`는 …"). 단일 출처(§0.1)를 지키려 예외를 한 줄에 몰아 둔 결과다.
- **왜 받아들일 만한가**: 하네스가 이미 이 형식을 한 번 써서 효과를 봤다 — 2026-11-21 "가로지르는 계약"은 산문 규칙 대신 명세 템플릿의 칸으로 넣었다(`templates/requirement-spec.md:25`, `review-reproduction.md:48` "명세 단계에서는 … '가로지르는 계약'이 같은 일을 앞에서 막는다"). 출처의 "빠뜨리는 실패는 칸으로"와 같다. 출처의 단어 시험 데이터는 공개되지 않았다(주장).
- **고치는 안**: `playbooks/writing/ROUTING.md` 규칙 문서 형식에 "실패의 종류를 먼저 가르고 그에 맞는 형식을 고른다" 표를 넣는다(후보 1과 한 절). core의 굵은 글씨는 판이 바뀔 때 늘리지 않는다(후보 13 래칫에 굵은 글씨 수를 포함).
- **대가**: 예외를 따로 조건 줄로 빼면 줄이 늘어 §0.2(상시 문서 작게)와 부딪힌다. 기존 core를 고쳐 쓰면 정책 문서 변경이라 높음 stakes 작업이 된다(`core.md:58`).

### C5. 중복은 세 번째에 묶고, 틀린 공유 코드는 되돌려 복제한다

- **내용과 출처**: Rule of three(Fowler *Refactoring*, Don Roberts) — "two instances of similar code do not require refactoring," 세 번째에 "should be extracted into a new procedure." Sandi Metz "The Wrong Abstraction" — "duplication is far cheaper than the wrong abstraction" / "If you find yourself passing parameters and adding conditional paths through shared code, the abstraction is incorrect." / "Once an abstraction is proved wrong the best strategy is to re-introduce duplication and let it show you what's right." mattpocock `codebase-design` — "One adapter means a hypothetical seam. Two adapters means a real one."
- **부딪히는 곳**: `playbooks/design-taste.md:35` "**Duplicate / Shotgun Surgery**: 한 변경에 여러 곳을 손대야 함 — 단일 출처로." `core.md:75` 사다리 ② "이 코드베이스에 이미 있나(재사용)".
- **왜 받아들일 만한가**: 사용자가 원하는 "중복 코드를 묶는 순서"를 정하는 근거가 된다. design-taste의 줄은 언제 묶나를 말하지 않아, 둘째 중복에서도 "단일 출처로"가 finding이 될 수 있다. 하네스 실측 근거는 없음.
- **고치는 안**: `design-taste.md:35`를 "같은 코드가 세 번째 나타나면 같은 저장소 안의 공유 위치로 묶는다. 다른 저장소의 쓰는 쪽이 둘 이상 생기면 라이브러리로 뺀다. 공유 코드에 쓰는 쪽마다 다른 매개변수·조건 분기가 늘면 묶음이 틀린 것이다 — 되돌려 복제한 뒤 다시 본다"로. **"공유 폴더 → 라이브러리" 단계의 기준(저장소가 둘 이상일 때)은 이번에 읽은 출처에 없다 — 추측이고, 사용자와 기준을 정해야 한다.**
- **대가**: 두 번째 중복까지는 한 변경에 두 곳을 고쳐야 하는 일(Shotgun Surgery)을 받아들인다. 하네스 규칙 문서의 단일 출처(§0.1)는 코드가 아니라 규칙에 관한 것이라 이 제안과 별개다 — 섞어 읽히지 않게 써야 한다.

### C6. 구현 위임의 근거 문장을 "같은 모델의 위임은 답을 낫게 하지 않는다"에 맞춘다

- **내용과 출처**: Claude Code best practices "What you can stop doing" — "Delegate to a subagent for a better answer | Handing the same task to a subagent doesn't make the answer any better. A fresh reviewer does help, because it hasn't seen your reasoning, which is a different thing from delegating." 같은 문서 — "by default it's the same model (or a smaller one) on the same task. You get parallelism or a fresh pair of eyes out of it, but not a smarter answer."
- **부딪히는 곳**: `src/core.md:97` "**위임의 목적은 품질(생성≠검증)과 메인 컨텍스트 보호** — 토큰 증가는 받아들이고, 비용을 이유로 메인이 직접 구현하지 않는다".
- **왜 받아들일 만한가**: 하네스 자신의 근거도 같은 쪽을 가리킨다 — README 145행 "'워커가 구현하면 더 낫다'는 이 비교로 보이지 않는다", 관측된 이득은 "구현한 쪽과 다른 워커가 명세에서 출발해 테스트를 쓰면 리뷰 전에 결함이 걸러졌다(6건)". 즉 이득은 구현 위임이 아니라 검증 분리에서 왔다. core 문장이 "품질"을 앞세우면 구현 위임 자체가 품질을 올린다는 뜻으로 읽힌다.
- **고치는 안**: `core.md:97` 마지막 문장을 "위임의 목적은 메인 맥락 보호와, 구현한 맥락과 검증하는 맥락을 가르는 것(테스트 설계·리뷰가 구현 의도를 모르게)이다 — 구현 위임 자체가 답을 낫게 한다는 근거는 없다(README 실측 절)"로. 사용자 결정(2026-11-21 "품질적인 면에서 높은 게 더 좋다")은 그대로 두고 근거 서술만 고친다.
- **대가**: 사용자 결정의 문면과 다르게 읽힐 수 있어 재합의가 필요하다. 규칙의 동작(중간↑ L1은 워커가 쓴다)은 바뀌지 않는다.

## 5. 권하지 않는 것 (더해도 나아지는 것이 없거나 근거가 약한 것)

- **질문은 5개까지, 한 번에 하나씩**(spec-kit `clarify` "Maximum of 5 total questions", "Present EXACTLY ONE question at a time") — 근거가 의견뿐이고, 하네스 실측은 반대 방향이다: `measurement-log.md:55` "오늘의 결정 3건이 '물었어야 함'". 한꺼번에 묻기(`task-units.md:33`)는 합의 뒤 멈춘 횟수 0이라는 관측이 있다(55행).
- **의도적 압축으로 맥락 사용률 40~60% 유지**(HumanLayer ACE-FCA) — 하네스의 압축 분석에서 작업 경계 압축의 피해 비율(9/20)이 도중 압축(20/40)과 거의 같았다(`NEXT.md:69`). 나아진다는 근거가 없다.
- **"탐색 위임으로 맥락을 지킬 필요는 이제 없다"**(Claude Code "Use subagents to protect your context window" 항목) — 하네스 세션 기록에서 압축 171건(35세션, 직전 맥락 중앙값 약 70만 토큰)과 압축 뒤 응답 언어 전환이 관측됐다(`NEXT.md:69`, README 110-129행). 이 환경에서는 맥락이 실제로 넘친다. 효과 크기는 여전히 미측정이므로 지금 규칙(사용자 결정)을 바꿀 근거도 없다.
- **현재 동작 명세를 하나 두고 변경마다 합치기**(OpenSpec "Specs are the source of truth", archive 때 delta 병합) — README 42-54행 "문서는 재독될 때만 존재한다"의 실측(문서 4종→2종)과 반대 방향이고, 하네스에서 그 문서를 누가 다시 읽을지가 없다(추측).
- **진행 상태 파일을 JSON으로**(Anthropic long-running "the model is less likely to inappropriately change or overwrite JSON files") — 하네스 상태는 이미 `set-state`만 쓰고 Edit/Write를 훅이 막는다(`core.md:32`). log는 사람이 읽는 기록이라 JSON이 득이 없다.
- **모든 단계를 문서화**(Cline `baby-steps` "Document every change with specific, focused d…") — 문서 증가가 불안함에서 온다는 하네스 실측(README 42-54행)과 반대이고 나아지는 것이 없다.
- **속성 기반 테스트 의무화**(Kiro correctness) — 근거가 벤더 설명뿐이고 언어·도구 의존이 크다. 불변식 테스트를 설계할 때의 선택지 정도면 충분하다(넣는다면 `review.md` 렌즈가 아니라 테스트 설계 워커 브리핑).
- **리뷰 응답에서 감사 표현 금지**(superpowers "❌ ANY gratitude expression") — 하네스의 리뷰 지적은 사람 리뷰어가 아니라 워커가 내고 메인은 ledger로 판정한다. 해당하는 상황이 거의 없다.
- **AGENTS.md로 옮기기**(agents.md 표준) — 이 하네스는 Claude Code 전용 훅에 기대므로 다른 에이전트 호환에서 얻는 것이 없다.
- **멀티 에이전트를 쓰지 말고 전체 기록을 공유하라**(Cognition "Share context, and share full agent traces") — 하네스의 리뷰 격리(`review.md:61` "절단 계약의 본질은 … 맥락 차단")는 의도된 반대다. 구현 병렬의 충돌 위험은 이미 `core.md:99` "파일 범위를 나눈다"·`task-units.md:28` "다음 task에 주는 영향"이 다룬다.

## 6. 읽은 출처 (47)

**Anthropic·Claude Code**
1. Claude Code — Best practices for Claude Code: https://code.claude.com/docs/en/best-practices.md — 결정론/비결정론 지시, 검증 수단, Stop 훅, "그만해도 되는 조언" 표.
2. Anthropic — Effective harnesses for long-running agents (2025-11-26): https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents — 진행 파일·git·기능 목록, 시작 때 기본 e2e 확인.
3. Anthropic — Harness design for long-running application development: https://www.anthropic.com/engineering/harness-design-long-running-apps — 생성·평가 분리, 구성요소 하나씩 빼 보기, 모델이 바뀌면 다시 보기.
4. Anthropic — Effective context engineering for AI agents: https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents — 최소 정보, just-in-time, 구조화 노트, 서브에이전트 요약.
5. Anthropic — Prompting best practices: https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices — 과잉 구현, 테스트 하드코딩, 자율과 안전.
6. Anthropic skills — skill-creator: https://github.com/anthropics/skills/blob/main/skills/skill-creator/SKILL.md — 스킬 평가: 기준선(옛 판), 변별 없는 검사, 분산.
7. Anthropic — Measuring AI agent autonomy in practice: https://www.anthropic.com/research/measuring-agent-autonomy — Claude가 멈추는 이유, 사람이 끼어드는 이유(사용 기록 분석).

**obra/superpowers** (https://github.com/obra/superpowers)
8. writing-skills — 규칙 문서의 TDD, 대조군, 실패 형식별 규칙 형식.
9. receiving-code-review — 리뷰 지적 검증, YAGNI 확인, 반박.
10. systematic-debugging — 근본 원인, 3회 실패 시 구조 의심.
11. verification-before-completion — 증거 없는 완료 주장 금지.
12. test-driven-development — red 확인(앞부분과 Verify RED 절).
13. subagent-driven-development — task별 새 구현 워커 + task 리뷰 + 마지막 넓은 리뷰.
14. references/fix-loop.md — 범위를 좁힌 재리뷰, 라운드 상한과 판정.
15. references/handling-reports.md — 워커 보고 상태 네 가지.
16. references/resuming.md — ledger로 이어받기.
17. brainstorming — 선택지 2~3개와 대가, 사용자가 고를 것과 메인이 정할 것.
18. writing-plans — task의 정확한 경로·시그니처, Interfaces(Consumes/Produces).

**HumanLayer**
19. Advanced context engineering for coding agents (ACE-FCA): https://github.com/humanlayer/advanced-context-engineering-for-coding-agents/blob/main/ace-fca.md — research/plan/implement, 사람 검토의 지렛대, 40~60%.
20. 12-factor agents README: https://github.com/humanlayer/12-factor-agents — 목록.
21. Factor 9 Compact errors — 연속 오류 약 3회에서 사람에게.
22. Factor 10 Small, focused agents — 3~10(최대 20) 단계.
23. Writing a good CLAUDE.md: https://www.humanlayer.dev/blog/writing-a-good-claude-md — 지시 수 150~200, progressive disclosure, LLM은 린터가 아니다.

**명세 주도 도구**
24. github/spec-kit spec-driven.md: https://github.com/github/spec-kit/blob/main/spec-driven.md — NEEDS CLARIFICATION, Simplicity/Anti-Abstraction gate.
25. spec-kit templates/plan-template.md + commands/plan.md — Complexity Tracking 표, research.md 형식.
26. spec-kit commands/clarify.md — 질문 5개 상한, 영향×불확실성.
27. spec-kit commands/analyze.md — 문서 사이 정합 검사와 심각도.
28. OpenSpec docs/concepts.md: https://github.com/Fission-AI/OpenSpec — 현재 동작 명세와 변경 delta.
29. OpenSpec docs/reviewing-changes.md — 계획을 읽는 순서, 범위가 슬며시 늘어나는 신호.
30. Kiro Bugfix Specs: https://kiro.dev/docs/specs/bugfix-specs/ — 지금·기대·바뀌지 않을 동작.
31. Kiro Correctness: https://kiro.dev/docs/specs/correctness/ — 명세에서 속성 기반 테스트.
32. Birgitta Böckeler — Understanding Spec-Driven-Development: Kiro, spec-kit, and Tessl: https://www.martinfowler.com/articles/exploring-gen-ai/sdd-3-tools.html — 실사용 비판(문제 크기, 마크다운 검토 부담, 지시 미준수·과준수).

**에이전트 규칙 모음·지침**
33. agents.md README: https://github.com/agentsmd/agents.md — AGENTS.md 형식.
34. OpenHands AGENTS.md: https://github.com/All-Hands-AI/OpenHands/blob/main/AGENTS.md — 검증 스킬 독립, 의존성 게시 7일 규칙.
35. Cline prompts — self-improving-cline: https://github.com/cline/prompts — 마감 때 규칙 개선 제안.
36. Cline prompts — baby-steps — 가장 작은 단계, 단계마다 확인·문서화.
37. Cursor Rules 문서: https://cursor.com/docs/context/rules — 규칙 크기, 반복 실수에만 규칙.
38. Devin — Coding Agents 101: https://devin.ai/agents101 — 단계별 멈춤, 피드백 루프, 다시 시작.
39. mattpocock/skills prototype: https://github.com/mattpocock/skills — 버리는 실험 코드와 판정 기록.
40. mattpocock/skills retro — 세션 회고, 기계적 위반은 검사로.
41. mattpocock/skills improve-codebase-architecture — 얕은 모듈 찾기, 기록한 결정 재론 금지.
42. mattpocock/skills codebase-design — deletion test, "One adapter … hypothetical seam".
43. addyosmani/agent-skills doubt-driven-development: https://github.com/addyosmani/agent-skills — 새 맥락 반대 리뷰, 지적 분류 순서, 3회 상한과 쪼개기.
44. addyosmani/agent-skills constraint-driven-development — 품질 기준 문서, 느슨해짐 감시, 래칫.

**실무자 글**
45. Armin Ronacher — Agentic Coding Recommendations: https://lucumr.pocoo.org/2025/6/12/agentic-coding/ — 단순한 코드, 의존성보다 생성, 도구는 빠르고 크게 실패.
46. Simon Willison — Designing agentic loops: https://simonwillison.net/2025/Sep/30/designing-agentic-loops/ — 분명한 목표와 테스트, 샌드박스, 범위 좁은 자격 증명.
47. Cognition — Don't Build Multi-Agents: https://cognition.com/blog/dont-build-multi-agents — 맥락 공유, 암묵 결정의 충돌.

그 밖에 짧게 확인한 것(위 수에 넣지 않음): Sandi Metz "The Wrong Abstraction"(https://sandimetz.com/blog/2016/1/20/the-wrong-abstraction — 인용한 세 문장 주변만), Wikipedia "Rule of three (computer programming)"(규칙 문장과 출처만), addyosmani `deprecation-and-migration`(설명과 Step 3·4만).

### 열지 못했거나 읽지 못한 것

- 열지 못함: openai/codex의 루트 `AGENTS.md`와 `codex-rs/AGENTS.md`(둘 다 404 — 옮겨진 듯). IFScale 등 HumanLayer가 기대는 지시 수 연구 논문(열지 않음 — 후보 13의 수치는 HumanLayer 글의 주장으로만 인용). superpowers `references/bulletproofing.md`·`testing-skills-with-subagents.md`, addyosmani `references/floor-guard.md`(열지 않음).
- 내려받았으나 읽지 않음(`src/`에 있음): Anthropic "Building effective agents"(인용한 "find the simplest solution possible…"은 3번 글이 옮긴 것), BMAD-METHOD README(grep만), Aider conventions, Kiro specs best practices, superpowers `executing-plans`·`dispatching-parallel-agents`·`finishing-a-development-branch`·`using-git-worktrees`(제목만)·`requesting-code-review`·SDD `cannot-verify`·`final-review`, Cline `memory-bank`·`new-task-automation`·`cline-continuous-improvement-protocol`·`writing-effective-clinerules`, addyosmani `source-driven-development`·`code-simplification`·`incremental-implementation`(머리말만), mattpocock `diagnosing-bugs`·`handoff`·`grill-me`(157바이트 — 내용 없음).
- 찾지 못함: "공유 폴더 → 라이브러리" 단계의 기준을 다룬 출처(C5에서 추측으로 표시). 리뷰 루프 수렴을 정량으로 잰 실무 글.
