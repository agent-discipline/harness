# task 04 초안 — `client-communication.md`의 줄과 사례에 대어 본 결과

작성 2026-11-22. 저장소 파일은 고치지 않았다. 메인이 사용자에게 보이고 확인받기 위한 초안이고, 확인받은 뒤에 `playbooks/decisions/client-communication.md`를 쓴다. 출처는 모두 2026-11-22에 `curl -sL`로 받아(원문은 `scratchpad/t04-src/`) 문장을 문자열로 찾은 것이다. 원문은 3절 끝의 출처 표에 있다. 열지 못했거나 문장을 찾지 못한 것은 3절 끝의 "출처 미확인"에 따로 모았다.

전제: 이 문서는 브라우저(웹 화면, 관리자 화면)가 우리 서버를 부르는 경우만 다룬다. 서버 사이는 `service-communication.md`, 망 밖의 암호화는 그 문서 5절(항상 TLS — https, wss)이 정한다. 모바일 네이티브 앱과 "우리가 배포하지 않는 시스템"이 대상인지는 8절 Q7·Q8에서 묻는다.

---

## 1. 분기표 초안

위에서부터 차례로 묻고, **처음 걸리는 줄**의 선택을 따른다. 아래 줄의 상황은 위 줄에 들지 않는다는 것을 앞에 깔고 있다. 한 기능이 두 호출로 나뉘는 것(진행률은 SSE로, 결과 파일은 HTTP로)은 호출마다 따로 줄을 고르는 것이라 걸침이 아니다. 한 호출이 두 줄에 걸리면 고르지 않고 묻는다(표 아래).

| # | 상황 | 선택 | 얻는 것 | 내주는 것 | 근거 | 확인한 날 |
|---|---|---|---|---|---|---|
| 0 | 브라우저가 부르려는 기능이 서버 안에서 gRPC 서비스로 열려 있다 | 브라우저는 gRPC(gRPC-Web)로 부르지 않는다. 브라우저가 부르는 우리 HTTP 서버를 아래 1~4번 줄로 정해 열고, 그 서버가 안에서 gRPC를 부른다(`service-communication.md` 3절) | 브라우저 앞에 gRPC-Web 번역 프록시를 두지 않는다. 브라우저 쪽에서 클라이언트 스트림과 양방향 스트림이 안 되는 제약을 받지 않는다 | 브라우저가 `.proto` 계약과 생성 코드를 쓰지 못해, 브라우저 쪽 계약(JSON의 모양)을 따로 둔다. 가운데 서버가 두 계약 사이를 옮기는 코드를 가진다 | 사용자 판단 2026-11-22(선택) · 일반 지식: [The state of gRPC in the browser](https://grpc.io/blog/state-of-grpc-web/), [grpc-web README](https://github.com/grpc/grpc-web) | 2026-11-22 |
| 1 | 연결이 열린 동안 브라우저도 서버도 상대가 묻지 않은 메시지를 보내고, 브라우저가 보낸 것과 서버가 보낸 것이 한 흐름 안에서 순서가 맞아야 한다(함께 편집에서 내 입력과 남의 입력) 【경계 — Q3】 | WebSocket (wss) | 한 연결로 두 쪽이 주고받는다. 텍스트와 바이너리 메시지를 보낸다. 포트 80·443과 HTTP 프록시를 지나도록 설계됐다 | 끊겼을 때 다시 붙기와 놓친 메시지 이어 받기를 직접 만든다(표준은 연결이 닫히면 close 이벤트를 내고 끝난다. 다시 붙을 때는 backoff를 쓰라고 RFC가 적는다). 생성자가 URL과 하위 프로토콜만 받아 인증 헤더를 싣지 못한다(쿠키 등 HTTP 서버의 인증 수단을 쓴다). backpressure가 없어 처리보다 빨리 오면 메모리나 CPU를 채운다. 리버스 프록시에 Upgrade 설정이 따로 필요하고, nginx는 기본으로 60초 동안 데이터가 없으면 끊는다(제품의 기본값). 여러 인스턴스에 나누는 방식은 `load-balancing.md` | 사용자 판단 2026-11-22(선택) · 일반 지식: [MDN WebSockets API](https://developer.mozilla.org/en-US/docs/Web/API/WebSockets_API), [WHATWG WebSockets](https://websockets.spec.whatwg.org/), [RFC 6455](https://www.rfc-editor.org/rfc/rfc6455), [nginx WebSocket proxying](http://nginx.org/en/docs/http/websocket.html) · 잴 것: 웹 통신 실험의 연결 수별 서버 메모리, 끊긴 뒤 다시 붙기까지의 시간과 놓친 메시지 수, 프록시를 거칠 때 끊기는 조건 | 2026-11-22 |
| 2 | 서버가 브라우저의 요청 없이, 값이 생길 때마다 브라우저로 보낸다(알림, 진행률, 상태 변화). 브라우저가 서버에 보내는 것은 하나하나 따로 응답을 받는 요청으로 보내도 된다(그 요청은 3·4번 줄) | SSE (EventSource) 【연결 한도 — Q5, 인증 — Q4】 | 끊기면 브라우저가 스스로 다시 붙고, 마지막으로 받은 이벤트 id를 `Last-Event-ID` 헤더로 보낸다 — 서버가 이벤트에 id를 매기고 그 뒤부터 보내면 놓친 것을 이어 받는다. 응답은 보통의 HTTP 응답(`text/event-stream`)이다 | 서버에서 브라우저로만 간다. EventSource는 생성자가 URL과 `withCredentials`만 받아 인증 헤더를 싣지 못하고 쿠키만 싣는다. HTTP/2가 아니면 브라우저와 도메인마다 열린 연결 수의 한도(6)에 걸려 탭을 여러 개 열면 막힌다(브라우저의 한도). 텍스트(UTF-8)만 보낸다. 다시 붙을 때 응답이 200이 아니거나 `Content-Type`이 다르면 다시 붙지 않고 멈춘다(로그인이 만료돼 401이 오면 멈춘다). 프록시가 응답을 모아 보내면 이벤트가 늦게 닿고(nginx는 `proxy_buffering`이 기본으로 켜져 있다 — 제품의 기본값), 오래된 프록시는 짧은 시간 뒤 연결을 끊는다고 표준이 적는다 | 사용자 판단 2026-11-22(선택) · 일반 지식: [WHATWG Server-sent events](https://html.spec.whatwg.org/multipage/server-sent-events.html), [MDN EventSource](https://developer.mozilla.org/en-US/docs/Web/API/EventSource), [MDN Using SSE](https://developer.mozilla.org/en-US/docs/Web/API/Server-sent_events/Using_server-sent_events), [nginx proxy module](http://nginx.org/en/docs/http/ngx_http_proxy_module.html) · 잴 것: 웹 통신 실험의 연결 수별 서버 메모리, 끊긴 뒤 다시 붙기까지의 시간과 놓친 메시지 수, 프록시의 버퍼링을 켜고 끌 때 이벤트가 닿기까지의 지연 | 2026-11-22 |
| 3 | 브라우저가 묻고 서버가 한 번 답한다. 서로 다른 화면이 같은 데이터를 서로 다른 필드와 깊이로 묻는다 【범위 — Q1】 | GraphQL (query와 mutation은 HTTP POST) | 응답이 질의와 같은 모양이고, 서버는 화면이 어떤 필드를 묻는지 안다. 관련된 객체를 따라가 한 요청으로 받는다(REST라면 왕복이 여러 번) | 보통 POST 하나의 엔드포인트라 HTTP 캐시가 그대로 듣지 않는다(query를 GET으로 받고 캐시 헤더를 주면 쓸 수 있지만 URL 길이에 한도가 있어 persisted query가 필요할 수 있다). 필드마다 resolver가 따로 돌아 N+1 조회가 생기고 batching(DataLoader 등)으로 막는다(크기는 잴 것). 클라이언트가 무거운 질의를 보낼 수 있어 demand control을 둔다. 파일 올리기는 GraphQL이 염두에 두지 않았고 문서는 signed URL을 권한다. 클라이언트 캐시를 쓰려면 객체마다 전역 ID를 낸다 | 사용자 판단 2026-11-22(선택) · 일반 지식: [Queries](https://graphql.org/learn/queries/), [Serving over HTTP](https://graphql.org/learn/serving-over-http/), [Performance](https://graphql.org/learn/performance/), [Caching](https://graphql.org/learn/caching/), [File Uploads](https://graphql.org/learn/file-uploads/), [RFC 9110 9.3.3](https://www.rfc-editor.org/rfc/rfc9110#section-9.3.3) · 잴 것: 웹 통신 실험의 화면 하나의 왕복 횟수와 서버의 조회 횟수(batching 전후), 응답 크기 | 2026-11-22 |
| 4 | 위 어디에도 들지 않는다 — 브라우저가 묻고 서버가 한 번 답한다 (기본) | HTTP + JSON (자원마다 URL) | GET 응답을 브라우저 캐시와 공유 캐시(CDN)가 다시 쓴다(URL이 캐시의 키). fetch가 인증 헤더를 싣는다. 프록시와 게이트웨이가 HTTP의 중개자로 정의돼 있다 | 서버가 먼저 보내지 못한다(서버는 요청에 응답을 보낸다). 화면 하나가 여러 자원을 보이면 자원마다 요청해 왕복이 는다(크기는 잴 것). 공유 캐시는 `Authorization`이 실린 요청의 응답을 허락하는 지시 없이 다시 쓰지 않는다. 다른 출처로 `Authorization`을 실으면 preflight 요청이 하나 더 간다 | 사용자 판단 2026-11-20(밖에서 부르는 쪽은 HTTP + JSON — `service-communication.md` 3절에서 옮김), 2026-11-22(기본) · 일반 지식: [RFC 9110](https://www.rfc-editor.org/rfc/rfc9110), [RFC 9111](https://www.rfc-editor.org/rfc/rfc9111), [MDN Using Fetch](https://developer.mozilla.org/en-US/docs/Web/API/Fetch_API/Using_Fetch), [MDN CORS](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/CORS), [graphql.org Queries](https://graphql.org/learn/queries/)(REST의 왕복) · 잴 것: 웹 통신 실험의 화면 하나의 왕복 횟수와 화면이 다 그려지기까지의 시간 | 2026-11-22 |

아래 경우에는 고르지 않고 사용자에게 묻는다(초안).

- 한 호출이 두 줄에 걸린다. 예: GraphQL로 묻는 화면의 일부 값을 실시간으로 받아야 한다(2번과 3번 — Q2).
- 브라우저도 서버로 보내는데 1번 줄의 "한 흐름 안의 순서"가 필요한지 가를 수 없다(채팅 등 — Q3).
- 인증을 헤더로 실어야 하는데 고른 줄이 SSE나 WebSocket이다(Q4).
- 이미 다른 방식으로 연 연결이 있다(이미 WebSocket을 쓰는 화면에 알림이 필요하다 — Q9).
- 2절 기능 표에서 고른 방식이 필요한 기능을 "조건부"로만 채우는데 그 조건을 채우지 못하거나, "확인하지 않았다"에 걸린다.

설계 메모(문서에는 넣지 않음):

- 1번 줄의 "한 흐름 안의 순서"는 사용자 말("양쪽으로 주고받는 경우")에 메인이 더한 조건이다. 더한 까닭: 브라우저가 가끔 보내는 것만으로 WebSocket이면, SSE + 보통의 요청으로 되는 경우(채팅의 보내기)까지 WebSocket이 되어 다시 붙기를 직접 만드는 대가를 치른다. 그러나 "순서가 맞아야 한다"는 문서로 받친 사실이 아니라 추론이다(WebSocket은 TCP 위의 한 연결이라는 것까지만 RFC로 확인 — 출처 미확인 6). 그래서 Q3으로 묻는다.
- 3번 줄은 사용자 말 그대로 두면 목록과 상세 화면(사례 ①)도 GraphQL에 든다. 사례에서 드러난 문제라 Q1으로 묻는다.
- 0번 줄은 선택이 "쓰지 않는다"인 줄이다. 여섯 칸을 갖게 하려고 "그러면 무엇을 하나"(우리 HTTP 서버가 안에서 gRPC를 부른다)를 선택 칸에 적었다. 표 밖의 한 문장으로 둘지는 Q11.

---

## 2. 기능 표

방식마다 기능을 지원하는지 적은 사실 표다. 칸의 값은 지원 / 조건부(조건을 적었다) / 확인하지 않았다 셋에 더해, 출처가 "안 된다"고 적은 곳은 **안 된다**, 그 방식에서 물음이 성립하지 않는 곳은 **해당 없음**으로 적었다(값을 둘 더한 것은 Q10). 확인한 날: 2026-11-22. 링크 기호는 3절 출처 표의 ID다.

| 방식 | 서버가 먼저 보내기 | 브라우저가 계속 보내기(양방향) | 끊긴 뒤 다시 붙고 놓친 것 이어 받기 | HTTP 캐시 | 인증 헤더 | 보통의 HTTP 프록시와 부하 분산 장치를 지나나 |
|---|---|---|---|---|---|---|
| HTTP + JSON | 해당 없음: 서버는 요청에 응답을 보낸다(R2 3.3) | 해당 없음(요청마다 따로) | 해당 없음(요청마다 새로 보낸다) | 지원: GET 응답(R3, M9). 공유 캐시는 `Authorization`이 실린 요청의 응답을 허락하는 지시가 있을 때만 다시 쓴다(R3 3.5) | 지원: fetch의 `headers`(M6). 다른 출처면 preflight(M10) | 지원: 프록시, 게이트웨이, 터널이 HTTP의 중개자다(R2 3.7) |
| GraphQL | 조건부: subscription. 전송은 GraphQL이 정하지 않고 보통 WebSocket이나 SSE를 쓴다(G4) — 그 방식의 행을 따른다 | 확인하지 않았다 | 조건부: subscription은 끊기면 클라이언트 라이브러리가 다시 구독하는 로직이 필요하다(G4). 놓친 것을 이어 받는지는 확인하지 않았다 | 조건부: 기본은 POST라 그대로 듣지 않는다(G1, R2 9.3.3). 서버가 query의 GET을 받고 캐시 헤더를 주면 HTTP 캐시와 CDN을 쓴다. URL 길이 한도 때문에 persisted query가 필요할 수 있다(G3) | 지원: query와 mutation은 보통의 HTTP 요청이다(G1). subscription은 그 전송 방식의 행 | 조건부: query와 mutation은 HTTP POST라 지난다(G1). subscription은 구독한 클라이언트마다 서버 인스턴스 하나에 묶여야 해 수평 확장이 어렵다고 문서가 적는다(G4) |
| SSE | 지원(W1, M1) | 안 된다: 단방향(M1) | 조건부: 브라우저가 다시 붙고 `Last-Event-ID`를 보낸다(W1). 이어 보내는 것은 서버가 id를 매기고 그 뒤부터 보내야 한다. 200이 아니거나 `Content-Type`이 다르면 다시 붙지 않는다(W1) | 해당 없음: EventSource의 요청은 cache mode가 `no-store`다(W1) | 조건부: 헤더는 싣지 못한다 — 생성자가 URL과 `withCredentials`만 받는다(W1 IDL, M3). 쿠키는 싣는다(`withCredentials`, M1) | 조건부: 응답을 모아 보내는 프록시는 이벤트를 늦춘다(N2 `proxy_buffering` 기본 on, W1의 chunking 경고). 오래된 프록시는 짧은 시간 뒤 연결을 끊는다(W1). HTTP/1.1이면 브라우저와 도메인마다 6개 연결의 한도(M2 — 브라우저의 한도) |
| WebSocket | 지원(M4, R1) | 지원(M4, R1) | 조건부: 직접 만든다. 표준은 닫히면 CLOSED로 두고 close 이벤트를 낸다(W2). 다시 붙을 때 무작위 지연과 backoff를 쓰라고 적는다(R1 7.2.3). 놓친 것 이어 받기는 확인하지 않았다(앱이 만든다고 본다) | 해당 없음: 여는 핸드셰이크 뒤로는 HTTP 응답이 아닌 프레임이다(R1 1.2·1.3) | 조건부: 생성자는 URL과 하위 프로토콜만 받는다(W2 IDL, M5). 서버는 쿠키, HTTP 인증, TLS 인증 같은 HTTP 서버의 인증 수단을 쓸 수 있다(R1 10.5) | 조건부: HTTP 프록시를 지나도록 설계됐지만(R1 1.1) Upgrade는 hop-by-hop 헤더라 리버스 프록시에 따로 설정해야 한다. nginx는 60초 동안 데이터가 없으면 끊고(제품의 기본값), ping으로 막는다(N1) |
| gRPC-Web (쓰지 않는다 — 0번 줄) | 조건부: 서버 스트림만, Google 클라이언트는 `grpcwebtext` 모드에서만(P2, P1) | 안 된다: 클라이언트 스트림과 양방향 스트림을 지원하지 않는다(P2) | 확인하지 않았다 | 확인하지 않았다 | 지원: 호출마다 metadata를 싣는다(P2의 예) | 조건부: gRPC-Web 요청을 gRPC로 옮기는 프록시가 반드시 있어야 한다(P1 "A mandatory proxy", P2 — 기본은 Envoy) |

---

## 3. 방식별 장단점 표

선택이 없는 사실만 모은 표다. 기능 표에 적은 것은 되풀이하지 않고 "기능 표"로 가리킨다(문서로 옮길 때의 꼴). 크기가 있는 것은 "잴 것"으로 두었고 5절에 모았다. 확인한 날: 2026-11-22.

| 방식 | 얻는 것 | 내주는 것 |
|---|---|---|
| HTTP + JSON | 자원마다 URL이 있어 그 URL이 캐시의 키가 된다(G2 "The URL in these APIs is a globally unique identifier", R3). 기능 표의 HTTP 캐시, 인증 헤더, 중개자 | 서버가 먼저 보내지 못한다(기능 표). 여러 자원을 보이는 화면은 자원마다 왕복한다(G5 "several roundtrips as one would need in a classic REST architecture") — 잴 것 |
| GraphQL | 응답이 질의와 같은 모양(G5). 관련 객체를 한 요청으로(G5). 한 화면의 요약 보기와 자세히 보기를 같은 질의의 필드 차이로 둔다(G5) | 단일 엔드포인트와 POST 기본(G1). N+1 조회와 batching(G3). 무거운 질의를 막는 demand control(G3). 파일 올리기를 염두에 두지 않았다(G6). subscription은 질의와 변수와 맥락을 구독 내내 들고 있어야 해 query보다 만들기 어렵고, 아키텍처가 복잡해진다(G4) |
| SSE | 브라우저가 다시 붙고 `Last-Event-ID`를 보낸다(W1). 보통의 HTTP 응답이다(M1 `text/event-stream`). 연결 한도는 shared worker로 EventSource 하나를 여러 페이지가 나눠 쓰면 피할 수 있다고 표준이 적는다(W1) | 단방향, 헤더 없음, 텍스트(UTF-8)만(W1 "Streams must be decoded using the UTF-8 decode algorithm"), HTTP/1.1의 연결 한도, 프록시 버퍼링(기능 표) |
| WebSocket | 양방향, 텍스트와 바이너리 프레임(R1 1.2), 포트 80·443(R1 1.1) | 다시 붙기를 직접 만든다, 인증 헤더 없음, 프록시 설정(기능 표). backpressure가 없다(M4). 구현은 프레임과 메시지 크기에 한도를 둬야 한다(R1 10.4) |
| gRPC-Web | 브라우저에서 `.proto`로 만든 클라이언트를 쓴다(P2) | 번역 프록시가 반드시 필요하다. 클라이언트 스트림과 양방향 스트림이 안 된다(기능 표). 브라우저가 HTTP/2 gRPC를 직접 쓰지 못하는 까닭은 요청을 세밀하게 다루는 브라우저 API가 없고 HTTP/2 프레임에 닿을 수 없어서다(P1). `grpcwebtext` 모드는 본문을 base64로 담는다(P2) |

### 확인한 출처와 원문 (2026-11-22에 열어 봄)

| ID | 링크 | 확인한 원문 |
|---|---|---|
| M1 | https://developer.mozilla.org/en-US/docs/Web/API/EventSource | "Unlike WebSockets , server-sent events are unidirectional" · "An EventSource instance opens a persistent connection to an HTTP server, which sends events in text/event-stream format." · `withCredentials`: "whether the EventSource object was instantiated with cross-origin ( CORS ) credentials set" |
| M2 | https://developer.mozilla.org/en-US/docs/Web/API/Server-sent_events/Using_server-sent_events | "When not used over HTTP/2 , SSE suffers from a limitation to the maximum number of open connections, which can be especially painful when opening multiple tabs, as the limit is per browser and is set to a very low number (6)." · "This limit is per browser + domain" · "When using HTTP/2, the maximum number of simultaneous HTTP streams is negotiated between the server and the client (defaults to 100)." · `retry`: "If the connection to the server is lost, the browser will wait for the specified time before attempting to reconnect." |
| M3 | https://developer.mozilla.org/en-US/docs/Web/API/EventSource/EventSource | "new EventSource(url) new EventSource(url, options)" · options: "withCredentials Optional A boolean value, defaulting to false , indicating if CORS should be set to include credentials." |
| W1 | https://html.spec.whatwg.org/multipage/server-sent-events.html | IDL: "constructor ( USVString url , optional EventSourceInit eventSourceInitDict = {})" · "dictionary EventSourceInit { boolean withCredentials = false ; }" · "Set request 's cache mode to \" no-store \"." · "The Last-Event-ID ` HTTP request header reports an EventSource object's last event ID string to the server when the user agent is to reestablish the connection." · "if res is a network error , then reestablish the connection" · "if res 's status is not 200, or if res 's ` Content-Type ` is not ` text/event-stream `, then fail the connection." · "Once the user agent has failed the connection , it does not attempt to reconnect." · "Legacy proxy servers are known to, in certain cases, drop HTTP connections after a short timeout." · "HTTP chunking can have unexpected negative effects on the reliability of this protocol" · "Clients that support HTTP's per-server connection limitation might run into trouble when opening multiple pages from a site" · "or by sharing a single EventSource object using a shared worker" · "Streams must be decoded using the UTF-8 decode algorithm." |
| M4 | https://developer.mozilla.org/en-US/docs/Web/API/WebSockets_API | "The WebSocket API makes it possible to open a two-way interactive communication session between the user's browser and a server." · "The WebSocket interface doesn't support backpressure . As a result, when messages arrive faster than the application can process them, it will either fill up the device's memory by buffering those messages, become unresponsive due to 100% CPU usage, or both." |
| M5 | https://developer.mozilla.org/en-US/docs/Web/API/WebSocket/WebSocket | "new WebSocket(url) new WebSocket(url, protocols)" |
| W2 | https://websockets.spec.whatwg.org/ | IDL: "constructor ( USVString url , optional ( DOMString or sequence < DOMString >) protocols = [])" · "Change the ready state to CLOSED (3)." … "Fire an event named close at the WebSocket object" (문서에서 "reconnect", "backoff"를 찾았으나 없었다) |
| R1 | https://www.rfc-editor.org/rfc/rfc6455 | 1.1: "it is designed to work over HTTP ports 80 and 443 as well as to support HTTP proxies and intermediaries" · 1.2: "there are types for textual data (which is interpreted as UTF-8 [RFC3629] text), binary data" · 7.2.3: "clients SHOULD use some form of backoff when trying to reconnect after abnormal closures" · 10.4: "Such an implementation SHOULD impose a limit on frame sizes and the total message size" · 10.5: "The WebSocket server can use any client authentication mechanism available to a generic HTTP server, such as cookies, HTTP authentication, or TLS authentication." · 4.1: "There is no limit to the number of established WebSocket connections a client can have with a single remote host." |
| R2 | https://www.rfc-editor.org/rfc/rfc9110 | 3.3: "An HTTP \"server\" is a program that accepts connections in order to service HTTP requests by sending HTTP responses." · 3.7: "There are three common forms of HTTP \"intermediary\": proxy, gateway, and tunnel." · 9.3.3: "Responses to POST requests are only cacheable when they include explicit freshness information … and a Content-Location header field that has the same value as the POST's target URI" · 7.8: "The Upgrade header field only applies to switching protocols on top of the existing connection" |
| R3 | https://www.rfc-editor.org/rfc/rfc9111 | "many HTTP caches in common use today only cache GET responses and therefore only use the URI as the cache key." · 3.5: "A shared cache MUST NOT use a cached response to a request with an Authorization header field … to satisfy any subsequent request unless the response contains a Cache-Control field with a response directive … that allows it to be stored by a shared cache" |
| N1 | http://nginx.org/en/docs/http/websocket.html | "since the “Upgrade” is a hop-by-hop header, it is not passed from a client to proxied server." · "By default, the connection will be closed if the proxied server does not transmit any data within 60 seconds." · "the proxied server can be configured to periodically send WebSocket ping frames to reset the timeout" |
| N2 | http://nginx.org/en/docs/http/ngx_http_proxy_module.html | "Default: proxy_buffering on;" · "When buffering is disabled, the response is passed to a client synchronously, immediately as it is received." · "Buffering can also be enabled or disabled by passing “ yes ” or “ no ” in the “X-Accel-Buffering” response header field." |
| G1 | https://graphql.org/learn/serving-over-http/ | "a GraphQL server operates on a single URL/endpoint, usually /graphql" · "Your GraphQL HTTP server must handle the HTTP POST method for query and mutation operations, and may also accept the GET method for query operations." · "the GET HTTP method may only be used for query operations" · "the guidelines that follow only apply to stateless query and mutation operations." |
| G2 | https://graphql.org/learn/caching/ | "In an endpoint-based API, clients can use HTTP caching to avoid refetching resources … The URL in these APIs is a globally unique identifier that the client can leverage to build a cache. In GraphQL, there’s no URL-like primitive that provides this globally unique identifier for a given object." |
| G3 | https://graphql.org/learn/performance/ | "GraphQL requests may seem challenging to cache given that the API is served through a single endpoint" · "Using GET can improve query performance because requests made with this HTTP method are typically considered cacheable by default" · "because browsers and CDNs impose size limits on URLs, it may not be possible to send a large document for complex operations in the query string of the URL. Using persisted queries" · "This is known as the N+1 problem" · "commonly solved by a batching technique … by using a tool like Facebook’s DataLoader" · "it may be possible for clients to request highly complex operations that place excessive load on the underlying data sources" |
| G4 | https://graphql.org/learn/subscriptions/ | "GraphQL doesn’t specify what transport protocol to use … In practice, you will often see them implemented with WebSockets or server-sent events." · "they are more complicated to implement than queries or mutations because you must maintain the GraphQL document, variables, and other context over the lifetime of the subscription. These requirements can be challenging when scaling GraphQL servers horizontally because each subscribed client must be bound to a specific instance of the server." · "logic to resubscribe to operations if the connection is disrupted" · "a GraphQL API that supports subscriptions will call for a more complicated architecture" |
| G5 | https://graphql.org/learn/queries/ | "letting clients fetch lots of related data in one request, instead of making several roundtrips as one would need in a classic REST architecture." · "the result has the same shape as the query … the server knows exactly what fields the client is asking for." · "a UI component that has a summarized and detailed view, where one includes more fields than the other." |
| G6 | https://graphql.org/learn/file-uploads/ | "GraphQL was not designed with file uploads in mind." · 절 제목 "Recommendation: Use signed URLs" · base64: "this is inefficient and is not suitable for larger binary files" |
| P1 | https://grpc.io/blog/state-of-grpc-web/ | "It is currently impossible to implement the HTTP/2 gRPC spec in the browser, as there is simply no browser API with enough fine-grained control over the requests. For example: there is no way to force the use of HTTP/2, and even if there was, raw HTTP/2 frames are inaccessible in browsers." · "A mandatory proxy for translating between gRPC-Web requests and gRPC HTTP/2 responses." (2019년 글 — 지원 범위는 P2가 더 새롭다) |
| P2 | https://github.com/grpc/grpc-web (README) | "gRPC-web clients connect to gRPC services via a special proxy; by default, gRPC-web uses Envoy" · "gRPC-web currently supports 2 RPC modes: Unary RPCs, Server-side Streaming RPCs (NOTE: Only when grpcwebtext mode is used.) Client-side and Bi-directional streaming is not currently supported" · "Payloads are base64-encoded." · 예: `var metadata = {'custom-header-1': 'value1'}; echoService.echo(request, metadata, …)` |
| M6 | https://developer.mozilla.org/en-US/docs/Web/API/Fetch_API/Using_Fetch | 예: `fetch("https://example.org/post", { method: "POST", headers: { "Content-Type": … } })` · "Request and response bodies are actually ReadableStream objects, and whenever you read them, you're streaming the content." |
| M7 | https://developer.mozilla.org/en-US/docs/Web/API/XMLHttpRequest/upload | "returns an XMLHttpRequestUpload object that can be observed to monitor an upload's progress." |
| M8 | https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Content-Disposition | "indicates whether content should be displayed inline in the browser … or downloaded as an attachment locally." |
| M9 | https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Caching | "there are two main types of caches: private caches and shared caches" · "The public value has the effect of making the response storable even if the Authorization header is present." |
| M10 | https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/CORS | "if the request is one that triggers a preflight due to the presence of the Authorization header in the request" |

확인 방법: 모든 페이지를 `curl -sL`로 받아 HTML을 글자로 바꾼 뒤 원문 문장을 문자열로 찾았다(WebFetch의 요약은 쓰지 않았다). 위 원문의 공백과 기호는 HTML을 벗길 때 생긴 것이 섞여 있다.

### 출처 미확인 (줄에 쓰지 않았거나, 쓰려면 표현을 낮추거나 빼야 하는 것)

1. SSE와 WebSocket 연결이 열린 동안 한 서버 인스턴스에 머문다 — GraphQL subscription에 대해서만 문장을 찾았다(G4). 1·2번 줄은 "여러 인스턴스에 나누는 방식은 `load-balancing.md`"로만 적었다.
2. REST(HTTP + JSON)에서 화면이 쓰지 않는 필드까지 받는다(over-fetching) — 문장을 찾지 못했다. 4번 줄의 내주는 것에 쓰지 않았다.
3. 토큰을 URL에 실으면 서버 로그나 기록에 남는다 — 열어 보지 않았다(Q4의 선택지 (다)를 고르려면 확인해야 한다).
4. HTTP/1.1의 6개 연결 한도가 SSE가 아닌 fetch에도 걸리는지 — MDN의 문장은 SSE의 맥락이다(M2). 사례 ②에 쓰지 않았다.
5. GraphQL로 파일을 내려받는 것에 대한 문장 — 올리기(G6)만 찾았다.
6. "한 WebSocket 연결 안의 메시지는 보낸 순서대로 닿고, SSE + 따로 보낸 요청은 두 흐름이라 그 사이 순서가 보장되지 않는다" — RFC 6455는 TCP 위에 얹는다고만 적는다(abstract "layered over TCP"). 1번 줄의 상황은 이 추론에 기대므로 Q3에서 묻는다.
7. gRPC-Web의 HTTP 캐시와 다시 붙기 — 확인하지 않았다(기능 표 그대로).
8. HTTP/2 위의 WebSocket(RFC 8441)과 WebTransport — 열어 보지 않았다. MDN은 backpressure가 문제면 WebTransport를 쓰라고 적지만(M4), 후보에 넣지 않았다.
9. fetch로 올리기의 진행률을 볼 수 있는지 — 확인하지 않았다. 사례 ③은 XHR의 upload 진행률(M7)만 썼다.

---

## 4. 규모 표

규모의 축마다 방식별로 무엇이 유리해지고 무엇이 문제가 되는지 방향만 적었다. 받치는 원문이 없으면 "방향도 잴 것"이다. 숫자는 브라우저나 표준, 제품이 정한 한도뿐이고 그렇게 밝혔다. 확인한 날: 2026-11-22.

| 축 | HTTP + JSON | GraphQL | SSE | WebSocket |
|---|---|---|---|---|
| 동시 연결 수 | 방향도 잴 것: 웹 통신 실험의 동시 사용자 수별 서버 메모리와 처리량 | query·mutation은 HTTP + JSON과 같다고 본다(방향도 잴 것). subscription은 구독한 클라이언트마다 인스턴스 하나에 묶여 수평 확장이 어렵다(G4) — 잴 것: 구독 수별 서버 메모리 | 브라우저 쪽: HTTP/1.1이면 브라우저와 도메인마다 6개(브라우저의 한도, M2), HTTP/2면 서버와 협상(MDN은 기본 100이라 적는다 — M2). 서버 쪽은 방향도 잴 것: 연결 수별 서버 메모리 | 클라이언트 쪽 한도는 표준에 없다고 적고, 서버는 지나친 연결을 거절할 수 있다(R1 4.1). 서버 쪽은 방향도 잴 것: 연결 수별 서버 메모리 |
| 화면 하나가 보내는 요청 수 | 자원이 늘면 왕복이 는다(G5) — 잴 것: 화면 하나의 왕복 횟수와 다 그려지기까지의 시간 | 한 요청으로 받는다(G5). 대신 서버 안의 조회가 N+1로 는다(G3) — 잴 것: 서버의 조회 횟수(batching 전후) | 연결 하나로 이어 받는다(M1). 브라우저가 보내는 것은 따로 요청(기능 표) | 연결 하나로 주고받는다(M4) |
| 응답 크기 | 방향도 잴 것: 응답 크기별 처리량(서버 사이의 크기 축은 `service-communication.md`의 실측 — 브라우저 경로는 재지 않았다) | 화면이 묻는 필드만 온다(G5). 무거운 질의는 서버 부하를 키운다(G3) — 잴 것: 질의 깊이별 응답 크기와 서버 시간 | 텍스트만이라 바이너리는 글자로 바꿔 담는다(W1) — 방향도 잴 것: 바꿔 담을 때의 크기 | 메시지가 크면 구현이 정한 한도에 걸린다(R1 10.4) — 방향도 잴 것: 메시지 크기별 처리량 |
| 밀어 주는 빈도 | 해당 없음(밀어 주지 않는다) | subscription은 그 전송 방식의 열 | 방향도 잴 것: 초당 이벤트 수별 브라우저와 서버의 CPU, 프록시 버퍼링이 더하는 지연 | 처리보다 빨리 오면 브라우저가 메모리를 채우거나 CPU가 100%가 된다(M4, backpressure 없음) — 잴 것: 초당 메시지 수별 브라우저 메모리 |

gRPC-Web은 쓰지 않으므로(0번 줄) 규모 표에서 뺐다.

---

## 5. "잴 것" 목록 (웹 통신 실험의 측정 항목)

위 1·3·4절에서 실제로 "잴 것"으로 적은 것만 모았다.

1. 화면 하나의 왕복 횟수와 화면이 다 그려지기까지의 시간: HTTP + JSON(자원마다 요청) 대 GraphQL(한 요청).
2. GraphQL의 서버 조회 횟수(N+1)와 응답 시간: batching(DataLoader 등) 전후, 질의 깊이별 응답 크기와 서버 시간.
3. 연결 수별 서버 메모리: SSE, WebSocket, GraphQL subscription. HTTP + JSON은 동시 사용자 수별 메모리와 처리량.
4. 끊긴 뒤 다시 붙기까지의 시간과 놓친 메시지 수: SSE(브라우저의 다시 붙기 + `Last-Event-ID`) 대 WebSocket(직접 만든 다시 붙기).
5. 프록시를 거칠 때: SSE의 버퍼링을 켜고 끌 때 이벤트가 닿기까지의 지연, WebSocket이 데이터 없이 끊기는 조건(nginx 기본값과 ping).
6. 응답과 메시지 크기: HTTP + JSON의 응답 크기별 처리량(브라우저 경로), SSE에서 바이너리를 글자로 바꿔 담을 때의 크기, WebSocket의 메시지 크기별 처리량.
7. 밀어 주는 빈도: SSE의 초당 이벤트 수별 CPU, WebSocket의 초당 메시지 수별 브라우저 메모리.

---

## 6. 사례에 대어 본 결과

| 사례 | 걸리는 줄 | 결과 |
|---|---|---|
| ① 상품 목록과 상세 화면 | 초안 그대로면 **3번(GraphQL)**, 의도는 4번 | **들어맞지 않는다.** 목록은 이름과 값만, 상세는 설명과 재고까지 — "서로 다른 화면이 같은 데이터를 서로 다른 필드로 묻는다"에 바로 든다. graphql.org도 요약 보기와 자세히 보기를 GraphQL의 예로 든다(G5). 이대로면 화면이 둘 이상인 거의 모든 서비스가 GraphQL로 가서 4번이 기본이 아니게 된다. **고칠 안**: 3번의 상황을 "화면을 만드는 클라이언트가 둘 이상이고(웹, 모바일 앱, 관리자 화면처럼 따로 만들고 따로 배포한다) 같은 데이터를 서로 다른 모양으로 묻는다"로 좁힌다 — Q1. |
| ② 대시보드 한 화면이 서로 다른 여섯 자원을 한 번에 보인다 | **4번**(3번의 상황은 "여러 화면"이라 들지 않는다) | **막힌다.** 4번이면 자원마다 요청해 왕복이 여섯이다(G5). GraphQL이 내세우는 것이 바로 이 경우(관련 데이터를 한 요청으로)인데 사용자의 조건("여러 화면이 같은 데이터를 다른 모양으로")에는 없다. 왕복 여섯이 문제인지는 크기라 잴 것이다. **고칠 안**: (가) 4번 그대로 두고 왕복은 잴 것 (나) 3번에 "화면 하나가 여러 자원을 한 번에 보인다"를 더한다 (다) 4번 안에서 그 화면용 엔드포인트 하나로 묶는다 — Q1. |
| ③ 파일 올리기의 진행률을 화면에 보인다 | 올리기는 **4번**, 올린 뒤 서버의 처리 진행률은 **2번** | **들어맞는다(두 호출로 나뉜다).** 올리는 동안의 진행률은 브라우저가 스스로 안다(XHR의 upload 진행률 — M7)라 서버가 밀 것이 없다. 서버가 파일을 처리하는 동안의 진행률은 2번(SSE). 막히는 곳: 올리기의 본문 형식(multipart인가 본문 그대로인가, Base64로 JSON에 넣지 않는가)을 정하는 줄이 이 문서에 없다. `service-communication.md` 4절의 바이트 줄과 Base64 줄은 "내부 서비스 사이"의 줄이다 — Q6. 화면이 GraphQL이면 graphql.org는 signed URL을 권한다(G6). |
| ④ 여러 사람이 한 문서를 함께 편집한다 | **1번(WebSocket)** | **잘 들어맞는다.** 내 입력과 남의 입력이 한 흐름에서 순서가 맞아야 한다. 내주는 것(다시 붙기와 놓친 입력을 직접 만든다, 인증 헤더 없음, 프록시 설정)을 함께 알린다. 편집이 부딪힐 때 어떻게 합치나(OT, CRDT)는 통신 방식이 아니라 이 문서의 일이 아니다 — "아직 줄이 없는 것". 인스턴스가 둘 이상이면 `load-balancing.md`. |
| ⑤ 주문 상태가 바뀌면 화면에 알린다(사용자가 탭을 오래, 여러 개 열어 둔다) | **2번(SSE)** | **들어맞되 대가가 크다.** 끊기면 브라우저가 다시 붙고 `Last-Event-ID`로 이어 받는다(W1). 막히는 곳 셋: HTTP/1.1이면 탭이 여러 개일 때 브라우저와 도메인마다 6개 한도에 걸린다(M2) · 탭을 오래 열어 두다 로그인이 만료되면 다시 붙을 때 401이 와서 EventSource가 멈춘다(W1 — 200이 아니면 다시 붙지 않는다) · 인증은 쿠키로만 싣는다. **고칠 안**: 2번에 "HTTP/2로 연다"를 조건으로 넣을지(Q5), 인증을 어떻게 실을지(Q4) 사용자가 고른다. |
| ⑥ 모바일 앱과 웹과 관리자 화면이 같은 데이터를 다르게 쓴다 | **3번(GraphQL)** | **잘 들어맞는다(사용자 말의 핵심 경우).** Q1의 좁힌 안으로도 든다. 막히는 곳: 모바일 네이티브 앱은 브라우저가 아니라서 이 문서의 브라우저 제약(EventSource의 헤더, 연결 한도, gRPC를 부르지 못함)이 그대로 걸리지 않는다. 앱이 이 문서를 따르는지 정해야 한다 — Q7. |
| ⑦ 관리자 화면에서 큰 엑셀 파일을 내려받는다 | **4번(HTTP)** | **들어맞는다.** `Content-Disposition: attachment`로 내려받게 한다(M8). 응답 본문은 스트림으로 읽힌다(M6). 만드는 데 오래 걸리면 진행률은 2번, 파일은 4번으로 나뉜다(③과 같다). 막히는 곳: 관리자 화면이 GraphQL을 쓰면 파일을 GraphQL로 받을지에 대한 문장을 찾지 못했다(출처 미확인 5) — Q6에 함께 묻는다. 서버 사이의 "1MB 이상은 바이트를 그대로"(실측)는 브라우저 경로에서 잰 것이 아니다. |
| ⑧ GraphQL을 쓰는 화면에 실시간 값 하나가 필요하다 | **2번과 3번이 함께 걸린다 → 묻는다** | **초안대로 묻는 데로 간다.** 확인한 사실이 물음을 바꾼다: GraphQL subscription은 그 자체가 전송이 아니라 보통 WebSocket이나 SSE 위에서 돈다(G4). 그래서 물음은 "subscription인가 SSE인가"가 아니라 "그 값을 GraphQL 스키마 안에서(subscription, 전송은 SSE나 WebSocket) 받나, 스키마 밖의 따로 된 SSE로 받나"다. subscription은 구독 내내 맥락을 들고 있어야 하고, 인스턴스에 묶여 수평 확장이 어렵고, 다시 구독하는 로직이 필요하다(G4). 따로 된 SSE는 그 값만 GraphQL 밖의 계약이 된다 — Q2. |

정리: 여덟 가운데 ③④⑦은 들어맞고(③⑦은 두 호출로 나뉜다), ⑤⑥은 들어맞되 사용자가 골라야 할 조건이 남는다(연결 한도와 인증, 모바일 앱). ①은 3번 줄이 사용자 말 그대로면 너무 넓다는 것이 드러났고, ②는 사용자 조건에 없는 GraphQL의 대표 경우라 어느 쪽으로 둘지 정해야 한다. ⑧은 초안대로 "묻는다"로 가지만, 물음의 모양을 고쳐야 한다.

---

## 7. 80줄 가늠

`messaging.md`(73줄)와 같은 꼴(머리, 분기표, 묻는 경우 목록, 기능 표, 장단점 표, 규모 표, 아직 줄이 없는 것)로 옮길 때의 줄 수다. 표의 한 줄은 한 줄로 센다. 출처 원문 표는 문서에 넣지 않고 링크만 둔다.

| 부분 | 줄 수 (가늠) |
|---|---|
| 제목, 머리 문단(전제, 읽는 법, 근거의 조건, 낱말) | 6 |
| 1절 분기표(머리 2 + 줄 5) + 앞 문장 2 | 9 |
| 묻는 경우 목록 + 앞 문장 | 7 |
| 2절 기능 표(머리 2 + 5) + 앞 문장 2 | 9 |
| 장단점 표(머리 2 + 5) + 앞 문장 | 8 |
| 3절 규모 표(머리 2 + 4) + 앞뒤 문장 | 8 |
| 아직 줄이 없는 것(편집 합치기, WebTransport, 출처 미확인 가운데 남길 것) | 3 |
| 절 제목과 빈 줄 | 14 |
| **합계** | **약 64줄** |

80줄 안에 든다고 본다. 8절의 답에 따라 늘 수 있는 것: 파일 줄(Q6 (가) — 1줄), GraphQL과 실시간 값의 줄(Q2 (가)나 (나) — 1줄), 이미 쓰는 연결 줄(Q9 (가) — 1줄), 모바일 앱의 줄이나 절(Q7 (가) — 3~6줄). 모두 더해도 약 74줄이다. 넘으면 이렇게 나눈다.

- `client-communication.md` — 분기표, 묻는 경우(어느 방식을 쓰나).
- `client-communication-traits.md` — 기능 표, 장단점 표, 규모 표(선택이 없는 사실만). 분기표의 줄이 이 문서를 가리킨다. `ROUTING.md`의 표에는 `client-communication.md` 한 줄만 둔다(I7).

함께 고칠 곳(이 문서 밖, 쓸 때 같은 task에서): `service-communication.md` 3절의 "밖에서 부르는 쪽" 줄에서 브라우저와 관리자 화면을 빼고 이 문서를 가리킨다(Q8의 답에 따라 남은 줄의 내주는 것을 채운다). 머리의 "밖에서 부르는 쪽" 낱말 풀이와 "아직 줄이 없는 것"의 "브라우저로 계속 밀어 주는 방식은 `client-communication.md`"도 맞춘다. `ROUTING.md`의 "(작성 중)"을 링크로 바꾼다.

---

## 8. 사용자에게 물어야 할 것

메인이 정하면 안 되는 갈림이다. 선택지와 그 결과를 함께 적었다.

**Q1. GraphQL 줄(3번)의 범위** (사례 ①②⑥)
- (가) 말 그대로 "서로 다른 화면이 같은 데이터를 서로 다른 모양으로" — 목록과 상세가 있는 거의 모든 서비스가 GraphQL로 간다. 4번(HTTP + JSON)은 사실상 기본이 아니게 된다.
- (나) "화면을 만드는 클라이언트가 둘 이상이고(웹, 모바일 앱, 관리자 화면) 같은 데이터를 서로 다른 모양으로 묻는다" — ⑥은 GraphQL, ①②는 HTTP + JSON. ②의 왕복 여섯은 내주는 것(잴 것)으로 남는다.
- (다) (나)에 "화면 하나가 여러 자원을 한 번에 보인다"를 더한다 — ②도 GraphQL. 대시보드가 하나라도 있으면 GraphQL 서버를 운영하게 된다.

**Q2. GraphQL을 쓰는 화면의 실시간 값** (사례 ⑧) — subscription도 전송은 SSE나 WebSocket이다(G4).
- (가) GraphQL subscription으로 받는다 — 한 스키마와 한 계약에 담긴다. 서버가 구독 내내 맥락을 들고, 인스턴스에 묶이고, 다시 구독하는 로직이 든다(G4). 전송(SSE 또는 WebSocket)은 2번·1번 줄로 다시 고른다.
- (나) 그 값만 따로 된 SSE(2번 줄)로 받는다 — GraphQL 서버는 stateless로 남는다. 그 값만 스키마 밖의 계약이 되어 계약이 둘이 된다.
- (다) 줄을 두지 않고 그때마다 묻는다(초안 그대로).

**Q3. WebSocket(1번)과 SSE(2번)의 경계** — 브라우저도 가끔 보내는 경우(채팅의 보내기, 좋아요)
- (가) 초안: "브라우저가 보낸 것과 서버가 보낸 것이 한 흐름 안에서 순서가 맞아야 할 때"만 WebSocket, 아니면 SSE + 보통의 요청. 다만 이 조건은 메인의 추론이고 출처로 받치지 못했다(출처 미확인 6).
- (나) 사용자 말 그대로 "브라우저도 그 연결로 계속 보낸다"면 WebSocket — 채팅은 WebSocket. 다시 붙기를 직접 만드는 대가를 더 자주 치른다.
- (다) 경계를 두지 않고 브라우저도 보내면 묻는다 — 웹 통신 실험(5절 4) 뒤에 정한다.

**Q4. 인증을 실어야 하는데 SSE(EventSource)가 헤더를 못 싣는 경우** (사례 ⑤, WebSocket도 같다)
- (가) 같은 출처에 두고 쿠키로 인증한다 — EventSource와 WebSocket이 그대로 쓴다. 쿠키 인증의 CSRF 대책이 따로 든다(이 초안에서 확인하지 않았다).
- (나) EventSource 대신 fetch로 SSE 응답을 스트림으로 읽는다 — 헤더를 싣는다(M6). 그 대신 브라우저의 다시 붙기와 `Last-Event-ID`를 직접 만든다(W1의 동작이 EventSource의 것이라서).
- (다) 토큰을 URL에 싣는다 — 출처 미확인 3(기록에 남는지)을 확인한 뒤에만 고를 수 있다.
- 함께 정할 것: 로그인이 만료되어 다시 붙을 때 401이 오면 EventSource가 멈춘다(W1). 화면이 이것을 어떻게 알아채고 다시 열지.

**Q5. SSE의 연결 한도** (사례 ⑤)
- (가) 2번 줄의 조건에 "HTTP/2로 연다"를 넣는다 — 탭이 여러 개여도 6개 한도에 걸리지 않는다(M2). 서버와 프록시가 HTTP/2를 받도록 세운다.
- (나) 한 출처의 페이지들이 shared worker로 EventSource 하나를 나눠 쓴다(W1이 적는 피하는 법) — 화면 코드가 복잡해진다.
- (다) 내주는 것에만 적고 설계 때 그때마다 본다.

**Q6. 파일 올리기와 내려받기는 어느 줄인가** (사례 ③⑦)
- (가) 이 문서에 줄을 둔다: "파일 올리기·내려받기 → HTTP로 바이트를 보낸다(올리기는 multipart 또는 본문 그대로, 내려받기는 `Content-Disposition`). GraphQL과 WebSocket으로 보내지 않는다" — 화면이 GraphQL이어도 파일은 따로 된 HTTP다.
- (나) `service-communication.md` 4절의 바이트 줄과 Base64 줄의 범위를 "내부 서비스 사이"에서 "부르는 쪽이 누구든"으로 넓히고 이 문서는 가리키기만 한다(I7). 다만 그 줄의 "1MB 이상" 실측은 서버 사이에서 잰 것이라 브라우저에는 실측의 범위 밖이 된다.
- (다) 화면이 GraphQL이면 signed URL(G6)까지 이 문서가 정한다 — 객체 저장소가 있다는 전제가 생긴다.

**Q7. 모바일 네이티브 앱은 이 문서의 대상인가** (사례 ⑥)
- (가) 대상이다 — 앱은 브라우저의 제약이 없어(gRPC를 직접 부를 수 있고, 헤더를 싣는다) 0번 줄과 2번 줄의 내주는 것이 앱에는 맞지 않는다. 앱의 줄이나 절을 따로 둔다(3~6줄).
- (나) 대상이 아니다 — 이 문서는 브라우저만. 앱은 표에 없는 갈림으로 ROUTING.md의 절차를 따른다(그때 묻는다).
- (다) 앱도 이 문서의 줄을 그대로 따른다(사용자 판단으로 맞춘다) — 앱에서 gRPC를 쓰지 않는 것도 함께 정해진다.

**Q8. "우리가 배포하지 않는 시스템이 우리를 부른다" 줄을 어디에 두나**
- (가) `service-communication.md` 3절에 남기고 비어 있는 내주는 것을 채운다(명세 task 04 그대로).
- (나) 외부 연계 문서(작성 예정)로 옮기고, 그때까지 3절에 "외부 연계 문서가 정한다"로 둔다.
- (다) 이 문서에 "브라우저가 아닌 밖의 클라이언트" 줄로 둔다 — 문서의 제목("웹과 서버")과 범위가 넓어진다.

**Q9. 이미 다른 방식으로 연 연결이 있을 때** (메시징의 "이미 쓰는 것을 먼저 본다"와 같은 결)
- (가) 이미 연 연결(예: 함께 편집의 WebSocket)이 그 기능을 할 수 있으면 그것을 쓰고 방식을 늘리지 않는다 — 분기표 맨 앞에 한 줄.
- (나) 줄대로 새로 고른다(알림은 SSE) — 한 화면이 연결 두 종류를 연다.
- (다) 묻는다(초안 그대로).

**Q10. 기능 표의 칸 값을 둘 더해도 되나** — 메시징 문서는 지원 / 조건부 / 확인하지 않았다 셋이다. 이 초안은 출처가 "안 된다"고 적은 곳(SSE의 양방향, gRPC-Web의 양방향 스트림)에 **안 된다**, 물음이 성립하지 않는 곳(HTTP + JSON의 서버가 먼저 보내기)에 **해당 없음**을 더했다. 셋으로 맞추면 "안 된다"를 "확인하지 않았다"로 낮춰 사실이 약해지고, `ROUTING.md`의 "줄은 이렇게 적는다"는 칸 값을 정하지 않으므로 이 문서 안의 일로 볼 수 있다.

**Q11. "브라우저에서 gRPC는 쓰지 않는다"를 줄(0번)로 둘지, 표 위의 한 문장으로 둘지** — 줄이면 여섯 칸(I1)과 "처음 걸리는 줄"의 순서에 들어가고, 문장이면 선택이 표 밖에 있게 되어 I1의 "선택이 있는 줄"을 어떻게 읽을지의 문제가 된다. 메인은 줄(0번)을 권하지만, 명세의 글을 어떻게 읽을지라 규칙 1(task 07)대로 묻는다.
