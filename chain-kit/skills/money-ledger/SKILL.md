---
name: money-ledger
description: >-
  Go 금융 백엔드에서 돈을 다루는 로직을 작성/검토할 때 사용한다. "결제 처리", "잔액 업데이트",
  "원장 기록", "정산", "환불", "송금 로직", "ledger", "balance" 같은 요청에 발동한다. 금액은
  float 금지(shopspring/decimal 또는 정수 minor unit), 이중원장(차변=대변) 균형, 멱등 처리,
  통화 일치, 명시적 반올림, 원장 대사(reconciliation)를 기준으로 작성한다.
allowed-tools: Read, Grep, Glob, Bash(git diff:*), Bash(go:*), Bash(gofmt:*)
---

# money-ledger — 금융 백엔드(Go) 돈 처리 Skill

돈을 건드리는 코드는 "대충 맞으면" 안 되고 **센트 한 푼까지 결정론적**이어야 한다.
아래 원칙을 Go 관례에 맞춰 적용한다.

## 1. 정밀도 — float 절대 금지
- 금액에 `float64`/`float32`를 쓰지 않는다. 이진 부동소수점은 0.1조차 정확히 표현 못 함.
- 두 가지 중 택1, 프로젝트에 이미 있는 쪽을 따른다:
  - **정수 minor unit**: 원화는 `int64`(원), USD는 `int64`(cents). 가장 단순·빠름.
  - **`github.com/shopspring/decimal`**: 분수·이율·환율처럼 소수 연산이 많을 때.
- DB 컬럼은 `NUMERIC(precision, scale)` 또는 정수. `float`/`double` 컬럼 금지.
- **반올림은 항상 명시**: `decimal`의 `Round`/`RoundBank`를 모드까지 정해서 쓴다(은행 반올림 등). 통화별 scale(예: KRW=0, USD=2)을 지킨다.

## 2. 이중원장 (double-entry)
- 모든 자금 이동은 **차변(debit) 합 = 대변(credit) 합**, 총합 0이어야 한다. 한쪽만 기록하지 않는다.
- 원장 엔트리는 **append-only**(수정·삭제 금지). 정정은 반대 분개(reversing entry)로.
- 잔액은 **엔트리의 집계로 도출**하거나, 캐시 잔액을 두면 엔트리와 **같은 트랜잭션 안에서** 갱신한다.

## 3. 멱등성 (중복 방지)
- 외부에서 들어오는 돈 이동 요청에는 **idempotency key**를 받는다.
- DB에 유니크 제약(`UNIQUE(idempotency_key)`)을 걸고, 재요청이 오면 **새로 실행하지 말고 기존 결과를 반환**한다.
  ```sql
  INSERT INTO ledger_tx (idempotency_key, ...) VALUES ($1, ...)
  ON CONFLICT (idempotency_key) DO NOTHING;
  ```
  → affected rows=0이면 이미 처리된 요청 → 저장된 결과 조회 후 반환.
- 재시도/타임아웃 상황에서 같은 돈이 두 번 움직이지 않는 게 최우선.

## 4. 동시성 — 잔액 갱신 경합
- 잔액 read-modify-write는 경합에 취약하다. **DB 트랜잭션 + 행 잠금**(`SELECT ... FOR UPDATE`) 또는 조건부 업데이트로 보호한다.
  ```sql
  UPDATE accounts SET balance = balance - $1
  WHERE id = $2 AND balance >= $1;   -- affected=0 이면 잔액 부족, 음수 방지
  ```
- 계좌 레벨 직렬화 or 낙관적 락 중 프로젝트 패턴을 따른다.

## 5. 다중 리소스 쓰기 — 정합성
- 원장 기록 + 외부 통지/정산이 한 오퍼레이션이면, **outbox 패턴**으로 원장과 같은 트랜잭션에 이벤트를 쓰고 비동기 발행한다. 2PC 대신 "원장이 진실의 원천".
- 컨슈머는 **멱등**해야 한다(at-least-once 전제).

## 6. 대사 (reconciliation)
- 내부 원장과 소스 오브 트루스(은행/PSP/온체인)를 **주기적으로 대조**해 drift를 탐지하는 경로가 있는가.
- 불일치는 알림(Slack)으로 올리고, 자동 보정하지 말고 **사람이 확인**하게 한다.

## 작성/검토 순서
1. 이 코드가 건드리는 "돈"이 어떤 타입으로 표현되는지부터 확인(float 쓰면 즉시 지적).
2. 이동이 이중원장으로 균형 잡히는지, 멱등한지, 잔액이 음수로 안 가는지.
3. 통화 단위·반올림이 명시됐는지.
4. 실패 시 돈이 어중간하게 반만 움직이지 않는지(원자성).
