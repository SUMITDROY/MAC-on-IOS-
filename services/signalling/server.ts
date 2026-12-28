import { createServer } from "node:https";
import { readFileSync } from "node:fs";
import { WebSocketServer, WebSocket } from "ws";

interface Room {
  host: WebSocket;
  guest?: WebSocket;
  offer?: string;
  answered: boolean;
}
export function attach(server: WebSocketServer) {
  const rooms = new Map<string, Room>();
  server.on("connection", (socket, req) => {
    socket.on("error", () => socket.terminate());
    const id = req.url ?? "";
    const existing = rooms.get(id);
    if (
      req.headers.origin ||
      !/^\/v1\/[a-f0-9]{32}$/.test(id) ||
      existing?.guest ||
      (!existing && rooms.size >= 64)
    )
      return socket.close(1008);
    const room: Room = existing ?? { host: socket, answered: false };
    if (existing) {
      room.guest = socket;
      if (room.offer) socket.send(room.offer);
    } else rooms.set(id, room);
    const timer = setTimeout(() => socket.terminate(), 1800000);
    const alive = setInterval(() => {
      if (!responsive) return socket.terminate();
      responsive = false;
      socket.ping();
    }, 15000);
    let responsive = true;
    socket.on("pong", () => {
      responsive = true;
    });
    socket.once("close", () => {
      clearTimeout(timer);
      clearInterval(alive);
      if (rooms.get(id) !== room) return;
      rooms.delete(id);
      room.host.terminate();
      room.guest?.terminate();
    });
    socket.on("message", (bytes, binary) => {
      try {
        const raw = bytes.toString();
        const msg: unknown = JSON.parse(raw);
        if (
          binary ||
          !msg ||
          typeof msg !== "object" ||
          !("type" in msg) ||
          !("sdp" in msg) ||
          typeof msg.sdp !== "string" ||
          !msg.sdp.startsWith("v=0")
        )
          return socket.close(1008);
        if (socket === room.host && msg.type === "offer" && !room.offer) {
          room.offer = raw;
          room.guest?.send(raw);
        } else if (
          socket === room.guest &&
          room.offer &&
          !room.answered &&
          msg.type === "answer"
        ) {
          room.answered = true;
          room.host.send(raw);
        } else socket.close(1008);
      } catch {
        socket.close(1008);
      }
    });
  });
}
if (require.main === module) {
  const { CERT, KEY, BIND } = process.env;
  if (!CERT || !KEY || !BIND) throw Error("Specify CERT, KEY and BIND");
  const https = createServer(
    { cert: readFileSync(CERT), key: readFileSync(KEY), minVersion: "TLSv1.2" },
    (_, res) => res.writeHead(204).end(),
  );
  const ws = new WebSocketServer({
    server: https,
    maxPayload: 65536,
    perMessageDeflate: false,
  });
  attach(ws);
  https.listen(8443, BIND);
  process.on("SIGTERM", () => {
    for (const c of ws.clients) c.terminate();
    ws.close();
    https.close();
  });
}
