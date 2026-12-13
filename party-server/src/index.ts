import http from "node:http";
import { pathToFileURL } from "node:url";
import { WebSocketServer, WebSocket, type RawData } from "ws";
import { RoomManager } from "./room_manager.js";
import type { PhaseDurationsConfig } from "./state_machine.js";
import type { ClientEnvelope } from "./types.js";

export interface PartyServerOptions {
  port?: number;
  reconnectGraceMs?: number;
  phaseDurations?: PhaseDurationsConfig;
}

interface SocketBinding {
  roomCode: string | null;
  playerId: string | null;
}

export interface PartyServerInstance {
  httpServer: http.Server;
  wss: WebSocketServer;
  roomManager: RoomManager;
  port: number;
  close: () => Promise<void>;
}

function sendJson(ws: WebSocket, data: unknown): void {
  if (ws.readyState === WebSocket.OPEN) {
    ws.send(JSON.stringify(data));
  }
}

export async function createPartyServer(
  options: PartyServerOptions = {},
): Promise<PartyServerInstance> {
  const bindings = new Map<WebSocket, SocketBinding>();

  const broadcastRoomState = (room: { roomCode: string; toStatePayload: () => unknown }) => {
    const msg = JSON.stringify({
      type: "room.state",
      payload: room.toStatePayload(),
    });
    for (const [ws, binding] of bindings.entries()) {
      if (binding.roomCode === room.roomCode && ws.readyState === WebSocket.OPEN) {
        ws.send(msg);
      }
    }
  };

  const roomManager = new RoomManager({
    reconnectGraceMs: options.reconnectGraceMs,
    phaseDurations: options.phaseDurations,
    onBroadcastRoomState: broadcastRoomState,
  });

  const httpServer = http.createServer((req, res) => {
    if (req.url === "/health" && req.method === "GET") {
      res.writeHead(200, { "content-type": "application/json" });
      res.end(
        JSON.stringify({
          ok: true,
          rooms: roomManager.getRoomCount(),
        }),
      );
      return;
    }
    res.writeHead(404, { "content-type": "application/json" });
    res.end(JSON.stringify({ error: "not_found" }));
  });

  const wss = new WebSocketServer({ server: httpServer });

  wss.on("connection", (ws: WebSocket) => {
    const binding: SocketBinding = { roomCode: null, playerId: null };
    bindings.set(ws, binding);

    ws.on("message", (raw: RawData) => {
      let msg: ClientEnvelope;
      try {
        msg = JSON.parse(raw.toString()) as ClientEnvelope;
      } catch {
        sendJson(ws, { type: "error", payload: { code: "invalid_json" } });
        return;
      }

      if (!msg || typeof msg.type !== "string") {
        sendJson(ws, { type: "error", payload: { code: "missing_type" } });
        return;
      }

      const payload =
        msg.payload && typeof msg.payload === "object" ? msg.payload : {};

      switch (msg.type) {
        case "room.create": {
          if (binding.roomCode && binding.playerId) {
            roomManager.handleDisconnect(binding.roomCode, binding.playerId);
            binding.roomCode = null;
            binding.playerId = null;
          }
          const playerId = String(payload.player_id ?? "").trim();
          const displayName =
            typeof payload.display_name === "string"
              ? payload.display_name
              : undefined;
          const entitledPacks = Array.isArray(payload.entitled_packs)
            ? payload.entitled_packs.map(String)
            : undefined;

          const res = roomManager.createRoom({
            playerId,
            displayName,
            entitledPacks,
          });
          if (!res.ok) {
            sendJson(ws, {
              type: "error",
              payload: { code: res.error, action: msg.type },
            });
            return;
          }
          binding.roomCode = res.room.roomCode;
          binding.playerId = playerId;
          // Ensure creator receives room.state + reconnect_token even if broadcast ran before binding was set
          sendJson(ws, {
            type: "room.state",
            payload: {
              ...res.room.toStatePayload(),
              reconnect_token: res.reconnectToken,
            },
          });
          break;
        }

        case "room.join": {
          if (binding.roomCode && binding.playerId) {
            roomManager.handleDisconnect(binding.roomCode, binding.playerId);
            binding.roomCode = null;
            binding.playerId = null;
          }
          const roomCode = String(payload.room_code ?? "").trim().toUpperCase();
          const playerId = String(payload.player_id ?? "").trim();
          const displayName =
            typeof payload.display_name === "string"
              ? payload.display_name
              : undefined;
          const entitledPacks = Array.isArray(payload.entitled_packs)
            ? payload.entitled_packs.map(String)
            : undefined;
          const reconnectToken =
            typeof payload.reconnect_token === "string"
              ? payload.reconnect_token
              : undefined;

          const res = roomManager.joinRoom({
            roomCode,
            playerId,
            displayName,
            entitledPacks,
            reconnectToken,
          });
          if (!res.ok) {
            sendJson(ws, {
              type: "error",
              payload: { code: res.error, action: msg.type },
            });
            return;
          }
          // Close any stale socket bound to the same player in this room
          for (const [otherWs, otherBinding] of bindings.entries()) {
            if (
              otherWs !== ws &&
              otherBinding.roomCode === res.room.roomCode &&
              otherBinding.playerId === playerId
            ) {
              otherBinding.roomCode = null;
              otherBinding.playerId = null;
            }
          }
          binding.roomCode = res.room.roomCode;
          binding.playerId = playerId;
          sendJson(ws, {
            type: "room.state",
            payload: {
              ...res.room.toStatePayload(),
              reconnect_token: res.reconnectToken,
            },
          });
          break;
        }

        case "room.configure": {
          if (!binding.roomCode || !binding.playerId) {
            sendJson(ws, {
              type: "error",
              payload: { code: "not_in_room", action: msg.type },
            });
            return;
          }
          const room = roomManager.getRoom(binding.roomCode);
          if (!room) {
            sendJson(ws, {
              type: "error",
              payload: { code: "room_not_found", action: msg.type },
            });
            return;
          }
          const res = room.configure(binding.playerId, payload);
          if (!res.ok) {
            sendJson(ws, {
              type: "error",
              payload: { code: res.error, action: msg.type },
            });
          }
          break;
        }

        case "room.start": {
          if (!binding.roomCode || !binding.playerId) {
            sendJson(ws, {
              type: "error",
              payload: { code: "not_in_room", action: msg.type },
            });
            return;
          }
          const room = roomManager.getRoom(binding.roomCode);
          if (!room) {
            sendJson(ws, {
              type: "error",
              payload: { code: "room_not_found", action: msg.type },
            });
            return;
          }
          const res = room.startRound(binding.playerId);
          if (!res.ok) {
            sendJson(ws, {
              type: "error",
              payload: { code: res.error, action: msg.type },
            });
          }
          break;
        }

        case "preload.ready": {
          if (!binding.roomCode || !binding.playerId) {
            sendJson(ws, {
              type: "error",
              payload: { code: "not_in_room", action: msg.type },
            });
            return;
          }
          const room = roomManager.getRoom(binding.roomCode);
          if (!room) {
            sendJson(ws, {
              type: "error",
              payload: { code: "room_not_found", action: msg.type },
            });
            return;
          }
          const res = room.markPreloadReady(binding.playerId);
          if (!res.ok) {
            sendJson(ws, {
              type: "error",
              payload: { code: res.error, action: msg.type },
            });
          }
          break;
        }

        case "submission.send": {
          if (!binding.roomCode || !binding.playerId) {
            sendJson(ws, {
              type: "error",
              payload: { code: "not_in_room", action: msg.type },
            });
            return;
          }
          const room = roomManager.getRoom(binding.roomCode);
          if (!room) {
            sendJson(ws, {
              type: "error",
              payload: { code: "room_not_found", action: msg.type },
            });
            return;
          }
          const res = room.submitCanvas(
            binding.playerId,
            payload.submission_state ?? payload,
          );
          if (!res.ok) {
            sendJson(ws, {
              type: "error",
              payload: { code: res.error, action: msg.type },
            });
          }
          break;
        }

        case "vote.cast": {
          if (!binding.roomCode || !binding.playerId) {
            sendJson(ws, {
              type: "error",
              payload: { code: "not_in_room", action: msg.type },
            });
            return;
          }
          const room = roomManager.getRoom(binding.roomCode);
          if (!room) {
            sendJson(ws, {
              type: "error",
              payload: { code: "room_not_found", action: msg.type },
            });
            return;
          }
          const res = room.castVote(
            binding.playerId,
            String(payload.matchup_id ?? ""),
            payload.choice,
          );
          if (!res.ok) {
            sendJson(ws, {
              type: "error",
              payload: { code: res.error, action: msg.type },
            });
          }
          break;
        }

        case "room.rematch": {
          if (!binding.roomCode || !binding.playerId) {
            sendJson(ws, {
              type: "error",
              payload: { code: "not_in_room", action: msg.type },
            });
            return;
          }
          const room = roomManager.getRoom(binding.roomCode);
          if (!room) {
            sendJson(ws, {
              type: "error",
              payload: { code: "room_not_found", action: msg.type },
            });
            return;
          }
          const res = room.rematch(binding.playerId);
          if (!res.ok) {
            sendJson(ws, {
              type: "error",
              payload: { code: res.error, action: msg.type },
            });
          }
          break;
        }

        default: {
          sendJson(ws, {
            type: "error",
            payload: { code: `unknown_message_type:${msg.type}` },
          });
        }
      }
    });

    ws.on("close", () => {
      bindings.delete(ws);
      if (binding.roomCode && binding.playerId) {
        roomManager.handleDisconnect(binding.roomCode, binding.playerId);
      }
    });
  });

  const listenPort = options.port ?? Number(process.env.PORT ?? 8787);
  await new Promise<void>((resolve) => {
    httpServer.listen(listenPort, () => resolve());
  });
  const addr = httpServer.address();
  const actualPort =
    addr && typeof addr === "object" ? addr.port : listenPort;

  return {
    httpServer,
    wss,
    roomManager,
    port: actualPort,
    close: async () => {
      roomManager.destroy();
      for (const ws of wss.clients) {
        ws.terminate();
      }
      await new Promise<void>((resolve, reject) => {
        wss.close((err) => (err ? reject(err) : resolve()));
      });
      await new Promise<void>((resolve, reject) => {
        httpServer.close((err) => (err ? reject(err) : resolve()));
      });
    },
  };
}

const isMain =
  typeof process !== "undefined" &&
  process.argv[1] &&
  (import.meta.url === pathToFileURL(process.argv[1]).href ||
    process.argv[1].endsWith("index.ts") ||
    process.argv[1].endsWith("index.js"));

if (isMain) {
  const port = Number(process.env.PORT ?? 8787);
  createPartyServer({ port }).then((srv) => {
    console.log(`Chalkin Party Server listening on :${srv.port}`);
  });
}
