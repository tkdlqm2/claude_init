# chain-kit

블록체인 + 금융 백엔드(Go) 엔지니어를 위한 Claude Code 플러그인.
**Skill · Subagent · Hook · MCP** 네 가지 확장 수단을 하나로 묶어, 팀 레포에 올려두면
동일한 작성 규칙·리뷰 기준·가드레일·외부 연동을 팀 전원이 한 번에 공유한다.

> 이 도메인에는 일반 서버에 없는 실패 모드가 있다 — 프라이빗키 유출(=자금 탈취),
> reorg/finality, nonce·gas, 돈 정밀도, 이벤트 멱등성. chain-kit은 이걸 각 확장 수단에 녹였다.

---

## 1. 스캐폴딩 구조

```
chain-kit/
├── .claude-plugin/
│   └── plugin.json                      # 플러그인 매니페스트(이름·설명·버전)
├── skills/                              # [Skill] 자동 발동 지식 — 필요할 때만 로드
│   ├── evm-tx-lifecycle/SKILL.md        #   온체인 전송: nonce·gas·재전송·확정·멱등
│   ├── chain-indexer/SKILL.md           #   이벤트 인덱싱: reorg·멱등 upsert·체크포인트
│   └── money-ledger/SKILL.md            #   금융(Go): decimal 정밀도·이중원장·멱등·대사
├── agents/                              # [Subagent] 컨텍스트 격리 병렬 리뷰어
│   ├── contract-security-reviewer.md    #   재진입·접근제어·서명 replay·MEV
│   └── money-safety-reviewer.md         #   float·통화 불일치·반올림·잔액 경합·멱등성
├── hooks/
│   └── hooks.json                       # [Hook] 생명주기 이벤트 → 스크립트 등록
├── scripts/
│   ├── _audit_lib.sh                    #   공용 감사 로깅 라이브러리(jq 비의존)
│   ├── audit-log.sh                     #   Pre/Post: 변이·외부 호출을 JSONL로 추적
│   ├── approval-gate.sh                 #   PreToolUse: 외부 쓰기 MCP는 사람 승인(ask)
│   ├── secret-guard.sh                  #   PreToolUse: 키·니모닉·자격증명 차단(fail-closed)
│   └── go-check.sh                      #   PostToolUse: gofmt·go vet(+solhint)
├── .mcp.json                            # [MCP] 외부 연동(전부 읽기 전용) + Slack
└── README.md
```

### 파일별 역할 요약

| 파일 | 수단 | 하는 일 |
|---|---|---|
| `skills/evm-tx-lifecycle` | Skill | 트랜잭션 전송 로직 작성·검토 시 nonce/gas/멱등/확정 기준 적용 |
| `skills/chain-indexer` | Skill | 이벤트 인덱서 작성 시 reorg 롤백·`(txHash,logIndex)` 멱등 upsert 적용 |
| `skills/money-ledger` | Skill | 돈 처리 시 float 금지·이중원장·멱등·대사 기준 적용 |
| `agents/contract-security-reviewer` | Subagent | 컨트랙트/온체인 코드 보안을 병렬 점검, 결론만 회수 |
| `agents/money-safety-reviewer` | Subagent | 돈 안전성(정밀도·경합·멱등)을 병렬 점검, 결론만 회수 |
| `scripts/secret-guard.sh` | Hook(Pre) | 프라이빗키·니모닉·하드코딩 자격증명을 **쓰기 전에 차단** |
| `scripts/go-check.sh` | Hook(Post) | Go 파일 수정 후 자동 포맷·정적검사 |
| `scripts/audit-log.sh` | Hook(Pre+Post) | 변이·외부 호출을 **감사 로그(JSONL)**로 추적 |
| `scripts/approval-gate.sh` | Hook(Pre) | 외부로 나가는 쓰기 MCP는 **사람 승인(ask)** 강제 |
| `scripts/_audit_lib.sh` | (공용) | 감사 로깅 함수·JSON 파싱(jq 비의존) |
| `.mcp.json` | MCP | evm-rpc·indexer-db·ledger-db(읽기 전용) + Slack 통지 |

---

## 2. 네 수단은 어떻게 "발동"되나

각 수단의 트리거 방식이 다르다 — 이게 설계의 핵심이다.

| 수단 | 누가 실행? | 트리거 | 예시 |
|---|---|---|---|
| **Skill** | 모델 | 자연어 요청과의 관련성(자동), 본문은 그때만 로드 | "출금 로직 짜줘" → evm-tx-lifecycle |
| **Subagent** | 모델이 위임 | "넓거나 병렬" 작업일 때, 결론만 회수 | "이 PR 돈 쪽 봐줘" → money-safety-reviewer |
| **Hook** | 하버스(셸) | 생명주기 **이벤트**에 결정론적(사람·모델 무관) | 파일 쓰기 전/후 자동 |
| **MCP** | 모델이 호출 | 요청에 필요할 때 pull 방식(권한 게이트) | "원장 조회해줘" → ledger-db |

### Hook 두 종류

```
PreToolUse  = 문지기 : 도구 실행 "전" / 입력 검사 / 차단 가능(exit 2)   → 예방
PostToolUse = 청소부 : 도구 실행 "후" / 결과 반응 / 차단 불가           → 후처리
```

- `secret-guard`가 **Pre**인 이유: 키는 디스크에 쓰이기 **전에** 막아야 의미가 있다.
- `go-check`가 **Post**인 이유: 포맷은 파일이 쓰인 **뒤** 정리하는 게 자연스럽다.

---

## 3. 설치

```bash
# 로컬 경로(또는 git repo URL)를 마켓플레이스로 등록
/plugin marketplace add ./chain-kit

# 설치
/plugin install chain-kit
```

설치하면 Skill·Subagent·Hook·MCP가 모두 활성화된다. 팀원은 이 레포만 등록하면 동일 환경을 공유한다.

---

## 4. 환경변수 (MCP용)

`.mcp.json`은 아래 값을 환경에서 읽는다. **시크릿을 코드에 넣지 말 것** (넣으면 secret-guard가 커밋을 차단한다).

| 변수 | 용도 |
|---|---|
| `RPC_KEY` | EVM RPC 제공자 키 |
| `INDEXER_PG_PW` | 인덱서 DB **읽기 전용** 비밀번호 |
| `LEDGER_PG_PW` | 원장 DB **읽기 전용** 비밀번호 |
| (Slack) | 공식 서버라 최초 1회 OAuth 인증, 별도 키 불필요 |

> DB는 반드시 `readonly` role로 연결한다 — 권한 자체가 안전장치다.

---

## 5. 사용 가이드 (실전 시나리오)

전부 **자연어로 지시**하면 되고, 모델이 적절한 수단을 골라 쓴다.

### A. 코드 작성 — Skill 자동 발동
```
나: "USDC 출금 트랜잭션 보내는 핸들러 짜줘"
→ evm-tx-lifecycle Skill 발동: nonce 직렬화·gas 버퍼·멱등 전송·확정 깊이 반영해 작성
→ 저장 시 secret-guard(Pre)가 키 하드코딩 감시, go-check(Post)가 gofmt 정리
```

### B. 코드 리뷰 — Subagent 위임(컨텍스트 격리)
```
나: "이번 PR에서 돈 건드리는 부분 리뷰해줘"
→ money-safety-reviewer에 위임 → 수십 파일 훑어도 메인 대화엔 심각도별 결론만 회수
   예) [Critical] 잔액 차감이 float64 / [High] idempotency key 없음 → 재시도 시 이중 집행
```

### C. 장애 조사 — MCP 읽기 체이닝
```
나: "12/28 14시에 출금 이슈 있었는데 왜 그런지 확인해봐"
→ ledger-db MCP: 그 시간대 트랜잭션 조회          [읽기]
→ (필요 판단) evm-rpc MCP: 해당 tx 상태·confirmation 조회  [읽기]
→ 원인 분석을 화면에 출력
```

### D. 정산 검토 → 통지 — 읽기 후, 사람 확인 후 쓰기
```
나: "정산 검토해봐"
→ ledger-db MCP로 원장 대사 → 화면에 결과 보고("B에 1,200원 drift")   [읽기]
   ── 사람이 결과 확인(human-in-the-loop) ──
나: "맞아, 재무팀 채널에 정산 내역 보내줘"
→ slack MCP로 전송 (쓰기라 권한 확인 후 발송)                        [쓰기 ⚠️]
```

> **읽기 → 판단 → 사람 확인 → 쓰기** 순서를 지킨다. 돈·외부 통지 같은 쓰기는 자동으로 밀어붙이지 않는다.

### 커밋
```
나: "지금까지 작업 커밋해줘"
→ commit Skill(상위 프로젝트)이 언어 감지·분할 판단·한글 메시지로 커밋
```

---

## 6. 설계 원칙

- **최소 권한 MCP**: RPC는 조회 메서드만, DB는 read-only role. **트랜잭션 전송은 AI 경로가 아니라 애플리케이션 코드**가 한다. AI가 건드리는 쓰기의 상한선은 Slack 통지까지.
- **결정론적 Hook (fail-closed)**: `secret-guard`는 `jq`가 없어도 원본 입력을 스캔해 키를 차단한다 — 의존성이 없다고 가드가 무력화되지 않는다.
- **돈은 float 금지**: `github.com/shopspring/decimal` 또는 정수 minor unit. DB는 `NUMERIC`/정수.
- **읽기는 자유, 쓰기는 확인**: 조회성 MCP는 자동, 전송·생성·변경은 사람 확인 + 권한 게이트.

---

## 7. 거버넌스 — 감사 로그 & 승인 게이트 (규제 환경용)

자율성보다 **통제·검증**을 우선하는 "통제형 하네스" 레이어. 금융권 등 규제 환경이 요구하는 두 가지를 결정론적 Hook으로 구현했다.

### 감사 로그 (audit-log.sh)
- 변이성 도구(`Bash`/`Write`/`Edit`)와 **모든 외부 MCP 호출**을 `PreToolUse`(의도)·`PostToolUse`(완료) 양쪽에서 **append-only JSONL**로 기록한다.
- 읽기 전용 내부 검색(`Read`/`Grep`/`Glob`)은 범위에서 제외(소음 방지).
- `secret-guard`의 차단, `approval-gate`의 승인 요청도 같은 로그에 남아, **무엇을 시도했고 무엇이 막혔는지** 한 파일로 추적된다.
- 기록 예:
  ```json
  {"ts":"2026-12-28T07:01:35Z","event":"PreToolUse","tool":"mcp__slack__post_message","decision":"ask","reason":"approval-gate","summary":"외부로 나가는 쓰기 동작이라 사람 승인이 필요합니다"}
  {"ts":"2026-12-28T07:01:36Z","event":"PreToolUse","tool":"Write","decision":"deny","reason":"secret-guard","summary":"프라이빗키로 의심되는 64-hex 값이 포함됨"}
  ```
- 로그 경로: 환경변수 `CHAIN_KIT_AUDIT_LOG`로 지정, 기본값 `./.chain-kit-audit.log`. (레포에 커밋되지 않도록 `.gitignore`에 등록되어 있다.)

### 사람 승인 게이트 (approval-gate.sh)
- **읽기 MCP(조회)는 자동 통과**, **외부로 나가는 쓰기 MCP는 사람 승인**을 거친다 — "읽기 자유 / 쓰기 확인"을 문서가 아니라 코드로 강제한다.
- 쓰기로 판단되면(`mcp__slack__*`, 또는 이름에 `post/send/create/update/delete/write/transfer/execute/approve`가 든 MCP 툴) `PreToolUse`에서 `permissionDecision: "ask"`를 반환해 사용자에게 **승인 프롬프트**를 띄운다.
- 모델의 선의가 아니라 하네스가 게이트를 쥔다.

---

## 8. 확장 아이디어

- **규제 강화**: PCI-DSS가 필요해지면 `secret-guard`에 카드번호(PAN) 마스킹 규칙, 전용 리뷰 Skill 추가. KYC/AML이면 거래 한도·의심거래 점검 Skill.
- **테스트 강제**: 커밋 전 `go test ./...` 통과를 강제하려면 `Stop` 훅 추가.
- **세션 컨텍스트 주입**: 현재 체인 네트워크·원장 스키마 버전을 `SessionStart` 훅으로 주입.

---

## 비고

- `/commit` Skill은 상위 프로젝트(`claude_init/.claude/skills/commit`)에 있어 여기 중복 포함하지 않았다. 이 플러그인만 단독 배포하려면 복사해 넣으면 된다.
- 현재 규제 범위는 "최소" 기준으로 구성되어 있다.
