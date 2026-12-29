# Bridge database

Amplify Gen 3 owns authentication in `auth."user"`. Eight public PostgreSQL tables store per-account data. Apply migrations in filename order and leave applied files unchanged. Existing devices must belong to real users. If an orphan blocks the new foreign key, investigate ownership before proceeding.

```mermaid
erDiagram
  AUTH_USER ||--o{ DEVICES : owns
  AUTH_USER ||--o{ SECURITY_EVENTS : records
  DEVICES ||--o| DEVICE_PREFERENCES : configures
  DEVICES ||--o{ DEVICE_KEYS : enrolls
  DEVICE_KEYS ||--o{ DEVICE_PAIRINGS : hosts
  DEVICE_KEYS ||--o{ DEVICE_PAIRINGS : controls
  DEVICE_PAIRINGS ||--o{ SESSIONS : authorizes
  SESSIONS ||--o{ SESSION_EVENTS : records
  SESSIONS ||--o{ CONNECTION_METRICS : samples
```

| Table | Records and constraints |
| --- | --- |
| devices | An owner, label and platform per device. Unenrolled inventory can be deleted unless retained by a security event. |
| device_keys | One unrevoked public key per device. P-256 uncompressed points or Ed25519 bytes. The schema checks encoding length. Enrollment must verify key validity and possession. |
| device_pairings | A Mac key and a mobile key under one owner. Pending requests default to two minutes and expire within five. Approve once. Control, audio routing and device selection default off. Changing scope requires a fresh pairing. |
| sessions | One open session per approved pair. Eight-hour maximum and five-minute pause window. A new start closes expired records for the same pair. |
| session_events | Triggers record start, pause, resume and end. Server code may add network changes. |
| device_preferences | Optional display, trackpad, audio, microphone and camera choices. These never grant permissions. |
| security_events | Typed account events with optional device link. The backend must submit these when actions occur. |
| connection_metrics | Timestamped path, RTT in ms, FPS, loss percentage and bitrate in kbps. No packet payloads. |

## Access and lifecycle

Every public table has owner-scoped row-level security. Composite foreign keys keep each relationship inside one account. Anonymous access is denied. Authenticated clients can read their own rows and edit permitted inventory and preference fields. Backend code must derive ownership from the verified identity and check access before using privileged database credentials. Never ship a server credential in a client.

Revoking a key revokes its pairings and ends their open session records in the same transaction. An ended record cannot resume. The streaming service must independently enforce deadlines, scope and revocation and stop active peers. Database triggers cannot close a live WebRTC connection. The native apps still use the local protocol.

Deleting an Amplify user cascades through that user's devices, history, preferences, metrics and audit rows. No scheduled pruning is installed. Set retention and sampling limits before writing telemetry at scale. Keep private keys, recovery tickets, passwords, screen content, keystrokes and recordings out of these tables.

## Verification

Run `scripts/test-cloud.sh` as a non-root user with Node and PostgreSQL tools on PATH. It uses a disposable socket-only cluster with synthetic identities. Never run `tests/cloud.sql` against a deployed database. Review the migration stage in Amplify after each push. A successful stage confirms schema installation. It does not test authenticated API calls.

## Internet invitations
A ninth temporary signalling table, direct_invites, uses separate owner-only policies and one answer per invitation. See [Internet mode](INTERNET.md) for contents and retention.
