# Persistence boundary
There is no database in the attended LAN build. The relay retains a room identifier, SDP offer and socket state in memory until teardown. It writes no session payloads to disk. No permanent device credentials exist.

Before account rollout introduce PostgreSQL migrations for users, device keys, trust edges, scoped permissions, sessions, participants and expiring pairing requests. Require transactional single use, revocation tests, retention limits and restore drills before allowing persistent trust. Keep media, input and clipboard content out of the schema.
