import { createServer } from "node:https";
import { execFileSync } from "node:child_process";
import { readFileSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import assert from "node:assert/strict";
import { once } from "node:events";
import { WebSocket, WebSocketServer } from "ws";
import { attach } from "./server";
test(
  "room isolation, admission, ordered exchange and replay closure",
  { timeout: 10000 },
  async (t) => {
    const dir = mkdtempSync(join(tmpdir(), "bridge-"));
    t.after(() => rmSync(dir, { recursive: true, force: true }));
    const crt = join(dir, "cert.pem"),
      key = join(dir, "key.pem");
    execFileSync(
      "openssl",
      [
        "req",
        "-x509",
        "-newkey",
        "ec",
        "-pkeyopt",
        "ec_paramgen_curve:prime256v1",
        "-nodes",
        "-days",
        "1",
        "-subj",
        "/CN=localhost",
        "-addext",
        "subjectAltName=IP:127.0.0.1",
        "-keyout",
        key,
        "-out",
        crt,
      ],
      { stdio: "ignore" },
    );
    const ca = readFileSync(crt);
    const https = createServer({ cert: ca, key: readFileSync(key) });
    const server = new WebSocketServer({ server: https, maxPayload: 65536 });
    https.listen(0, "127.0.0.1");
    attach(server);
    await once(server, "listening");
    t.after(() => {
      for (const c of server.clients) c.terminate();
      server.close();
      https.close();
    });
    const addr = server.address();
    assert(typeof addr === "object" && addr);
    const connect = (id: string) =>
      new WebSocket("wss://127.0.0.1:" + addr.port + "/v1/" + id, { ca });
    assert.equal((await once(connect("invalid"), "close"))[0], 1008);
    const samples: number[] = [];
    for (let i = 0; i < 101; i++) {
      const id = i.toString(16).padStart(32, "0");
      const a = connect(id);
      await once(a, "open");
      const b = connect(id);
      await once(b, "open");
      if (!i) assert.equal((await once(connect(id), "close"))[0], 1008);
      const offer = JSON.stringify({ type: "offer", sdp: "v=0" + id });
      const answer = offer.replace("offer", "answer");
      const start = performance.now();
      a.send(offer);
      assert.equal(String((await once(b, "message"))[0]), offer);
      b.send(answer);
      assert.equal(String((await once(a, "message"))[0]), answer);
      if (i) samples.push(performance.now() - start);
      b.send(answer);
      assert.equal((await once(b, "close"))[0], 1008);
    }
    samples.sort((a, b) => a - b);
    console.log("Loopback WSS exchange ms p50/p95", samples[49], samples[94]);
  },
);
