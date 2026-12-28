#!/usr/bin/env bash
# chain-kit 공용 감사 로깅 라이브러리. 다른 훅 스크립트가 source 해서 쓴다.
# jq 의존 없이 동작하도록 JSON 파싱/생성을 손으로 한다(가드가 의존성으로 무력화되지 않게).

# 감사 로그 경로: 기본은 작업 중인 프로젝트 루트의 .chain-kit-audit.log (append-only).
AUDIT_LOG="${CHAIN_KIT_AUDIT_LOG:-$PWD/.chain-kit-audit.log}"

# read_field <json> <key> → 첫 번째 문자열 값 (중첩 무시, v1)
read_field() {
  printf '%s' "$1" \
    | grep -oE "\"$2\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" \
    | head -1 \
    | sed -E "s/.*:[[:space:]]*\"([^\"]*)\".*/\1/"
}

# 문자열을 JSONL 한 줄에 안전하게 넣도록 정제(따옴표·백슬래시·개행 제거, 길이 제한)
_sanitize() {
  printf '%s' "$1" | tr -d '\r' | tr '\n\t' '  ' | tr -d '"\\' | cut -c1-200
}

# audit_append <event> <tool> <decision> <reason> <summary>
audit_append() {
  local ts tool reason summary
  ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  tool="$(_sanitize "${2:-unknown}")"
  reason="$(_sanitize "${4:-}")"
  summary="$(_sanitize "${5:-}")"
  printf '{"ts":"%s","event":"%s","tool":"%s","decision":"%s","reason":"%s","summary":"%s"}\n' \
    "$ts" "${1:-tool_use}" "$tool" "${3:-logged}" "$reason" "$summary" \
    >> "$AUDIT_LOG" 2>/dev/null || true
}
