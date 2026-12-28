---
name: commit
description: >-
  git 변경사항을 Conventional Commit 형식으로 커밋할 때 사용한다. "커밋해줘", "커밋 만들어줘",
  "지금까지 작업 커밋", "commit", "커밋 메시지 작성" 같은 요청에 발동한다. 프로젝트의 언어·빌드
  도구를 먼저 감지해 그에 맞는 lint/build 등 pre-commit 체크를 돌리고, diff를 분석해 서로 다른
  논리적 변경이 섞여 있으면 원자적 커밋으로 분할을 제안하며, 한글로 메시지를 생성한다.
allowed-tools: Bash(git add:*), Bash(git status:*), Bash(git commit:*), Bash(git diff:*), Bash(git log:*), Bash(git branch:*), Read, Grep, Glob
---

# Smart Git Commit (Skill)

변경사항을 **Conventional Commit** 형식의 잘 포맷된 커밋으로 만든다.

사용자 요청에 옵션이 함께 올 수 있다:
- 커밋 메시지 문구가 주어지면 그것을 기반으로 다듬는다.
- `--no-verify` → pre-commit 체크 건너뛰기.
- `--amend` → 직전 커밋 수정.

---

## STEP 1 — 현재 상태 파악 (항상 먼저)

아래를 실행해 저장소 상태를 확인한다. (이 Skill은 슬래시 커맨드가 아니므로 컨텍스트가
자동 주입되지 않는다 — 직접 실행해서 읽는다.)

```bash
git status --porcelain
git branch --show-current
git diff --cached --stat
git diff --stat
git log --oneline -5
```

---

## STEP 2 — Pre-commit 체크 (`--no-verify`가 아니면 반드시)

**이 프로젝트의 언어/빌드 도구를 먼저 감지한 뒤** 그에 맞는 커맨드만 실행한다 —
다른 언어의 커맨드를 그대로 가져다 쓰지 않는다. 감지는 매니페스트 파일로 한다
(`package.json`, `go.mod`, `pom.xml`/`build.gradle`, `pyproject.toml` 등).

| 언어/스택 | pre-commit 체크 |
|---|---|
| Node/TS | `package.json`의 `lint` / `typecheck` / `build` 스크립트 |
| Go | `gofmt -l .`, `go vet ./...`, `go build ./...` |
| Java/Kotlin | `./gradlew check` 또는 `mvn verify` |
| Python | `ruff`(또는 `flake8`) + 프로젝트에 정의된 테스트 커맨드 |
| 그 외 | `README.md` / `Makefile` / CI 설정에서 실제 쓰는 lint·build 커맨드를 찾아 사용 |

- 체크가 **실패하면** 바로 커밋하지 말고, 문제를 먼저 고칠지 아니면 그대로 진행할지 사용자에게 묻는다.
- 매니페스트가 없거나 스크립트를 못 찾으면 건너뛰되, 건너뛴 사실을 알린다.

---

## STEP 3 — 스테이징

- 이미 스테이징된 파일이 있으면 **그 파일만** 커밋 대상으로 삼는다.
- 스테이징된 파일이 0개면, 모든 수정·신규 파일을 `git add`로 추가한다.

---

## STEP 4 — diff 분석 & 커밋 분할 판단

`git diff --cached`로 실제 변경을 읽고, 아래 기준으로 **서로 다른 논리적 변경이 섞여 있는지** 본다:

1. **다른 관심사**: 코드베이스의 관련 없는 부분에 대한 변경
2. **다른 유형의 변경**: feat / fix / refactor 등이 혼합
3. **파일 패턴**: 소스 코드 vs 문서 등 성격이 다른 파일
4. **논리적 그룹화**: 따로 이해·리뷰하는 편이 쉬운 변경
5. **크기**: 분해하면 더 명확해지는 매우 큰 변경

여러 관심사가 섞여 있으면 **원자적 커밋 여러 개로 분할**할 것을 제안하고, 동의하면
변경을 나눠서 스테이징→커밋하도록 돕는다. 하나의 목적이면 단일 커밋으로 간다.

---

## STEP 5 — 메시지 작성 & 커밋

`<type>: <description>` 형식으로 작성한다. type은 다음 중 하나:

- `feat`: 새로운 기능
- `fix`: 버그 수정
- `docs`: 문서 변경
- `style`: 코드 스타일 변경(포맷팅 등)
- `refactor`: 버그 수정도 기능 추가도 아닌 코드 변경
- `perf`: 성능 개선
- `test`: 테스트 추가 또는 수정
- `chore`: 빌드 프로세스·도구 등의 변경

**작성 규칙**
- **한글**로 작성한다.
- 현재형·명령형으로 쓴다("추가한다"/"추가" 류, 과거형 금지).
- 첫 줄은 72자 이하로 간결하게.
- 이모지·이모티콘을 쓰지 않는다.
- `🤖 Generated with Claude Code`, `Co-Authored-By: Claude ...` 같은 attribution 라인은 **넣지 않는다**.
- 커밋 직전 항상 diff와 메시지가 일치하는지 다시 확인한다.

### 좋은 메시지 예시
- feat: 사용자 인증 시스템 추가
- fix: 렌더링 프로세스의 메모리 누수 해결
- docs: 새로운 엔드포인트로 API 문서 업데이트
- refactor: 파서의 에러 처리 로직 단순화
- chore: 개발자 도구 설정 프로세스 개선

### 분할 커밋 예시
- 첫 번째 커밋: feat: 새로운 solc 버전 타입 정의 추가
- 두 번째 커밋: docs: 새로운 solc 버전에 대한 문서 업데이트
- 세 번째 커밋: chore: package.json 의존성 업데이트
- 네 번째 커밋: test: 새로운 solc 버전 기능에 대한 단위 테스트 추가
