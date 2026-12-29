# Local benchmark history
All measurements in milliseconds, median / p95. Same Mac, debug builds. See TESTING.md for methodology.

| Iteration | Signalling | WebRTC echo | 640×360 video |
|---|---|---|---|
| Foundation | WS 0.166 / 0.293 | pending | pending |
| Capture host | WS 0.169 / 0.266 | pending | pending |
| Flutter | WS 0.191 / 0.343 | pending | pending |
| Native transport | — | 0.088 / 0.145 | pending |
| Cold single frame | — | 0.419 / 0.690 | timeout |
| Continuous warm-up | — | 0.114 / 0.320 | 14.104 / 14.801 |
| Input and TLS | WSS 0.262 / 0.617 | 0.111 / 0.160 | 14.068 / 15.328 |

Tests that failed to compile produced no samples. The warm series excludes first-frame startup.

## 2026-12-28T11:53:15Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.5352499999999054 0.9701669999999467
- WebRTC RTT ms p50/p95 0.164708 0.61
- Warm frames 16
- 640x360 source to renderer ms p50/p95 14.148625 15.561042

## 2026-12-28T11:59:11Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.617040999999972 1.6537920000000668
- WebRTC RTT ms p50/p95 1.024459 2.79975
- Warm frames 10
- 640x360 source to renderer ms p50/p95 20.197042 26.879667

iPhone 17 Pro simulator on iOS 26.5, one debug integration run. Home settled 721 ms after invoking Dart main. A refused loopback endpoint showed an error 285 ms after initiating the tap. These include Flutter test scheduling and exclude OS startup. The Mac benchmarks above ran concurrently with simulator setup.

## 2026-12-28T12:03:48Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.2728749999999991 0.6289160000000038
- WebRTC RTT ms p50/p95 0.106416 0.155125
- Warm frames 17
- 640x360 source to renderer ms p50/p95 16.725708 18.660583

### Swift peer to iOS 26.5 simulator
First attempt failed during certificate setup before timing. The successful debug session took 1,301 ms from Connect tap to visible video controls including negotiation and automatic test code comparison. One displayed DataChannel RTT was 2 ms. These are single observations on the same computer. Touch-to-display remains unmeasured.

## 2026-12-28T12:08:55Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.2963330000000042 0.8103330000000142
- WebRTC RTT ms p50/p95 0.123875 0.152916
- Warm frames 15
- 640x360 source to renderer ms p50/p95 20.311416 37.69925

## 2026-12-28T12:11:34Z · FAIL

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.2151670000000081 0.2902090000000044
- Sources/Bridge/Local.swift:26:87: error: [TrailingComma] add trailing comma to the last element in multiline collection literal
- Sources/Bridge/Local.swift:25:1: error: [LineLength] line is too long

## 2026-12-28T12:12:23Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.2502089999999271 0.408375000000035
- WebRTC RTT ms p50/p95 0.243709 2.350542
- Warm frames 13
- 640x360 source to renderer ms p50/p95 18.487583 20.144834

Live Mac display to iPhone 17 Pro simulator, same machine. One observed application RTT was 1 ms after first-frame rendering. Physical input-to-display latency remains unknown.

## 2026-12-28T12:37:10Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.8560420000001159 2.7315839999998843
- WebRTC RTT ms p50/p95 0.175541 0.468416
- Warm frames 12
- 640x360 source to renderer ms p50/p95 17.07225 19.048333

## 2026-12-28T12:44:14Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.3052500000000009 0.8650830000000269
- WebRTC RTT ms p50/p95 0.178042 0.619708
- Warm frames 14
- 640x360 source to renderer ms p50/p95 17.54725 31.159625

Sharp text iteration. Pre-integration Swift loopback echo p50/p95 was 0.121/0.156 ms and synthetic 640×360 source to decoder was 16.115/17.061 ms. The separate 2560×1440 simulator test took 1281 ms from tap to confirmed full resolution and showed a single 1 ms RTT. The small-frame suite above ran during builds. Its p95 was higher than earlier runs and is not a full-resolution latency measurement.

Physical iPhone 15 Plus build 2, private Wi-Fi, Sharp text. Mac reported 2214 × 1440 capture and the iPhone reported 2214 × 1440 decoded. One observed application ping was 20 ms RTT. No measured frame rate or touch-to-pixel result.

## 2026-12-28T17:31:22Z · FAIL

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.22391699999997172 0.3028750000000002
- WebRTC RTT ms p50/p95 0.130209 0.167667
- Warm frames 16
- 640x360 source to renderer ms p50/p95 16.520458 18.748

## 2026-12-28T17:39:46Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.4337920000000395 0.9547910000000002
- WebRTC RTT ms p50/p95 0.125958 0.140625
- Warm frames 17
- 640x360 source to renderer ms p50/p95 14.533209 16.3665

Build 3 local signalling resume took 5.28 and 10.33 ms in separate loopback runs with synthetic SDP. These exclude network detection, peer setup and video. Simulator initial stream startup measured 1347 ms and RTT 2 ms at 2560 × 1440. Physical results pending.

Build 3 physical iPhone 15 Plus over LAN, 2214 × 1440 capture and receive, 30 fps target, 10 ms RTT single live sample. Control enabled.

## 2026-12-28T17:46:12Z · FAIL

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.5697079999999914 1.5248750000000655
- WebRTC RTT ms p50/p95 0.124083 0.15325
- Warm frames 17
- 640x360 source to renderer ms p50/p95 15.758125 17.2535

## 2026-12-28T17:46:56Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.4244579999999587 1.4818329999999378
- WebRTC RTT ms p50/p95 0.118084 0.149125
- Warm frames 17
- 640x360 source to renderer ms p50/p95 15.405042 17.325125

## 2026-12-28T17:52:43Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.26175000000000637 0.5236669999999322
- WebRTC RTT ms p50/p95 0.118834 0.128959
- Warm frames 17
- 640x360 source to renderer ms p50/p95 19.602667 25.077375

Build 5 simulator after process suspension, 2214 × 1440 received, 1–2 ms RTT samples. No physical lock recovery timing yet.

## 2026-12-28T17:58:45Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.23500000000001364 0.3480000000000132
- WebRTC RTT ms p50/p95 0.13575 0.167834
- Warm frames 16
- 640x360 source to renderer ms p50/p95 17.026375 18.956166

## 2026-12-29T06:44:00Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.13183399999996936 0.20129199999999514
- WebRTC RTT ms p50/p95 0.103083 0.11825
- Warm frames 18
- 640x360 source to renderer ms p50/p95 17.0655 18.747667

## 2026-12-29T06:59:09Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.14483300000000554 0.225166999999999
- WebRTC RTT ms p50/p95 0.0835 0.097958
- Warm frames 18
- 640x360 source to renderer ms p50/p95 16.857458 18.80975

## 2026-12-29T07:10:00Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.13054199999999128 0.2707919999999717
- WebRTC RTT ms p50/p95 0.121625 0.160542
- Warm frames 18
- 640x360 source to renderer ms p50/p95 14.004709 22.377333

AWS Mumbai STUN binding response from this Mac measured 84 ms once. This is address discovery only. No cellular video latency measured.

## 2026-12-29T07:24:02Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.12791700000002493 0.25058399999998926
- WebRTC RTT ms p50/p95 0.0615 0.095708
- Warm frames 18
- 640x360 source to renderer ms p50/p95 13.704125 14.571042

## 2026-12-29T07:32:31Z · FAIL

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.1395419999999774 0.3818339999999978
- WebRTC RTT ms p50/p95 0.084083 0.112459
- Warm frames 17
- 640x360 source to renderer ms p50/p95 14.106916 15.497584

## 2026-12-29T07:34:19Z · PASS

Local checks on Darwin arm64. Physical input-to-display unmeasured.

- Loopback WSS exchange ms p50/p95 0.15808400000000233 0.3685829999999868
- WebRTC RTT ms p50/p95 0.05375 0.073375
- Warm frames 18
- 640x360 source to renderer ms p50/p95 13.787125 15.191583

Direct mode using live Amplify signalling, same-Mac simulator, 2214 × 1440. Receiver RTT samples were 2 ms on build 7 and 1 ms on build 8. AWS STUN public candidates appeared within the first two 100 ms polling ticks in the native test. No cellular RTT measurement.
