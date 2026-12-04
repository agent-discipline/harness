import sys
D = '<스크래치>/harness-refine/t10/'
t = open(D + 'core-before.md', encoding='utf-8').read()
lines = t.split('\n')
ladder_old = lines[74]

R = []  # (id, old, new)
R.append(('C1', "상시 주입 문서의 크기에 대한 원칙이다 — 워커를 덜 쓰라는 뜻이 아니다(§5).",
 "상시 주입 문서의 크기에 대한 원칙이다 — 워커를 덜 쓰라는 뜻이 아니다(§5). 크기는 글자 수(`wc -m src/core.md`)로 잰다. 상한을 넘으면 문장을 줄이지 않고 세부를 조건부 문서로 옮기며, 이 문서에는 요지와 가리키는 줄을 남긴다(옮겨도 0.3의 방어선은 지우지 않는다)."))
R.append(('C2', "**질문·답변·명세 작성은 메인이 직접**)",
 "**질문·답변·명세 작성은 메인이 직접**. 묻는 것은 답에 따라 사용자가 받는 결과나 되돌리는 비용이 달라지는 것이고, 요청보다 작은 안이 있으면 그 안도 분기로 함께 묻는다. 답이 하나뿐인 것은 메인이 정해 명세의 \"기본으로 정한 것\"에 적고 합의 때 한꺼번에 보인다. 검증 강도·리뷰 횟수를 낮추는 것은 답이 하나뿐인 것으로 보지 않고 늘 묻는다)"))
R.append(('C3', ladder_old,
 "- **구현 사다리**(Ponytail 이식 — MIT, DietrichGebert/ponytail): 코드·설정·스크립트를 쓰기 전에 `playbooks/implementation-ladder.md`를 읽고 그 순서대로 고른다 — 정말 필요한가 → 이 코드베이스에서 찾는다 → 표준·플랫폼 → 설치된 의존성 → 새 의존성·새 기술은 전환 기준 → 최소 코드. 버그는 근본 원인에서 고친다. 게으름은 검증·안전선·실패를 드러내기에 적용하지 않는다(목록 정본은 그 문서 §6)."))
R.append(('C4', "③diff self-review — 의도 외 변경 없나",
 "③diff self-review — 의도 외 변경을 찾고, 함께 바뀌어야 하는 곳 가운데 diff에 없는 곳과 지우거나 바꾼 이름이 남은 곳을 찾는다(§5 회수와 같은 대조 — 메인이 직접 쓴 변경에도)"))
R.append(('C5', "⑥반증 질문 1회 — 다른 호출 경로? 빈·중복·오래된 데이터? 권한 없는 사용자? 테스트가 실패모드를 재현하나?",
 "⑥반증 1회 — 다른 호출 경로, 빈·중복·오래된 데이터, 권한 없는 사용자의 입력으로 변경 경로를 한 번씩 따라가 결과를 log에 적는다(테스트가 실패모드를 재현하는지는 아래 그린 위장 점검)"))
R.append(('C6', "**그린 위장 점검**: 테스트가 계약을 실검증하나 · fail-open 골든 · exit 마스킹(`| tail` 류) 없나.",
 "**그린 위장 점검**: fail-open 골든(어떤 출력이든 통과)과 exit 마스킹(`| tail` 류)을 찾아 없애고, 새로 쓰거나 옮긴 테스트는 그것이 지키는 줄을 한 번 고장 내 실패를 본다. 테스트를 어디에 쓰고 고장 내기를 누가 어떻게 하나 = `playbooks/testing.md`."))
R.append(('C7', "보고와 실제 diff 범위 대조(범위 밖 파일·커밋 메시지 규칙) ·",
 "보고와 실제 diff 범위 대조(범위 밖 파일·커밋 메시지 규칙, packet의 \"함께 바뀌어야 하는 곳\" 가운데 diff에 없는 곳, 지우거나 바꾼 이름을 `git grep -nw`로 다시 찾아 남은 곳) · 고장 내기 기록 가운데 한 건 이상을 다시 돌린다(`testing.md` §2) ·"))
R.append(('C8', "실제 읽은 파일 · 실행한 검증 명령+결과 · 미완료 항목 · 이벤트 원시각.",
 "실제 읽은 파일 · 함께 바뀌어야 하는 곳(찾은 명령·건수·고치지 않기로 한 곳과 이유 — `implementation-ladder.md` §3) · 실행한 검증 명령+결과(고장 내기 포함) · 뺀 것과 다시 더할 조건 · 확인하지 않은 것과 알아야 할 위험 · 미완료 항목 · 이벤트 원시각."))
R.append(('C9', "NEXT 항목 착수도 새 작업 폴더 spec부터 — §1)",
 "NEXT 항목 착수도 새 작업 폴더 spec부터 — §1. log 완료 요약의 \"확인하지 않은 것과 위험\"·\"뺀 것과 다시 더할 조건\"과 이번 변경이 더하거나 고친 `단순화:` 주석(`git diff <base> -U0 | grep -E '^\\+.*(단순화|ponytail):'`)을 NEXT \"다음에 확인할 것\"으로 옮기고, 고칠 때를 적지 않은 주석은 \"고칠 때 없음\"으로 표시한다)"))
R.append(('C10', "| `playbooks/refactoring.md` | 리팩토링 작업 착수 시 (고정 순서 자기완결) |",
 "| `playbooks/implementation-ladder.md` | 코드·설정·스크립트를 쓰기 전(메인이 직접 쓰는 낮은 stakes·긴급 포함) · 구현 워커 브리핑을 쓸 때(브리핑에 이 경로를 넣는다) · 리뷰의 과잉 구현 렌즈 |\n"
 "| `playbooks/testing.md` | 테스트를 설계하거나 쓸 때 · 테스트 워커 브리핑을 쓸 때 · 구현 워커를 회수할 때 · 명세의 \"불변식 → 지키는 테스트\" 표를 채울 때 |\n"
 "| `playbooks/reading-test.md` | 규칙 문서(core.md·playbooks·templates·agents)를 고친 작업을 검증할 때 · 리뷰에서 정책 문서 지적을 재현할 때 |\n"
 "| `playbooks/refactoring.md` | 리팩토링 작업 착수 시 (고정 순서 자기완결) |"))
R.append(('C11', "`docs/plans/2026-11-21/implementation-by-workers/`.\n",
 "`docs/plans/2026-11-21/implementation-by-workers/`.\n> v4.9 (2026-11-2x): §4 구현 사다리를 `implementation-ladder.md`로 옮김(요지만 남김) · 테스트를 어디에 쓰나와 고장 내기(`testing.md`) · 읽기 시험(`reading-test.md`) · 함께 바뀌어야 하는 곳과 이름 잔존 대조(§4 ③·§5) · 인터뷰에서 묻는 기준(§1) · 크기는 글자 수(§0.2) — `docs/plans/2026-11-22/service-communication-http-default/` task 10.\n"))

out = t
for rid, old, new in R:
    n = out.count(old)
    if n != 1:
        print('FAIL', rid, n); sys.exit(1)
    out = out.replace(old, new)
open(D + 'core-after.md', 'w', encoding='utf-8').write(out)
print('before chars', len(t), 'lines', t.count('\n'))
print('after  chars', len(out), 'lines', out.count('\n'))
for rid, old, new in R:
    print(rid, 'old', len(old), 'new', len(new), 'delta', len(new) - len(old))
