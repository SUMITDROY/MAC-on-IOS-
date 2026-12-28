# Mac host
Build with Swift 6 and macOS 14 or later. Run `scripts/mac.sh` from the root. The script embeds WebRTC, ad-hoc signs and verifies the development bundle. Open `apps/macos-host/.build/debug/Bridge.app`. Look for a display icon in the menu bar.

In System Settings → Privacy & Security grant only Bridge Screen & System Audio Recording for screen frames and Accessibility for control. The optional phone playback mode captures system audio. Device selection uses macOS preferences. Reopen after approval. Local Network permission may also be requested. A rebuilt ad-hoc app may require renewed approval. Stop before changing displays. Quit to terminate the host. No login item is installed.

For local invitations install Node at /opt/homebrew/bin/node or /usr/local/bin/node and run npm ci under services/signalling before packaging. The host bundles the relay script and ws. Use Create Wi-Fi invitation on a private LAN, or Connect iPhone Simulator with one booted iPhone. No custom server is required. Approve only matching codes. Invitations expire after 120 seconds. Stop / Reject ends sharing.

The HD build uses the existing Apple Development identity. To reproduce it set BRIDGE_SIGN_IDENTITY to the appropriate identity from security find-identity -v -p codesigning before running scripts/mac.sh. Without that variable signing is ad hoc. Check both permission indicators whenever the signing identity changes.
