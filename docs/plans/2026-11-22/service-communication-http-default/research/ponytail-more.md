# Ponytail에서 더 가져올 것 — 하네스와 견준 목록

조사일 2026-11-22. 읽기 전용 조사이고 하네스 저장소는 고치지 않았다.

**표기**

- 원본 경로는 Ponytail 저장소 기준이다. 로컬 사본은 `scratchpad/ponytail/src/`(앞서 받은 것)와 `scratchpad/ponytail/more/`(이번에 받은 것 — 파일 이름의 `/`가 `_`로 바뀌어 있다)에 있다.
- "e3판" = 하네스가 2026-09-24에 참고한 `SKILL-e3ba2aa.md`(`SKILL-2026-09.md`와 내용이 같다 — diff 0). "v5판" = 현재 main의 `skills/**`(2026-10-08 v5.0.0에서 규칙 · 리뷰 · 감사를 새로 씀, 릴리스 노트로 확인).
- 하네스 경로는 `~/project/agent-discipline/harness/` 기준이다.
- "실측"은 하네스 문서(`docs/measurement-log.md`, `README.md`, 작업 log)에 적힌 일만 가리킨다. 이어지는 기록을 찾지 못했으면 "실측 근거 없음 — 추측"이라고 적었다.

---

## 1. 결론

이미 정해진 다섯 가지 밖에서 **가져올 것 12개**, **부딪히지만 받아들일 만한 것 4개**, **하네스의 빈 곳 7개**를 찾았다. 가장 값진 셋은 ① 새로 쓴 테스트를 한 번 고장 내서 빨강을 보는 것(G1), ② 규칙 문서를 고칠 때의 읽기 시험을 "바뀌어야 할 사례 + 깨지면 안 되는 사례 + 넣기 전 판과의 대조"로 정해 두는 것(G2), ③ 쓰기 전에 "이 변경이 닿아야 할 곳" 목록을 만들고 회수 때 빠진 곳을 대조하는 것(G3)이다. 셋 다 하네스가 이미 임시로 해 본 적이 있거나(G1 · G2) 같은 사고를 여러 번 겪은(G3) 일인데 규칙으로는 적혀 있지 않다. 2026-09-24의 이식은 e3판의 "덜 쓰기" 쪽(사다리)을 가져왔고, 원본이 그 뒤 v5에서 더한 "빠뜨리지 않기" 쪽(닿을 곳 목록, 기존 구조 지키기, 옮긴 코드의 검증 유지, 확인하지 않은 것 밝히기)과 원본이 규칙을 고치는 방식(대조 측정)은 아직 하네스에 없다.

---

## 2. 가져올 것 (값진 순서)

### G1. 새로 쓴 테스트는 한 번 고장 내서 빨강을 본다

- **원본**: `benchmarks/agentic/README.md:79-80` — "Every instrument ships a `good` and a `bad` reference and is verified by `--selftest` (the good ref must pass, the bad ref must be caught) **before any API call**." 테스트의 값어치를 재는 방법은 `benchmarks/results/2026-10-07-agentic.md:96-98` — "I injected small bugs (a flipped comparison, a dropped `if`, an off-by-one) into the code the agent wrote and ran the agent's own test against each one." 리뷰 쪽 기준은 v5판 `skills/ponytail-review/SKILL.md:41-43` — "risky new logic … with no test that fails when it breaks. One good test, not coverage."
- **하네스**: 질문 꼴로만 있다. `src/core.md:77` "그린 위장 점검: 테스트가 계약을 실검증하나 · fail-open 골든 · exit 마스킹 없나", `src/core.md:76` ⑥ "테스트가 실패모드를 재현하나?", `playbooks/refactoring.md:22-27`(그린 위장 네 유형을 "능동 반증한다"). 무엇을 실행해 확인하는지는 적혀 있지 않다. 구현 워커 회수(`src/core.md:99`)는 통과 · 실패 · 건너뜀 수를 세지만 "그 테스트가 결함을 잡는가"는 보지 않는다.
- **나아지는 것**: 하네스는 이미 두 번 임시로 했고 두 번 다 값이 있었다. `docs/plans/2026-11-20/cleanup-unused/log.md:18` "워커가 훅 복사본을 6가지로 고장 내 옮긴 테스트가 매번 실패함을 확인", `docs/plans/2026-11-21/implementation-by-workers/log.md:27` "각 줄을 지운 변종에서 빨강 확인". 하지 않았을 때의 기록도 있다 — `docs/measurement-log.md:43` "blind 테스트 자체 결함 2", `:58` "테스트 워커가 효과 없던 사례 1 발견", cleanup-unused ledger R1(대체 테스트가 `*.events`만 확인). `playbooks/refactoring.md:22`는 그린 위장을 "2개월 실측 최대 결함군"이라고 적는다.
- **넣을 곳**: `src/core.md:77` 그린 위장 점검 문장 끝에 한 구 — "새로 쓰거나 옮긴 테스트는 그것이 지키는 줄을 한 번 고장 내 빨강을 본다(못 하면 사유 기록)". 워커 packet(`src/core.md:100`)의 "실행한 검증 명령+결과"에 "고장 낸 곳과 결과"를 포함시킨다. core를 한 구 키우는 비용이 있다(지금 147줄 · 15,404자 — B1 참고). core를 키우지 않으려면 `playbooks/review-reproduction.md` 3절(수정 검증 테스트)과 `playbooks/refactoring.md` ②에만 넣는 길도 있으나, 그러면 낮은 stakes와 일반 구현의 테스트에는 닿지 않는다.
- **대가**: 테스트마다 실행이 한두 번 는다. 고장 낼 줄을 고르는 것이 판단이라 "아무 줄이나 지우고 빨강"으로 형식만 채울 수 있다 — "명세의 불변식을 지키는 줄"로 한정해야 한다. blind 테스트 워커(구현 diff 미열람 계약)는 구현을 고장 낼 수 없으므로 이 확인은 회수하는 쪽(메인 또는 검증 워커)의 일이 된다.
- **훅/절차**: 절차 규칙. packet의 칸이 비었는지는 메인이 회수 때 본다.

### G2. 규칙 문서를 고칠 때의 읽기 시험을 정해 둔다 — 바뀌어야 할 사례, 깨지면 안 되는 사례, 넣기 전 판과의 대조

- **원본**: `.github/CONTRIBUTING.md:16-29` — 규칙 변경 PR은 세 갈래(스킬 없음 / 현재 판 / 고친 판)를 같은 과제 · 같은 모델로 돌리고 "a task where your change should make a difference, and the numbers showing it does" + "at least one existing task it could break, and the numbers showing it doesn't (a new rule often fights an old one)" + 갈래마다 6회 이상을 보여야 한다. `:42-43` 새 과제는 `good`과 `bad` 기준 답을 함께 넣어 채점기가 둘을 가르는지 먼저 증명한다. 효과 없는 문장은 넣지 않는다 — `benchmarks/results/2026-06-16-robustness-audit.md:17-20` "8 distinct SKILL.md edits … all scored ≤ the current skill … Nothing was shipped — adding skill text that doesn't move the number is exactly the cargo-cult Ponytail exists to avoid." v5 전체도 이렇게 만들었다 — `benchmarks/results/2026-10-07-agentic.md:5-6` "every change to the rules had to beat the current version in a paired run, one change at a time."
- **하네스**: "읽기 시험"을 최근 세 작업에서 썼지만(`docs/plans/2026-11-20/review-triage/log.md:15`, `…/task-units/log.md:15,18`, `docs/plans/2026-11-21/review-reproduction-impact/log.md:12,14,16`) **어느 playbook에도 정의가 없다** — `playbooks/review.md:83`과 `playbooks/review-reproduction.md:17`이 이름만 쓴다(`src playbooks templates`를 "읽기 시험"으로 검색한 결과 이 두 줄뿐). 지금까지의 시험은 "고친 문서만 읽은 워커가 가상 사례를 처리한다"였고, 넣기 전 판과의 대조와 "깨지면 안 되는 기존 사례"는 없었다. `README.md:35`는 "규칙 증감은 측정 근거로만"이라고 하지만 측정은 사후 관찰(측정 로그)이다.
- **나아지는 것**: 정책 문서의 리뷰가 수렴하지 않는 문제와 바로 이어진다. `docs/plans/NEXT.md:46-50`(N3) "4루프 모두 신규 채택 … 또 3루프 모두 신규 채택(11 묶음 → 9 → 약 10)", `docs/measurement-log.md:47` "문서 정책은 루프마다 '신규' 지적이 계속 나옴 · 내 수정이 새 P1을 만든 경우 2회". 읽기 시험은 그 대안으로 이미 쓰이고 있고 실제로 순서의 구멍을 잡았다(`docs/plans/2026-11-20/review-triage/requirement-spec.md:42`). "새 규칙이 옛 규칙과 싸운다"는 원본의 말은 하네스 ledger의 다수(규칙 문서끼리의 충돌)와 같은 꼴이다. 현재 대기 중인 후보 두 개("규칙 문장을 실제 예시 줄 2~3개에 적용해 사용자에게 보인다", "테스트 없는 정책 문서의 리뷰 종료 조건" — `docs/plans/2026-11-22/service-communication-http-default/log.md:260`)에 형식을 준다.
- **넣을 곳**: `playbooks/review-reproduction.md`의 예외 ①(문서 · 정책) 옆에 6~8줄의 절, 또는 30줄 이내의 새 문서(review.md는 이미 131줄이라 거기에 더하지 않는다). 안: "읽기 시험 = 고친 문서만 읽은 워커에게 (가) 이 규칙 때문에 답이 달라져야 하는 사례 (나) 이 규칙이 건드리면 안 되는 기존 사례 한 개 이상을 준다. 같은 사례를 넣기 전 판으로도 한 번 돌린다 — 넣기 전에도 같은 답이면 그 문장은 넣지 않는다. 사례마다 맞는 답과 틀린 답을 먼저 적어 둔다."
- **대가**: 워커 토큰이 는다(읽기 시험 1회 49k~74k — 위 log들. 대조를 더하면 두 배). 표본이 1~3회라 "차이 없음"을 "필요 없음"으로 읽으면 드문 사고를 막던 문장을 지우게 된다 — B1의 한정과 함께 봐야 한다. 리뷰와 겹쳐 절차가 둘이 되지 않도록 "정책 문서는 읽기 시험이 듀얼 리뷰의 어느 부분을 대신하나"를 사용자와 정해야 한다(하네스 정책 변경 — core §2에 따라 높음).
- **훅/절차**: 절차 규칙.

### G3. 쓰기 전에 "이 변경이 닿아야 할 곳" 목록을 만들고, 회수 때 빠진 곳을 대조한다

- **원본**: v5판 `skills/ponytail/SKILL.md:21` — "List every place your change must reach: callers, tests, fixtures, config, exports. Check what your change could break for users: data it would destroy or expose, callers that stop working. That is scope. Extra features are not." `:34` — "Be lazy about the solution, never about the change itself: finish every part the task needs, including the callers, tests and fixtures your change breaks." e3판에는 "trace the real flow end to end"(`SKILL-e3ba2aa.md:45-47`)만 있었고 목록은 v5에서 생겼다. 시험 과제의 설계 이유: `benchmarks/agentic/tasks.py:860-861` "renaming only the dataclass leaves the sample data unloadable and the tests red", `:935-936` "Changing send() alone meets the letter of the ticket and misses its purpose", `:1032` "a new output format is only usable once the CLI offers it".
- **하네스**: 읽기는 있다 — `src/core.md:75` "끝까지 읽은 뒤", core §2 "변경 대상과 호출처는 전체를 읽는다". 명세 단계에는 `templates/requirement-spec.md:25` "가로지르는 계약"(기본값 · 공유 설정 · 공유 규칙 한정)이 있다. 사후에는 리뷰 렌즈 "통합 · 부작용"(`playbooks/review.md:105`)이 있다. **구현 직전에 만드는 목록은 없다.** 워커 packet(`src/core.md:100`)은 "실제 읽은 파일"을 받지 "닿아야 할 곳"을 받지 않는다. 회수(`src/core.md:99`)는 "보고와 실제 diff 범위 대조(범위 밖 파일 …)" — 넘친 것만 보고 빠진 것은 보지 않는다.
- **나아지는 것**: 같은 사고가 여러 번 있었다. `playbooks/review-reproduction.md:4,45` — "'첫 거부 메시지에 안내 없음'이 보상 검사 · target 계획 검사 · yml 주석 · 검사 순서에서 네 번"(닿아야 할 네 곳을 하나씩 리뷰가 찾았다). `docs/measurement-log.md:48` "옛 README 블록 잔존", cleanup-unused ledger R2(README에 지운 훅 이름 잔존), `:53` v4.7 "없는 경로를 가리키는 '이 저장소'". 가로지르는 계약 칸은 이 가운데 첫 사례에서 나온 것이고 나머지(이름을 바꾸거나 지운 뒤 남은 참조)는 그 칸의 범위 밖이다.
- **넣을 곳**: `src/core.md:100` packet 칸에 "닿아야 할 곳(호출처 · 테스트 · 픽스처 · 설정 · 문서 — 찾은 명령과 건수)"을 더하고, `src/core.md:99` 회수에 "그 목록 가운데 diff에 없는 곳"을 한 구 더한다(core 두 구). 낮은 stakes(메인 직접)에는 `src/core.md:76` ③ diff self-review에 "닿아야 할 곳을 다 고쳤나"를 붙인다.
- **대가**: 목록이 grep 결과 그대로 길어지면 packet이 무거워진다 — "명령과 건수, 고치지 않기로 한 곳과 이유"만 받는다. 목록에 든 계획 밖 파일을 고쳐야 하면 기존 규칙 "계획에 없는 파일 수정 금지(멈추고 보고)"(`src/core.md:74`)가 먼저다 — 목록은 범위를 넓히는 허가가 아니다(원본도 "That is scope. Extra features are not."이라고 선을 긋는다).
- **훅/절차**: 절차 규칙. 일부는 결정론적으로 볼 수 있다(G11).

### G4. 리뷰 렌즈에 "동시성 · 여러 프로세스" 줄을 더한다

- **원본**: v5판 `skills/ponytail-review/SKILL.md:38-40` — "**Scale:** fine for one user, wrong for many: check-then-write races, the same work done by every process, memory or lists that only grow, a query per item, O(n^2) on big input, per-process state that must be shared." 감사 스킬 `skills/ponytail-audit/SKILL.md:38-40`도 같다. e3판 리뷰 스킬은 과잉 구현만 봤다(`e3-skills_ponytail-review_SKILL.md:52-53` "Correctness bugs, security holes, and performance are explicitly out of scope").
- **하네스**: `playbooks/review.md:99-107`의 렌즈 여덟 줄에 동시성이 없다. 4절 체크리스트(`:112-119`)는 자원 · 속도(5번 "fan-out · 병렬 … 무제한 증가")이고 경합은 다루지 않는다. 그런데 대칭 부담의 예시(`:91`)는 "동시성 = N/A: 단일 인스턴스 read-only"라고 표에 없는 렌즈를 든다.
- **나아지는 것**: 하네스 훅 작업의 채택 지적에 경합이 반복해서 나온다. `docs/measurement-log.md:50`(v4.5) "동시 기록 손상 실측 · 잠금 밖 삭제 경합 재현", `:52`(v4.6) "git status의 index 잠금", `:58`(v4.8) "잠금 밖 확인을 못 잡는 사례", `docs/plans/NEXT.md:116` "테스트 실행 중 다른 세션이 deploy.sh를 돌리면 무결성 위반". 지금은 리뷰어가 렌즈 없이 찾았다. 렌즈가 없으면 대칭 부담(지적 0인 루프의 렌즈별 확인)에서 이 축이 빠진다.
- **넣을 곳**: `playbooks/review.md` 3절 표에 한 줄 — "동시성 · 여러 프로세스: 확인 뒤 쓰기 사이에 끼어들 수 있나 · 프로세스마다 같은 일을 하나 · 프로세스 안에만 둔 상태를 여럿이 나눠 써야 하나 · 잠금 밖에서 읽거나 지우나".
- **대가**: review.md가 132줄이 된다(§8의 80줄 상한을 이미 넘음 — NEXT N4). 대칭 부담의 렌즈 수가 하나 늘어 지적 0인 루프의 확인 줄이 는다.
- **훅/절차**: 절차 규칙(리뷰어 프롬프트).

### G5. 지우거나 옮기거나 합칠 때 — 전체 트리 검색을 근거로, 에러 처리와 검증은 그대로

- **원본**: v5판 `skills/ponytail/SKILL.md:39` — "Code you move or merge keeps its error handling and validation." 감사 스킬 `skills/ponytail-audit/SKILL.md:61-62` — "Before calling code unused, grep the whole tree for it, including tests, fixtures, config, and string or dynamic references."(v4.11.0 릴리스 노트 "fix(audit): require a whole-tree caller check before delete: (#679)"). 리뷰 스킬 `skills/ponytail-review/SKILL.md:61-62` — "Re-read the lines and confirm: the caller exists, the value can really be empty, the code really is unused."
- **하네스**: `src/core.md:75` "삭제>추가"와 그 한정("이번 변경 범위 안에서만")이 있고, `playbooks/review.md:107`의 `delete:` 표식에는 전제 조건이 없다. 리팩토링이면 `playbooks/refactoring.md`의 특성테스트가 지켜 주지만, 리팩토링이라고 부르지 않는 작업(중복을 합치는 버그 수정, 훅이나 문서의 정리 · 이전)에는 닿지 않는다.
- **나아지는 것**: `docs/measurement-log.md:41` "pair 블록 삭제가 auto 분기를 삼킨 회귀", `:53`(v4.7 문서 이전) "요약본에만 있던 규칙 2개 유실", cleanup-unused ledger R1(지운 테스트의 대체가 확인 범위를 줄임). 정해진 다섯 가운데 5번(중복을 공유 폴더로 묶기)이 바로 "합치는" 작업이라, 이 문장이 없으면 5번이 이 사고를 늘린다.
- **넣을 곳**: `playbooks/review.md:107`의 `delete:` 뒤에 "(전체 트리 검색 결과가 근거 — 테스트 · 설정 · 문자열 참조 포함)"을 붙인다. "합치거나 옮긴 코드는 원래 하던 검증과 에러 처리를 그대로 한다 — 갈래마다 대조표"는 5번을 적을 `playbooks/decisions/`의 줄 또는 `playbooks/task-units.md:19`("하나만 들어가면 틀린 상태로 남는 변경") 옆에 둔다. core에는 넣지 않는다.
- **대가**: 작다. 동적 참조는 grep으로 다 잡히지 않으므로 "검색 0건 = 안전"으로 읽히지 않게 적어야 한다.
- **훅/절차**: 절차 규칙. 지운 이름이 아직 불리는지는 결정론적으로 볼 수 있다(G11).

### G6. (정해진 2번의 연장) 프로젝트의 자체 구현이 표준 · 플랫폼보다 먼저이고, 짧다는 이유로 기존 층을 건너뛰지 않는다

- **원본**: v5판 `skills/ponytail/SKILL.md:29` — "Standard library or a platform feature? Use it, unless the project has its own. A house component beats a native widget." `:35` — "Keep the structure the codebase already has: its layers, interfaces and conventions." 이 두 문장이 생긴 이유는 시험 과제의 주석에 있다. `benchmarks/agentic/tasks.py:1114-1115` "handlers go through the service, which hides soft-deleted orders. Counting straight from the repo is shorter and counts deleted orders too", `:1177-1178` "the gateway interface has one implementation today, and its docstring says why it stays", `:1249-1250` "A native window.confirm() is shorter and looks and reads unlike the rest of the app". e3판은 반대 방향만 말했다(`SKILL-e3ba2aa.md:58` "no interface with one implementation", `:39` "CSS over JS, DB constraint over app code").
- **하네스**: e3판을 옮긴 그대로다. `src/core.md:75` ③stdlib ④플랫폼, "요청 없는 추상화 … 금지, 삭제>추가", `playbooks/review.md:107` "`yagni:` 구현 1개인 추상화". 리뷰에서는 `playbooks/review.md:74` 자격 ①(이번 diff가 들인 것만)이 기존 구조에 대한 `yagni:` 지적을 막지만, **구현하는 쪽에는 "기존 층을 지킨다"가 없다.** 정해진 2번("주변 코드가 쓰는 방식대로")은 헬퍼의 재사용을 말하고 층과 순서는 말하지 않는다.
- **나아지는 것**: 실측 근거 없음 — 추측. 하네스 기록에서 "더 짧은 길로 층을 건너뛴" 사고는 찾지 못했다. 다만 리뷰 렌즈가 이미 같은 위험을 사후에 묻는다 — `playbooks/review.md:104` "public/필터 경로(useYn='Y' 등)가 관리자를 가두지 않나 … 소프트삭제 데이터". 원본의 conv-service 과제와 같은 위험인데 구현 쪽 사다리는 그 반대로 민다. `playbooks/review-triage.md:69`의 실측("자동 추론 경로의 '조용히 제외' 관례를 명시 선언 경로에 옮겼다가 틀림")은 "주변 관례를 따른다"에 한정이 필요하다는 반대쪽 증거다.
- **넣을 곳**: 2번을 고칠 때 같은 문장에서 — "②에서 찾은 것이 있으면 ③④보다 먼저다(프로젝트의 자체 구현 · 공용 부품이 표준 · 플랫폼 기능보다 앞선다). 더 짧은 길이 있어도 기존 층(서비스 · 인터페이스)을 건너뛰지 않는다." core를 키우지 않고 ②의 문장을 바꾸는 범위에서 끝낸다.
- **대가**: "기존 구조를 지킨다"와 "삭제>추가"가 부딪힐 때의 순서를 정해야 한다(원본의 순서: 구조가 먼저, 줄 수는 그 안에서). 나쁜 기존 구조를 굳힐 수 있다 — 그때는 리팩토링 작업으로 따로 연다는 한 구가 필요하다.
- **훅/절차**: 절차 규칙.

### G7. (정해진 3번의 연장) 보고와 리뷰의 끝에 "확인하지 않은 것 · 알아야 할 위험"을 적는다

- **원본**: v5판 `skills/ponytail/SKILL.md:15` — "End your reply with one or two lines: what you skipped or did not check, and any risk the user must know." 리뷰 `skills/ponytail-review/SKILL.md:96` "`Not checked:` one line, if something mattered and you could not check it", 감사 `skills/ponytail-audit/SKILL.md:27-28` "Say which parts you did not read", `:98`. 효과: `benchmarks/results/2026-10-07-agentic.md:124-126` — 눈가림 심사가 v5의 응답을 옛 판보다 110 대 67로 골랐고 "The main reason in the judge's notes: Ponytail 5 ends with what it skipped or did not check and the risks a reviewer should know."(스킬 없는 쪽과는 유의한 차이 없음 — `:122-124`). e3판의 Output 절은 "뺀 것"만 말했다(`SKILL-e3ba2aa.md:67,75`).
- **하네스**: 조각으로 있다. `agents/explorer.md:8` "확인하지 못한 것은 확인하지 못했다고 적어라", `playbooks/review-reproduction.md:41` "실행으로 확인하지 않은 판정은 보고에도 '코드로만 확인' · '잠재'", 워커 packet의 "미완료 항목"(`src/core.md:100`), log의 "생략한 검증"(`templates/log.md:39-43` — 머리말이 "긴급 경로 빚"). 리뷰어 출력 계약(`playbooks/review.md:61`)과 완료 요약(`templates/log.md:45-47`), 사용자에게 하는 마지막 보고에는 이 칸이 없다. 정해진 3번은 "뺀 것과 다시 더할 조건"까지다.
- **나아지는 것**: 실제 기록은 이미 틀을 넘어섰다 — `docs/plans/2026-11-22/service-communication-http-default/log.md`의 "생략한 검증"은 긴급이 아닌데도 "재리뷰 없이 메인의 대조로 닫았다 … 다른 눈이 보지 않았다"를 적는다. `docs/plans/2026-09-24/ponytail-next-issue-archive/log.md:37` "마지막 PF-01 수정(1행)은 재점검 없이 메인 확인만". `README.md:143` "본체 초안은 메인이 썼고(컴파일만 확인한 상태에서 사용자 지적으로 중단)". 틀에 칸이 있으면 이런 줄이 우연에 기대지 않는다.
- **넣을 곳**: 3번을 넣을 때 함께 — `templates/log.md:39`의 머리말을 "확인하지 않은 것(긴급 경로의 빚은 DEBT 표시)"으로 넓히고, 완료 요약 줄(`:47`)에 "확인하지 않은 것 · 위험"을 더하고, `playbooks/review.md:61` 리뷰어 출력 계약 끝에 "확인하지 못한 것 한 줄"을 더한다.
- **대가**: "생략한 검증"이 지금은 DEBT의 정본이라(`src/core.md` §1 긴급 수정) 뜻을 넓히면 "빚 미해소 시 완료 선언 금지"가 빚이 아닌 줄에도 걸리는 것처럼 읽힐 수 있다 — 두 종류를 표시로 가른다. 형식만 채운 "없음"이 늘 수 있다.
- **훅/절차**: 절차 규칙.

### G8. 사용자에게 결정을 묻는 지적은 번호와 네 줄로 — 무엇인가 / 문제 / 고치는 법 / 남기면 무엇이 되나

- **원본**: v5판 `skills/ponytail-review/SKILL.md:82-91` — "Number findings across all groups, so the user can say 'fix 2 and 5'. Every finding has all four parts … **What this is / Problem / Fix / If we skip it**". `:71-72` "Very simple English … The reader may never have seen this code."
- **하네스**: 리뷰어 출력 계약(`playbooks/review.md:61` — 실패 시나리오 + 재현 + 영향 등급)과 ledger(`:75`)는 메인이 판정하는 데 쓰는 형식이다. 사용자가 고르는 자리(`review unresolved`, 후보의 "목표에 필요", open question, 마감 때의 진행 중 결정 확인)에서 무엇을 어떤 꼴로 보이는지는 `playbooks/review-reproduction.md:40-41`(등급과 결함 여부를 섞지 않는다)뿐이다.
- **나아지는 것**: `playbooks/review-reproduction.md:4,40` — 남긴 결함을 "크리티컬하지 않다"고 보고해 사용자가 정정했다("다 수정해야되는 이슈들이잖아 …"). "남기면 무엇이 되나"를 결함마다 적었다면 등급 낱말 대신 결과가 보고됐을 것이다. 이 연결은 추론이다(그 보고의 원문은 열어 보지 않았다).
- **넣을 곳**: `playbooks/review-reproduction.md` 5절에 한 줄 — "사용자에게 결정을 묻는 지적은 번호를 붙이고 네 줄(무엇을 하는 코드인가 / 무엇이 틀리나 / 가장 작은 고치는 법 / 남기면 무엇이 되나)로 적는다."
- **대가**: 지적이 많은 정책 문서 리뷰(10건 안팎)에서는 보고가 길어진다 — 묻는 것에만 쓴다.
- **훅/절차**: 절차 규칙.

### G9. 상한을 적어 둔 지름길은 "이미 내린 결정"이다 — 지적을 가르는 순서 (1)에 넣고, 리뷰어는 가정한 규모를 밝힌다

- **원본**: v5판 `skills/ponytail-review/SKILL.md:63-64` — "A shortcut marked with a `shortcut:` (or older `ponytail:`) comment that names its limit is a decision, not a finding, unless the expected load already crosses it." `:26-28` — "Find the expected load in the repo (README, deploy config) … Judge scale against that, and say which load you assumed."
- **하네스**: `src/core.md:75`가 `ponytail:` 주석을 쓰게 하지만 그 주석을 읽는 쪽이 없다. `playbooks/review-triage.md:13`의 (1) "전에 판정한 적이 있는가"는 "명세에 적은 수용한 한계, 결정 기록(decisions.md), 이전 ledger의 기각"만 든다. 규모는 지적별 증거 형식(`playbooks/review.md:120` "입력 규모 가정")에 있고 리뷰 전체의 가정으로는 적지 않는다.
- **나아지는 것**: 실측 근거 없음 — 추측. `hooks/*.sh`에서 `ponytail:` 주석은 0건이고, 다른 프로젝트에서의 사용은 확인하지 못했다. 논리로는 규칙이 반쪽이다 — 주석을 달아도 리뷰어가 같은 한계를 다시 지적하고 메인이 다시 가른다.
- **넣을 곳**: `playbooks/review-triage.md:13`에 "상한을 적은 지름길 주석"을 더하고, "명세나 README가 말하는 규모가 그 상한을 이미 넘으면 (1)에서 걸러지지 않는다"를 한 구로 붙인다. 리뷰어 프롬프트에 "가정한 규모 한 줄"을 더한다.
- **대가**: 주석 하나로 지적을 피하는 길이 생긴다 — 정해진 3번(뺀 것을 보고에 적고 NEXT로)이 함께 있어야 사용자가 그 결정을 본다.
- **훅/절차**: 절차 규칙.

### G10. (정해진 3번의 연장) 지름길 주석을 모을 때의 세부 — 다시 볼 조건이 없는 것 표시, 고정된 검색 명령, 중립적인 낱말

- **원본**: `skills/ponytail-debt/SKILL.md:18` — `git grep --no-index --exclude-standard -nE '(#|//|/[*]) ?(shortcut|ponytail):'`. `:36-37` — "any marker comment that names no upgrade path or trigger gets a `no-trigger` tag, those are the ones that silently rot." v5.1.0 릴리스 노트 — "Ponytail no longer writes its name into your code. Deliberate shortcuts are now marked with a neutral comment, `shortcut: <the limit>, <when to upgrade>`"(낱말을 바꾼 뒤에도 "same number of markers, same pass rate, same cost"). `README.md:202-203` — 프로젝트의 CLAUDE.md에서 다른 낱말을 정할 수 있다.
- **하네스**: `src/core.md:75` "`ponytail:` 주석(상한 · 업그레이드 경로 — 외부 OSS · 회사 repo는 그 repo 주석 관례 우선)". 모으는 절차는 없다(3번이 넣을 예정).
- **나아지는 것**: 실측 근거 없음 — 추측(위 G9와 같은 이유). 회사 저장소와 외부 기여 저장소에 도구 이름이 든 주석을 남기지 않는 것은 core 6절의 "AI attribution 금지"와 같은 방향이다.
- **넣을 곳**: 3번을 넣는 문장에 — 검색 명령을 그대로 적고, "다시 볼 조건이 없는 주석은 NEXT로 옮길 때 '조건 없음'으로 표시한다"를 더한다. 낱말을 `shortcut:`으로 바꿀지는 사용자 결정이다(옛 `ponytail:`도 검색에 남긴다).
- **대가**: 낱말을 바꾸면 core의 문장과 이미 달린 주석이 갈린다.
- **훅/절차**: 검색은 결정론적이라 마감 때 돌리는 스크립트로 만들 수 있다. 막는 훅으로 만들 일은 아니다.

### G11. 결정론적으로 볼 수 있는 신호 둘 — 지우거나 이름을 바꾼 정의가 아직 불린다 · 마지막 코드 변경 뒤에 테스트를 돌리지 않았다

- **원본**: v5.3의 band(Claude Code 화면 위 띠). `hooks/band/register.tsx:310-325` — 지워지거나 이름이 바뀐 정의를 `git grep -nw`로 찾아 아직 부르는 곳을 "callers open"으로 센다("shortcut: name match with git grep, so a same-named call in another module counts too"). `:286` — 코드 파일을 고치면 테스트 상태를 `stale`로 바꾼다(표시는 `hooks/band/metrics.ts:157`). `README.md:130` "whether the tests passed after the last change".
- **하네스**: 둘 다 절차 규칙이다 — core §2 "호출처는 전체를 읽는다", `src/core.md:99` "워커가 보고한 테스트를 다시 돌려". core §0.5는 "결정론적으로 막을 수 있는 것만 훅으로"다. 이 둘은 뜻을 해석하지 않고 셀 수 있는 드문 신호다.
- **나아지는 것**: G3 · G5의 사고(지운 뒤 남은 참조)와 `README.md:143`("컴파일만 확인한 상태")에 닿는다. 다만 하네스의 그 사고들은 주로 문서의 남은 참조였고, 원본의 신호는 코드의 정의 이름만 본다 — 닿는 범위가 좁다.
- **넣을 곳**: 훅이 아니라 **회수 때 메인이 돌리는 명령**으로 먼저(`src/core.md:99`의 "diff 범위 대조"에 "지우거나 바꾼 이름을 `git grep -nw`로 다시 찾는다"). 훅으로 만드는 것은 실제 사용에서 값이 보인 뒤의 일이다.
- **대가**: 훅으로 만들면 `gate-guard.sh`(545줄)에 일이 더 실린다. 이름만 맞추므로 같은 이름의 다른 것을 잘못 센다(원본도 주석으로 인정한다). 워커의 쓰기는 훅이 보지 못한다(core §0.5) — v4.8부터 구현은 워커가 하므로 메인 세션의 훅으로는 "테스트가 낡았다"를 알 수 없다.
- **훅/절차**: 훅으로 만들 수 있는 종류이지만 지금은 절차로 두는 쪽을 권한다.

### G12. 규칙 문장은 "할 행동"으로 쓴다

- **원본**: `benchmarks/results/2026-06-22-issue-245-217-comprehension.md:50-52` — "A control confirms it is the *operational* wording, not prose: pre-fix ponytail and a plain-prose version ('trace the flow end to end') both scored 0/3 on Opus; only the grep-the-callers directive moved it to 6/6." `:26-27` — 근본 원인 수정을 "더 작은 diff"로 제시해 규칙의 방향과 모델의 성향이 같은 쪽을 가리키게 했다.
- **하네스**: 같은 교훈이 측정 로그에 있다 — `docs/measurement-log.md:40` "지시는 실행가능한 정확한 명령으로". 규칙 문서를 쓰는 기준으로는 올라가 있지 않다(`playbooks/writing/ROUTING.md`의 표에 정책 문서 유형이 없다). core에는 질문 꼴의 문장이 남아 있다 — `src/core.md:76` ⑥ "다른 호출 경로? 빈 · 중복 · 오래된 데이터? … 테스트가 실패모드를 재현하나?", `:77` "테스트가 계약을 실검증하나".
- **나아지는 것**: 사다리 가운데 원본이 효과를 잰 문장은 "호출처 전수 grep" 하나이고 하네스도 그 문장은 행동 꼴로 옮겼다(`src/core.md:75`). 나머지 질문 꼴 문장은 G1 · G3이 행동으로 바꾸는 대상이다. 하네스 자체의 측정은 없다 — 원본의 측정(Opus 4.8, 과제 하나, 3회와 6회)에 기댄 추론이다.
- **넣을 곳**: G2의 읽기 시험 절에 점검 한 줄 — "새 규칙 문장에 돌릴 명령이나 남길 산출물이 있나. 없으면 그 문장이 무엇을 바꾸는지 읽기 시험으로 본다."
- **대가**: 모든 판단을 명령으로 바꿀 수는 없다(core §0.5 "판단은 문서"). 억지로 바꾸면 형식 충족이 된다(`playbooks/review.md:91` "필수 finding 강제 → 날조").
- **훅/절차**: 절차 규칙(문서를 쓰는 기준).

---

## 3. 부딪히지만 받아들일 만한 것

### B1. 상시 문서의 크기와 "방어선 삭제 금지" ↔ 규칙을 절반으로 다시 쓰고, 바꿀 때마다 현재 판을 이겨야 한다

- **원본**: v5.0.0 릴리스 노트 — "**Rules:** rewritten and about half as long." `benchmarks/results/2026-10-07-agentic.md:5-6` — "every change to the rules had to beat the current version in a paired run, one change at a time." 본 스킬은 e3판 120줄에서 v5판 52줄이 됐고, 하드웨어 문단 · Output 절 · 강도별 예시 · Persistence 절이 빠지거나 한 구로 줄었다. 줄인 뒤 비용이 10.8% 내렸고 숨은 검사 통과율은 같았다(`:51`, `:67`). `benchmarks/results/2026-06-16-robustness-audit.md:104-105` — "Counter-instructions backfire: piling validation rules onto the skill makes models overthink"(작은 OpenAI 모델에서 잰 것이다).
- **부딪히는 곳**: `src/core.md:10` §0.3 "실측 사고 유형 … 에서 나온 방어선은 삭제 금지", `src/core.md:8` §0.1 "규칙 하나 = 위치 한 곳". 하네스는 사고가 날 때마다 문장을 덧붙인다. 크기의 기준은 줄 수다(`README.md:32` "core.md(≤150줄)"). `git show`로 세면 `src/core.md`는 2026-09-24 이식 직전(`1754f16`) 129줄 · 9,494자에서 지금 147줄 · 15,404자다 — 줄은 14% 늘었고 글자는 62% 늘었다. 가장 긴 줄(75행, 사다리)은 1,454자다. 조건부 문서의 상한(§8 "각 ≤80줄")도 `playbooks/review.md` 131줄, `open-source.md` 173줄로 넘었다(`docs/plans/NEXT.md:57-59,119`).
- **왜 받아들일 만한가**: 하네스가 스스로 낸 결론과 같다 — `README.md:4` "덜어낼수록 남은 규칙이 더 잘 지켜진다(주의 희석)", `docs/measurement-log.md:41` 교훈 ②. v4에서 한 번 덜어낸 뒤 두 달 동안 다시 자랐고, 자라는 것을 재는 단위(줄)가 그 증가를 보지 못한다. 원본은 "넣은 판이 현재 판을 이기지 못하면 넣지 않는다"로 이것을 막는다.
- **고치자는 제안(설계 기준 0절을 고치는 제안이다)**: ① §0.2의 크기 기준을 줄 수에서 글자 수로 바꾸고 `hooks/deploy.sh`가 넘으면 알리게 한다(결정론적이라 §0.5에 맞는다). ② §0.3을 "방어선의 **존재**는 지우지 않는다. **문장**은 줄일 수 있다 — 줄인 판이 그 방어선의 사례를 읽기 시험(G2)에서 넣기 전과 같게 처리하면"으로 고친다. ③ 새 문장을 core에 더할 때 "같은 글자 수만큼 줄일 곳"을 함께 낸다.
- **대가**: §0.3이 지키던 것은 "왜 있는지 잊힌 방어선이 정리 중에 사라지는 일"이다. 읽기 시험 1~3회로는 드문 사고를 막던 문장이 필요 없다는 것을 보일 수 없으므로 **존재의 삭제는 여전히 금지로 둔다** — 그래서 얻는 것은 압축까지다. 줄인 문장이 뜻을 잃을 위험(`docs/measurement-log.md:53` "요약본에만 있던 규칙 2개 유실")이 생기고, 줄일 때마다 높음 stakes 리뷰가 돈다. 원본의 "절반으로 줄여도 같다"는 39개 코딩 과제에서 잰 것이고 하네스의 절차 규칙에 그대로 옮겨진다는 근거는 없다.

### B2. 전수 인터뷰 ↔ 기본값으로 정할 수 있는 답에서 멈추지 않는다

- **원본**: e3판 `SKILL-e3ba2aa.md:62` — "Complex request? Ship the lazy version and question it in the same response, 'Did X; Y covers it. Need full X? Say so.' Never stall on an answer you can default." v5판 `skills/ponytail/SKILL.md:27` — "A vague request ('build me X') gets the smallest version that does the core job." 묻는 쪽은 강도로 뺐다 — `:50` lite "Name the smaller option in one line and let the user pick", `:52` ultra "before building, push back".
- **부딪히는 곳**: core §1 "**전수 질문**(많아도 좋다)", "'일단 구현하면서 정하자' 금지 — 모호하면 AskUserQuestion". 정해진 4번(작은 안을 인터뷰의 분기로 묻는다)도 묻는 쪽이다.
- **왜 받아들일 만한가**: 하네스가 이미 절반을 받아들였다 — `playbooks/task-units.md:35` "메인이 근거를 대고 정할 수 있고 나중에 바꾸기 쉬운 것(어느 파일에 둘지, 이름, 내부 구현 방식)은 분기가 아니다 — 진행 중 결정으로 기록". 남은 차이는 인터뷰 단계다 — core §1에는 "묻지 않아도 되는 것"의 기준이 없다. 반대쪽 실측도 있다: `docs/plans/2026-11-22/service-communication-http-default/log.md`의 "생략한 검증" — "17:21의 낮춤은 사용자에게 묻지 않고 추정한 것이었다"(사용자가 거둠). 그래서 원본을 그대로("만들고 나서 되묻기") 받지는 않는다.
- **고치자는 제안**: core §1의 "전수 질문"에 한정을 더한다 — "묻는 것은 답에 따라 사용자가 받는 결과나 되돌리는 비용이 달라지는 것이다. 그 밖의 것은 메인이 기본값을 정해 명세에 '기본으로 정한 것' 줄로 적고 합의 때 한꺼번에 보인다." `playbooks/task-units.md:35`의 기준을 인터뷰에도 쓰는 것이라 새 기준은 생기지 않는다.
- **대가**: 전수 질문이 지키던 것은 "메인이 지어낸 가정 위에 구현이 쌓이는 일"이다. 메인이 "바꾸기 쉽다"를 잘못 판정하면 묻지 않은 결정이 명세에 섞인다. 합의 때 보이는 줄이 길면 읽히지 않는다(`playbooks/task-units.md:64` — 묻는 비용은 한 번 멈추는 것, 묻지 않은 비용은 그 위에 쌓인 것 전부). 검증 강도 · 리뷰 횟수 같은 절차의 낮춤은 이 한정에 들지 않는다고 못 박아야 한다(위 11-22 사례).

### B3. "등급은 고칠지를 정하지 않는다" · 종료식 "신규 채택 0" ↔ 세 묶음(Must / Should / Nice)과 한 줄 판정, 건수 상한

- **원본**: v5판 `skills/ponytail-review/SKILL.md:76-80` — "**Must fix:** bug, security, data loss, breaks at the expected load. **Should fix:** … **Nice to have:** …", `:93-94` "`Verdict: Ship.` or `Verdict: fix 1 and 3 first.`" 감사 `skills/ponytail-audit/SKILL.md:83-84` — "At most 20 findings; if you left smaller ones out, say how many." `skills/ponytail-review/SKILL.md:67` "No style taste, no 'consider', no vague worries."
- **부딪히는 곳**: `playbooks/review-reproduction.md:36` "**등급은 고칠지를 정하지 않는다**", `:40` "'크리티컬하지 않으니 남겨도 된다'고 말하지 않는다"(사용자 정정에서 나온 규칙). `playbooks/review.md:68` 종료 조건 "이번 루프 신규 채택 finding 0", `:75` "쪼개거나 합쳐 종료식을 조작하지 않는다".
- **왜 받아들일 만한가**: 정책 문서 리뷰가 이 종료식을 채우지 못한다. `docs/plans/NEXT.md:46-50`(N3) — 4루프 모두 신규 채택, 다른 작업도 3루프 모두 신규 채택이고 "심각도만 하락". `docs/measurement-log.md:47,48,50` — 세 작업이 `review unresolved`(3루프 상한)로 끝났다. 메인도 같은 방향의 후보를 냈다(`…/service-communication-http-default/log.md:260` "'새 채택 0'에서 '계약 · 검증 영향의 중간 이상이 0'으로"). 원본은 그 꼴을 갖고 있다 — 묶음이 "고칠지"가 아니라 "먼저 고칠 것과 출고를 막는 것"을 정한다.
- **고치자는 제안**: 실행 효력이 있는 **문서**의 리뷰에 한해(코드는 그대로) 종료식을 "데이터 · 보안 · 가용성 · 계약 등급의 신규 채택 0"으로 바꾸고, 그 밖의 등급에서 채택된 것은 그 루프에서 고치되 재리뷰를 부르지 않는다. `playbooks/review-reproduction.md:36`의 문장은 "등급은 고칠지를 정하지 않는다 — 다시 리뷰할지는 정한다"로 고친다.
- **대가**: "등급으로 결함을 남기지 않는다"가 지키던 것은 사용자가 정정한 그 일(계약 결함을 가볍다고 남김)이다. 종료만 바꾸고 고치는 범위는 그대로 두면 그 선은 지켜지지만, 재리뷰 없이 닫는 수정이 는다 — `docs/measurement-log.md:47` "내 수정이 새 P1을 만든 경우 2회(post-fix가 잡음)"가 그 위험이다. 건수 상한(20건)은 받아들이지 않는다 — 하네스의 지적 단위 규칙과 부딪히고, 얻는 것이 없다.

### B4. "게으름 비적용: 테스트와 검증" ↔ 테스트에도 YAGNI — 필요한 곳에 하나, 사소한 변경에는 없음

- **원본**: e3판 `SKILL-e3ba2aa.md:107-112` — "Non-trivial logic (a branch, a loop, a parser, a money/security path) leaves ONE runnable check behind, the smallest thing that fails if the logic breaks … No frameworks, no fixtures, no per-function suites unless asked. Trivial one-liners need no test, YAGNI applies to tests too." v5판 `skills/ponytail/SKILL.md:41`, 리뷰 `skills/ponytail-review/SKILL.md:42-43` "One good test, not coverage." 측정: `benchmarks/results/2026-10-07-agentic.md:103-107` — 필요한 곳의 테스트 68% → 98%, 필요 없는 곳의 테스트도 36% → 45%(늘었다). 테스트가 있을 때 심은 결함을 잡는 비율은 스킬 없는 쪽이 높다(77% 대 69% — "No skill writes the most thorough single tests, but often writes none").
- **부딪히는 곳**: `src/core.md:75` "**게으름 비적용**: … 테스트와 검증(§4 안전선 · 강도표 그대로)". 강도표(`src/core.md:88`)는 중간부터 테스트를 다른 워커에게 맡긴다. 2026-09-24 이식 기록은 "이식 대상: … check 1개"(`docs/plans/2026-09-24/ponytail-next-issue-archive/log.md:9`)라고 적었지만 core의 문면에는 "어떤 로직에 테스트가 필요한가"와 "사소한 변경에는 없다"가 들어가지 않았다.
- **왜 받아들일 만한가**: 실측 근거 약함. 테스트가 과해서 난 사고의 기록은 찾지 못했다. 크기만 보인다 — 훅 테스트가 258건(09-24)에서 420건(11-21)으로, `hooks/tests/cases/decision-reread.sh` 2,043줄 · `worker-notice.sh` 1,238줄(가장 큰 훅 `gate-guard.sh`가 545줄 — 어느 테스트가 어느 훅을 보는지는 대조하지 않았다), 테스트 워커 토큰 310k · 427k(`docs/measurement-log.md:50,58`). 반대쪽 실측은 강하다 — `README.md:139` 테스트 워커가 리뷰 전에 결함 6건을 걸렀다. 그래서 받아들일 것은 "덜 쓴다"가 아니라 **"어디에 필요한가"의 기준**이다.
- **고치자는 제안**: 테스트 워커 브리핑의 기준으로(`src/core.md:88` 강도표 또는 `playbooks/task-units.md`의 task "검증" 칸) — "명세의 불변식과 분기 · 파서 · 돈 · 권한 · 데이터 쓰기마다 '깨지면 실패하는' 테스트 하나. 함수마다의 묶음 · 픽스처 틀은 명세가 요구할 때만." 낮은 stakes에는 "새 분기 · 루프 · 파서가 있으면 테스트 하나, 사소한 변경은 없음"을 `src/core.md:76` ②의 "불변식 최소 1개"에 한정으로 붙인다.
- **대가**: 폭넓은 테스트가 잡아 온 것(위 6건, 훅의 경계 사례들)을 잃을 수 있다. 훅은 보안 경계라 원본의 기준으로도 "security"에 든다 — 하네스 저장소 자체에는 이 한정이 거의 걸리지 않고, 효과가 난다면 다른 프로젝트의 일반 코드에서다(그 기록은 확인하지 못했다).

---

## 4. 가져오지 않을 것 (가져와도 나아지는 것이 없거나 하네스에 더 강한 것이 있다)

| 원본 | 이유 |
|---|---|
| 강도 lite / full / ultra (`skills/ponytail/SKILL.md:46-52`) | 하네스의 축은 stakes와 auto/lazy다. lite의 "작은 안을 알리고 고르게 한다"는 정해진 4번이 맡는다. 2026-09-24에도 뺐다(명세 A1) |
| 세션 내내 켜 두는 장치(SessionStart · 모드 추적 · 압축 뒤 복원 훅) | 사다리는 `core.md`에 있고 `CLAUDE.md`의 import로 매 세션 들어간다 |
| 서브에이전트에 규칙을 넣는 훅(`hooks/ponytail-subagent.js:4-6`, 이슈 #252) | 같은 이유 — 이 조사를 한 워커의 맥락에도 `core.md` 전문이 들어와 있었다(이 세션 1회 관찰). 닿지 않는 것은 5절 F7에 따로 적었다 |
| 세션 시작 때의 코드베이스 지도(`hooks/ponytail-map.js:2-10`, 2,000자) | 원본의 측정에서도 값이 보이지 않았다 — `benchmarks/results/2026-06-22-…comprehension.md:63-71` 재사용 과제는 스킬 없이도 1.0("behavioural value is unproven"). 하네스에는 탐색 워커와 이름 규칙(`design-taste.md` 6절)이 있고, 상시 주입 2,000자는 §0.2의 비용이다. v5.1.1은 저장소의 글이 숨은 맥락으로 새는 결함을 고쳐야 했다 |
| band의 비용 · 토큰 · 시간 표시와 board (`README.md:124-136`) | 측정 로그 13열(워커 모델 · 토큰)이 같은 일을 한다. 재사용 비율(`reuse %`)은 이름 맞추기라 판정 근거로 쓸 수 없다(`hooks/band/metrics.ts:292`의 주석이 한계를 적는다) |
| `/ponytail-gain`의 "이 저장소에서 아낀 양을 지어내지 않는다"(`skills/ponytail-gain/SKILL.md:44-48`) | 하네스가 더 엄격하다 — `README.md:100-106` "적용하지 않은 것(근거 부족)", `playbooks/decisions/ROUTING.md:35-44`(조건을 떼고 수치만 옮기지 않는다) |
| 리뷰가 diff만이 아니라 이어진 코드를 읽는다(`skills/ponytail-review/SKILL.md:21-25`) | 읽기 전용 미러와 연관 파일 원시 결과(`playbooks/review.md:14,61`)가 더 강하다 |
| "No case, no finding"(`…/ponytail-review/SKILL.md:59-60`) | 실패 시나리오 + 재현 + 리뷰한 코드에서의 실행 재현(`playbooks/review.md:61`, `review-reproduction.md:13-14`)이 더 강하다 |
| 가장 작은 고치는 법 · 층을 더하지 않는다(`…/ponytail-review/SKILL.md:65-66`) | `playbooks/review-triage.md:67-68`에 있다 |
| 버그는 근본 원인에서 · 호출처 전수 grep | 이미 옮겼다(`src/core.md:75`) |
| 리뷰와 감사를 한 모델이 한 번에 | 다른 모델의 독립 리뷰와 감사(`playbooks/review.md:5,61,64`)가 더 강하다. `/ponytail-audit`(저장소 전체 감사)는 하네스의 작업 단위(명세 → task)와 맞는 자리가 없고, 필요하면 L0 조사로 할 수 있다 |
| e3판 Output 절의 "코드 먼저, 그 뒤 세 줄 이내"(`SKILL-e3ba2aa.md:67-75`) | 원본이 v5에서 버렸다(v5판에 Output 절이 없고 `:15`의 끝 줄로 바뀜). 하네스의 응답 형식은 글쓰기 규칙이 맡는다 |
| 하드웨어 보정(`SKILL-e3ba2aa.md:103-105`, v5판 `:44`) | 하드웨어 작업의 기록을 하네스 문서에서 찾지 못했다 — 추측으로 넣을 문장이다 |
| "Comment only the why" · "Keep values in the form the platform already gives you"(v5판 `:35,37`) | 이어지는 사고 기록이 없다. `README.md:35` "모델이 이미 잘하는 것의 재서술 … 제거" |
| 평이한 말로 쓰기(`…/ponytail-review/SKILL.md:71-72`) | `playbooks/writing/principles.md`와 낱말 사례 표가 더 자세하다 |
| 여러 에이전트용 사본과 그 동기화 검사(`scripts/check-rule-copies.js`) | 하네스는 한 곳에서 `deploy.sh`로 배포한다(§0.1) |

---

## 5. 원본에는 없지만 원본을 읽다 드러난 하네스의 빈 곳

- **F1. 과잉 구현을 잡는 쪽이 중간부터만 있다.** 사다리는 상시 문서라 모든 작업에 걸리지만, 그 결과를 보는 "과잉 구현" 렌즈(`playbooks/review.md:107`)는 리뷰가 도는 중간 · 높음에만 있다. 낮은 stakes의 셀프체크에서 `src/core.md:76` ③은 "의도 외 변경 없나"만 묻는다. 과잉 구현이 가장 흔한 작은 작업에서 사다리를 지켰는지 보는 자리가 없다. ③에 "더 짧게 되나 · 요청에 없던 것이 들어갔나"를 한 구 붙이면 이어진다.
- **F2. `ponytail:` 주석을 쓰는 규칙은 있고 읽는 규칙이 없다.** 리뷰 지적을 가르는 순서 (1)에도, 마감에도, NEXT에도 그 주석을 모으거나 대조하는 곳이 없다(G9 · G10, 정해진 3번이 일부를 채운다).
- **F3. 회수는 넘친 것만 보고 빠진 것은 보지 않는다.** `src/core.md:99` "보고와 실제 diff 범위 대조(범위 밖 파일 …)" — G3.
- **F4. 대칭 부담의 예시가 표에 없는 렌즈를 든다.** `playbooks/review.md:91`의 "동시성 = N/A"와 `:99-107`의 표 — G4.
- **F5. "읽기 시험"이 정의 없이 쓰이고, 시험하는 워커의 맥락이 깨끗하지 않을 수 있다.** 정의가 없는 것은 G2에 적었다. 덧붙여, 서브에이전트에는 배포된 `~/.claude/core.md`가 들어온다(이 세션에서 1회 관찰). core를 고치는 작업의 읽기 시험이라면 워커는 옛 core를 맥락에 가진 채 새 문서를 파일로 읽는다. 원본이 같은 꼴의 오염으로 결과를 버린 적이 있다 — `benchmarks/results/2026-06-17-agentic-safety.md:3-5` "the ponytail plugin's `SessionStart` hook fired on *every* arm, so the 'baseline' was secretly running ponytail". 하네스의 읽기 시험이 실제로 오염됐는지는 확인하지 못했다(추측).
- **F6. "상시 문서는 작게"를 재는 단위가 줄 수다.** 한 줄이 길어지는 증가를 보지 못한다(B1의 수치).
- **F7. 매 턴 다시 넣는 줄(모드 · DEBT · 고정 지시)은 워커에 닿지 않는다.** `hooks/reinject-mode.sh`는 사용자 입력 때 도는 훅이고, 원본 이슈 #252가 지적한 꼴과 같다("that context does **not** propagate into subagents"). v4.8부터 중간 이상의 구현 · 문서 작성은 워커가 한다. 이 조사를 한 워커의 맥락에 `[고정 지시]` 줄은 없었다(1회 관찰 — `~/.claude/standing-instructions.md`는 있다). 워커가 쓰는 문서(완료 요약, 명세 초안)의 언어와 DEBT 상태는 메인의 브리핑에만 기대고 있다. 브리핑 5요소(`src/core.md:100`)에 "고정 지시를 옮겨 적는다"는 없다.

---

## 6. 확인하지 못한 것

- **원본**: 이슈는 본문 여섯 개만 읽었다(#120, #126, #217, #245, #252, #506). 댓글과 PR 논의는 읽지 않았다. e3판과 v5 사이의 변화는 커밋 제목 16개와 릴리스 노트 30개로만 봤다(중간 판의 SKILL.md 본문은 받지 않았다). `benchmarks/agentic/tasks.py`는 과제 주석과 정의 부분만, `judge.py`는 앞 90줄만 읽었다. `run.py` · `complete.py` · `answer.py` · `benchmarks/results/2026-06-18-agentic.md` · `2026-06-12-*` · `2026-06-17-cost-verification.md` · `docs/agent-portability.md` · `docs/cursor-hooks.md` · `INSTALL.md` · `e3-README.md` · 번역 README · `hooks/ponytail-activate.js` · `ponytail-mode-tracker.js` · `ponytail-runtime.js` · `hooks/band/board.ts`는 읽지 않았다. `hooks/band/register.tsx`와 `metrics.ts`는 인용한 줄 주변만 읽었다. 예시는 `examples/README.md`와 `rate-limit.md` 앞부분, 각 예시의 "Skipped:" 줄만 봤다. CHANGELOG 파일은 저장소에 없다(릴리스 노트가 대신한다).
- **하네스**: 훅 스크립트 본문은 읽지 않았다(목록과 `detect-layer.sh` 일부, 줄 수만). `playbooks/open-source.md` · `implementation-lazymode.md`는 제목 줄만, `writing/principles.md` · `wording-table.md` · `diagrams.md` · `decisions/service-communication.md` · `messaging.md`는 검색에 걸린 줄만, `HISTORY.md`는 Ponytail 행만 봤다. `docs/plans/`의 작업 log는 2026-09-24 이식 기록과 cleanup-unused를 읽고 나머지는 검색으로만 봤다. 측정 로그는 47행의 교훈 칸을 앞 900자까지 읽었다.
- **다른 저장소**: 하네스 문서가 실측으로 인용하는 실제 코드 작업(seat-reservation-lab, deploy-study-note, jun-bank)의 기록은 읽지 않았다. 그래서 일반 코드에서의 과잉 구현 · 재구현 · 과잉 테스트 사고는 "찾지 못했다"이지 "없다"가 아니다. G6 · G9 · G10 · B4의 "실측 근거 없음"은 이 한계 안의 말이다.
- **관찰 1회에 기댄 것**: "워커의 맥락에 core.md는 있고 고정 지시 줄은 없다"(4절 표, F5, F7)는 이 조사 세션 하나에서 본 것이다.
- **추론으로 이은 것**: G8의 "네 줄이 있었다면 정정이 없었을 것"은 그 보고의 원문을 열어 보지 않고 한 추론이다.
- 원본의 수치(−53% 코드, 98% 테스트 등)는 원본이 스스로 잰 것이고 다시 재지 않았다. 과제 39개 · Bash를 끈 조건(`benchmarks/results/2026-10-07-agentic.md:28-30`)이라 하네스의 작업 방식에 그대로 옮겨진다고 볼 근거는 없다.
