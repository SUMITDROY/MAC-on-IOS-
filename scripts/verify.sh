#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
log=$(mktemp)
trap 'rm -f "$log"' EXIT
verify(){
 (cd services/signalling && npx --no-install prettier --check '*.ts' && npm test) || return 1
 (cd apps/macos-host && swift format lint --strict -r Sources Tests && swift test) || return 1
 (cd apps/mobile && dart format --set-exit-if-changed lib test && flutter analyze && flutter test) || return 1
}
result=PASS
if ! verify 2>&1 | tee "$log"; then result=FAIL; fi
{
 printf '\n## %s · %s\n\n' "$(date -u +%FT%TZ)" "$result"
 printf 'Local checks on %s. Physical input-to-display unmeasured.\n\n' "$(uname -sm)"
 grep -E 'Loopback WSS|WebRTC RTT|source to renderer|Warm frames|error:|failed -' "$log" | sed 's/^# //;s/^/- /' || true
} >> docs/LATENCY.md
test "$result" = PASS
