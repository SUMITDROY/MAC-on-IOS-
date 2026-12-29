# Direct internet pairing · experimental

Use the production Amplify Basic backend with a private Bridge account. Provision an email and password from Authentication → Users on the production branch. Public sign-up stays off. An AWS console login is separate.

1. In Bridge on the Mac expand **Internet · Direct connection**, sign in and start pairing.
2. Turn off iPhone Wi-Fi to test a separate mobile network. In Bridge open the same section, enter the same account and tap **Connect over internet** within two minutes.
3. Compare the full code independently and approve on the Mac only if both match. Use Stop to disconnect. Do not send codes or passwords in chat.
4. Confirm actual video, input and measured RTT while Wi-Fi remains off. If direct connection fails, try another network or use local pairing. There is no paid fallback.

Both endpoints use HTTPS against a fixed Amplify backend and a branch publishable key served by the hosted app. Never substitute a privileged key. The sign-in cookie and access token are used in memory. Sign in again for a new session. The Mac checks every two seconds for an answer during pairing. No cloud polling is required during the video stream.

One owner-scoped direct_invites row holds WebRTC session descriptions including IP candidates, fingerprints and temporary ICE credentials. Amplify can read these descriptions. The Mac deletes the row after retrieving the answer or cancelling when possible. Read and answer access expire after two minutes. If interrupted, stale data can remain until the next invitation for that account or account deletion. No media or remote-control events pass through this table.

The clients ask the AWS Mumbai STUN endpoint for public address candidates. WebRTC attempts direct ICE connectivity. No Kinesis signalling channel, TURN credentials or paid relay is provisioned. Symmetric NAT or blocked UDP can prevent connection. The Basic plan stops at its quotas. No automatic WAN recovery, unattended access or persistent device trust is enabled. Keep the Mac awake with an operator present.
