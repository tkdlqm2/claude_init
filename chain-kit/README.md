# chain-kit

블록체인 + 금융 백엔드(Go) 엔지니어용 Claude Code 플러그인. **Skill · Subagent · Hook · MCP**를 하나로 묶어, 팀 레포에 올려두면 동일한 작성 규칙·리뷰 기준·가드레일·외부 연동을 전원이 공유한다.

## 구성

```
chain-kit/
├── .claude-plugin/plugin.json      # 매니페스트
├── skills/                         # 자동 발동 지식 (progressive disclosure)
│   ├── evm-tx-lifecycle/           #  온체인 전송: nonce·gas·재전송·확정·멱등
│   ├── chain-indexer/              #  이벤트 인덱싱: reorg·멱등 upsert·체크포인트
│   └── money-ledger/               #  금융: decimal 정밀도·이중원장·멱등·대사 (Go)
├── agents/                         # 서브에이전트 (컨텍스트 격리 병렬 리뷰)
│   ├── contract-security-reviewer.md
│   └── money-safety-reviewer.md
├── hooks/hooks.json                # 결정론적 Hook 등록
├── scripts/
│   ├── secret-guard.sh             #  PreToolUse: 프라이빗키·니모닉·자격증명 차단 (fail-closed)
│   └── go-check.sh                 #  PostToolUse: gofmt/go vet (+solhint)
└── .mcp.json                       # 최소 권한 MCP: RPC·인덱서DB·원장DB(ro) + Slack
```

## 각 조각의 역할

| 조각 | 무엇 | 발동 |
|---|---|---|
| **Skill** | "무엇을 아는가" — 전송/인덱싱/돈 처리 규칙 | 자연어로 모델이 자동 선택, 본문은 필요할 때만 로드 |
| **Subagent** | "무겁고 병렬인 일" — 보안·돈 안전성 리뷰 | 위임·결론만 회수(컨텍스트 격리) |
| **Hook** | "무조건 지켜야 하는 것" — 키 차단·포맷 | 하버스가 셸로 강제(결정론적) |
| **MCP** | "외부와 연결" — 온체인/DB/Slack | 전부 읽기 전용, 전송 권한은 앱 코드 |

## 설치

```bash
/plugin marketplace add ./chain-kit     # 로컬 경로(또는 git repo URL)
/plugin install chain-kit
```

## 환경변수 (MCP용)

`.mcp.json`은 아래 값을 환경에서 읽는다. 시크릿은 코드에 넣지 말 것:

- `RPC_KEY` — EVM RPC 제공자 키
- `INDEXER_PG_PW` — 인덱서 DB **읽기 전용** 비밀번호
- `LEDGER_PG_PW` — 원장 DB **읽기 전용** 비밀번호
- Slack은 공식 서버라 최초 1회 OAuth 인증

## 설계 원칙

- **최소 권한 MCP**: RPC는 조회 메서드만, DB는 read-only role. 트랜잭션 **전송은 AI가 아니라 애플리케이션 코드**가 한다.
- **결정론적 Hook (fail-closed)**: `secret-guard`는 `jq`가 없어도 원본 입력을 스캔해 키를 차단한다 — 의존성이 없다고 가드가 무력화되지 않는다.
- **돈은 float 금지**: `shopspring/decimal` 또는 정수 minor unit. DB는 `NUMERIC`/정수.

## 비고

- `/commit` Skill은 상위 프로젝트(`claude_init`)에 이미 있어 여기에 중복 포함하지 않았다. 이 플러그인만 단독 배포하려면 복사해 넣으면 된다.
- 규제 범위는 현재 "최소" 기준. PCI-DSS(카드 마스킹)·KYC/AML이 필요해지면 `secret-guard`에 PAN 마스킹 규칙, 전용 리뷰 Skill을 추가하면 된다.
