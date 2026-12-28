# Diagnostics
- No invitation — check the WSS host name, certificate chain, LAN binding and HTTPS 204. Use the bare origin without a path.
- Codes differ — reject immediately. Verify both devices and the relay before creating a fresh invitation.
- Connected but blank — move a window locally, check Screen Recording and reopen the app. Record whether motion was necessary. Isolated Wi-Fi clients may have no route even if signalling succeeds.
- Clicks ignored — verify Accessibility, exit secure input fields and tap inside the video. Restart after changing displays.
- Session ended — use a fresh invitation after expiry, sleep, backgrounding or network changes. Automatic recovery is pending.

### iPhone connection errors
USB pairing for Xcode does not carry Bridge traffic. Select Create Wi-Fi invitation on the Mac and scan inside Bridge. A simulator QR points at loopback and cannot work on another device. A QR expires in two minutes and accepts one connection. Use the latest installed app and the same private LAN. Check iOS Settings → Privacy & Security → Local Network → Bridge. If the network isolates clients, switch both devices to a trusted network that permits peer traffic.

A timeout or unreachable network precedes TLS verification. A refused connection typically means the listener is no longer available. A certificate error requires a fresh trusted invitation. Do not install an unknown certificate or disable verification.
