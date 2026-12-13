import { randomUUID } from "node:crypto";
import { PartyRoom, type PhaseDurationsConfig } from "./state_machine.js";
import type { PlayerRecord } from "./types.js";

const ROOM_CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ"; // 24 letters, excluding I and O
const MAX_PLAYERS_PER_ROOM = 8;

export interface RoomManagerOptions {
  reconnectGraceMs?: number;
  phaseDurations?: PhaseDurationsConfig;
  onBroadcastRoomState?: (room: PartyRoom) => void;
}

export class RoomManager {
  private readonly rooms = new Map<string, PartyRoom>();
  private readonly graceTimers = new Map<string, ReturnType<typeof setTimeout>>();
  private readonly reconnectGraceMs: number;
  private readonly phaseDurations?: PhaseDurationsConfig;
  private readonly onBroadcastRoomState?: (room: PartyRoom) => void;
  private joinSeq = 0;

  constructor(options: RoomManagerOptions = {}) {
    this.reconnectGraceMs = options.reconnectGraceMs ?? 30_000;
    this.phaseDurations = options.phaseDurations;
    this.onBroadcastRoomState = options.onBroadcastRoomState;
  }

  destroy(): void {
    for (const timer of this.graceTimers.values()) {
      clearTimeout(timer);
    }
    this.graceTimers.clear();
    for (const room of this.rooms.values()) {
      room.destroy();
    }
    this.rooms.clear();
  }

  getRoom(roomCode: string): PartyRoom | undefined {
    return this.rooms.get(roomCode.trim().toUpperCase());
  }

  getRoomCount(): number {
    return this.rooms.size;
  }

  private generateRoomCode(): string {
    for (let attempt = 0; attempt < 1000; attempt++) {
      let code = "";
      for (let i = 0; i < 4; i++) {
        code +=
          ROOM_CODE_ALPHABET[
            Math.floor(Math.random() * ROOM_CODE_ALPHABET.length)
          ];
      }
      if (!this.rooms.has(code)) {
        return code;
      }
    }
    throw new Error("failed_to_generate_unique_room_code");
  }

  createRoom(params: {
    playerId: string;
    displayName?: string;
    entitledPacks?: string[];
  }): { ok: true; room: PartyRoom; reconnectToken: string } | { ok: false; error: string } {
    const playerId = params.playerId.trim();
    if (!playerId) {
      return { ok: false, error: "missing_player_id" };
    }

    const roomCode = this.generateRoomCode();
    const room = new PartyRoom({
      roomCode,
      hostPlayerId: playerId,
      durations: this.phaseDurations,
      onStateChange: (r) => this.onBroadcastRoomState?.(r),
    });

    const reconnectToken = randomUUID();
    const hostRecord: PlayerRecord = {
      player_id: playerId,
      display_name: (params.displayName ?? "Host").trim() || "Host",
      reconnect_token: reconnectToken,
      connected: true,
      joined_at_ms: Date.now() * 1000 + ++this.joinSeq,
      entitled_packs: this.normalizeEntitledPacks(params.entitledPacks),
      preload_ready: false,
      submitted: false,
      submission_state: null,
      is_spectator: false,
      is_ghost: false,
    };

    room.players.set(playerId, hostRecord);
    this.rooms.set(roomCode, room);
    this.onBroadcastRoomState?.(room);
    return { ok: true, room, reconnectToken };
  }

  joinRoom(params: {
    roomCode: string;
    playerId: string;
    displayName?: string;
    entitledPacks?: string[];
    reconnectToken?: string;
  }):
    | { ok: true; room: PartyRoom; reconnected: boolean; reconnectToken: string }
    | { ok: false; error: string } {
    const code = params.roomCode.trim().toUpperCase();
    const playerId = params.playerId.trim();
    if (!code || !playerId) {
      return { ok: false, error: "missing_room_code_or_player_id" };
    }

    const room = this.rooms.get(code);
    if (!room) {
      return { ok: false, error: "room_not_found" };
    }

    const existing = room.players.get(playerId);
    if (existing) {
      if (
        existing.connected &&
        (!params.reconnectToken || params.reconnectToken !== existing.reconnect_token)
      ) {
        return { ok: false, error: "player_already_connected" };
      }
      this.clearGraceTimer(code, playerId);
      existing.connected = true;
      if (params.displayName && params.displayName.trim().length > 0) {
        existing.display_name = params.displayName.trim();
      }
      if (params.entitledPacks) {
        existing.entitled_packs = this.normalizeEntitledPacks(params.entitledPacks);
      }
      this.onBroadcastRoomState?.(room);
      return {
        ok: true,
        room,
        reconnected: true,
        reconnectToken: existing.reconnect_token,
      };
    }

    if (room.phase !== "LOBBY") {
      return { ok: false, error: "room_already_in_progress" };
    }
    if (room.players.size >= MAX_PLAYERS_PER_ROOM) {
      return { ok: false, error: "room_full" };
    }

    const reconnectToken = randomUUID();
    const player: PlayerRecord = {
      player_id: playerId,
      display_name: (params.displayName ?? "Botanist").trim() || "Botanist",
      reconnect_token: reconnectToken,
      connected: true,
      joined_at_ms: Date.now() * 1000 + ++this.joinSeq,
      entitled_packs: this.normalizeEntitledPacks(params.entitledPacks),
      preload_ready: false,
      submitted: false,
      submission_state: null,
      is_spectator: false,
      is_ghost: false,
    };

    room.players.set(playerId, player);
    this.onBroadcastRoomState?.(room);
    return { ok: true, room, reconnected: false, reconnectToken };
  }

  handleDisconnect(roomCode: string, playerId: string): void {
    const code = roomCode.trim().toUpperCase();
    const room = this.rooms.get(code);
    if (!room) {
      return;
    }
    const player = room.players.get(playerId);
    if (!player) {
      return;
    }

    player.connected = false;
    room.recheckPhaseProgress();

    const key = this.graceKey(code, playerId);
    if (this.graceTimers.has(key)) {
      clearTimeout(this.graceTimers.get(key)!);
    }

    const timer = setTimeout(() => {
      this.graceTimers.delete(key);
      this.expireDisconnectedPlayer(code, playerId);
    }, this.reconnectGraceMs);

    this.graceTimers.set(key, timer);
  }

  private expireDisconnectedPlayer(roomCode: string, playerId: string): void {
    const room = this.rooms.get(roomCode);
    if (!room) {
      return;
    }
    const player = room.players.get(playerId);
    if (!player || player.connected) {
      return;
    }

    room.players.delete(playerId);

    const connectedHumans = room
      .getConnectedHumanPlayers()
      .sort((a, b) => a.joined_at_ms - b.joined_at_ms);

    if (connectedHumans.length === 0) {
      this.clearRoomGraceTimers(roomCode);
      room.destroy();
      this.rooms.delete(roomCode);
      return;
    }

    if (room.hostPlayerId === playerId) {
      const newHost = connectedHumans[0];
      room.hostPlayerId = newHost.player_id;
      if (
        room.phase === "LOBBY" &&
        room.packId !== "starter_conservatory" &&
        !newHost.entitled_packs.includes(room.packId)
      ) {
        room.packId = "starter_conservatory";
        room.canvasId = "demo_conservatory_60";
        room.regionCount = 60;
      }
    }

    this.onBroadcastRoomState?.(room);
  }

  private clearRoomGraceTimers(roomCode: string): void {
    const prefix = `${roomCode}:`;
    for (const [key, timer] of this.graceTimers.entries()) {
      if (key.startsWith(prefix)) {
        clearTimeout(timer);
        this.graceTimers.delete(key);
      }
    }
  }

  private clearGraceTimer(roomCode: string, playerId: string): void {
    const key = this.graceKey(roomCode, playerId);
    const existing = this.graceTimers.get(key);
    if (existing) {
      clearTimeout(existing);
      this.graceTimers.delete(key);
    }
  }

  private graceKey(roomCode: string, playerId: string): string {
    return `${roomCode}:${playerId}`;
  }

  private normalizeEntitledPacks(packs?: string[]): string[] {
    const set = new Set<string>(["starter_conservatory"]);
    if (Array.isArray(packs)) {
      for (const p of packs) {
        if (typeof p === "string" && p.trim().length > 0) {
          set.add(p.trim());
        }
      }
    }
    return Array.from(set);
  }
}
