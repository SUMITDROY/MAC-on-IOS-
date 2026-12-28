# Bridge
```mermaid
flowchart LR
 Mac[SwiftUI host] <-->|WSS SDP| Relay[Node signalling]
 Relay <-->|WSS SDP| Phone[Flutter client]
 Mac -->|ScreenCaptureKit to WebRTC SRTP| Phone
 Phone -->|DTLS data channel| Mac
```
The relay pairs two sockets in memory. Mac offers video and a reliable channel. Both users compare a transcript code before the host installs the answer. Capture and input require an approved live session. Future hosts implement the same wire contract. Internet deployment adds account and device authorization before rendezvous and short-lived TURN access.
