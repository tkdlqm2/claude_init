#!/usr/bin/env bash
# PreToolUse 가드: 프라이빗키/니모닉/자격증명이 커밋·작성 경로에 들어오면 결정론적으로 차단한다.
# 종료코드 2 = 거부(도구 실행 안 됨).
# jq가 있으면 해당 필드만 정밀 검사하고, 없으면 원본 입력 전체를 스캔한다(fail-closed:
# 의존성이 없다고 가드를 무력화하지 않는다).
set -uo pipefail

ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
. "$ROOT/scripts/_audit_lib.sh"

input=$(cat)
tool=$(read_field "$input" tool_name)

# 차단 시 감사 로그 남기고 거부(exit 2)
_deny() {
  echo "secret-guard: $1 — 차단" >&2
  audit_append "PreToolUse" "${tool:-unknown}" "deny" "secret-guard" "$1"
  exit 2
}

if command -v jq >/dev/null 2>&1; then
  payload=$(printf '%s' "$input" | jq -r '.tool_input.command // .tool_input.content // .tool_input.new_string // ""')
else
  # jq 미설치: 원본 JSON을 스캔하되, 이스케이프된 따옴표(\")를 풀어 리터럴 탐지가 동작하게 한다.
  payload=$(printf '%s' "$input" | sed 's/\\"/"/g')
fi
[ -z "$payload" ] && exit 0

# 1) EVM 프라이빗키(0x + 64 hex)
if printf '%s' "$payload" | grep -qiE '0x[a-f0-9]{64}'; then
  _deny "프라이빗키로 의심되는 64-hex 값이 포함됨"
fi

# 2) 니모닉/시드 문구
if printf '%s' "$payload" | grep -qiE 'mnemonic|seed[ _-]?phrase'; then
  _deny "니모닉/시드 문구로 의심되는 내용"
fi

# 3) 하드코딩된 자격증명/키 할당
if printf '%s' "$payload" | grep -qiE '(PRIVATE_KEY|SECRET|API[_-]?KEY|PASSWORD)[[:space:]]*[:=][[:space:]]*["'\''][^"'\'' ]{6,}'; then
  _deny "하드코딩된 자격증명으로 의심되는 할당(환경변수/시크릿 매니저 사용)"
fi

exit 0
