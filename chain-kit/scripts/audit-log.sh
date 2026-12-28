#!/usr/bin/env bash
# 감사 로그 훅: 변이성 도구(Bash/Write/Edit)와 외부 MCP 호출을 추적한다.
# PreToolUse(의도)와 PostToolUse(완료) 양쪽에 등록되어, 무엇을 시도했고 끝났는지 남긴다.
# 비차단(exit 0). 읽기 전용 내부 검색(Read/Grep/Glob)은 범위에서 제외(hooks.json 매처).
set -uo pipefail

ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
. "$ROOT/scripts/_audit_lib.sh"

input=$(cat)
tool=$(read_field "$input" tool_name)
event=$(read_field "$input" hook_event_name); [ -z "$event" ] && event="tool_use"

# 요약: 명령/내용/URL 중 있는 것
summary=$(read_field "$input" command)
[ -z "$summary" ] && summary=$(read_field "$input" content)
[ -z "$summary" ] && summary=$(read_field "$input" url)

audit_append "$event" "${tool:-unknown}" "logged" "audit" "$summary"
exit 0
