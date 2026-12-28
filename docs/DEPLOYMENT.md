# Private development relay
Use Node 22, npm and OpenSSL 3. Set BIND to the server's private interface and supply a full certificate chain and matching private key for a name resolvable on the LAN. Both clients must already trust its issuer. Do not include secrets in source control. From the repository root run

```sh
cp -n .env.example .env
# Edit .env locally before continuing. Use absolute paths.
cd services/signalling
npm ci
npm test
node --env-file=../../.env dist/server.js
```

Use wss://your-server-name:8443 in Bridge. Verify a 204 HTTPS response before inviting. Stop with SIGTERM to close clients. The example loopback binding is for same-machine tests only. Keep port 8443 restricted to the test LAN. No public deployment, DNS, certificate issuance, TURN or service installation occurs. Relay memory is disposable. Back up configuration through a secure secret manager. At 3 Mbps a one-way stream would transfer roughly 1.35 GB/hour before overhead, currently peer to peer.
