# task 03 초안 — `messaging.md`의 줄과 사례에 대어 본 결과

작성 2026-11-22. 저장소 파일은 고치지 않았다. 이 초안은 메인이 사용자에게 보이고 확인받기 위한 것이고, 확인받은 뒤에 `playbooks/decisions/messaging.md`를 쓴다. 출처는 모두 2026-11-22에 실제로 열어 원문을 확인한 것이다(아래 2절의 표 끝에 원문). 열지 못했거나 문장을 찾지 못한 것은 2절 끝의 "출처 미확인"에 따로 모았다.

전제: 이 문서에는 `service-communication.md` 2절의 메시지 줄(Outbox + 메시지 브로커 + Inbox)을 고른 뒤에 온다. Outbox, Inbox, 멱등은 거기서 정했으므로 여기서 되풀이하지 않는다.

---

## 1. 분기표 초안

위에서부터 차례로 묻고, **처음 걸리는 줄**의 선택을 따른다. 같은 경우가 두 줄에 걸리지 않게, 아래 줄의 상황은 "위 줄에 들지 않는다"를 앞에 깔고 있다. 0번 줄은 위 줄과 아래 줄이 서로 다른 답을 내는 조합을 먼저 걸러 낸다.

| # | 상황 | 선택 | 얻는 것 | 내주는 것 | 근거 | 확인한 날 |
|---|---|---|---|---|---|---|
| 0 | 1번이나 2번에 드는데, 브로커를 직접 운영하지 않으려 한다 | 고르지 않는다. 사용자에게 묻는다(관리형 Kafka·RabbitMQ를 쓸지, 클라우드 큐의 한계를 받아들일지) | 다시 읽기·라우팅이 필요한 설계를 클라우드 큐에 조용히 얹지 않는다 | 설계가 한 번 멈춘다 | ROUTING.md "줄을 따를 때"(두 줄이 부딪히면 고르지 않는다) · 클라우드 큐의 한계는 4번 줄 | 2026-11-22 |
| 1 | 받는 쪽이 지난 메시지를 다시 읽어야 한다(나중에 생긴 받는 쪽이 처음부터 읽는다, 버그를 고친 뒤 다시 처리한다). 또는 같은 키(주문 번호 등)의 메시지가 보낸 순서대로 처리되어야 한다 | Kafka | 읽어도 지워지지 않고 토픽마다 정한 보관 기간 동안 몇 번이고 다시 읽는다. 받는 쪽이 읽는 위치를 되돌려 다시 처리한다. 같은 키를 같은 파티션에 쓰면 그 파티션 안의 순서대로 읽는다. 받는 쪽 그룹이 여럿이면 그룹마다 따로 읽는다 | 순서는 파티션 안에서만 지켜진다. 한 그룹 안에서 한 파티션은 한 소비자만 읽어, 한 그룹의 병렬 소비자는 파티션 수를 넘지 못한다(share group은 넘을 수 있으나 그때 순서가 어떻게 되는지는 확인하지 않았다). 보관 기간만큼 디스크를 쓴다(크기는 잴 것) | 일반 지식: [Kafka 소개](https://kafka.apache.org/intro/), [Kafka 설계](https://kafka.apache.org/44/design/design/) · 잴 것: 메시징 실험의 Kafka `acks=all`과 `acks=1`의 처리량·지연, 브로커를 죽였을 때 유실·중복 건수, 보관량에 따른 디스크 | 2026-11-22 |
| 2 | 1번에 들지 않고, 메시지마다 받는 곳이 달라진다(종류, 지역 같은 키나 헤더로 고른다). 또는 건별로 재시도하고 정한 횟수를 넘긴 것을 따로 모아야 한다 | RabbitMQ (quorum queue + exchange + dead letter exchange) | exchange가 라우팅 키와 바인딩으로 메시지를 보낼 큐를 고른다(direct, topic, headers, fanout). quorum queue는 재전달 횟수를 세고, 기본 한도(4.0부터 20)를 넘긴 메시지를 버리거나 dead letter로 보낸다. 거절(`requeue=false`)·TTL 만료·길이 초과도 dead letter로 보낸다. Raft로 복제한다 | ack를 받은 메시지는 큐에서 지워져 다시 읽지 못한다(다시 읽으려면 RabbitMQ stream을 따로 둔다 — 그 경우는 1번 줄). 재전달이 순서를 바꿀 수 있다. 보내는 쪽 확인(publisher confirm)을 받지 않은 메시지는 quorum queue도 지켜 주지 못한다. quorum queue는 메시지 색인을 메모리에 둬, 쌓일수록 메모리를 쓴다(크기는 잴 것) | 일반 지식: [AMQP 개념](https://www.rabbitmq.com/tutorials/amqp-concepts), [Queues](https://www.rabbitmq.com/docs/queues), [Dead Letter Exchanges](https://www.rabbitmq.com/docs/dlx), [Quorum Queues](https://www.rabbitmq.com/docs/quorum-queues), [Confirms](https://www.rabbitmq.com/docs/confirms) · 잴 것: 메시징 실험의 publisher confirm + 수동 ack와 자동 ack의 처리량·지연, 브로커를 죽였을 때 유실·중복 건수, 쌓였을 때의 메모리와 처리량 | 2026-11-22 |
| 3 | 1·2번에 들지 않고, 이미 Redis를 운영하고 있고, 보관할 양이 그 Redis의 메모리에 들어가며, Redis가 죽으면 마지막 몇 건을 잃어도 된다 | Redis Streams | 브로커를 새로 두지 않는다. consumer group으로 나눠 읽고, 처리 중인 메시지 목록(PEL)과 전달 횟수로 멈춘 메시지를 다른 소비자가 가져가 다시 처리한다. 범위를 지정해 지난 메시지를 다시 읽는다 | 데이터가 메모리에 있어 보관할 양이 메모리 크기를 넘지 못한다. `MAXLEN`·`XTRIM`으로 자른 것은 다시 읽지 못한다. 복제가 비동기라 장애 조치 뒤 마지막 쓰기가 빠질 수 있고, 잃지 않으려면 AOF를 강한 fsync로 둬야 한다(처리량의 대가는 잴 것). 실패분 모으기는 기능이 아니라 받는 쪽이 전달 횟수를 보고 다른 스트림으로 옮기는 코드다 | 일반 지식: [Redis Streams](https://redis.io/docs/latest/develop/data-types/streams/) · 잴 것: 메시징 실험의 `appendfsync everysec`과 `always`의 처리량·지연, Redis를 죽였을 때 유실 건수, 메시지 수에 따른 메모리 | 2026-11-22 |
| 4 | 1~3번에 들지 않고, 브로커를 직접 운영하지 않으려 한다 | 클라우드 큐 【어느 제품인지 사용자 선택 — 7절 Q2】 | 브로커 서버를 운영하지 않는다(OCI Queue는 "fully managed serverless"). 받은 메시지는 정한 시간 동안 다른 소비자에게 보이지 않고, 지우지 않으면 다시 보인다(건별 재시도). 정한 횟수를 넘기면 dead-letter queue로 옮긴다. SQS FIFO 큐는 순서를 지키고 큐에 중복을 들이지 않는다 | 메시지 크기와 보관 기간에 제품의 한도가 있다(3절). SQS 표준 큐는 같은 메시지가 두 번 오거나 순서가 바뀔 수 있다. SQS FIFO 큐에는 초당 API 호출 한도가 있다(제품의 한도). 한 큐의 메시지는 한 소비자가 처리하므로, 받는 쪽이 여럿이면 SNS 같은 것을 앞에 두고 받는 쪽마다 큐를 둔다. 망 밖으로 나가므로 TLS(`service-communication.md` 5절)와 왕복 지연, 사용료를 치른다(크기는 잴 것) | 일반 지식: [SQS 표준 큐](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/standard-queues.html), [SQS FIFO 큐](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-fifo-queues.html), [visibility timeout](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-visibility-timeout.html), [SQS DLQ](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-dead-letter-queues.html), [SNS → SQS fanout](https://docs.aws.amazon.com/sns/latest/dg/sns-sqs-as-subscriber.html), [OCI Queue](https://docs.oracle.com/en-us/iaas/Content/queue/overview.htm) · 잴 것: 메시징 실험의 집 서버에서 클라우드 큐까지의 보내기·받기 지연 | 2026-11-22 |
| 5 | 1~4번에 들지 않고, 다음 값이 앞 값을 덮어 쓴다(시세, 현재 상태, 캐시 무효화). 꺼져 있던 받는 쪽은 그동안의 값을 받지 않아도 된다 | NATS (core) 【Outbox 전제와 부딪힘 — 7절 Q4】 | 서버가 메시지를 저장하지 않아 작고 빠르다(빠른 정도는 잴 것). 연결된 구독자 모두에게 간다. 같은 서버에 JetStream을 켜면 일부 주제만 저장할 수 있다(6번 줄) | 최대 한 번 전달이다. 꺼져 있거나 재시작 중이거나 아직 구독하지 않은 받는 쪽은 그 메시지를 받지 못하고, 서버는 나중을 위해 두지 않는다 | 일반 지식: [Core NATS](https://docs.nats.io/nats-concepts/core-nats) · 잴 것: 메시징 실험의 core NATS와 다른 방식의 전달 지연, 받는 쪽을 껐다 켰을 때 놓친 건수 | 2026-11-22 |
| 6 | 1~5번에 들지 않고, 이미 NATS를 쓰고 있으며, 받는 쪽이 꺼져 있어도 메시지가 남아야 한다 | NATS JetStream (파일 저장, 복제 3) | 최소 한 번 전달이고 재시작해도 남으며 다시 읽을 수 있다. ack가 제때 오지 않으면 다시 보낸다. 보관 정책을 고른다: 한도까지 둔다(Limits), 관심 있는 소비자가 다 읽으면 지운다(Interest), 한 소비자가 ack하면 지운다(WorkQueue) | dead-letter queue가 없다 — `MaxDeliver`를 넘긴 메시지는 버려지고, 알림(advisory)을 받아 직접 옮겨야 한다. 메모리 저장은 재시작하면 잃는다. 복제 1이면 그 서버가 죽을 때 스트림도 멈춘다 | 일반 지식: [JetStream](https://docs.nats.io/nats-concepts/jetstream), [Streams](https://docs.nats.io/nats-concepts/jetstream/streams), [Retention policies](https://docs.nats.io/learn/jetstream/retention-policies), [Acknowledgment](https://docs.nats.io/learn/jetstream/acknowledgment), [Reading back](https://docs.nats.io/learn/jetstream/reading-back) · 잴 것: 메시징 실험의 JetStream 파일 저장 복제 1과 3의 처리량·지연, 서버를 죽였을 때 유실·중복 건수 | 2026-11-22 |
| 7 | 위 어디에도 들지 않는다 (기본) | 【사용자 선택 — 7절 Q1】 | (고른 방식의 2절 행) | (고른 방식의 2절 행) | 사용자 판단 (받을 것) | — |

줄로 두지 않는 것(한 줄): Redis Pub/Sub은 최대 한 번 전달이라, 받는 쪽이 꺼져 있거나 처리하지 못하면 그 메시지를 영영 잃는다([Redis Pub/Sub](https://redis.io/docs/latest/develop/pubsub/)). 받는 쪽이 꺼져도 남아야 하면 Redis Streams(3번 줄)다.

설계 메모(문서에는 넣지 않음):
- 1번 줄은 "다시 읽기"와 "키 순서" 두 물음을 한 줄에 합쳤다. 두 줄로 나누면 선택이 둘 다 Kafka여서, I7(한 선택은 한 줄에만)을 어떻게 읽느냐에 따라 겹침이 된다. 다시 읽기만 보면 RabbitMQ stream, JetStream(Limits), Redis Streams도 할 수 있다(2절). 그런데도 Kafka를 고르는 것은 출처로 정해지는 일이 아니라 사용자 판단이다(7절 Q3).
- 사용자가 예로 든 "지연이 아주 낮아야 하고 가벼워야 하나"는 크기가 있는 조건이라 줄의 상황으로 쓰면 경계값이 필요하다(I2). 5번 줄은 이것을 크기 없는 사실("다음 값이 앞 값을 덮어 쓴다, 놓쳐도 된다")로 바꿨다. 같은 이유로 "양이 적다"를 "보관할 양이 그 Redis의 메모리에 들어간다"로 바꿨다(읽는 쪽이 자기 수치로 판단할 수 있다).
- Kafka 4.x의 share group은 레코드마다 ack하고 전달 횟수를 세며 dead-letter queue도 둘 수 있다([Kafka 설계](https://kafka.apache.org/44/design/design/), [운영](https://kafka.apache.org/44/operations/basic-kafka-operations/)). 그래서 2번 줄의 "건별 재시도와 실패분 모으기"는 RabbitMQ만의 것이 아니다. 2번 줄이 RabbitMQ를 고르는 까닭은 라우팅과 함께 묻기 때문이고, 재시도만 필요한 경우를 2번에 둘지는 7절 Q5.

---

## 2. 방식별 장단점 표

크기 없는 사실만 적었다. 크기가 있는 것은 "잴 것"으로 두었고 4절에 모았다.

| 방식 | 얻는 것 | 내주는 것 | 출처 |
|---|---|---|---|
| Kafka | 읽어도 지워지지 않고 보관 기간 동안 다시 읽는다 · 읽는 위치를 되돌려 다시 처리 · 파티션 안의 순서 · 그룹마다 따로 읽음 · share group은 레코드마다 ack, 전달 횟수, DLQ | 순서는 파티션 안에서만 · 한 그룹의 병렬 소비자는 파티션 수까지(일반 consumer group) · 레코드 배치 크기 기본 한도 | K1, K2, K3, K4 |
| RabbitMQ | exchange로 메시지마다 큐를 고른다 · 재전달 한도와 dead letter · Raft 복제(quorum queue) · stream을 쓰면 다시 읽기와 많은 소비자 | ack된 메시지는 큐에서 지워진다 · 재전달이 순서를 바꿀 수 있다 · confirm 받지 않은 메시지는 지켜 주지 못한다 · 자동 ack는 안전하지 않다 · quorum queue는 색인을 메모리에, 큰 메시지는 디스크를 많이 쓴다 | R1~R7 |
| Redis Streams | 새 브로커 없이 · consumer group · 처리 중 목록과 전달 횟수로 다시 처리 · 범위로 다시 읽기 | 메모리에 담긴다 · 자르면 다시 못 읽는다 · 비동기 복제로 장애 조치 뒤 빠질 수 있음 · AOF 강한 fsync가 필요 · 실패분 모으기는 직접 | D1 |
| NATS core / JetStream | core: 저장하지 않아 작고 빠르다, 연결된 구독자 모두에게 · JetStream: 최소 한 번, 재시작해도 남음, 다시 읽기, 보관 정책 셋 | core: 최대 한 번, 꺼져 있던 받는 쪽은 못 받는다 · JetStream: DLQ 없음(MaxDeliver를 넘으면 버림), 메모리 저장은 재시작 때 잃음 · 메시지 크기 기본 한도 | N1~N7 |
| 클라우드 큐 (SQS, OCI Queue) | 브로커 운영 없음 · 건별 재시도(visibility timeout)와 DLQ · SQS는 여러 가용 영역에 저장 · SQS FIFO는 순서와 중복 없음 | 크기·보관 기간의 제품 한도 · 표준 큐는 중복과 순서 바뀜 · FIFO 큐는 초당 호출 한도 · 받는 쪽이 여럿이면 SNS 같은 것과 큐 여럿 · 망 밖(TLS, 왕복 지연, 사용료) | S1~S6, O1 |
| (Redis Pub/Sub) | — | 최대 한 번, 처리 못 한 메시지는 영영 잃는다 | D2 |

### 확인한 출처와 원문 (2026-11-22에 열어 봄)

| ID | 링크 | 확인한 원문 |
|---|---|---|
| K1 | https://kafka.apache.org/intro/ | "Events in a topic can be read as often as needed-unlike traditional messaging systems, events are not deleted after consumption." · "you define for how long Kafka should retain your events through a per-topic configuration setting, after which old events will be discarded." · "Kafka guarantees that any consumer of a given topic-partition will always read that partition's events in exactly the same order as they were written." |
| K2 | https://kafka.apache.org/44/design/design/ | "Our topic is divided into a set of totally ordered partitions, each of which is consumed by exactly one consumer within each subscribing consumer group at any given time." · "A consumer can deliberately rewind back to an old offset and re-consume data." · (share group) "The number of consumers in a share group can exceed the number of partitions in a topic. Records are acknowledged individually" · "Delivery attempts to consumers in a share group are counted, which enables automated handling of unprocessable records." · "By default, when acks=all, acknowledgement happens as soon as all the current in-sync replicas have received the message." |
| K3 | https://kafka.apache.org/44/configuration/broker-configs/ | `message.max.bytes`: "The largest record batch size allowed by Kafka (after compression if compression is enabled)." "Default: 1048588" |
| K4 | https://kafka.apache.org/44/operations/basic-kafka-operations/ | "Share group dead-letter queues are enabled if the share.version feature at least 2" |
| R1 | https://www.rabbitmq.com/tutorials/amqp-concepts | "Exchanges take a message and route it into zero or more queues." · "A fanout exchange routes messages to all of the queues that are bound to it and the routing key is ignored." · "When message acknowledgements are in use, a broker will only completely remove a message from a queue" (문장 앞부분만 확인) |
| R2 | https://www.rabbitmq.com/docs/queues | "A queue in RabbitMQ is an ordered collection of messages." · "the broker still dequeues in FIFO, but any redelivery can change order." |
| R3 | https://www.rabbitmq.com/docs/dlx | "basic.reject or basic.nack with requeue parameter set to false" · "The message expires due to per-message TTL" · "The message is dropped because its queue exceeded a length limit" · "The message is returned more times to a quorum queue than the delivery-limit" |
| R4 | https://www.rabbitmq.com/docs/quorum-queues | "Starting with RabbitMQ 4.0, the delivery limit for quorum queues defaults to 20." · "A quorum queue relies on a consensus protocol called Raft" · "Quorum queues cannot provide any safety guarantees for messages that have not been confirmed to the publisher." · "Each quorum queue process maintains an in-memory index of the messages in the queue," · "With large messages (say, 1 MiB and higher), quorum queue disk footprint can be large." |
| R5 | https://www.rabbitmq.com/docs/streams | "Streams model an append-only log of messages that can be repeatedly read until they expire." · "Streams will allow any number of consumers to consume the same messages from the same queue" · "Streams are designed to store larger amounts of data in an efficient manner with minimal in-memory overhead." |
| R6 | https://www.rabbitmq.com/docs/configure | `max_message_size`: "The largest allowed message payload size in bytes." 기본 `16777216` |
| R7 | https://www.rabbitmq.com/docs/confirms | "automatic message acknowledgement should be considered unsafe and not suitable for all workloads." · "consumers must be prepared to handle redeliveries" |
| D1 | https://redis.io/docs/latest/develop/data-types/streams/ | "A Redis stream is a data structure that acts like an append-only log" · "To query the stream by range we are only required to specify two IDs, start and end." · "The counter that you observe in the XPENDING output is the number of deliveries of each message." · "once the deliveries counter reaches a given large number that you chose, it is probably wiser to put such messages in another stream ... This is basically the way that Redis Streams implements the dead letter concept" · "move data from Redis to a storage which is not in memory" · "AOF must be used with a strong fsync policy if persistence of messages is important in your application. By default the asynchronous replication will not guarantee that XADD commands or consumer groups state changes are replicated" |
| D2 | https://redis.io/docs/latest/develop/pubsub/ | "Redis' Pub/Sub exhibits at-most-once message delivery semantics." · "If the subscriber is unable to handle the message (for example, due to an error or a network disconnect) the message is forever lost." |
| N1 | https://docs.nats.io/nats-concepts/core-nats | "core NATS is at-most-once." · "If a subscriber is offline, restarting, or not subscribed yet, it never sees that message. The server does not store it for later." · "It keeps core NATS small and fast" |
| N2 | https://docs.nats.io/nats-concepts/jetstream | "JetStream adds a persistence layer on top, giving you at-least-once delivery" · "messages survive restarts and can be replayed." · "if a message isn't acknowledged in time, the server redelivers it" |
| N3 | https://docs.nats.io/learn/jetstream/retention-policies | "WorkQueue keeps a message only until one consumer acks it." · "Interest keeps a message only while some consumer still wants it." |
| N4 | https://docs.nats.io/learn/jetstream/acknowledgment | "JetStream has no built-in dead-letter queue." · "MaxDeliver drops a message with no dead-letter." · "JetStream publishes an advisory when a message hits its max delivery limit." |
| N5 | https://docs.nats.io/learn/jetstream/reading-back | "You can re-read a stream whenever you want" |
| N6 | https://docs.nats.io/running-a-nats-service/configuration | `max_payload`: "Maximum number of bytes in a message payload." 기본 `1MB` · "It is not recommended to use values over 8MB but max_payload can be set up to 64MB." |
| N7 | https://docs.nats.io/nats-concepts/jetstream/streams | "The other option is memory, which is faster but lost on restart." · "The stream lives on one server. If that server goes down, the stream goes down with it." (복제 1의 예) |
| S1 | https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/quotas-messages.html | "The maximum is 1,048,576 bytes (1 MiB)." · "By default, a message is retained for 4 days. ... The maximum is 1,209,600 seconds (14 days)." · "Each partition in a FIFO queue is limited to 300 transactions per second, per API action" (값은 모드·배치·리전에 따라 다름 — 줄에는 "한도가 있다"만) |
| S2 | https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/standard-queues.html | "Standard queues ensure at-least-once message delivery, but due to the highly distributed architecture, more than one copy of a message might be delivered, and messages may occasionally arrive out of order." · "Amazon SQS redundantly stores the message in multiple availability zones (AZs) before acknowledging it." |
| S3 | https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-visibility-timeout.html | "When you receive a message from an Amazon SQS queue, it remains in the queue but becomes temporarily invisible to other consumers." · "If you don't delete it before the timeout expires, the message becomes visible again in the queue" |
| S4 | https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-dead-letter-queues.html | "The maxReceiveCount is the number of times a consumer can receive a message from a source queue before it is moved to a dead-letter queue." |
| S5 | https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-fifo-queues.html | "The order in which messages are sent and received is strictly preserved" · "Duplicates aren't introduced into the queue." |
| S6 | https://docs.aws.amazon.com/sns/latest/dg/sns-sqs-as-subscriber.html | "When you subscribe an Amazon SQS queue to an Amazon SNS topic, you can publish a message to the topic and Amazon SNS sends an Amazon SQS message to the subscribed queue." |
| O1 | https://docs.oracle.com/en-us/iaas/Content/queue/overview.htm | "Oracle Cloud Infrastructure (OCI) Queue is a fully managed serverless service" · "Maximum retention period is configurable to values of 10 seconds to 7 days at the queue level. The default value is 1 day." · "Maximum message size | 256 KB" · "has more delivery attempts than the configured maximum delivery attempts, the message is transferred to a dead letter queue (DLQ)." |

확인 방법: kafka.apache.org, redis.io, docs.nats.io는 페이지를 받아 원문 문장을 문자열로 찾았다. rabbitmq.com, docs.aws.amazon.com, docs.oracle.com은 WebFetch의 요약 모델이 돌려준 인용이다(rabbitmq.com은 직접 받기가 Cloudflare에 막혔다). 뒤의 세 곳은 문서를 쓸 때 출처 확인 워커가 한 번 더 열어 보는 것이 안전하다.

### 출처 미확인 (줄에 쓰지 않았거나, 쓰려면 메인이 표현을 낮추거나 빼야 하는 것)

1. "Kafka에는 메시지마다 받는 곳을 고르는 라우팅이 없다" — 없음을 말하는 문장을 찾지 못했다. 2번 줄은 RabbitMQ의 있음만 적었다.
2. "SQS·OCI Queue에서 지운 메시지는 다시 읽을 수 없다" — 처리 뒤 지운다는 문장(S3)은 있으나 다시 읽기가 없다는 문장은 찾지 못했다. 0번·4번 줄은 이 문장을 쓰지 않고 "1번에 들면 묻는다"로 피했다.
3. Kafka share group을 쓸 때 파티션 안의 순서가 지켜지는지 — 확인하지 않았다(1번 줄에 그렇게 적음).
4. NATS JetStream에서 같은 주제(subject) 안의 순서 보장 — 확인하지 않았다. 그래서 1번 줄의 "키 순서"에 JetStream을 후보로 적지 않았다.
5. Redis Streams 메시지 하나의 크기 한도 — 문서에서 찾지 못했다. 3절의 크기 행에 비워 두었다.
6. SQS FIFO 큐 문서의 다른 주소(`FIFO-queues.html`)는 본문이 비어 열리지 않았다. 같은 내용을 `sqs-fifo-queues.html`(S5)에서 확인했다.
7. 관리형 Kafka·RabbitMQ(예: AWS MSK, Amazon MQ)의 존재와 조건 — 열어 보지 않았다. 0번 줄의 "관리형 Kafka·RabbitMQ를 쓸지"는 사용자에게 묻는 선택지로만 적었다.

---

## 3. 규모 표

방향만 적었다. 경계값은 적지 않았다. 숫자가 있는 곳은 모두 **제품이 문서에 적은 한도**(실측이 아니라 사양)이고 출처 ID를 붙였다.

| 축 | Kafka | RabbitMQ | Redis Streams | NATS | 클라우드 큐 |
|---|---|---|---|---|---|
| 초당 메시지 수 | 파티션을 늘려 그룹의 소비자를 늘린다(소비자 수는 파티션 수까지, K2). `acks`를 느슨하게 할수록 빨라지고 잃을 수 있다 — 잴 것: 메시징 실험의 `acks=all`·`acks=1` 처리량 | quorum queue는 Raft 복제를 거치고, confirm과 수동 ack를 켜야 안전하다 — 잴 것: 메시징 실험의 안전한 설정과 자동 ack의 처리량 | 한 Redis가 쓰기를 모두 받고, fsync를 강하게 할수록 대가가 크다 — 잴 것: `appendfsync` 설정별 처리량 | core는 저장하지 않는다. JetStream은 파일·복제 수에 따라 달라진다 — 잴 것: core와 JetStream(복제 1·3)의 처리량 | SQS 표준 큐는 호출 수를 거의 제한하지 않는다고 적혀 있다(S2). FIFO 큐는 초당 호출 한도가 있다(제품의 한도, S1). 망을 왕복한다 — 잴 것: 집 서버에서의 보내기·받기 지연 |
| 메시지 크기 | 레코드 배치 기본 한도 `message.max.bytes` = 1048588바이트(제품의 한도, K3). 바꿀 수 있다 | `max_message_size` 기본 16777216바이트(제품의 한도, R6). quorum queue는 큰 메시지에서 디스크를 많이 쓴다(R4) | 한도 미확인(2절 미확인 5). 메시지가 클수록 메모리를 빨리 채운다 | `max_payload` 기본 1MB, 최대 64MB, 8MB 넘는 값은 권하지 않는다(제품의 한도, N6) | SQS 1 MiB(S1, 더 크면 S3에 두고 참조를 보내는 확장 라이브러리), OCI Queue 256 KB(O1) — 제품의 한도 · 잴 것(공통): 메시징 실험의 메시지 크기별 처리량 |
| 보관할 양 | 디스크에 둔다. 보관 기간이 길수록 디스크가 는다 — 잴 것: 보관량별 디스크 | 큐는 ack되면 지운다. 쌓이면 quorum queue의 메모리 색인이 는다(R4) — 잴 것: 쌓였을 때의 메모리와 처리량. 오래 둘 것은 stream(디스크, 메모리 부담 적음, R5) | 메모리 크기가 상한이다. 넘으면 잘라야 하고 자른 것은 다시 못 읽는다(D1) — 잴 것: 메시지 수별 메모리 | JetStream은 한도(크기, 나이, 개수)까지 둔다(N7). 메모리 저장은 재시작에 잃는다 | SQS 최대 14일(기본 4일, S1), OCI 최대 7일(기본 1일, O1) — 제품의 한도. 그보다 오래 둘 수 없다 |
| 받는 쪽의 수 | 그룹을 더하면 그룹마다 따로 읽는다(K2). 보관 중인 데이터를 그룹끼리 함께 쓴다 | fanout·topic exchange가 받는 쪽마다 큐에 복사한다(R1) — 받는 쪽이 늘수록 큐와 쌓임이 받는 쪽마다 생긴다. stream은 소비자 수에 제한이 없다고 적혀 있다(R5) — 잴 것: 받는 쪽 수별 처리량 | consumer group을 여럿 둔다(D1) | core는 연결된 구독자 모두에게(N1). JetStream Interest는 관심 있는 소비자가 다 읽으면 지운다(N3) | 한 큐는 한 소비자가 처리한다. 받는 쪽이 늘면 SNS 같은 것과 큐를 받는 쪽마다 더한다(S6) — 잴 것: 받는 쪽 수별 사용료 |

---

## 4. "잴 것" 목록 (메시징 실험의 측정 항목)

위 1·3절에서 실제로 "잴 것"으로 적은 것만 모았다.

1. 방식별 안전한 설정과 빠른 설정의 처리량과 지연: Kafka `acks=all` 대 `acks=1` · RabbitMQ quorum queue + publisher confirm + 수동 ack 대 자동 ack · Redis Streams `appendfsync always` 대 `everysec` · NATS JetStream 파일 저장 복제 1 대 3, 그리고 core NATS.
2. 브로커를 죽였을 때의 유실 건수와 중복 건수: Kafka, RabbitMQ, Redis(장애 조치 포함), JetStream.
3. 받는 쪽을 껐다 켰을 때 놓친 건수: core NATS.
4. 쌓였을 때의 메모리와 처리량: RabbitMQ quorum queue · Redis Streams(메시지 수별 메모리).
5. 보관량에 따른 디스크: Kafka.
6. 메시지 크기별 처리량: 다섯 방식 공통.
7. 받는 쪽 수별 처리량: RabbitMQ(fanout) — 다른 방식도 함께 재면 견줄 수 있다.
8. 집 서버에서 클라우드 큐까지의 보내기·받기 지연, 받는 쪽 수별 사용료: 클라우드 큐.
9. core NATS와 다른 방식의 전달 지연.

(`service-communication.md`에 이미 있는 메시징 실험 항목 — 보낸 뒤 반영까지의 시간, 인메모리 이벤트의 유실, Outbox를 거친 전달 지연 — 은 거기 있으므로 되풀이하지 않는다.)

---

## 5. 사례에 대어 본 결과

| 사례 | 걸리는 줄 | 결과 |
|---|---|---|
| ① 주문 완료를 정산 서비스에 알린다. 잃으면 안 되고, 정산이 나중에 지난 것을 다시 읽어야 할 수 있다 | 1번 (Kafka) | **잘 들어맞는다.** 다시 읽기와 주문 번호의 순서가 둘 다 1번에 든다. 주문 번호를 키로 쓰면 그 주문의 이벤트 순서가 지켜진다. 잃지 않는 정도는 `acks`와 복제에 달렸고 그 크기는 잴 것이라, ROUTING.md대로 사용자에게 "근거가 일반 지식이고 잴 것이 붙었다"를 함께 알린다. 직접 운영하지 않으려 하면 0번에서 멈춘다. |
| ② 회원 가입 뒤 환영 메일을 보낸다. 건별 재시도, 실패분 모으기 | 2번 (RabbitMQ) | **들어맞지만 다툼이 남는다.** 2번 줄의 "건별 재시도와 실패분"에 바로 걸린다. 그러나 같은 일을 클라우드 큐(4번, DLQ)와 Kafka share group(K2·K4)도 한다. 순서상 2번이 먼저라 RabbitMQ가 되는데, 이미 Kafka를 쓰는 곳에서는 브로커를 하나 더 들이는 결과가 된다. **고칠 안**: 2번 줄을 "메시지마다 받는 곳이 달라진다"만 남기고, 건별 재시도는 "이미 쓰는 브로커가 지원하면 그것을 쓴다"는 앞 줄로 뺀다 — 7절 Q5. |
| ③ 대시보드용 조회 수를 모은다. 양이 많고 잃어도 된다 | **어느 줄에도 깔끔히 걸리지 않는다** | 다시 읽기·순서·라우팅이 없어 1·2번이 아니다. Redis가 있으면 3번의 "메모리에 들어간다"를 따져야 하는데 양이 많으면 빠진다. 5번은 "다음 값이 앞 값을 덮어 쓴다"가 아니라(조회 수는 더해야 한다) 빠진다. 결국 7번(기본)에 떨어진다. 더 큰 문제는 앞 문서와의 충돌이다: `service-communication.md` 2절은 다른 프로세스로 알리는 메시지를 모두 **Outbox + 브로커 + Inbox**로 보낸다. 잃어도 되는 조회 수에 Outbox를 거치게 하는 것은 이 문서가 정할 수 없다(I5·I7 — 선택은 그 문서의 줄). **고칠 안**: task 05의 등급(B1의 "잃어도 된다")을 받아 `service-communication.md` 2절 메시지 줄에 "잃어도 되는 메시지는 Outbox를 생략할 수 있나"를 사용자에게 묻는다(7절 Q4). 그 답이 나오면 이 문서에 "잃어도 되고 양이 많다" 줄을 더할지 정한다. |
| ④ 한 이벤트를 서비스 다섯이 각자 받는다 | 받는 쪽 수를 묻는 줄이 없다 → 다른 조건에 따라 1·2·7번 | **분기표가 이 물음을 다루지 않는다.** 다섯 방식 모두 여러 받는 쪽을 지원하지만(Kafka 그룹, RabbitMQ fanout, Redis 그룹, NATS, SQS는 SNS + 큐 다섯) 들이는 것이 다르다: 클라우드 큐만 받는 쪽마다 큐와 앞단(SNS)을 더한다. 4번 줄의 내주는 것에 적었으므로 4번을 고른 사람은 알게 된다. 그 밖의 줄에서는 결과가 달라지지 않아 줄을 더하지 않아도 된다고 본다. **고칠 안**: 분기표 아래 한 문장 "받는 쪽이 여럿인 것만으로는 방식을 가르지 않는다. 규모 표의 '받는 쪽의 수' 행을 본다"를 둔다. |
| ⑤ 이미 Redis만 있는 작은 서비스에서 작업을 뒤로 넘긴다. 잃으면 안 된다 | **3번과 7번 사이에서 막힌다** | 3번 줄은 "Redis가 죽으면 마지막 몇 건을 잃어도 된다"가 조건이라 빠진다. 4번은 직접 운영을 피하려 할 때만이다. 7번(기본)에 가면 Redis 하나로 충분한 작은 서비스에 브로커를 새로 들이게 된다. 실제로는 Redis Streams + AOF 강한 fsync(D1)로 잃지 않게 할 수 있으나, 그 대가(처리량)는 잴 것이고 장애 조치 때 복제가 비동기인 문제(D1)는 fsync만으로는 남는다. **고칠 안**: 둘 가운데 하나를 사용자가 고른다 — (가) 3번 줄을 "잃으면 안 되면 AOF `appendfsync always`와 복제 확인(`WAIT`)을 함께 쓴다, 장애 조치 뒤 빠질 수 있음을 받아들인다"로 넓힌다 (나) 지금처럼 두고 7번(기본)으로 보낸다 — 7절 Q6. |

정리: 다섯 가운데 ①은 잘 들어맞고, ②는 들어맞되 순서 때문에 브로커가 늘 수 있고, ④는 줄이 필요 없다는 판단을 한 문장으로 적으면 되고, ③과 ⑤는 어느 줄에도 걸리지 않거나 앞 문서와 부딪혀 사용자의 답이 있어야 풀린다.

---

## 6. 80줄 가늠

`service-communication.md`(78줄)와 같은 방식으로 세면, 이 초안을 문서로 옮길 때의 줄 수는 이렇다(머리 문단과 빈 줄 포함, 출처 원문 표는 문서에 넣지 않고 링크만).

| 부분 | 줄 수 (가늠) |
|---|---|
| 제목, 머리 문단(전제, 읽는 법, 근거의 조건) | 6 |
| 분기표(머리 2 + 줄 8) + 앞뒤 문장 | 14 |
| Redis Pub/Sub 한 줄, ④의 한 문장, 설계 메모를 줄인 문장 | 5 |
| 방식별 장단점 표(머리 2 + 6) + 앞 문장 | 10 |
| 규모 표(머리 2 + 4) + 앞 문장 | 8 |
| "잴 것"은 줄마다 근거 칸에 있으므로 따로 두지 않거나 목록 9줄 | 0~11 |
| 아직 줄이 없는 것(출처 미확인 가운데 남길 것) | 4 |
| 절 제목과 빈 줄 | 12~14 |
| **합계** | **약 59~72줄** |

80줄 안에 든다고 본다. 다만 줄 하나하나가 길고(표의 한 줄이 한 줄로 세어진다), 7절의 답에 따라 줄이 셋까지 늘 수 있다(③의 "잃어도 되고 양이 많다", ⑤의 Redis 조건, ②의 "이미 쓰는 브로커"). 80줄을 넘으면 이렇게 나눈다.

- `messaging.md` — 분기표와 그 앞뒤 문장(어느 방식을 쓰나).
- `messaging-traits.md` — 방식별 장단점 표, 규모 표, 제품 한도(방식마다 무엇을 얻고 내주나). 분기표의 줄이 이 문서를 가리킨다.

나누는 경우 I7을 지키려면 "선택"은 `messaging.md`에만 두고, `messaging-traits.md`에는 선택이 없는 사실만 둔다. ROUTING.md의 "무엇을 읽나" 표에는 `messaging.md` 한 줄만 둔다(traits는 messaging.md가 가리킨다).

---

## 7. 사용자에게 물어야 할 것

메인이 정하면 안 되는 갈림이다. 선택지와 그 결과를 함께 적었다.

**Q1. 위 줄에 들지 않을 때의 기본(7번 줄)은 무엇인가**
- (가) RabbitMQ quorum queue — 작업을 넘기는 일반적인 경우에 맞고 라우팅과 재시도가 따라온다. 다시 읽기가 없다.
- (나) Kafka — 나중에 다시 읽기가 필요해져도 바꾸지 않아도 된다. 라우팅과 건별 재시도(share group 밖)는 약하다.
- (다) NATS JetStream — 가볍게 시작하고 core NATS와 같은 서버를 쓴다. DLQ를 직접 만든다.
- (라) 기본을 두지 않는다 — 7번에 오면 사용자에게 묻는다.

**Q2. 클라우드 큐를 줄로 둘지, 둔다면 어느 제품인지** (집 서버 네 대 + 오라클 클라우드 엣지)
- (가) OCI Queue를 4번 줄의 제품으로 둔다 — 이미 쓰는 클라우드다. 메시지 256 KB, 보관 최대 7일(O1).
- (나) SQS를 둔다 — 명세의 후보 이름 그대로. 따로 AWS 계정과 망 밖 왕복이 생긴다.
- (다) 제품을 정하지 않고 "클라우드 큐"로 두고 특성만 적는다.
- (라) 4번 줄을 빼고, 직접 운영하지 않으려는 경우는 0번처럼 묻는다(집 서버에서 브로커를 운영한다는 전제).

**Q3. "다시 읽기"가 필요하면 Kafka로 할지** — RabbitMQ stream, JetStream(Limits), Redis Streams도 다시 읽기를 한다(R5, N5, D1).
- (가) Kafka(초안 그대로) — 키 순서와 그룹별 읽기를 함께 얻는다.
- (나) 이미 쓰는 브로커에 다시 읽기 기능이 있으면 그것을 쓰고, 없을 때만 Kafka.

**Q4. 잃어도 되는 메시지도 Outbox를 거치는가** (사례 ③, 5번 줄 core NATS)
- 이것은 `service-communication.md` 2절의 선택이라 이 문서에서 정하지 않는다(I5·I7). (가) 모든 메시지가 Outbox를 거친다 → 5번 줄(core NATS)은 이 문서에서 빼고 "규칙으로 쓰지 않는 것"으로 (나) task 05의 "잃어도 된다" 등급은 Outbox를 생략한다 → `service-communication.md` 2절에 줄을 더하는 일이 생긴다(task 02를 다시 연다) (다) task 05가 끝난 뒤 묻는다.

**Q5. 건별 재시도·실패분 모으기만 필요할 때** (사례 ②)
- (가) 초안대로 RabbitMQ(2번 줄).
- (나) 이미 쓰는 브로커가 지원하면(Kafka share group, SQS/OCI DLQ) 그것을 쓴다 — 2번 줄은 "메시지마다 받는 곳이 달라진다"만.

**Q6. Redis만 있는 작은 서비스에서 잃으면 안 되는 작업** (사례 ⑤)
- (가) 3번 줄을 넓혀 Redis Streams + AOF 강한 fsync + `WAIT`. 장애 조치 때 빠질 수 있음을 내주는 것에 적는다.
- (나) 지금대로 두어 7번(기본)으로 보낸다.

**Q7. 1번 줄을 둘로 나눌지** — "다시 읽기"와 "키 순서"가 같은 Kafka라 한 줄로 합쳤다. 나누면 I7("한 선택은 한 문서의 한 줄에만")을 "같은 선택을 두 줄에 둘 수 없다"로 읽을지 "같은 내용을 두 문서에 두지 않는다"로 읽을지 정해야 한다. 이 읽기는 명세의 글을 어떻게 읽을지의 문제라 규칙 1(task 07)대로 메인이 정하지 않고 묻는다.
