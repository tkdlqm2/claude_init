---
name: chain-indexer
description: >-
  온체인 이벤트/로그를 DB로 인덱싱하는 백엔드를 작성·검토할 때 사용한다. "이벤트 인덱서",
  "로그 수집", "reorg 처리", "블록 스캔", "eth_getLogs", "체크포인트" 같은 요청에 발동한다.
  confirmation depth, reorg 롤백·재처리, (txHash,logIndex) 멱등 upsert, gap 감지를 기준으로 작성한다.
allowed-tools: Read, Grep, Glob, Bash(git diff:*), Bash(go:*)
---

# chain-indexer — 온체인 이벤트 인덱싱 Skill

인덱서의 난이도는 "로그 읽기"가 아니라 **체인이 되돌아간다(reorg)**는 데서 온다.

## 1. reorg / finality
- confirmation depth 이하의 최신 블록은 **임시(pending)** 로 저장하고, 재구성되면 **해당 블록 이후 데이터를 롤백 후 재처리**한다.
- 확정 깊이가 지난 블록만 "final"로 승격한다.

## 2. 멱등 upsert (at-least-once 흡수)
- 로그의 자연키는 `(txHash, logIndex)`. 여기에 유니크 제약을 걸어 **중복 수신을 흡수**한다.
  ```sql
  INSERT INTO events (tx_hash, log_index, ...) VALUES (...)
  ON CONFLICT (tx_hash, log_index) DO UPDATE SET ...;
  ```
- 재시작·중복 폴링에도 같은 이벤트가 두 번 반영되지 않는다.

## 3. gap / 체크포인트
- 마지막으로 처리한 블록 높이를 **체크포인트**로 저장하고, 재시작 시 거기서 이어간다.
- 블록 번호 연속성을 검사해 누락 구간(gap)을 감지·재스캔한다.

## 4. 성능
- `eth_getLogs`는 블록 범위를 적절히 배치, 토픽 필터로 범위를 좁힌다. RPC rate limit에 백오프.

## 검토 순서
reorg 롤백 경로 유무 → (txHash,logIndex) 멱등성 → 체크포인트/gap → RPC 배치·백오프.
