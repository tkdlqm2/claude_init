#!/usr/bin/env bash
# 사람 승인 게이트(PreToolUse): 외부로 나가는 "쓰기" MCP 호출은 사람 승인을 거치게 한다.
# 읽기(조회) MCP는 그대로 통과. 쓰기로 판단되면 permissionDecision "ask"를 반환해
# 사용자에게 승인 프롬프트를 띄운다(결정론적 게이트 — 모델 판단에 맡기지 않음).
#
# "읽기는 자유 / 쓰기는 확인" 정책을 문서가 아니라 코드로 강제한다.
set -uo pipefail

ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
. "$ROOT/scripts/_audit_lib.sh"

input=$(cat)
tool=$(read_field "$input" tool_name)

is_write=0
case "$tool" in
  mcp__slack__*) is_write=1 ;;   # Slack 전송은 외부로 나감
esac
# 변이 동사를 포함한 MCP 툴(post/send/create/update/delete/write/transfer/execute/approve)
if printf '%s' "$tool" | grep -qiE '^mcp__.*(post|send|create|update|delete|write|transfer|execute|approve)'; then
  is_write=1
fi

if [ "$is_write" -eq 1 ]; then
  reason="외부로 나가는 쓰기 동작이라 사람 승인이 필요합니다: ${tool}"
  audit_append "PreToolUse" "${tool:-unknown}" "ask" "approval-gate" "$reason"
  # PreToolUse JSON: 사용자에게 승인 여부를 묻는다
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' \
    "$(printf '%s' "$reason" | tr -d '"\\')"
  exit 0
fi

exit 0
