# Bridge 1
WSS /v1/<room> with UUID v4 as lowercase hex room. First socket offers, second answers. Each sends one complete local description after ICE gathering. Relay forwards JSON {type,sdp} once, in order. Disconnect ends both. Compare first 10 hex digits of SHA256(offer SDP bytes followed by answer SDP bytes) in UTF-8 on both endpoints before approving. No persistent trust.
Ordered reliable channel bridge.v1 accepts JSON {kind:"click"|"right",x,y} with finite normalized [0,1] coordinates, {kind:"text",text} up to 20 UTF-16 units or {kind:"ping"} echoed by host. Reject unknown commands. Main display only.

Additional reliable commands are {kind:"scroll",delta:Int} in ±200 pixels and {kind:"key",key:"esc"|"tab"|"enter"|"delete"|"left"|"right"|"up"|"down"}. Unordered pointer.v1 uses zero retransmissions and only accepts {kind:"move",x,y}. Ping response is plain pong. Input is capped at 512 bytes per event. Signalling messages are UTF-8 text up to 64 KiB. Invitations use UUID v4 (122 random bits) without separators.

Automatic local invitations append #sha256=<64 lowercase hex digits> to the WSS URL. SHA-256 covers the DER leaf certificate. The fragment stays on the client and is stripped before the WebSocket request. Only the expected host, port and matching certificate qualify for the temporary local trust exception. The relay admits a single peer and stops accepting after the first valid upgrade. No server certificate is installed.

An optional ping extension reports width and height of the rendered video in pixels and previous application rtt in milliseconds. The host accepts dimensions from 1 to 16384 and latency from 0 to 60000. These are advisory statistics only. Legacy ping and pong remain compatible.
