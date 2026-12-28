#!/usr/bin/env bash
# PostToolUse: Go 파일 수정 직후 포맷/정적검사를 돌린다(결정론적). 소스에 .sol이 있으면 solhint도 시도.
# 비차단: 문제를 알리되 종료코드 0으로 끝낸다(자동 수정 보조용). go 모듈이 아니면 조용히 통과.
set -uo pipefail

# go.mod가 있을 때만 Go 체크
if [ -f go.mod ]; then
  if command -v gofmt >/dev/null 2>&1; then
    unformatted=$(gofmt -l . 2>/dev/null || true)
    if [ -n "$unformatted" ]; then
      gofmt -w . 2>/dev/null || true
      echo "go-check: gofmt로 포맷 정리함 →" $unformatted >&2
    fi
  fi
  if command -v go >/dev/null 2>&1; then
    go vet ./... >/dev/null 2>&1 || echo "go-check: 'go vet' 경고 있음 — 확인 권장" >&2
  fi
fi

# solidity 린트(있을 때만)
if ls ./**/*.sol >/dev/null 2>&1 && command -v solhint >/dev/null 2>&1; then
  solhint '**/*.sol' >/dev/null 2>&1 || echo "go-check: solhint 경고 있음 — 확인 권장" >&2
fi

exit 0
