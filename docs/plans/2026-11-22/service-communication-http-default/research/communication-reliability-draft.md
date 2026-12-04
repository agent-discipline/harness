# task 05 초안 — `communication-reliability.md`의 등급과 줄, 사례에 대어 본 결과

작성 2026-11-23. 저장소의 다른 파일은 고치지 않았다. 이 초안은 메인이 사용자에게 보이고 확인받기 위한 것이고, 확인받은 뒤에 `playbooks/decisions/communication-reliability.md`를 쓴다. 출처는 모두 2026-11-23에 실제로 받아 원문에서 문장을 찾은 것이다(5절의 표). 열지 못했거나 문장을 찾지 못한 것은 9절에 모았다.

읽은 기준: 명세(`requirement-spec.md`)의 I1~I9, task 05, "분기의 답" 표 · `playbooks/decisions/`의 네 문서. `파일:줄`은 `origin/main`(`7688bad`, task 10 병합 뒤)의 줄이다. 이 작업 트리(`docs/communication-decisions`, `fb4b336`)와 견주면 `service-communication.md`, `messaging.md`, `client-communication.md`는 줄 번호가 같고(머리 문단 3행의 문장만 다르다), `ROUTING.md`만 줄이 밀린다(이 트리의 14행 = `main`의 14행, 그 아래는 `main`이 3~5줄 많다).

**먼저 알릴 것**: 분기 B(등급)는 11-22 14:44에 이미 **B1(세 등급)** 으로 답을 받았다. 이 초안이 1절에서 세 안을 다시 늘어놓는 것은 규칙 2(규칙을 정하는 task는 합의 전에 사례에 대어 본 결과를 보인다 — `task-units.md` §2)에 따라 사례에 대어 본 결과를 함께 보이고 B1을 유지할지 확인받기 위해서다. 메인이 B1을 바꾸자는 것이 아니다.

---

## 1. 등급 (분기 B)

### 등급은 누가 정하나

어떤 호출이나 메시지가 어느 등급인지는 **업무 사실**(잃어도 되는가)이다. 11-23 17:24의 답 ①과 `templates/requirement-spec.md` 7절의 "어느 선택을 골랐든 묻는다"(`main` 81행 "잃어도 되는 작업인가")에 따라, 명세 7절에서 "알아서 정하고 기록한다"를 골랐어도 등급은 메인이 정하지 않는다. 메인은 아래 "가르는 물음"에 대한 자기 답과 그 근거를 적어 **등급 후보**로 내고, 사용자가 확인한다. 언제 묻는지(호출마다인가, 명세 인터뷰에서 한꺼번에인가)는 6절 Q2.

### 안 B1 — 세 등급 (11-22 14:44에 고른 안)

| 등급 | 한 줄 뜻 |
|---|---|
| 잃으면 안 된다 | 처리되지 않고 사라지면, 아무도 모르는 채로 돈·재고·계약·사용자의 데이터가 틀린 채 남는다 |
| 다시 요청하면 된다 | 실패하면 부른 쪽(사람이나 서비스)이 그 실패를 알고, 같은 요청을 다시 보내면 결과가 맞춰진다 |
| 잃어도 된다 | 사라져도 다음 값이 덮어 쓰거나, 틀린 값이 업무 판단에 쓰이지 않는다 |

**가르는 물음**(위에서부터 묻고, 처음 "예"인 등급):

1. 이 호출(메시지)이 처리되지 않고 사라졌을 때, 부른 쪽도 사람도 그 사실을 모르는 채로 돈·재고·계약·사용자가 맡긴 데이터가 틀린 상태로 남는가? → 예: **잃으면 안 된다**
2. 실패가 부른 쪽에 드러나고(오류 응답, 화면의 실패 표시), 같은 요청을 다시 보내면 맞는 결과가 되는가? → 예: **다시 요청하면 된다**
3. 사라진 것을 다음 값이 덮어 쓰거나, 잃은 만큼 틀린 값이 돈·재고·계약·사용자 데이터의 판단에 쓰이지 않는가? → 예: **잃어도 된다**
4. 셋 다 "아니오"이거나 답할 수 없다 → 고르지 않고 묻는다.

- 얻는 것: 동기 호출과 메시지 모두 "사라지면 무엇이 틀리나" 하나로 가른다. 가장 무거운 대가(멱등 키, Outbox, 실패분 모으기)를 첫째 등급에만 치르고, 둘째 등급은 재시도로, 셋째 등급은 대가를 거의 치르지 않는다. `messaging.md`가 이미 쓰는 낱말("잃으면 안 되는 작업" 13행, "잃어도 되는 작업" 17행)과 같다.
- 내주는 것: 둘째 등급은 동기 호출에서는 뜻이 분명하지만 메시지에서는 흐리다 — 보내고 끝나는 메시지는 실패가 부른 쪽에 드러나지 않으므로 물음 2에 "예"가 되기 어렵다(사례 5). 등급이 "잃는 것"만 보므로 "두 번 처리되면 틀리나"는 등급과 따로 물어야 한다(사례 4·7 — 6절 Q6).

**가르기 어려운 경우**
- 같은 종류의 통신이라도 쓰임새에 따라 등급이 갈린다. 조회수는 화면 표시용이면 잃어도 되지만 광고 정산에 쓰이면 잃으면 안 된다(사례 4). 메일도 비밀번호 재설정과 주문 확인이 다르다(사례 5).
- 동기 호출이 타임아웃으로 끝나면 부른 쪽은 실패를 "알지만" 결과를 모른다(이미 처리됐을 수 있다 — AWS1). 결제 승인처럼 결과를 모르는 것 자체가 문제가 되면 물음 1에 "예"로 본다.
- 한 요청 안에 등급이 다른 호출이 섞인다(주문 생성은 잃으면 안 되고, 추천 목록은 잃어도 된다). 등급은 요청이 아니라 호출(메시지) 하나마다 매긴다.

### 안 B2 — 두 등급 (잃으면 안 된다 / 그 밖)

- 가르는 물음: 위 물음 1 하나. "예"면 잃으면 안 된다, 아니면 그 밖.
- 얻는 것: 물음이 하나라 가르기 쉽다. 메시지에서 둘째 등급이 흐린 문제(사례 5)가 사라진다.
- 내주는 것: "그 밖"에 한 가지 처리만 준다. 상품 목록 조회(자동 재시도가 맞다)와 조회수 이벤트(재시도할 까닭이 없다)가 같은 줄을 받는다 — "그 밖"에 자동 재시도를 주면 잃어도 되는 호출까지 재시도가 부하를 더하고, 안 주면 다시 요청하면 되는 조회가 일시적 실패에도 바로 실패한다(사례 3·4).
- 가르기 어려운 경우: B1과 같다(물음 1의 경계).

### 안 B3 — 사용자가 등급을 직접 적는다

- 가르는 물음: 문서에는 두지 않는다. 프로젝트마다 사용자가 등급의 이름과 기준을 명세에 적고, 줄은 "등급 X면 무엇"을 그 프로젝트에서 정한다.
- 얻는 것: 업무에 맞는 등급(예: 돈 / 재고 / 화면 / 통계)을 둘 수 있다.
- 내주는 것: 분기 문서가 줄을 미리 둘 수 없다 — 이 문서는 "선택지와 대가"의 목록이 되고, 프로젝트마다 타임아웃·재시도·Outbox의 짝을 다시 정한다. `messaging.md` 13·17행의 "잃으면 안 되는 / 잃어도 되는 작업"이 가리킬 등급 이름이 프로젝트마다 달라진다.
- 가르기 어려운 경우: 사용자가 적은 기준이 위 "가르기 어려운 경우"를 다루지 않으면 매번 묻게 된다.

참고(줄이 아니다): Google SRE 책은 요청을 네 가지 criticality로 가른다(SRE1). 다만 그 축은 "과부하 때 무엇부터 버리나"(얼마만큼의 사용 불가를 받아들이나)이고, 이 초안의 축은 "사라지면 무엇이 틀리나"다. 그 책은 "four values were sufficiently robust to model almost every service"라 적고 값을 더하면 운영 비용이 는다고 적는다 — 등급의 수를 고를 때의 참고일 뿐, 우리 등급의 근거로 쓰지 않는다.

---

## 2. 줄 초안 — 동기 호출

아래 줄은 B1을 전제로 했다. 줄의 근거는 지금은 모두 일반 지식이라, 문서에 넣을 때는 "사용자 판단(날짜)"이 6절의 답으로 더해진다. 값(몇 초, 몇 번, 몇 퍼센트)은 적지 않았다. 【Q○】는 6절의 물음에 걸린 칸이다. `S○`·`M○`는 이 초안에서만 쓰는 번호다.

| # | 상황 | 선택 | 얻는 것 | 내주는 것 | 근거 | 확인한 날 |
|---|---|---|---|---|---|---|
| S1 | 모든 동기 호출(등급과 상관없이) | 연결 타임아웃과 요청 타임아웃을 반드시 정한다. 값은 불린 쪽의 응답 시간 분포에서 고른다 | 불린 쪽이 느리거나 응답하지 않아도 부른 쪽의 스레드·연결이 끝없이 묶이지 않는다(`service-communication.md` 23행의 내주는 것을 막는 첫 장치) | 타임아웃보다 늦게 오는 정상 응답을 실패로 처리한다(그 비율은 값에 달렸다). 타임아웃은 "처리되지 않았다"는 뜻이 아니다 — 불린 쪽에서는 이미 처리됐을 수 있다(S2·S11) | 일반 지식: AWS1("set a timeout on any remote call", "A timeout or failure doesn't necessarily mean that side effects haven't happened"), GRPC1("By default, gRPC does not set a deadline … always explicitly set a realistic deadline") · 잴 것: 장애 대응 실험의 불린 쪽 응답 시간 분포와 타임아웃 값별 거짓 타임아웃 비율 | 2026-11-23 |
| S2 | 잃으면 안 된다. 상태를 바꾸는 호출(결제 승인, 주문 생성) | 부르는 쪽이 만든 요청 식별자(멱등 키)를 계약에 넣고, 일시적 실패와 타임아웃에는 같은 키로 재시도한다. 불린 쪽은 키 기록과 변경을 한 트랜잭션으로 하고, 같은 키에는 처음과 같은 뜻의 응답을 돌려준다 【Q6 — 멱등 키를 등급에 묶나】 | 결과를 모르는 채 다시 보내도 두 번 처리되지 않는다 | 불린 쪽이 키와 결과를 저장하고, 보관 기간을 정하고, 같은 키에 다른 내용이 온 경우를 처리한다. 키 기록이 변경과 함께 커밋되는 만큼 쓰기가 느려진다(크기는 잴 것) | 일반 지식: AWS2("incorporate a unique caller-provided client request identifier into our API contract", ACID 문장, "semantically equivalent response"), AZ1("Consider whether the operation is idempotent. If so, it's inherently safe to retry") · 잴 것: 장애 대응 실험의 멱등 키 저장이 더하는 쓰기 지연 | 2026-11-23 |
| S3 | 다시 요청하면 된다. 멱등인 호출(읽기, 같은 값으로 덮어 쓰기) 【Q4】 | 메인의 안: 일시적 실패에만 정한 횟수까지 자동 재시도한다. 멱등이 아니면 재시도하지 않고 실패를 부른 쪽에 돌려준다 | 일시적 실패(연결 끊김, 잠깐의 과부하)가 사용자에게 보이지 않는다 | 재시도는 불린 쪽에 일을 더 시킨다("retries are selfish"). 사용자가 실패를 보기까지 시간이 는다(크기는 잴 것) | 일반 지식: AWS1("retries are selfish"), AZ1("For some noncritical operations, it's better to fail fast rather than retry several times"), GRPC2(재시도는 정책을 정해야 하고 `retryableStatusCodes`로 고른다) · 잴 것: 장애 대응 실험의 재시도 횟수별 성공률과 응답 시간 | 2026-11-23 |
| S4 | 잃어도 된다 | 재시도하지 않는다. 실패는 기록만 하고 넘어간다 | 장애 때 재시도가 부하를 더하지 않는다. 부른 쪽이 기다리지 않는다 | 일시적 실패로도 그 값을 잃는다(유실 건수는 잴 것) | 일반 지식: AZ1(fail fast 문장) · 잴 것: 장애 대응 실험의 일시적 장애 동안 잃은 건수 | 2026-11-23 |
| S5 | 재시도하는 모든 호출(S2·S3) | 재시도 간격은 지수 백오프(exponential backoff — 시도마다 간격을 늘린다)에 지터(jitter — 간격에 무작위 값을 섞는다)를 더한다 | 같은 장애를 본 여러 클라이언트가 같은 순간에 몰려 다시 부르지 않는다 | 성공하기까지의 시간이 는다(크기는 잴 것). 간격의 시작값과 상한을 정해야 한다 | 일반 지식: SRE2("Always use randomized exponential backoff when scheduling retries"), AWS1("If errors are caused by load, retries can be ineffective if all clients retry at the same time. To avoid this problem, we employ jitter"), GRPC2("Jitter of plus or minus 20% is applied to the backoff delay" — gRPC의 기본 동작, 값은 제품의 것) · 잴 것: 장애 대응 실험의 지터 유무별 불린 쪽의 요청 몰림과 회복 시간 | 2026-11-23 |
| S6 | 호출이 여러 층으로 이어진다(A→B→C) | 재시도는 사슬의 한 층에서만 한다. 나머지 층은 재시도하지 않고 실패를 위로 돌려준다 【Q3 — 어느 층인가】 | 층마다 재시도해 부하가 곱해지는 것을 막는다(층이 셋이고 층마다 세 번 시도하면 맨 아래는 3×3×3 = 스물일곱 배 — 메인이 직접 계산한 예이고 잰 값이 아니다. AWS1의 예는 다섯 층에서 243배) | 재시도하는 층이 아닌 곳의 일시적 실패도 위로 올라간다. 위층에서 재시도하면 아래층이 이미 한 일을 버린다 | 일반 지식: AWS1("If each layer retries independently, the load on the database will increase 243x", "our best practice is to retry at a single point in the stack"), SRE2("avoid amplifying retries by issuing retries at multiple levels"), AZ1("It might be better to configure the lower-level task to fail fast and report the reason for the failure back to the task that invoked it") · 잴 것: 장애 대응 실험의 층마다 재시도할 때와 한 층에서만 할 때 맨 아래의 요청 배수 | 2026-11-23 |
| S7 | 재시도하는 모든 호출 | 요청 하나의 시도 횟수에 상한을 두고, 부르는 쪽 프로세스 전체의 재시도에도 상한(재시도 예산, 토큰 버킷)을 둔다 | 장애가 길어져도 재시도가 불린 쪽의 부하를 계속 키우지 않는다 | 예산을 넘으면 일시적 실패도 그대로 실패한다. 값(횟수, 예산)을 정해야 한다 | 일반 지식: SRE2("Limit retries per request … Consider having a server-wide retry budget"), SRE1("we implement a per-request retry budget of up to three attempts" — Google의 값이고 우리 값이 아니다), AWS1("limiting retries locally using a token bucket"), GRPC2(`retryThrottling`) · 잴 것: 장애 대응 실험의 예산 유무별 불린 쪽 부하와 회복 시간 | 2026-11-23 |
| S8 | 불린 쪽이 오래 실패한다(일시적 실패가 아니다) 【Q5 — 쓰나, 등급과 묶나】 | 서킷 브레이커(circuit breaker — 실패가 쌓이면 일정 시간 호출을 막고 바로 실패시킨 뒤, 몇 건만 흘려 회복을 확인한다)를 둔다 | 실패할 호출을 기다리지 않고 바로 실패한다. 불린 쪽이 회복할 시간을 얻는다 | 열린 동안에는 성공했을 호출도 실패한다. 상태가 셋(닫힘·열림·반열림)이라 동작을 시험하기 어렵고 회복이 늦어질 수 있다(AWS1). 열고 닫는 기준 값을 정해야 하고, 막혔을 때의 응답(S10)을 함께 정한다. 라이브러리를 더하면 `ROUTING.md`의 전환 기준이 걸린다 | 일반 지식: AZ2("The Circuit Breaker pattern helps prevent an application from repeatedly trying to run an operation that's likely to fail", Open·Half-Open 문장), AWS1("circuit breakers introduce modal behavior into systems that can be difficult to test, and can introduce significant addition time to recovery") · 잴 것: 장애 대응 실험의 서킷 브레이커 유무별 부른 쪽 지연과 오류, 불린 쪽 회복 뒤 정상으로 돌아오기까지의 시간 | 2026-11-23 |
| S9 | 호출이 여러 층으로 이어진다(A→B→C) | 처음 요청을 받은 층이 기한을 정하고, 아래층으로는 남은 시간을 넘긴다. 각 층은 일을 시작하기 전에 남은 시간을 보고, 없으면 시작하지 않는다. 전송 방식(gRPC인가 HTTP인가)은 이 줄이 정하지 않는다 — `service-communication.md` 38행 | 위층이 이미 포기한 요청을 아래층이 계속 처리하지 않는다. 층마다 따로 정한 타임아웃이 어긋나 생기는 헛일이 준다 | gRPC는 Java·Go에서 기본으로 넘기지만, HTTP로 부르면 남은 시간을 헤더 등으로 넘기는 코드를 직접 만든다(어느 헤더를 쓸지는 9절 — 확인하지 못함). 기한을 너무 길게 잡으면 아래층 장애 때 위층 자원이 묶이고, 짧게 잡으면 비싼 요청이 늘 실패한다 | 일반 지식: SRE2("servers should employ deadline propagation", "High deadlines can result in resource consumption in higher levels of the stack … Short deadlines can cause some more expensive requests to fail consistently"), GRPC1("Automatically propagating the deadline … enabled by default (e.g. Java and Go)") · 잴 것: 장애 대응 실험의 C가 느릴 때 기한 전파 유무별 B·C의 헛일(이미 포기된 요청의 처리 수) | 2026-11-23 |
| S10 | 응답 하나가 여러 호출의 결과를 모으는데 그 가운데 일부가 실패했다(타임아웃, 서킷 브레이커 열림 포함) 【Q8】 | 메인의 안: 실패한 호출이 잃으면 안 된다면 응답 전체를 실패로 한다. 다시 요청하면 되거나 잃어도 되는 호출이면 그 부분을 비우고 나머지를 응답하며, 비었다는 표시를 응답에 넣는다 | 부가 기능 하나의 장애로 화면 전체가 실패하지 않는다 | 응답 계약에 "비었음"을 표시하는 방법을 정하고, 부르는 쪽(화면)이 그것을 다뤄야 한다. 비운 응답을 사용자가 정상 결과로 오해할 수 있다 | 일반 지식: SRE2("Graceful degradation takes the concept of load shedding one step further by reducing the amount of work that needs to be performed"), AZ2("degrade its functionality") · 잴 것: 없음(크기가 없는 선택 — 실패 수와 응답 시간은 S8의 실험) | 2026-11-23 |
| S11 | 잃으면 안 된다. 재시도를 다 써도 결과를 모른다(마지막 시도도 타임아웃) | 실패로 단정하지 않는다. "확인 중" 상태로 두고, 같은 멱등 키로 나중에 결과를 확인해 맞춘다(보정) | 처리됐는데 실패로 보고해 두 번 처리되거나, 처리되지 않았는데 성공으로 보는 일을 막는다 | 상태 하나와 그것을 나중에 확인하는 작업(보정 배치 등)을 만든다. 사용자는 결과를 바로 받지 못한다 | 일반 지식: AWS1("A timeout or failure doesn't necessarily mean that side effects haven't happened"), AWS2(같은 키에 같은 뜻의 응답) · 잴 것: 장애 대응 실험의 "확인 중"으로 남는 건수와 맞춰지기까지의 시간 | 2026-11-23 |

---

## 3. 줄 초안 — 메시징

전제: `service-communication.md` 2절(25행)이 "메시지: Outbox + 메시지 브로커 + Inbox", 받는 쪽의 멱등을 정했다. 방식마다의 "잃지 않는 설정"은 `messaging.md` 2절이 정했다. 이 절은 그것을 되풀이하지 않고, **등급에 따라 무엇을 켜고 끄나**만 정한다(I7).

| # | 상황 | 선택 | 얻는 것 | 내주는 것 | 근거 | 확인한 날 |
|---|---|---|---|---|---|---|
| M1 | 잃으면 안 된다 | Outbox를 거친다(지금 규칙 그대로 — `service-communication.md` 25행). 브로커는 `messaging.md` 2절의 잃지 않는 설정으로 세운다(같은 문서 13행) | DB에 쓴 것과 보낸 메시지가 어긋나지 않는다 | `service-communication.md` 25행의 내주는 것(메시지 릴레이, 중복, 늦게 닿음) | 사용자 판단 2026-11-20(`service-communication.md` 25행) · 일반 지식: MS1("Messages are guaranteed to be sent if and only if the database transaction commits", "The Message relay might publish a message more than once") · 잴 것: 메시징 실험의 Outbox를 거친 전달 지연(`service-communication.md` 25행과 같은 항목) | 2026-11-23 |
| M2 | 잃어도 된다 【Q1 — 사용자에게 물을 분기】 | (사용자가 고른다) 가: 지금처럼 Outbox를 거친다 / 나: Outbox를 거치지 않고, 트랜잭션이 커밋된 뒤 브로커로 바로 보낸다 / 다: 나에 더해 저장하지 않는 방식(core NATS, Redis Pub/Sub)도 쓸 수 있게 한다 | 가: 규칙이 하나다. 나: 메시지 릴레이와 Outbox 테이블이 필요 없고 늦게 닿지 않는다. 다: 나에 더해 브로커의 저장 비용도 없다 | 가: 잃어도 되는 메시지에도 Outbox의 대가를 치른다. 나: 커밋 뒤 보내기 전에 죽으면 그 메시지를 잃는다(등급이 받아들인 손실). 다: 나에 더해 받는 쪽이 꺼져 있던 동안의 메시지를 받지 못하고, `messaging.md`에 줄을 더해야 한다(같은 문서 73행) | 일반 지식: MS1, AZ3("the system can't publish the OrderCreated event to the message bus … Lost events can cause data inconsistencies" — DB와 브로커에 따로 쓰는 문제), NATS·Redis Pub/Sub은 `messaging.md` 33·56행의 출처 · 잴 것: 메시징 실험의 Outbox 유무별 보내기 지연과 처리량, 보내는 쪽을 죽였을 때 잃은 건수 | 2026-11-23 |
| M3 | 받는 쪽이 메시지를 처리한다. 잃으면 안 되거나 다시 요청하면 된다 | 처리를 마친 뒤에 확인(ack)하거나 읽은 위치를 저장한다(최소 한 번 전달 — at-least-once) | 받는 쪽이 처리 중에 죽어도 그 메시지가 다시 온다 | 같은 메시지가 두 번 올 수 있어 M4가 필요하다. 확인이 늦는 만큼 처리량이 준다(`messaging.md` 19행, 크기는 잴 것) | 일반 지식: KAFKA1("read the messages, process the messages, and finally save its position … This corresponds to the "at-least-once" semantics"), RMQ1("any delivery (message) that was not acked is automatically requeued when the channel (or connection) on which the delivery happened is closed", "automatic message acknowledgement should be considered unsafe") · 잴 것: 메시징 실험의 확인 시점별 처리량(`messaging.md` 19행과 같은 항목) | 2026-11-23 |
| M3' | 받는 쪽이 메시지를 처리한다. 잃어도 된다 【Q11】 | (사용자가 고른다) 가: M3과 같다 / 나: 받자마자 확인한다(자동 ack, 위치를 먼저 저장 — 최대 한 번 전달, at-most-once) | 가: 규칙이 하나다. 나: 전달이 빠르고 중복 처리를 만들 필요가 줄어든다 | 가: 잃어도 되는 메시지에도 확인의 대가를 치른다. 나: 받는 쪽이 처리 중에 죽으면 그 메시지를 잃는다. RabbitMQ 문서는 자동 ack를 안전하지 않다고 적는다 | 일반 지식: KAFKA1("read the messages, then save its position … This corresponds to "at-most-once""), RMQ1 · 잴 것: 메시징 실험의 자동 ack와 수동 ack의 처리량(`messaging.md` 19행과 같은 항목) | 2026-11-23 |
| M4 | M3으로 받는다(같은 메시지가 두 번 올 수 있다) | 받는 쪽은 처리한 메시지의 id를 처리와 같은 트랜잭션에 적고(Inbox), 이미 적힌 id면 버린다. `service-communication.md` 25행의 "받는 쪽을 멱등으로"를 만드는 방법이다 【Q7 — 덮어 쓰는 처리도 Inbox를 거치나】 | 다시 온 메시지가 두 번 반영되지 않는다(잔액을 두 번 빼지 않는다) | 처리마다 id를 한 번 더 쓴다. id 테이블을 언제 지울지 정한다. 처리가 DB 밖의 일(메일 보내기, 외부 호출)이면 한 트랜잭션으로 묶이지 않아 이 방법만으로는 막지 못한다(사례 5·8) | 사용자 판단 2026-11-20(Inbox — `service-communication.md` 25행) · 일반 지식: MS2("a consumer must be idempotent", "the message handler inserts the message's ID into the PROCESSED_MESSAGE table"), RMQ1("consumers must be prepared to handle redeliveries and otherwise be implemented with idempotence in mind"), KAFKA1("In many cases messages have a primary key and so the updates are idempotent") · 잴 것: 메시징 실험의 Inbox 기록이 더하는 처리 지연 | 2026-11-23 |
| M5 | 받는 쪽이 정한 횟수만큼 다시 받아도 처리하지 못한다. 잃으면 안 되거나 다시 요청하면 된다 | 실패분을 따로 모으고(dead letter), 모인 것을 사람이 알게 한다(알림). 원인을 고친 뒤 다시 보낼지는 사람이 정한다 | 처리할 수 없는 메시지 하나가 큐를 막거나 끝없이 다시 오지 않는다. 잃지 않고 남는다 | 모인 곳을 지켜보고 다시 보내는 절차를 만든다. 다시 보내면 순서가 바뀐다(M6). 횟수를 정해야 한다. RabbitMQ 4.3부터는 nack로 되돌린 것이 횟수에 세지 않아 reject를 써야 한다(`messaging.md` 44행) | 일반 지식: RMQ2("The message is returned more times to a quorum queue than the delivery-limit"), 방식별 지원은 `messaging.md` 2절 기능 표 · 잴 것: 장애 대응 실험의 일시적 실패가 몇 번째 시도 안에 풀리는지(횟수를 정하는 근거) | 2026-11-23 |
| M5' | M5의 상황인데 잃어도 된다 | 메인의 안: 따로 모으지 않고 버린 뒤 건수만 기록한다 | 모인 곳을 운영하지 않는다 | 원인을 나중에 볼 메시지가 남지 않는다 | 일반 지식: RMQ2(dead letter를 두지 않으면 버린다 — `messaging.md` 44행) · 잴 것: 없음(크기가 없는 선택 — 버린 건수는 장애 대응 실험에서 함께 센다) | 2026-11-23 |
| M6 | 같은 키의 메시지를 보낸 순서대로 처리해야 하는데(`messaging.md` 7행 "키 순서"), 재시도나 실패분 모으기(M5)가 끼어든다 【Q9】 | (사용자가 고른다) 가: 앞 메시지가 풀릴 때까지 같은 키의 뒤 메시지를 멈춘다 / 나: 메시지에 순번(버전)을 싣고, 받는 쪽이 이미 반영한 것보다 오래된 것은 버린다 / 다: 순서가 필요한 흐름에는 실패분 모으기를 두지 않고, 처리할 때까지 멈춘다 | 가·다: 순서가 지켜진다. 나: 한 메시지가 막혀도 뒤 메시지가 흐른다 | 가·다: 메시지 하나가 막히면 그 키(또는 그 파티션) 전체가 멈춘다. 나: 순번을 만들고 싣는 쪽의 코드가 필요하고, 버린 오래된 메시지의 내용이 필요한 처리(더하기)에는 쓸 수 없다 | 일반 지식: RMQ3("any redelivery can change order"), 방식별 키 순서는 `messaging.md` 2절 기능 표 · 잴 것: 메시징 실험의 멈춤이 뒤 메시지 지연에 주는 영향 | 2026-11-23 |

줄의 수: 동기 11 + 메시징 8 = **19줄**(이 가운데 사용자가 고를 칸이 있는 줄 8). 80줄 가늠은 8절.

---

## 4. 사례에 대어 본 결과

여덟 사례를 B1에 대고, 결과가 B2·B3에서 어떻게 달라지는지 함께 적었다.

| 사례 | 등급(B1) | 닿는 줄과 행동 | 가를 수 없거나 줄이 없는 곳 | B2·B3에서 |
|---|---|---|---|---|
| ① 결제 승인 호출 | 잃으면 안 된다(물음 1 예 — 결과를 모르면 돈이 틀린다) | S1 타임아웃 · S2 멱등 키를 싣고 같은 키로 재시도 · S5 백오프와 지터 · S6 한 층에서만 · S7 상한 · S11 마지막도 타임아웃이면 "확인 중" 뒤 보정 | 결제 대행사는 대개 **외부 시스템**이다. `service-communication.md` 3행은 외부 시스템을 부르는 것을 외부 연계 문서(작성 예정)로 보낸다 — 이 문서의 줄이 외부 호출에도 걸리나가 정해지지 않았다(Q10). 상대가 멱등 키를 받지 않으면 S2가 서지 않는다 | B2: 같다(첫째 등급). B3: 사용자가 등급과 줄을 적을 때까지 정해지지 않는다 |
| ② 주문 생성 뒤 재고 차감 메시지 | 잃으면 안 된다 | M1 Outbox · M3 처리 뒤 확인 · M4 Inbox · M5 실패분 모으기와 알림 | 같은 상품의 차감끼리는 순서가 없어도 되지만, 주문 취소(재고 되돌림)와 차감 사이에는 순서가 필요할 수 있다 — M6의 상황인지는 업무 사실이라 물어야 한다 | B2·B3: B1과 같다 |
| ③ 상품 목록 조회 | 다시 요청하면 된다(물음 2 예 — 실패가 화면에 보이고 다시 누르면 된다) | S1 · S3 일시적 실패에 자동 재시도(Q4) · S5 · S6 · S7 · 목록 옆 추천 영역이 실패하면 S10으로 그 부분만 비운다 | 없음 | B2: "그 밖"이라 조회수 이벤트(④)와 같은 줄 — 자동 재시도를 "그 밖"에 주느냐에 따라 ③이나 ④ 가운데 하나가 맞지 않는 처리를 받는다 |
| ④ 조회수 올리기 이벤트 | 잃어도 된다(화면 표시용이면). 광고 정산에 쓰이면 잃으면 안 된다 | 화면 표시용: S4 재시도 없음 · M2(Q1의 답에 따라 Outbox를 거치나) · M3'(Q11) · M5' 버리고 센다 | **잃어도 되지만 두 번 세면 틀린다.** 조회수는 더하는 값이라 다음 값이 덮어 쓰지 않고, M3(최소 한 번)으로 받으면 중복이 수를 부풀린다. 등급은 "잃음"만 보므로 중복은 따로 물어야 한다(Q6·Q7). 쓰임새가 등급을 가르므로 메인이 정할 수 없다 | B2: "그 밖" — ③과 같은 처리. B3: 사용자가 "통계" 같은 등급을 둘 수 있다 |
| ⑤ 알림 메일 보내기 | 갈린다 — 비밀번호 재설정 메일은 사용자가 못 받으면 다시 요청하므로 "다시 요청하면 된다", 주문 확인 메일은 못 받아도 주문은 맞으므로 "잃어도 된다"에 가깝다 | M1 또는 M2 · M3 · M5/M5' | 메시지에서 "다시 요청하면 된다"는 뜻이 흐리다 — 보내고 끝나는 메시지라 실패가 보낸 쪽에 드러나지 않는다(사람이 "안 왔다"고 알아챌 때만). 메일 서버 호출은 DB 밖의 일이라 M4(Inbox)로 중복을 막지 못한다 — 처리 뒤 확인 전에 죽으면 메일이 두 번 간다. 메일 서버가 외부면 Q10 | B2: "그 밖" 하나라 흐림이 없다. B3: 사용자가 적는다 |
| ⑥ A→B→C로 이어지는 호출에서 C가 느리다 | 호출마다 매긴다(A→B가 결제면 잃으면 안 된다 등) | S1 층마다 타임아웃 · S9 A가 정한 기한의 남은 시간을 B가 C에 넘기고, 남은 시간이 없으면 C를 부르지 않는다 · S6 재시도는 한 층에서만 · S8 B가 C에 대해 서킷 브레이커(Q5) · C가 B의 응답에서 부가 부분이면 S10 | 재시도를 A·B 가운데 어디서 할지(Q3). 서킷 브레이커와 재시도 예산(S7)을 함께 둘지 — AWS1은 서킷 브레이커 대신 토큰 버킷을 쓴다고 적는다(Q5). B가 HTTP로 C를 부르면 기한을 넘기는 방법이 정해지지 않았다(9절) | B2·B3: 등급과 상관없는 줄(S1·S6·S9)은 같다 |
| ⑦ 같은 주문 생성 요청이 재시도로 두 번 온다 | 주문 생성 자체는 "다시 요청하면 된다"로도 읽힌다(실패가 보이고 다시 누르면 된다). 그러나 두 번 처리되면 주문이 둘 생긴다 | B1에서 "다시 요청하면 된다"로 매기면 S3 — 멱등이 아니므로 자동 재시도는 하지 않는다. 그러나 사용자가 다시 누르거나 브라우저가 다시 보낸 요청은 막지 못한다. "잃으면 안 된다"로 매기면 S2 멱등 키로 막는다 | **등급과 중복의 축이 다르다.** 멱등 키는 "잃으면 안 되나"가 아니라 "두 번 처리되면 틀리나"에 걸려야 맞다(Q6) | B2: "그 밖"이면 멱등 키가 없다 — 같은 틈. B3: 사용자가 적는다 |
| ⑧ 소비자가 처리 중에 죽는다 | 메시지의 등급대로 | 잃으면 안 된다·다시 요청하면 된다: M3 — 확인하지 않았으므로 다시 온다(RMQ1, KAFKA1) → M4 — DB 처리와 id 기록이 한 트랜잭션이면, 커밋 전에 죽었을 때는 둘 다 없어 다시 처리하고 커밋 뒤에 죽었을 때는 id가 있어 버린다. 잃어도 된다: M3'의 나를 고르면 그 메시지를 잃는다 | 처리가 DB 밖의 일을 포함하면(⑤의 메일, 외부 호출) 한 트랜잭션이 되지 않아 줄이 없다 — 외부 쪽이 멱등 키를 받으면 S2를 메시지 처리에도 쓰는 줄을 더할지 물어야 한다 | B2: "그 밖"에 M3'의 어느 쪽을 줄지 하나로 정해야 한다 |

정리: 여덟 가운데 ①②⑥⑧은 줄에 닿는다(①은 외부 시스템의 범위 Q10, ②는 순서의 업무 사실이 남는다). ③④는 B1이 B2보다 맞는 처리를 준다. ④⑦은 **등급이 중복을 다루지 않는다**는 같은 틈을 드러낸다(Q6). ⑤는 메시지에서 둘째 등급이 흐리다는 것을 드러낸다(Q12).

---

## 5. 확인한 출처와 원문 (2026-11-23에 받아 문장을 찾음)

확인 방법: 모든 페이지를 `curl`로 받아 태그를 걷어 낸 본문에서 아래 문장을 문자열로 찾았다(요약 모델의 인용이 아니다). AWS1은 받을 때 `builder.aws.com`의 같은 글로 옮겨졌다.

| ID | 링크 | 찾은 원문 |
|---|---|---|
| GRPC1 | https://grpc.io/docs/guides/deadlines/ | "By default, gRPC does not set a deadline which means it is possible for a client to end up waiting for a response effectively forever. To avoid this you should always explicitly set a realistic deadline in your clients." · "Automatically propagating the deadline from an incoming RPC to outgoing RPCs … is enabled by default (e.g. Java and Go)." (가운데는 페이지 문장 그대로가 아니라 줄임) · "gRPC converts the deadline to a timeout from which the already elapsed time is already deducted." |
| GRPC2 | https://grpc.io/docs/guides/retry/ | "Retry is enabled by default, but there is no default retry policy. Without a retry policy, gRPC cannot safely retry RPCs in most cases." · `"retryableStatusCodes": [ "UNAVAILABLE" ]` · "Jitter of plus or minus 20% is applied to the backoff delay to avoid hammering servers at the same time from a large number of clients." · "gRPC supports throttle limit that prevents server overload due to retries." · "Once the response header is received, the RPC is committed. No further retries will be attempted" |
| AWS1 | https://aws.amazon.com/builders-library/timeouts-retries-and-backoff-with-jitter/ (→ https://builder.aws.com/content/3EumjoZascWd1oZiEgL8ORlv3qE/timeouts-retries-and-backoff-with-jitter) | "A best practice in Amazon is to set a timeout on any remote call, and generally on any call across processes even on the same box. This includes both a connection timeout and a request timeout." · "A timeout or failure doesn't necessarily mean that side effects haven't happened." · "If errors are caused by load, retries can be ineffective if all clients retry at the same time. To avoid this problem, we employ jitter." · "If each layer retries independently, the load on the database will increase 243x" · "our best practice is to retry at a single point in the stack." · "retries are selfish." · "circuit breakers introduce modal behavior into systems that can be difficult to test, and can introduce significant addition time to recovery. We have found that we can mitigate this risk by limiting retries locally using a token bucket." · "we choose an acceptable rate of false timeouts (such as 0.1%). Then, we look at the corresponding latency percentile" (값은 그들의 예 — 우리 값으로 쓰지 않는다) |
| AWS2 | https://aws.amazon.com/builders-library/making-retries-safe-with-idempotent-APIs/ | "incorporate a unique caller-provided client request identifier into our API contract. Requests from the same caller with the same client request identifier can be considered duplicate requests" · "the process that combines recording the idempotent token and all mutating operations related to servicing the request must meet the properties for an atomic, consistent, isolated, and durable (ACID) operation." · "deliver a semantically equivalent response in every case for the same unique request identifier for some interval." · 절 제목 "Same client request ID, different intent" |
| AWS3 | https://aws.amazon.com/blogs/architecture/exponential-backoff-and-jitter/ | "Most AWS SDKs now support exponential backoff and jitter as part of their retry behavior" · "Let's call the algorithm above "Full Jitter", and consider two alternatives." (줄에는 쓰지 않았다 — 지터를 만드는 방식이 여럿이라는 참고) |
| SRE1 | https://sre.google/sre-book/handling-overload/ | "A request made to a backend is associated with one of four possible criticality values" · CRITICAL_PLUS "Reserved for the most critical requests, those that will result in serious user-visible impact if they fail." · SHEDDABLE_PLUS "This is the default for batch jobs, which can retry requests minutes or even hours later." · "We found that four values were sufficiently robust to model almost every service." · "we implement a per-request retry budget of up to three attempts." |
| SRE2 | https://sre.google/sre-book/addressing-cascading-failures/ | "Rather than inventing a deadline when sending RPCs to backends, servers should employ deadline propagation." · "High deadlines can result in resource consumption in higher levels of the stack when lower levels of the stack are having problems. Short deadlines can cause some more expensive requests to fail consistently." · "Always use randomized exponential backoff when scheduling retries." · "Limit retries per request. Don't retry a given request indefinitely. Consider having a server-wide retry budget." · "avoid amplifying retries by issuing retries at multiple levels" · "Graceful degradation takes the concept of load shedding one step further by reducing the amount of work that needs to be performed." · "Propagating cancellations reduces unneeded or doomed work" |
| AZ1 | https://learn.microsoft.com/en-us/azure/architecture/patterns/retry | "Consider whether the operation is idempotent. If so, it's inherently safe to retry. Otherwise, retries could cause the operation to be executed more than once, with unintended side effects." · "The retry policy should be tuned to match the business requirements of the application and the nature of the failure. For some noncritical operations, it's better to fail fast rather than retry several times" · "if a task that contains a retry policy invokes another task that also contains a retry policy, this extra layer of retries can add long delays to the processing. It might be better to configure the lower-level task to fail fast and report the reason for the failure back to the task that invoked it." |
| AZ2 | https://learn.microsoft.com/en-us/azure/architecture/patterns/circuit-breaker | "The Circuit Breaker pattern helps prevent an application from repeatedly trying to run an operation that's likely to fail." · "Open: The request from the application fails immediately and an exception is returned to the application." · "Half-Open: A limited number of requests from the application are allowed to pass through and invoke the operation." · "degrade its functionality, invoke an alternative operation" |
| AZ3 | https://learn.microsoft.com/en-us/azure/architecture/databases/guide/transactional-outbox-cosmos | "Regardless of the error, the system can't publish the OrderCreated event to the message bus, and other services aren't notified that an order was created." · "Lost events can cause data inconsisten[cies]" (Cosmos DB 전용 글이다 — 일반 Transactional Outbox 패턴 페이지는 열지 않았다, 9절) |
| MS1 | https://microservices.io/patterns/data/transactional-outbox.html | "Messages are guaranteed to be sent if and only if the database transaction commits" · "The Message relay might publish a message more than once. It might, for example, crash after publishing a message but before recording the fact that it has done so." · "a message consumer must be idempote[nt]" |
| MS2 | https://microservices.io/patterns/communication-style/idempotent-consumer.html | "At-least once delivery guarantees that a message broker will deliver a message to a consumer even if errors occur. One side-effect, however, is that the consumer can be invoked repeatedly for the same message. Consequently, a consumer must be idempotent" · "the message handler inserts the message's ID into the PROCESSED_MESSAGE table." |
| KAFKA1 | https://kafka.apache.org/44/design/design/ | "At most once –Messages may be lost but are never redelivered. At least once –Messages are never lost but may be redelivered." · "It can read the messages, then save its position in the log, and finally process the messages. … This corresponds to "at-most-once" semantics" · "It can read the messages, process the messages, and finally save its position. … This corresponds to the "at-least-once" semantics" · "In many cases messages have a primary key and so the updates are idempotent" · "the Kafka producer also supports an idempotent delivery option which guarantees that resending will not result in duplicate entries in the log." |
| RMQ1 | https://www.rabbitmq.com/docs/confirms | "When manual acknowledgements are used, any delivery (message) that was not acked is automatically requeued when the channel (or connection) on which the delivery happened is closed." · "consumers must be prepared to handle redeliveries and otherwise be implemented with idempotence in mind." · "automatic message acknowledgement should be considered unsafe and not suitable for all workloads." |
| RMQ1' | https://www.rabbitmq.com/docs/reliability | "consumer applications will need to perform deduplication or handle incoming messages in an idempotent manner." |
| RMQ2 | https://www.rabbitmq.com/docs/dlx | "Messages from a queue can be "dead-lettered", which means these messages are republished to an exchange when any of the following four events occur." · "The message is returned more times to a quorum queue than the delivery-limit." |
| RMQ3 | https://www.rabbitmq.com/docs/queues | "Multiple active consumers on the same queue: the broker still dequeues in FIFO, but any redelivery can change order." |

---

## 6. 사용자에게 물을 것

메인이 정하면 안 되는 갈림이다. 등급(분기 B)은 1절에 있다 — 아래는 그 밖에 정해야 문서가 서는 것들이다. 권하는 안은 메인의 안이고, 근거가 일반 지식뿐이라는 것을 함께 알린다.

**Q0. 등급: B1을 유지하나** — 1절과 4절의 결과. 권하는 안: B1 유지. 이유: ③④에서 B2는 둘 가운데 하나에 맞지 않는 처리를 준다. 다만 Q6·Q12의 답으로 B1의 틈을 메운다.

**Q1. 잃어도 되는 메시지도 Outbox를 거치나** (M2, `messaging.md` 73행이 이 문서로 미룬 것. 명세 템플릿 7절은 "메시지를 Outbox로 거치는 것"을 줄이 정해 둔 것으로 보므로 바꾸려면 이 답이 필요하다)
- 가. 모두 거친다(지금 그대로) — 얻는 것: 규칙이 하나, `service-communication.md`를 고치지 않는다. 내주는 것: 잃어도 되는 메시지에도 메시지 릴레이와 지연을 치른다.
- 나. 잃어도 되는 등급은 커밋 뒤 바로 보낸다 — 얻는 것: 릴레이와 Outbox 테이블이 없다. 내주는 것: 커밋과 보내기 사이에 죽으면 잃는다. `service-communication.md` 25행에 등급 조건을 더한다.
- 다. 나에 더해 저장하지 않는 방식도 줄로 둔다 — 얻는 것: 브로커의 저장 비용도 없다. 내주는 것: 꺼져 있던 받는 쪽이 못 받는다. `messaging.md`에 줄을 더하는 일이 따라온다(그 문서 73행 "core NATS를 줄로 둘지는 그 뒤에 본다").
- 권하는 안: **가**(메시징 실험 전까지). 이유: 나·다가 얻는 것(지연, 처리량)은 모두 재지 않았고, 잃는 것은 크기와 상관없이 생긴다. 실험 뒤 I8대로 다시 묻는다.

**Q2. 등급을 언제 묻나**
- 가. 명세 인터뷰에서 그 설계의 호출·메시지를 한꺼번에 늘어놓고, 메인의 등급 후보와 가르는 물음의 답을 함께 보여 확인받는다 — 얻는 것: 한 번에 끝나고 명세에 남는다. 내주는 것: 구현 중에 새로 생긴 호출은 따로 묻는다.
- 나. 호출이나 메시지를 만들 때마다 묻는다 — 얻는 것: 빠뜨리지 않는다. 내주는 것: 질문이 잦다.
- 권하는 안: **가**, 구현 중에 생긴 것은 나.

**Q3. 재시도는 사슬의 어느 층에서 하나** (S6)
- 가. 처음 요청을 받은 층(맨 위) 한 곳 — 얻는 것: 사용자 요청 하나의 재시도를 한 곳에서 센다. 내주는 것: 아래층이 이미 한 일을 버리고 다시 한다(AWS1 "may waste work from previous calls").
- 나. 실패한 호출 바로 위의 층 한 곳 — 얻는 것: 다시 하는 일이 가장 적다. 내주는 것: 위층들은 재시도하지 않아야 하므로 층마다 "재시도하지 않는다"를 지켜야 한다.
- 다. 층과 상관없이 "멱등 키를 가진 층"에서만 — 얻는 것: S2와 맞물린다. 내주는 것: 키가 없는 사슬은 재시도할 곳이 없다.
- 권하는 안: **나**. 이유: AZ1이 "lower-level task to fail fast and report … to the task that invoked it"라 적어 반대 방향이지만, AWS1은 맨 위의 재시도가 일을 버린다고 적는다 — 출처끼리 갈리므로 실험(9절 잴 것 3)으로 견준 뒤 정하는 것도 선택지로 둔다.

**Q4. "다시 요청하면 된다"인 동기 호출을 자동으로 재시도하나** (S3)
- 가. 멱등이면 정한 횟수까지 자동 재시도 — 얻는 것: 일시적 실패가 사용자에게 보이지 않는다. 내주는 것: 불린 쪽 부하, 실패를 보기까지의 시간.
- 나. 재시도하지 않고 빨리 실패해 사람이 다시 누르게 한다 — 얻는 것: 장애 때 부하가 늘지 않는다. 내주는 것: 일시적 실패가 그대로 보인다.
- 권하는 안: **가**(S7의 상한·예산과 함께).

**Q5. 서킷 브레이커를 쓰나, 등급과 묶나** (S8)
- 가. 모든 동기 호출에 둔다.
- 나. 두지 않고 재시도 예산(S7, 토큰 버킷)으로 갈음한다 — AWS1이 고른 방식.
- 다. 잃어도 되거나 다시 요청하면 되는 호출에만 두고(막히면 S10으로 비운다), 잃으면 안 되는 호출은 S11로 간다.
- 얻는 것·내주는 것은 S8 줄. 권하는 안: **나**를 기본으로, 불린 쪽이 오래 죽는 일이 관측되면 다를 더한다. 이유: 서킷 브레이커는 라이브러리를 더하는 일이 되기 쉽고(전환 기준), 시험이 어렵다는 대가가 출처에 있다.

**Q6. 멱등 키를 등급에 묶나, "두 번 처리되면 틀리나"로 따로 가르나** (S2, 사례 ④⑦)
- 가. 등급에 묶는다(잃으면 안 되는 쓰기만) — 얻는 것: 물음이 하나. 내주는 것: 주문 생성(⑦)처럼 다시 요청하면 되지만 두 번이면 틀리는 호출이 빠진다.
- 나. 등급과 따로 "두 번 처리되면 틀리나"를 묻고, 예면 등급과 상관없이 멱등 키 — 얻는 것: ⑦의 틈이 메워진다. 내주는 것: 호출마다 물음이 둘이 된다.
- 권하는 안: **나**. 이 답은 업무 사실이라 등급처럼 메인이 후보를 내고 사용자가 확인한다.

**Q7. 값을 덮어 쓰는 처리도 Inbox를 거치나** (M4)
- 가. 모두 거친다(`service-communication.md` 25행 그대로). 나. 처리 자체가 멱등(같은 키에 같은 값을 덮어 씀)이면 Inbox 테이블을 생략한다 — KAFKA1의 "primary key" 문장. 내주는 것: "처리 자체가 멱등인가"를 가르는 판단이 하나 더 생기고, 틀리면 중복이 반영된다.
- 권하는 안: **가**. 바꾸면 이미 합의한 줄을 바꾸는 것이다.

**Q8. 부분 실패 때 나머지만 응답하나** (S10)
- 가. 메인의 안대로(잃으면 안 되는 부분이 실패하면 전체 실패, 그 밖은 비우고 표시). 나. 늘 전체를 실패로 한다 — 얻는 것: 응답 계약이 단순. 내주는 것: 부가 기능 하나가 화면 전체를 막는다.
- 권하는 안: **가**.

**Q9. 키 순서와 재시도·실패분 모으기가 부딪힐 때** (M6) — 가·나·다는 M6 줄. 권하는 안: 정하지 않고 그때마다 묻는다(업무에 따라 "더하기"인지 "덮어 쓰기"인지가 갈려 한 가지로 정할 수 없다). 고르면 그 안을 줄로 둔다.

**Q10. 이 문서의 줄이 외부 시스템 호출과 브라우저의 호출에도 걸리나** (사례 ①⑤)
- 가. 서비스 사이(내부)만 — 외부 호출은 외부 연계 문서(작성 예정), 브라우저 호출은 `client-communication.md`. 내주는 것: 결제 대행사·메일 서버처럼 가장 중요한 호출이 줄 없이 남는다.
- 나. 부르는 상대와 상관없이 타임아웃·재시도·멱등 키의 줄(S1~S11)은 모든 동기 호출에 걸린다. 상대가 멱등 키를 받는지 같은 상대의 사정은 외부 연계 문서가 정한다.
- 권하는 안: **나**. 이유: S1~S11은 상대가 누구든 같은 문제(결과를 모름, 부하가 곱해짐)를 다룬다.

**Q11. 잃어도 되는 메시지를 받자마자 확인하나** (M3') — 가: 처리 뒤 확인(M3과 같다). 나: 자동 ack. 권하는 안: **가**. 이유: 자동 ack는 RabbitMQ 문서가 안전하지 않다고 적고, 얻는 것(처리량)은 재지 않았다.

**Q12. 메시지에서 "다시 요청하면 된다"를 어떻게 다루나** (사례 ⑤)
- 가. 메시지에는 두 등급만 쓰고, 동기 호출에서 둘째 등급인 것은 메시지가 되면 "잃으면 안 된다"로 올린다 — 얻는 것: 메시지에서 흐림이 없다. 내주는 것: 비밀번호 재설정 메일 같은 것까지 무거운 처리를 받는다.
- 나. 메시지의 둘째 등급은 첫째 등급과 같은 줄을 받되 실패분 모으기의 알림만 뺀다.
- 다. 메시지의 둘째 등급은 셋째 등급과 같은 줄을 받는다.
- 권하는 안: **가**. 이유: "실패가 보낸 쪽에 드러난다"는 조건이 메시지에서는 서지 않는다.

**Q13. 낱말** — 작업 지시는 "차단기"였으나, 초안은 `playbooks/writing/principles.md` 규칙 20(현업에서 통용되는 외래어는 한글 표기)에 따라 "서킷 브레이커"로 적었다. "백오프", "지터"도 같은 이유다. "실패분 모으기(dead letter)"와 "기한"은 `messaging.md`·`service-communication.md`의 낱말을 그대로 썼다(규칙 11). 바꿀 것이 있으면 알려 주면 된다.

---

## 7. 앞의 세 문서에 넣을 가리킴

| 위치(`main` 기준) | 지금 | 넣을 한 구의 초안 |
|---|---|---|
| `service-communication.md:23` (동기 호출 줄의 내주는 것) | 불린 쪽이 느리면 관련 없는 부분까지 실패할 수 있다 | 끝에 "— 이것을 막는 타임아웃, 재시도, 서킷 브레이커는 `communication-reliability.md` 2절" |
| `service-communication.md:25` (메시지 줄) | Outbox + 브로커 + Inbox, 받는 쪽 멱등 | 선택 칸 끝에 "확인 시점, 중복 처리, 실패분 모으기는 `communication-reliability.md` 3절". Q1에서 나·다를 고르면 상황 칸에 "잃어도 되는 메시지는 `communication-reliability.md`의 M2" |
| `service-communication.md:38` (기한·취소 전파 줄) | gRPC 단건 호출을 고른다 | 얻는 것 끝에 "기한을 누가 정하고 어떻게 넘기나는 `communication-reliability.md`" — 이 줄의 선택(전송 방식)은 바꾸지 않는다 |
| `service-communication.md:79` (아직 줄이 없는 것) | 이미 `communication-reliability.md`를 가리킨다 | 바꾸지 않는다(문서가 생기면 링크로) |
| `messaging.md:13` (잃으면 안 되는 작업) | "등급의 기준은 `communication-reliability.md`가 정한다" | "잃으면 안 되는 작업" → "잃으면 안 되는 등급(`communication-reliability.md` 1절)"로 낱말을 맞춘다. 문장의 뜻은 그대로 |
| `messaging.md:19` (RabbitMQ 줄) | "확인 방식과 실패분 처리를 어떻게 둘지는 `communication-reliability.md`가 정한다" | 바꾸지 않는다(링크로) |
| `messaging.md:73` (잃어도 되는 메시지의 Outbox) | 이 문서가 정한다고 미뤘다 | Q1의 답을 적는다. 가면 "잃어도 되는 메시지도 Outbox를 거친다(`communication-reliability.md` M2)" |
| `client-communication.md:77` (아직 줄이 없는 것) | 타임아웃·재시도에 대한 말이 없다 | Q10에서 나를 고르면 "화면이 부르는 호출의 타임아웃과 재시도, 부분 실패 때의 응답은 `communication-reliability.md`" |
| `ROUTING.md:14` (무엇을 읽나 표) | "`communication-reliability.md` (작성 중)" | 링크로 바꾸고 괄호에 "등급을 먼저 가른다 — 가르는 물음은 1절" |

### 기존 세 문서가 이미 말한 것과 부딪힐 수 있는 곳

- `service-communication.md:17` 사가 줄 "중복 수신을 멱등으로 처리해야 한다" · `:25` "같은 메시지가 두 번 갈 수 있어 받는 쪽을 멱등으로 만든다", "Outbox + 메시지 브로커 + Inbox" — M1·M4는 이것을 되풀이하지 않고 가리킨다. Q1(나·다)이나 Q7(나)을 고르면 이 줄의 선택을 바꾸는 것이라 이 줄을 고쳐야 한다(I5 — 사용자의 답으로만).
- `service-communication.md:23` "불린 쪽이 느리거나 응답하지 않으면 … 관련 없는 부분까지 실패할 수 있다"(출처 Circuit Breaker pattern) — S1·S8의 얻는 것과 맞는다. 부딪히지 않는다.
- `service-communication.md:31,35,36,38,39,53` "기한·취소의 전파"는 gRPC를 고르는 이유다. S9가 "HTTP로도 기한을 넘긴다"를 선택으로 두면 "기한 전파가 필요하면 gRPC"(38행)와 부딪힌다 — 그래서 S9는 전송 방식을 정하지 않고 38행을 가리킨다. HTTP로 남은 호출에 기한을 넘기는 코드를 만드는 것은 S9의 내주는 것으로만 적었다.
- `messaging.md:7` 낱말 "건별 재시도와 실패분 모으기", `:41-46` 기능 표, `:44` RabbitMQ 4.3의 nack/reject — M5는 낱말과 사실을 그대로 쓰고 방식별 지원은 기능 표를 가리킨다.
- `messaging.md:13` "잃으면 안 되는 작업이면 … 잃지 않는 설정으로 세운다", `:17` Redis Streams는 "잃어도 되는 작업"에만, `:25` "잃으면 안 되는 작업인데 클러스터가 … 갖추지 못한 경우" 묻는다 — 등급 이름을 "작업"에서 "등급"으로 바꾸면 이 세 곳의 낱말을 함께 맞춘다(뜻은 그대로). 1절의 가르는 물음이 이 세 곳의 "잃으면 안 되는/잃어도 되는"의 정의가 된다.
- `messaging.md:18,52` Kafka의 "처리한 뒤 위치 저장"(at-least-once), `:53` RabbitMQ "수동 ack", "자동 ack는 안전하지 않다" — M3과 같은 말이다. M3'의 나(자동 ack)를 고르면 `messaging.md`의 "잃지 않는 설정"과는 부딪히지 않지만(잃어도 되는 등급에만), 같은 사실을 두 곳에 적지 않도록 M3'은 그 칸을 가리킨다.
- `messaging.md:73` "잃어도 되는 메시지 … 지금은 Outbox를 거친다 … `communication-reliability.md`가 정하고, core NATS를 줄로 둘지는 그 뒤에 본다" — Q1이 이것을 정한다.
- `client-communication.md` — 타임아웃·재시도·등급에 대한 문장이 없다. 다시 붙기와 백오프는 WebSocket 칸(`:52` RFC 6455 7.2.3 "첫 시도를 무작위로 늦추고 backoff")과 SSE의 `retry`(`:60`)에 있다 — 이것은 연결을 다시 여는 일이고 S5(호출의 재시도)와 다른 것이라 부딪히지 않는다. Q10에서 나를 고르면 브라우저의 fetch 호출에도 S1~S10이 걸린다는 가리킴만 더한다.
- `ROUTING.md` 전환 기준(`main` 57행 "코드에 새 의존성(라이브러리)을 더하는 것도 새 기술을 더하는 것") — 서킷 브레이커나 재시도 라이브러리를 더하면 이 기준이 앞선다. 이 문서의 줄은 "무엇을 한다"만 정하고 라이브러리를 고르지 않는다.
- `templates/requirement-spec.md`(`main` 81행 "잃어도 되는 작업인가"는 늘 묻는다, 84행 "메시지를 Outbox로 거치는 것"은 줄이 정해 둔 것) — 1절의 "등급은 메인이 정하지 않는다"와 Q1이 이것과 맞는다.

---

## 8. 80줄 가늠

| 부분 | 줄 수 (가늠) |
|---|---|
| 제목, 머리 문단(읽는 법, 근거, 낱말) | 6 |
| 1절 등급: 표(머리 2 + 3) + 가르는 물음 4 + 누가 정하나·가르기 어려운 경우 4 + 앞뒤 문장 | 16 |
| 2절 동기 호출: 표(머리 2 + 11) + 앞 문장 | 15 |
| 3절 메시징: 표(머리 2 + 8) + 앞 문장 | 12 |
| 묻는 경우(가를 수 없음, 외부 시스템 등) | 5 |
| 아직 줄이 없는 것 | 3 |
| 절 제목과 빈 줄 | 14 |
| **합계** | **약 71줄** |

80줄 안에 든다고 본다. Q1에서 다를 고르거나 Q6·Q12로 등급 표에 줄이 늘면 넘을 수 있다. 넘으면 I6대로 나눈다 — `communication-reliability.md`(등급과 동기 호출) · `messaging-reliability.md`(메시지의 등급별 줄). ROUTING 표에는 앞의 것 하나만 두고 그것이 뒤의 것을 가리킨다.

---

## 9. 잴 것 (장애 대응 실험의 측정 목록)

위 줄에서 실제로 "잴 것"으로 적은 것만 모았다. 메시징 실험 쪽 항목은 `messaging.md`·`service-communication.md`에 이미 있는 것과 겹치면 그쪽을 가리킨다.

1. 불린 쪽의 응답 시간 분포와 타임아웃 값별 거짓 타임아웃 비율(S1).
2. 재시도 횟수별 성공률과 응답 시간(S3), 일시적 실패가 몇 번째 시도 안에 풀리는지(M5).
3. 층마다 재시도할 때와 한 층에서만 할 때 맨 아래의 요청 배수(S6), 그리고 재시도 층(위·아래)에 따라 버려지는 일의 양(Q3).
4. 지터 유무별 불린 쪽의 요청 몰림과 회복 시간(S5).
5. 재시도 예산 유무별 불린 쪽 부하와 회복 시간(S7).
6. 서킷 브레이커 유무별 부른 쪽 지연과 오류, 회복 뒤 정상까지의 시간(S8) — 재시도 예산(5)과 같은 장애에서 견준다(Q5).
7. C가 느릴 때 기한 전파 유무별 B·C의 헛일(S9).
8. 멱등 키 저장이 더하는 쓰기 지연(S2), "확인 중"으로 남는 건수와 맞춰지기까지의 시간(S11).
9. 잃어도 되는 등급에서 일시적 장애 동안 잃은 건수(S4)와 버린 건수(M5').
10. 메시징 실험과 함께: Outbox 유무별 보내기 지연·처리량과 보내는 쪽을 죽였을 때 잃은 건수(M2) · Inbox 기록이 더하는 처리 지연(M4) · 같은 키 멈춤이 뒤 메시지 지연에 주는 영향(M6). 확인 시점별 처리량(M3·M3')과 Outbox를 거친 전달 지연(M1)은 `messaging.md:19`, `service-communication.md:25`의 항목 그대로.

---

## 10. 확인하지 못한 것

1. **HTTP에서 기한을 넘기는 표준 헤더** — 찾아 열지 않았다. S9는 "헤더 등으로 넘기는 코드를 직접 만든다"까지만 적었다. 쓸 때 공식 문서(예: gRPC의 HTTP 매핑, 사용하는 프레임워크)를 열어 확인하거나 9절의 "확인하지 못함"으로 둔다.
2. **Microsoft의 일반 Transactional Outbox 패턴 페이지** — 받은 것은 Cosmos DB 전용 글(AZ3)이다. 일반 패턴 페이지의 주소를 확인하지 않아 열지 않았다. M2의 근거는 MS1이 주이고 AZ3은 보조다.
3. **gRPC 재시도의 hedging과 "server push back"** — 같은 페이지에 이름은 있으나 문장을 읽지 않았다. 줄에 쓰지 않았다.
4. **AWS1 본문의 일부** — 받은 본문이 15KB로, 글의 뒤쪽(백오프의 세부, 지터 절의 끝)이 빠졌을 수 있다. 줄에 쓴 문장은 모두 받은 본문에서 찾은 것이다.
5. **SRE1의 criticality가 호출 사슬로 넘어가는지** — 기억으로는 "propagated automatically"라는 문장이 있으나 받은 본문에서 찾지 못했다. 쓰지 않았다(등급을 사슬로 넘길지는 Q2·Q7과 함께 볼 거리).
6. **결제 대행사·메일 서버 같은 외부 상대가 멱등 키를 받는지** — 상대마다 다르고 열어 보지 않았다(Q10).
7. **NATS JetStream의 중복 제거(`Nats-Msg-Id`)와 Kafka의 트랜잭션(exactly-once)** — 열지 않았다. M4는 받는 쪽의 Inbox만 다뤘다. KAFKA1에서 "idempotent delivery option"(보내는 쪽 중복 제거)의 존재만 확인했다.
8. **RabbitMQ의 `redeliver` 플래그로 중복을 거를 수 있나** — RMQ1'은 "This is a hint … This is not guaranteed"라 적는다(문장 앞부분만 확인). 그래서 M4에 쓰지 않았다.
