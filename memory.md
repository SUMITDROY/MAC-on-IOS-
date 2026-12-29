# Bridge — memory

## Lookup
- Scope and acceptance gates live in ROADMAP.md and docs/TESTING.md.
- Swift entry, permission checks, lifecycle, capture and input live in apps/macos-host/Sources/Bridge/{App,Session,Capture,Input}.swift.
- Flutter UI, peer lifecycle and mapping live in apps/mobile/lib/{main,link,protocol}.dart.
- WSS relay and TLS integration test live in services/signalling/{server,test}.ts. See docs/API.md and docs/PROTOCOL.md.
- docs/WEBRTC.md covers media. docs/DATABASE.md and docs/AI_INTEGRATION.md describe deferred boundaries.
- Start with docs/TROUBLESHOOTING.md for setup failures and docs/KNOWN_LIMITATIONS.md for unsupported scenarios.

## Resume
Next gate is an attended session with a trusted TLS origin and macOS privacy grants. Verify a static desktop on first connect, then movement, approval denial, coordinate accuracy, Unicode and revocation. Test controls on a disposable document. Keep unattended access disabled.

Simulator session regression test lives in scripts/simulator.sh, apps/macos-host/Tests/BridgeTests/Simulator.swift and apps/mobile/integration_test/session_test.dart. The relay adapter is services/signalling/simulator.cjs.

The authorized build is outputs/builds/Bridge.app. After ad-hoc rebuilds, a stale Accessibility entry may need removal and re-addition in System Settings with user approval. Use Connect iPhone Simulator for a new local session.

Latest working local configuration: Apple Development–signed Mac v0.2.0, iPhone build 2, 2214 × 1440 verified on private Wi-Fi. The user deferred internet deployment.

## Build 3 · LAN
Resume lifecycle spans services/signalling/local.cjs, Session.swift, link.dart and main.dart. Devices.swift controls Mac preferences. Capture.swift and Sound.swift feed iOS AppDelegate.swift. See decision.md entries 007–008 and docs/TESTING.md for outstanding hardware checks.

Build 4 local scrolling lives in apps/mobile/lib/desktop_scroll.dart with gesture coverage in apps/mobile/test/desktop_scroll_test.dart.

Build 5 uses foreground probes in link.dart and main.dart. Mac preference allowMediaSelection in Session.swift. See decision 010.

Cloud configuration lives in amplify.jsonc and migrations/. See docs/AMPLIFY.md and scripts/test-cloud.sh.

Eight application tables and access rules are documented in docs/DATABASE.md. Regression fixtures live in tests/cloud.sql.

Internet mode lives in Direct.swift, direct.dart, direct_invites migration and docs/INTERNET.md. Test with scripts/test-cloud.sh and scripts/verify.sh.

Build 7 fixes direct signalling header order in direct.dart. Regression coverage lives in test/direct_http_test.dart.

Direct signalling recovery tests live in DirectTests.swift and direct_test.dart. BRIDGE_TEST_STUN=1 enables the live STUN probe.
