# Bridge development backend for AWS Amplify Gen 3

Amplify reads amplify.jsonc at the repository root. Only site/ goes to hosting. Public email sign-up is disabled. A device row is inventory metadata and cannot authorize control. Provision the first user through Amplify's managed user tools after deployment. Never store invitations, raw credentials, session tickets, or media in this table.

Run scripts/test-cloud.sh with Node and PostgreSQL tools installed as an unprivileged user. The test creates a disposable socket-only database, emulates auth.uid() with two test identities and checks access grants and row isolation. Local PostgreSQL cannot validate Amplify's managed login service.

After deployment, verify the environment and migration status in Amplify. Confirm anonymous device access is denied and registration is disabled before connecting any clients. A working hosted page alone does not establish backend readiness. Keep private configuration, .secrets/, and amplify.local.json outside Git.

This stage leaves LAN pairing unchanged. See [direct internet pairing](INTERNET.md) for native sign-in and signalling. Trusted enrollment and relay are separate work.

See [database design](DATABASE.md) for the full schema, session transitions and retention behavior.
