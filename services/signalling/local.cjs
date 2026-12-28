const { createServer } = require("node:https");
const { randomBytes, X509Certificate } = require("node:crypto");
const { execFileSync } = require("node:child_process");
const fs = require("node:fs");
const { networkInterfaces, tmpdir } = require("node:os");
const { join } = require("node:path");
const { createInterface } = require("node:readline");
const { WebSocketServer } = require("ws");

const sim = process.argv[2] === "simulator";
const ip = sim
  ? "127.0.0.1"
  : Object.entries(networkInterfaces())
      .filter(([name]) => /^en\d+$/.test(name))
      .flatMap(([, addresses]) => addresses)
      .find(
        (a) =>
          a.family === "IPv4" &&
          !a.internal &&
          /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(a.address),
      )?.address;
if (!ip) throw Error("Join private Wi-Fi first");
const directory = fs.mkdtempSync(join(tmpdir(), "bridge-session-"));
const key = join(directory, "key"),
  cert = join(directory, "cert");
let server, hash;
try {
  execFileSync(
    "/usr/bin/openssl",
    [
      "req",
      "-x509",
      "-newkey",
      "rsa:2048",
      "-nodes",
      "-days",
      "1",
      "-subj",
      "/CN=Bridge",
      "-keyout",
      key,
      "-out",
      cert,
    ],
    { stdio: "ignore" },
  );
  const pem = fs.readFileSync(cert);
  hash = new X509Certificate(pem).fingerprint256
    .replaceAll(":", "")
    .toLowerCase();
  server = createServer(
    { cert: pem, key: fs.readFileSync(key), minVersion: "TLSv1.2" },
    (_, res) => res.writeHead(404).end(),
  );
} finally {
  fs.rmSync(directory, { recursive: true, force: true });
}
const path = "/v1/" + randomBytes(16).toString("hex");
const ws = new WebSocketServer({
  noServer: true,
  maxPayload: 65536,
  perMessageDeflate: false,
});
const { timingSafeEqual } = require("node:crypto");
const lines = createInterface({ input: process.stdin });
const output = (type, sdp = "") =>
  process.stdout.write(JSON.stringify({ type, sdp }) + "\n");
const quit = () => process.exit(0);
lines.on("close", quit);
let active = null,
  initial = null,
  ticket = null,
  claimed = false,
  deadline = 0,
  expiry,
  approved = false;
const matches = (value) =>
  typeof value === "string" &&
  ticket !== null &&
  /^[a-f0-9]{64}$/.test(value) &&
  timingSafeEqual(Buffer.from(value), Buffer.from(ticket));
function drop(socket) {
  if (active !== socket) return;
  active = null;
  if (!approved || !ticket) quit();
  if (!deadline) deadline = Date.now() + 300000;
  expiry = setTimeout(quit, Math.max(0, deadline - Date.now()));
  output("paused");
}
server.on("upgrade", (req, stream, head) => {
  const resume = claimed;
  if (
    req.url !== path ||
    req.headers.origin ||
    active ||
    (resume &&
      (!approved ||
        Date.now() >= deadline ||
        !matches(req.headers["x-bridge-resume"])))
  )
    return stream.destroy();
  ws.handleUpgrade(req, stream, head, (socket) => {
    active = socket;
    claimed = true;
    if (resume) {
      clearTimeout(expiry);
      expiry = setTimeout(quit, Math.max(0, deadline - Date.now()));
    }
    let answered = false,
      alive = true;
    const heartbeat = setInterval(() => {
      if (!alive) return socket.terminate();
      alive = false;
      socket.ping();
    }, 5000);
    socket.on("pong", () => (alive = true));
    socket.on("error", () => socket.terminate());
    socket.on("close", (code) => {
      clearInterval(heartbeat);
      if (socket === active && code === 1000) quit();
      drop(socket);
    });
    if (resume) {
      const negotiation = setTimeout(() => socket.terminate(), 30000);
      socket.once("close", () => clearTimeout(negotiation));
      socket.once("message", () => clearTimeout(negotiation));
      output("resume");
    } else {
      socket.send(initial);
      initial = null;
    }
    socket.on("message", (bytes, binary) => {
      if (socket !== active) return;
      try {
        const msg = JSON.parse(bytes.toString());
        if (!binary && msg.type === "end") return quit();
        if (!binary && msg.type === "pause" && approved)
          return socket.terminate();
        if (
          binary ||
          answered ||
          msg.type !== "answer" ||
          typeof msg.sdp !== "string" ||
          !msg.sdp.startsWith("v=0")
        )
          return socket.close(1008);
        answered = true;
        output(resume ? "resumedAnswer" : "answer", msg.sdp);
      } catch {
        socket.close(1008);
      }
    });
  });
});
lines.on("line", (line) => {
  const msg = JSON.parse(line);
  if (msg.type === "offer" && !claimed && !initial) {
    initial = line;
    server.listen(0, ip, () =>
      output(
        "invite",
        "wss://" + ip + ":" + server.address().port + path + "#sha256=" + hash,
      ),
    );
  } else if (msg.type === "offer" && active && approved) {
    active.send(line);
  } else if (msg.type === "approved" && active) {
    clearTimeout(expiry);
    deadline = 0;
    approved = true;
    ticket = randomBytes(32).toString("hex");
    active.send(JSON.stringify({ type: "ticket", value: ticket }));
  } else if (msg.type === "pause" && active) {
    active.terminate();
  } else if (msg.type === "stop") {
    if (active) active.close(4001, "Revoked");
    setTimeout(quit, 150);
  }
});
setTimeout(quit, 8 * 3600000);
