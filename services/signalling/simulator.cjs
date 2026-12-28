const fs = require("node:fs"),
  https = require("node:https"),
  crypto = require("node:crypto"),
  WS = require("ws");
const { attach } = require("./dist/server");
const read = (name) => fs.readFileSync(name, "utf8");
const ca = read("cert.pem");
const server = https.createServer({ cert: ca, key: read("key.pem") });
attach(new WS.Server({ server, maxPayload: 65536 }));
server.listen(0, "127.0.0.1", () => {
  const url =
    "wss://127.0.0.1:" +
    server.address().port +
    "/v1/" +
    crypto.randomBytes(16).toString("hex");
  const socket = new WS(url, { ca });
  const offer = read("offer");
  socket.on("open", () =>
    socket.send(JSON.stringify({ type: "offer", sdp: offer }), () =>
      fs.writeFileSync("url", url),
    ),
  );
  socket.on("message", (bytes) => {
    const { sdp } = JSON.parse(bytes.toString());
    const code = crypto
      .createHash("sha256")
      .update(offer + sdp)
      .digest("hex")
      .slice(0, 10);
    const interval = setInterval(() => {
      const match = read("mobile.log").match(/Client code ([0-9a-f]{10})/);
      if (!match) return;
      clearInterval(interval);
      if (code !== match[1]) throw Error("Verification mismatch");
      console.log("Codes matched");
      fs.writeFileSync("pending", sdp);
      fs.renameSync("pending", "answer");
    }, 100);
  });
});
