const { test } = require("node:test");
const assert = require("node:assert/strict");
const { spawn } = require("node:child_process");
const { once } = require("node:events");
const { createInterface } = require("node:readline");
const tls = require("node:tls");
const { X509Certificate } = require("node:crypto");
const WebSocket = require("ws");
test(
  "approval, network loss, invalid ticket, rotation, replay and explicit close",
  { timeout: 12000 },
  async (t) => {
    const p = spawn(process.execPath, [
      require.resolve("./local.cjs"),
      "simulator",
    ]);
    t.after(() => p.kill());
    const lines = createInterface({ input: p.stdout })[Symbol.asyncIterator]();
    const next = async () => JSON.parse((await lines.next()).value);
    const write = (type) =>
      p.stdin.write(JSON.stringify({ type, sdp: "v=0" }) + "\n");
    write("offer");
    const uri = new URL((await next()).sdp);
    const cert = tls.connect({
      host: uri.hostname,
      port: uri.port,
      rejectUnauthorized: false,
    });
    await once(cert, "secureConnect");
    const leaf = new X509Certificate(cert.getPeerCertificate().raw);
    assert.equal(
      uri.hash,
      "#sha256=" + leaf.fingerprint256.replaceAll(":", "").toLowerCase(),
    );
    cert.end();
    uri.hash = "";
    const join = (ticket) =>
      new WebSocket(uri, {
        ca: leaf.toString(),
        checkServerIdentity: (_, c) =>
          c.raw.equals(leaf.raw) ? undefined : new Error("pin"),
        headers: ticket ? { "X-Bridge-Resume": ticket } : {},
      });
    async function exchange(client, resume) {
      const offer = once(client, "message");
      if (resume) {
        assert.equal((await next()).type, "resume");
        write("offer");
      }
      assert.equal(JSON.parse((await offer)[0]).type, "offer");
      client.send(JSON.stringify({ type: "answer", sdp: "v=0" }));
      assert.equal((await next()).type, resume ? "resumedAnswer" : "answer");
      const issued = once(client, "message");
      write("approved");
      return JSON.parse((await issued)[0]).value;
    }
    const a = join();
    const key = await exchange(a, false);
    a.terminate();
    assert.equal((await next()).type, "paused");
    await assert.rejects(once(join("f".repeat(64)), "open"));
    const interrupted = join(key);
    assert.equal((await next()).type, "resume");
    await assert.rejects(once(join(key), "open"));
    interrupted.terminate();
    assert.equal((await next()).type, "paused");
    const start = performance.now();
    const b = join(key);
    const key2 = await exchange(b, true);
    assert.notEqual(key, key2);
    console.log("Local signalling resume ms", performance.now() - start);
    b.close(4000);
    assert.equal((await next()).type, "paused");
    await assert.rejects(once(join(key), "open"));
    const c = join(key2);
    await exchange(c, true);
    const exit = once(p, "exit");
    c.close(1000);
    assert.equal((await exit)[0], 0);
  },
);
