---
name: evm-tx-lifecycle
description: >-
  EVM 체인으로 트랜잭션을 전송/관리하는 백엔드 로직을 작성·검토할 때 사용한다. "트랜잭션 전송",
  "출금 처리", "nonce", "gas 추정", "stuck tx 재전송", "컨펌 처리", "서명" 같은 요청에 발동한다.
  nonce 경쟁 직렬화, gas/EIP-1559, 멱등 전송, confirmation/finality, 금액은 wei(BigInt) 기준으로 작성한다.
allowed-tools: Read, Grep, Glob, Bash(git diff:*), Bash(go:*)
---

# evm-tx-lifecycle — EVM 트랜잭션 전송 Skill

온체인 전송은 "보내면 끝"이 아니라 **nonce·gas·확정·재전송**이 얽힌 상태 기계다.

## 1. nonce 관리
- 같은 계정에서 동시 전송 시 nonce가 겹치면 교체/실패한다. **계정별 전송을 직렬화**하거나 nonce 추적기로 다음 nonce를 할당한다.
- `pending` nonce를 기준으로 하되, 재시작 시 체인 상태로 복구한다.

## 2. gas
- `eth_estimateGas` + 안전 버퍼. EIP-1559면 `maxFeePerGas`/`maxPriorityFeePerGas`를 base fee 추세로 산정.
- **stuck tx 재전송**: 멤풀에서 안 빠지면 **같은 nonce + 더 높은 gas**로 replace. 새 nonce로 또 보내면 이중 전송 위험.

## 3. 멱등성 (이중 전송 금지)
- 전송 요청에 idempotency key를 받고, **보내기 전에 DB에 의도(intent)를 먼저 기록**한다.
- 재시도 시 기존 tx가 있으면 새로 보내지 말고 상태를 조회해 이어간다. "돈이 두 번 나가는" 것이 최악.

## 4. confirmation / finality
- tx가 블록에 들어갔다고 끝이 아니다. **체인별 확정 깊이**(몇 블록 후 안전)를 정해 그만큼 지나야 "성공" 처리.
- reorg로 되돌아갈 수 있으므로 확정 전에는 `pending`으로 둔다(→ chain-indexer와 동일 원칙).

## 5. 금액·키
- 금액은 **wei 단위 BigInt**(`*big.Int`). float 금지.
- 프라이빗키는 코드/로그/DB에 평문으로 두지 않는다(→ secret-guard Hook이 커밋을 차단).
- 전송 서명은 안전한 서명자(KMS/HSM 등)에 위임, 애플리케이션이 키를 직접 쥐지 않는 구조를 선호.

## 검토 순서
nonce 경쟁 → gas/재전송 전략 → 멱등 전송 → 확정 깊이 → 금액 타입/키 취급.
