# Bridge — skills

Read memory.md and PROGRESS.md first. Trace the affected path through ARCHITECTURE.md and packages/protocol/PROTOCOL.md. Keep network messages versioned and validate at both endpoints. Prefer Swift actor isolation, strict TypeScript and typed Dart. Keep platform callbacks short. Avoid logging payloads or invitations.

For every iteration add a regression test, format using swift format, dart format and local Prettier, then run scripts/verify.sh. Inspect the newest docs/LATENCY.md entry even on failure. Rebuild affected native apps. Record hardware, build, sample counts and untested paths in docs/TESTING.md. Update PROGRESS.md, memory.md and decision.md when scope or assumptions change. Keep failed samples visible. Never mark a hardware gate from loopback numbers.
