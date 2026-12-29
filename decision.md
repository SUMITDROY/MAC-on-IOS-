# Bridge — decision

## 001 · Separate signalling from media
Use strict Node TypeScript with ws for ephemeral rendezvous. No REST framework or data store is needed for the first session. Add account APIs and persistent trust only with a revocation model.

## 002 · Local approval
Each session gets a new invitation, a two-minute approval window and a fresh WebRTC negotiation. Compare SDP transcript hashes on two trusted screens to detect substitution. This relies on a person checking the code. It provides no reusable device identity.

## 003 · Bounded capture
Pass ScreenCaptureKit NV12 buffers to the native WebRTC encoder factory. Three capture buffers, 30 Hz maximum and a 1280×720 bounding box keep the initial workload small. No forced codec or hardware acceleration claim. Pointer movement can expire independently from reliable clicks and text.

## 004 · Timing
Measure WSS exchange, DataChannel echo and source-to-decoder separately. The initial cold frame timed out. Feed 20 warm-up frames before the steady-state sample and keep cold-start validation open. Never add these medians to estimate physical latency.

## 005 · Automatic attended invitations
The local host starts a one-session Node helper with an ephemeral TLS certificate. Host SDP crosses child pipes. The invitation carries a random path and certificate fingerprint in the URL fragment. The client permits a self-signed certificate only for that invitation's host, port and fingerprint. Compare the transcript code before approving. Simulator mode listens on loopback and uses a simulator-only launch environment. LAN mode selects a private en-interface IPv4 address. No trust root, permanent server, port forwarding or persistent device credential is installed.

## 006 · Local readability before WAN
The user deferred internet hosting. Keep automatic invitations local and give desktop text the highest priority. Use screen-content encoding and Retina-aware capture. Keep display coordinates in Mac points. Show received dimensions rather than inferring quality from the requested size. Use an explicit zoom mode so panning never posts mouse events. Select a profile before starting the session. See docs/WEBRTC.md for the limits.

## 007 · Resume an attended LAN session
Keep a random 256-bit bearer ticket in process memory on both ends. Issue after approval over certificate-pinned WSS, consume on reconnect and rotate after the new answer. A disconnect during renegotiation can require a fresh invitation. Allow five minutes after loss and cap the listener at eight hours. Explicit stop revokes access. Do not persist credentials or replay input. Rebuild the live peer after interruption.

## 008 · Local controls and media
Use relative pointer events for trackpad mode. Landscape fill crops vertically on wide screens, with fit available. Use Apple's Continuity devices and a Mac opt-in for changing microphone and camera preferences. Stream optional mono PCM over an unordered WebRTC channel. Restore Mac mute state on normal teardown. Keep the host awake against idle system sleep during the approved session and grace interval.

## 009 · Landscape scrolling
Keep full width as the default. A right-edge scroll bar translates the local desktop view. Two fingers still scroll content inside Mac apps. Fit desktop shows all edges at once. Reset the transform on width changes so rotation restores a reachable origin.

## 010 · Foreground recovery and persistent device selection
Build 5 keeps a healthy peer across minimize. Probe on return, wait for foreground before reconnecting, and treat transport errors as recoverable. Keep the same ticket usable during an interrupted negotiation until successful approval rotates it. Reject simultaneous clients and retain the original five-minute grace deadline. This supersedes the immediate consumption rule in 007. Only the device selection opt-in persists in Mac defaults. It applies to every approved session until turned off.

## 011 · Amplify Gen 3
Use managed email authentication with registration disabled and PostgreSQL row-level security. Only the owner can manage device metadata. Enrollment and remote control require separate authorization.

## 012 · Device trust and ownership
Use Amplify identities and owner-scoped composite references. Bind each pairing to two enrolled keys. Only trusted backend code writes authorization, audit and telemetry rows. Revocation closes dependent database sessions. No media or credential persistence. See docs/DATABASE.md.

## 013 · Direct internet only
Use the existing Amplify Basic plan, authenticated temporary offers and AWS STUN. No paid relay or metered signalling channel. Both people must compare codes. Network compatibility is limited.

## 014 · Internet pairing timeouts
Retry transient reads and check the exact invitation ID before repeating an uncertain publish. Preserve the two-minute limit and require both codes. Use gathered public candidates when slower interfaces stall. The mobile client waits up to ten two-second intervals for a delayed invitation.
