#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
device=${1:?Supply booted iPhone simulator UDID}
tmp=$(mktemp -d)
export BRIDGE_TEST_DIR="$tmp"
cleanup(){
 if [[ -n ${relay:-} ]]; then kill "$relay" 2>/dev/null || true; fi
 if [[ -n ${host:-} ]]; then kill "$host" 2>/dev/null || true; fi
 rm -rf "$tmp"
}
trap cleanup EXIT
(cd services/signalling && npx --no-install tsc)
cd "$tmp"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 1 -subj /CN=localhost -addext subjectAltName=IP:127.0.0.1 -keyout key.pem -out cert.pem
cert=$(openssl x509 -in cert.pem -outform DER|openssl base64 -A)
swift test --package-path "$root/apps/macos-host" --filter Simulator.testSession >host.log 2>&1 &
host=$!
for i in {1..600}; do [[ -s offer ]] && break; sleep .1; done
[[ -s offer ]] || { cat host.log;exit 1; }
node "$root/services/signalling/simulator.cjs" &
relay=$!
for i in {1..50}; do [[ -s url ]] && break; sleep .1; done
url=$(cat url)
cd "$root/apps/mobile"
flutter test integration_test/session_test.dart -d "$device" --dart-define="BRIDGE_TEST_CERT=$cert" --dart-define="BRIDGE_TEST_URL=$url" -r expanded |tee "$tmp/mobile.log" &
client=$!
for i in {1..1800}; do
 if grep -q 'Streaming test pattern' "$tmp/mobile.log" 2>/dev/null; then
 xcrun simctl io "$device" screenshot "$tmp/pattern.png"
 if [[ -n ${BRIDGE_SCREENSHOT:-} ]];then cp "$tmp/pattern.png" "$BRIDGE_SCREENSHOT";fi
 break
 fi
 kill -0 "$client" 2>/dev/null || break
 sleep .1
done
wait "$client" || { cat "$tmp/host.log";exit 1; }
wait "$host" || { cat "$tmp/host.log";exit 1; }
unset host
cat "$tmp/host.log"
