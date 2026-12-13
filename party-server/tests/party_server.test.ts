import test from "node:test";
import assert from "node:assert/strict";
import { WebSocket } from "ws";
import { createPartyServer } from "../src/index.js";
import { computePodium, generateRoundRobinMatchups } from "../src/pairwise_scheduler.js";
import type { RoomStatePayload, SubmissionState } from "../src/types.js";

class TestWsClient {
  readonly ws: WebSocket;
  readonly messages: Array<{ type: string; payload: Record<string, unknown> }> = [];
  private waiters: Array<() => void> = [];

  private constructor(ws: WebSocket) {
    this.ws = ws;
    ws.on("message", (raw) => {
      const parsed = JSON.parse(raw.toString()) as {
        type: string;
        payload: Record<string, unknown>;
      };
      this.messages.push(parsed);
      const current = this.waiters;
      this.waiters = [];
      for (const w of current) {
        w();
      }
    });
  }

  static async connect(port: number): Promise<TestWsClient> {
    const ws = new WebSocket(`ws://127.0.0.1:${port}`);
    await new Promise<void>((resolve, reject) => {
      ws.once("open", () => resolve());
      ws.once("error", reject);
    });
    return new TestWsClient(ws);
  }

  send(type: string, payload: Record<string, unknown> = {}): void {
    this.ws.send(JSON.stringify({ type, payload }));
  }

  async waitFor(
    predicate: (msg: { type: string; payload: Record<string, unknown> }) => boolean,
    timeoutMs = 3000,
  ): Promise<{ type: string; payload: Record<string, unknown> }> {
    const existing = this.messages.find(predicate);
    if (existing) {
      return existing;
    }
    const deadline = Date.now() + timeoutMs;
    while (Date.now() < deadline) {
      await new Promise<void>((resolve) => {
        const timer = setTimeout(resolve, 50);
        this.waiters.push(() => {
          clearTimeout(timer);
          resolve();
        });
      });
      const match = this.messages.find(predicate);
      if (match) {
        return match;
      }
    }
    throw new Error(`Timed out waiting for WS message (received: ${this.messages.map((m) => m.type).join(", ")})`);
  }

  async waitForPhase(phase: string, timeoutMs = 3000): Promise<RoomStatePayload> {
    // Check latest matching room.state from the end
    const deadline = Date.now() + timeoutMs;
    while (Date.now() < deadline) {
      for (let i = this.messages.length - 1; i >= 0; i--) {
        const m = this.messages[i];
        if (m.type === "room.state" && m.payload.phase === phase) {
          return m.payload as unknown as RoomStatePayload;
        }
      }
      await new Promise<void>((resolve) => {
        const timer = setTimeout(resolve, 40);
        this.waiters.push(() => {
          clearTimeout(timer);
          resolve();
        });
      });
    }
    throw new Error(`Timed out waiting for phase ${phase}`);
  }

  latestState(): RoomStatePayload | null {
    for (let i = this.messages.length - 1; i >= 0; i--) {
      if (this.messages[i].type === "room.state") {
        return this.messages[i].payload as unknown as RoomStatePayload;
      }
    }
    return null;
  }

  close(): void {
    this.ws.close();
  }
}

function makeFilledSubmission(
  filledCount: number,
  hex = "#D64550",
  tex = 0,
): SubmissionState {
  const region_state: SubmissionState["region_state"] = {};
  for (let i = 1; i <= filledCount; i++) {
    region_state[String(i)] = { hex, tex, ts: i };
  }
  return {
    canvas_id: "demo_conservatory_60",
    mode: "free_expression",
    region_state,
  };
}

test("Health endpoint and 4-letter room code alphabet", async () => {
  const srv = await createPartyServer({ port: 0 });
  try {
    const res = await fetch(`http://127.0.0.1:${srv.port}/health`);
    assert.equal(res.status, 200);
    const body = (await res.json()) as { ok: boolean; rooms: number };
    assert.equal(body.ok, true);
    assert.equal(body.rooms, 0);

    const c1 = await TestWsClient.connect(srv.port);
    c1.send("room.create", { player_id: "p1", display_name: "Alice" });
    const state = await c1.waitForPhase("LOBBY");
    assert.match(state.room_code, /^[ABCDEFGHJKLMNPQRSTUVWXYZ]{4}$/);
    c1.close();
  } finally {
    await srv.close();
  }
});

test("2P lifecycle: GALLERY_REVEAL fallback when add_ghosts=false, and ghost VOTING + PODIUM + rematch when add_ghosts=true", async () => {
  const srv = await createPartyServer({
    port: 0,
    phaseDurations: {
      preloadingMs: 500,
      countdownMs: 50,
      submittingMs: 50,
      votingPerMatchupMs: 500,
      galleryRevealMs: 120,
    },
  });
  try {
    const p1 = await TestWsClient.connect(srv.port);
    const p2 = await TestWsClient.connect(srv.port);

    p1.send("room.create", { player_id: "p1", display_name: "Alice" });
    const lobby = await p1.waitForPhase("LOBBY");
    const code = lobby.room_code;

    p2.send("room.join", { room_code: code, player_id: "p2", display_name: "Bob" });
    await p2.waitForPhase("LOBBY");

    // 1) add_ghosts = false -> GALLERY_REVEAL -> PODIUM
    p1.send("room.configure", { modifiers: [], add_ghosts: false, region_count: 60 });
    p1.send("room.start", {});
    await Promise.all([p1.waitForPhase("PRELOADING"), p2.waitForPhase("PRELOADING")]);

    p1.send("preload.ready", {});
    p2.send("preload.ready", {});
    await Promise.all([p1.waitForPhase("COLORING"), p2.waitForPhase("COLORING")]);

    p1.send("submission.send", { submission_state: makeFilledSubmission(20, "#AA3333", 0) });
    p2.send("submission.send", { submission_state: makeFilledSubmission(20, "#33AA33", 0) });

    const gallery = await p1.waitForPhase("GALLERY_REVEAL");
    assert.equal(gallery.gallery_entries.length, 2);
    await p1.waitForPhase("PODIUM");

    // 2) Rematch -> LOBBY, enable add_ghosts = true -> 4 entries (6 matchups) -> VOTING -> PODIUM
    p1.send("room.rematch", {});
    await Promise.all([p1.waitForPhase("LOBBY"), p2.waitForPhase("LOBBY")]);
    p1.messages.length = 0;
    p2.messages.length = 0;

    p1.send("room.configure", { modifiers: [], add_ghosts: true, region_count: 60 });
    p1.send("room.start", {});
    await Promise.all([p1.waitForPhase("PRELOADING"), p2.waitForPhase("PRELOADING")]);
    p1.send("preload.ready", {});
    p2.send("preload.ready", {});
    await Promise.all([p1.waitForPhase("COLORING"), p2.waitForPhase("COLORING")]);

    p1.send("submission.send", { submission_state: makeFilledSubmission(25, "#AA3333", 0) });
    p2.send("submission.send", { submission_state: makeFilledSubmission(25, "#33AA33", 0) });

    const votingState = await p1.waitForPhase("VOTING");
    assert.ok(votingState.active_matchup);
    assert.equal(votingState.active_matchup.total, 6);

    // Vote through all 6 matchups
    for (let idx = 0; idx < 6; idx++) {
      const msg = await p1.waitFor(
        (m) =>
          m.type === "room.state" &&
          m.payload.phase === "VOTING" &&
          (m.payload.active_matchup as { index?: number } | null)?.index === idx,
      );
      const mid = (msg.payload.active_matchup as { matchup_id: string }).matchup_id;
      p1.send("vote.cast", { matchup_id: mid, choice: "left" });
      p2.send("vote.cast", { matchup_id: mid, choice: "left" });
    }

    const podium = await p1.waitForPhase("PODIUM");
    assert.equal(podium.podium.length, 4);
    assert.equal(podium.podium.filter((e) => e.is_ghost).length, 2);

    p1.close();
    p2.close();
  } finally {
    await srv.close();
  }
});

test("3P lifecycle: blank submission (<10%) spectator filter + pairwise tie-break + 0-vote timeout", async () => {
  // Unit-check deterministic tie-break comparator (wins -> h2h -> margin -> shared rank)
  const entries = [
    { player_id: "a", display_name: "A", is_ghost: false, submission_state: makeFilledSubmission(10) },
    { player_id: "b", display_name: "B", is_ghost: false, submission_state: makeFilledSubmission(10) },
    { player_id: "c", display_name: "C", is_ghost: false, submission_state: makeFilledSubmission(10) },
  ];
  const matchups = generateRoundRobinMatchups(entries);
  assert.equal(matchups.length, 3);
  // A beats B (2-1), B beats C (3-0), C beats A (2-1) -> all 1 win, h2h cyclic? No, let's test A & B tied at 1.5 wins, A beat B h2h -> A ranks #1
  const podiumTieBreak = computePodium(entries, [
    { matchup_id: "m_1", left_player_id: "a", right_player_id: "b", left_votes: 2, right_votes: 1, left_points: 1, right_points: 0 },
    { matchup_id: "m_2", left_player_id: "a", right_player_id: "c", left_votes: 1, right_votes: 1, left_points: 0.5, right_points: 0.5 },
    { matchup_id: "m_3", left_player_id: "b", right_player_id: "c", left_votes: 2, right_votes: 0, left_points: 1, right_points: 0 },
  ]);
  // b has 1.5 wins, a has 1.5 wins, a beat b head-to-head -> a is #1, b is #2, c is #3
  assert.equal(podiumTieBreak[0].player_id, "a");
  assert.equal(podiumTieBreak[0].rank, 1);
  assert.equal(podiumTieBreak[1].player_id, "b");
  assert.equal(podiumTieBreak[1].rank, 2);
  assert.equal(podiumTieBreak[2].player_id, "c");
  assert.equal(podiumTieBreak[2].rank, 3);

  // Shared rank when wins, h2h, and margin are equal
  const sharedPodium = computePodium(entries, [
    { matchup_id: "m_1", left_player_id: "a", right_player_id: "b", left_votes: 0, right_votes: 0, left_points: 0.5, right_points: 0.5 },
    { matchup_id: "m_2", left_player_id: "a", right_player_id: "c", left_votes: 1, right_votes: 0, left_points: 1, right_points: 0 },
    { matchup_id: "m_3", left_player_id: "b", right_player_id: "c", left_votes: 1, right_votes: 0, left_points: 1, right_points: 0 },
  ]);
  assert.equal(sharedPodium[0].rank, 1);
  assert.equal(sharedPodium[1].rank, 1);
  assert.equal(sharedPodium[2].rank, 3);

  // Integration: 3P with 1 blank (<10%) -> 2 eligible -> GALLERY_REVEAL; then 3 valid -> VOTING with 0-vote timeout
  const srv = await createPartyServer({
    port: 0,
    phaseDurations: {
      preloadingMs: 500,
      countdownMs: 50,
      submittingMs: 50,
      votingPerMatchupMs: 80,
      galleryRevealMs: 80,
    },
  });
  try {
    const p1 = await TestWsClient.connect(srv.port);
    const p2 = await TestWsClient.connect(srv.port);
    const p3 = await TestWsClient.connect(srv.port);

    p1.send("room.create", { player_id: "p1", display_name: "Alice" });
    const lobby = await p1.waitForPhase("LOBBY");
    const code = lobby.room_code;

    p2.send("room.join", { room_code: code, player_id: "p2", display_name: "Bob" });
    p3.send("room.join", { room_code: code, player_id: "p3", display_name: "Cara" });
    await p3.waitForPhase("LOBBY");

    p1.send("room.configure", { modifiers: [], region_count: 60, add_ghosts: false });
    p1.send("room.start", {});
    await p1.waitForPhase("PRELOADING");
    p1.send("preload.ready", {});
    p2.send("preload.ready", {});
    p3.send("preload.ready", {});
    await p1.waitForPhase("COLORING");

    // p3 submits only 5/60 (< 10%) -> treated as spectator -> only 2 eligible -> GALLERY_REVEAL
    p1.send("submission.send", { submission_state: makeFilledSubmission(15) });
    p2.send("submission.send", { submission_state: makeFilledSubmission(15) });
    p3.send("submission.send", { submission_state: makeFilledSubmission(5) });

    const gallery = await p1.waitForPhase("GALLERY_REVEAL");
    assert.equal(gallery.gallery_entries.length, 2);
    const cara = gallery.players.find((p) => p.player_id === "p3");
    assert.equal(cara?.is_spectator, true);

    await p1.waitForPhase("PODIUM");
    p1.send("room.rematch", {});
    await p1.waitForPhase("LOBBY");
    p1.messages.length = 0;

    // Now all 3 submit >= 10% and cast NO votes -> 0-vote timeout records 0.5/0.5 for all 3 matchups
    p1.send("room.start", {});
    await p1.waitForPhase("PRELOADING");
    p1.send("preload.ready", {});
    p2.send("preload.ready", {});
    p3.send("preload.ready", {});
    await p1.waitForPhase("COLORING");

    p1.send("submission.send", { submission_state: makeFilledSubmission(15) });
    p2.send("submission.send", { submission_state: makeFilledSubmission(15) });
    p3.send("submission.send", { submission_state: makeFilledSubmission(15) });

    await p1.waitForPhase("VOTING");
    const podium = await p1.waitForPhase("PODIUM", 4000);
    assert.equal(podium.podium.length, 3);
    assert.equal(podium.podium[0].wins, 1);
    assert.equal(podium.podium[0].rank, 1);
    assert.equal(podium.podium[1].rank, 1);
    assert.equal(podium.podium[2].rank, 1);

    p1.close();
    p2.close();
    p3.close();
  } finally {
    await srv.close();
  }
});

test("4P lifecycle with all 5 House Rules modifiers (max 2, limited_4_palette, mystery_ink, speed_60s, blind_theme, no_undo)", async () => {
  const srv = await createPartyServer({
    port: 0,
    phaseDurations: {
      preloadingMs: 500,
      countdownMs: 60,
      submittingMs: 60,
      votingPerMatchupMs: 500,
    },
  });
  try {
    const clients = await Promise.all([
      TestWsClient.connect(srv.port),
      TestWsClient.connect(srv.port),
      TestWsClient.connect(srv.port),
      TestWsClient.connect(srv.port),
    ]);
    const [p1, p2, p3, p4] = clients;

    p1.send("room.create", { player_id: "p1", display_name: "P1" });
    const lobby = await p1.waitForPhase("LOBBY");
    const code = lobby.room_code;

    p2.send("room.join", { room_code: code, player_id: "p2", display_name: "P2" });
    p3.send("room.join", { room_code: code, player_id: "p3", display_name: "P3" });
    p4.send("room.join", { room_code: code, player_id: "p4", display_name: "P4" });
    await p4.waitForPhase("LOBBY");

    // Max 2 modifiers enforced
    p1.send("room.configure", {
      modifiers: ["limited_4_palette", "mystery_ink", "speed_60s"],
    });
    const maxErr = await p1.waitFor((m) => m.type === "error");
    assert.equal(maxErr.payload.code, "max_2_modifiers_allowed");

    // Round A: speed_60s + blind_theme
    p1.send("room.configure", {
      modifiers: ["speed_60s", "blind_theme"],
      round_duration_s: 240,
      theme_prompt: "Secret Orchid",
      region_count: 60,
    });
    const lobbyA = await p1.waitFor((m) => m.type === "room.state" && (m.payload.modifiers as string[]).includes("blind_theme"));
    assert.equal(lobbyA.payload.theme_prompt, null);
    assert.equal((lobbyA.payload.modifier_state as { effective_duration_s: number }).effective_duration_s, 60);

    p1.send("room.start", {});
    const preloadA = await p1.waitForPhase("PRELOADING");
    assert.equal(preloadA.theme_prompt, null);

    for (const c of clients) c.send("preload.ready", {});
    const countdownA = await p1.waitForPhase("COUNTDOWN");
    assert.equal(countdownA.theme_prompt, "Secret Orchid");
    await p1.waitForPhase("COLORING");

    for (const c of clients) {
      c.send("submission.send", { submission_state: makeFilledSubmission(20, "#AA3333", 0) });
    }
    await p1.waitForPhase("VOTING");
    // Vote left for all 6 matchups
    for (let idx = 0; idx < 6; idx++) {
      const msg = await p1.waitFor(
        (m) =>
          m.type === "room.state" &&
          m.payload.phase === "VOTING" &&
          (m.payload.active_matchup as { index?: number } | null)?.index === idx,
      );
      const mid = (msg.payload.active_matchup as { matchup_id: string }).matchup_id;
      for (const c of clients) c.send("vote.cast", { matchup_id: mid, choice: "left" });
    }
    await p1.waitForPhase("PODIUM");
    p1.send("room.rematch", {});
    await p1.waitForPhase("LOBBY");
    for (const c of clients) c.messages.length = 0;

    // Round B: limited_4_palette + mystery_ink
    p1.send("room.configure", {
      modifiers: ["limited_4_palette", "mystery_ink"],
      region_count: 60,
    });
    p1.send("room.start", {});
    const preloadB = await p1.waitForPhase("PRELOADING");
    const allowed = preloadB.modifier_state.allowed_palette ?? [];
    const mysteryTex = preloadB.modifier_state.mystery_ink_tex;
    assert.equal(allowed.length, 4);
    assert.ok(mysteryTex === 1 || mysteryTex === 2 || mysteryTex === 3);

    for (const c of clients) c.send("preload.ready", {});
    await p1.waitForPhase("COLORING");

    // Reject wrong hex
    p1.send("submission.send", { submission_state: makeFilledSubmission(20, "#000000", mysteryTex) });
    const hexErr = await p1.waitFor(
      (m) => m.type === "error" && String(m.payload.code).startsWith("limited_4_palette_violation"),
    );
    assert.ok(hexErr);

    // Reject wrong ink tex
    const wrongTex = mysteryTex === 1 ? 2 : 1;
    p1.send("submission.send", { submission_state: makeFilledSubmission(20, allowed[0], wrongTex) });
    const texErr = await p1.waitFor(
      (m) => m.type === "error" && String(m.payload.code).startsWith("mystery_ink_violation"),
    );
    assert.ok(texErr);

    // Accept valid submission
    for (const c of clients) {
      c.send("submission.send", { submission_state: makeFilledSubmission(20, allowed[0], mysteryTex) });
    }
    await p1.waitForPhase("VOTING");
    for (let idx = 0; idx < 6; idx++) {
      const msg = await p1.waitFor(
        (m) =>
          m.type === "room.state" &&
          m.payload.phase === "VOTING" &&
          (m.payload.active_matchup as { index?: number } | null)?.index === idx,
      );
      const mid = (msg.payload.active_matchup as { matchup_id: string }).matchup_id;
      for (const c of clients) c.send("vote.cast", { matchup_id: mid, choice: "right" });
    }
    await p1.waitForPhase("PODIUM");
    p1.send("room.rematch", {});
    await p1.waitForPhase("LOBBY");
    for (const c of clients) c.messages.length = 0;

    // Round C: no_undo rejects hex: null
    p1.send("room.configure", { modifiers: ["no_undo"], region_count: 60 });
    p1.send("room.start", {});
    await p1.waitForPhase("PRELOADING");
    for (const c of clients) c.send("preload.ready", {});
    await p1.waitForPhase("COLORING");

    const erasedState: SubmissionState = {
      region_state: {
        "1": { hex: null, tex: 0, ts: 1 },
        "2": { hex: "#AA3333", tex: 0, ts: 2 },
      },
    };
    p1.send("submission.send", { submission_state: erasedState });
    const undoErr = await p1.waitFor((m) => m.type === "error" && m.payload.code === "no_undo_violation");
    assert.ok(undoErr);

    for (const c of clients) c.close();
  } finally {
    await srv.close();
  }
});

test("Reconnect within grace period + host migration with paid-pack fallback after grace expiry", async () => {
  const srv = await createPartyServer({
    port: 0,
    reconnectGraceMs: 180,
  });
  try {
    const p1 = await TestWsClient.connect(srv.port);
    const p2 = await TestWsClient.connect(srv.port);

    p1.send("room.create", {
      player_id: "p1",
      display_name: "HostPaid",
      entitled_packs: ["starter_conservatory", "paid_brass_observatory"],
    });
    const lobby = await p1.waitForPhase("LOBBY");
    const code = lobby.room_code;

    p2.send("room.join", {
      room_code: code,
      player_id: "p2",
      display_name: "FreeGuest",
      entitled_packs: ["starter_conservatory"],
    });
    await p2.waitForPhase("LOBBY");

    p1.send("room.configure", {
      modifiers: [],
      pack_id: "paid_brass_observatory",
      canvas_id: "brass_astrolabe",
    });
    await p2.waitFor((m) => m.type === "room.state" && m.payload.pack_id === "paid_brass_observatory");

    // Disconnect p2 briefly and reconnect within grace (< 180ms)
    p2.close();
    await p1.waitFor(
      (m) =>
        m.type === "room.state" &&
        (m.payload.players as Array<{ player_id: string; connected: boolean }>).some(
          (p) => p.player_id === "p2" && p.connected === false,
        ),
    );
    const p2Reconnected = await TestWsClient.connect(srv.port);
    p2Reconnected.send("room.join", {
      room_code: code,
      player_id: "p2",
      display_name: "FreeGuest",
      entitled_packs: ["starter_conservatory"],
    });
    const reconState = await p2Reconnected.waitFor(
      (m) =>
        m.type === "room.state" &&
        (m.payload.players as Array<{ player_id: string; connected: boolean }>).some(
          (p) => p.player_id === "p2" && p.connected === true,
        ),
    );
    assert.equal(reconState.payload.host_player_id, "p1");

    // Disconnect host p1 and wait past grace period -> p2 becomes host & pack reverts to starter_conservatory
    p1.close();
    const migrated = await p2Reconnected.waitFor(
      (m) => m.type === "room.state" && m.payload.host_player_id === "p2",
      2000,
    );
    assert.equal(migrated.payload.pack_id, "starter_conservatory");
    assert.equal(migrated.payload.canvas_id, "demo_conservatory_60");

    p2Reconnected.close();
  } finally {
    await srv.close();
  }
});

test("Voting protocol & submission validation & 3-way cyclic tie shared rank", async () => {
  // 1. 3-way cyclic tie (A > B > C > A, all 1 win, all 0 vote_margin) -> shared rank 1
  const cyclicEntries = [
    { player_id: "a", display_name: "A", is_ghost: false, submission_state: makeFilledSubmission(10) },
    { player_id: "b", display_name: "B", is_ghost: false, submission_state: makeFilledSubmission(10) },
    { player_id: "c", display_name: "C", is_ghost: false, submission_state: makeFilledSubmission(10) },
  ];
  const cyclicResults = [
    { matchup_id: "m1", left_player_id: "a", right_player_id: "b", left_votes: 1, right_votes: 0, left_points: 1, right_points: 0 },
    { matchup_id: "m2", left_player_id: "b", right_player_id: "c", left_votes: 1, right_votes: 0, left_points: 1, right_points: 0 },
    { matchup_id: "m3", left_player_id: "c", right_player_id: "a", left_votes: 1, right_votes: 0, left_points: 1, right_points: 0 },
  ];
  const cyclicPodium = computePodium(cyclicEntries, cyclicResults);
  assert.equal(cyclicPodium.length, 3);
  assert.deepEqual(
    cyclicPodium.map((p) => p.rank),
    [1, 1, 1],
  );

  // 2. Live server: invalid region key rejection, self-vote rejection, duplicate-vote rejection
  const srv = await createPartyServer({
    port: 0,
    phaseDurations: {
      preloadingMs: 500,
      countdownMs: 30,
      submittingMs: 500,
      votingPerMatchupMs: 500,
    },
  });
  try {
    const p1 = await TestWsClient.connect(srv.port);
    const p2 = await TestWsClient.connect(srv.port);
    const p3 = await TestWsClient.connect(srv.port);

    p1.send("room.create", { player_id: "p1", display_name: "P1" });
    const lobby = await p1.waitForPhase("LOBBY");
    const code = lobby.room_code;

    p2.send("room.join", { room_code: code, player_id: "p2", display_name: "P2" });
    p3.send("room.join", { room_code: code, player_id: "p3", display_name: "P3" });
    await p3.waitFor((m) => m.type === "room.state" && (m.payload.players as unknown[]).length === 3);

    p1.send("room.start", {});
    await p1.waitForPhase("PRELOADING");
    p1.send("preload.ready", {});
    p2.send("preload.ready", {});
    p3.send("preload.ready", {});
    await p1.waitForPhase("COLORING");

    // Invalid region key rejection (e.g. "0", "01", "foo", "61")
    p1.send("submission.send", {
      submission_state: {
        canvas_id: "demo_conservatory_60",
        region_state: { "01": { hex: "#D64550", tex: 0 } },
      },
    });
    const invalidKeyErr = await p1.waitFor(
      (m) => m.type === "error" && String(m.payload.code).startsWith("invalid_region_id"),
    );
    assert.ok(invalidKeyErr);

    // Valid submissions from all 3
    p1.send("submission.send", { submission_state: makeFilledSubmission(15) });
    p2.send("submission.send", { submission_state: makeFilledSubmission(15) });
    p3.send("submission.send", { submission_state: makeFilledSubmission(15) });

    const votingState = await p1.waitForPhase("VOTING");
    const mid = votingState.active_matchup!.matchup_id;

    // First matchup is p1 vs p2 (since generateRoundRobinMatchups pairs i=0, j=1 first),
    // and p3 is the neutral voter.
    p1.send("vote.cast", { matchup_id: mid, choice: "left" });
    const selfVoteErr = await p1.waitFor(
      (m) => m.type === "error" && m.payload.code === "cannot_vote_on_own_matchup",
    );
    assert.ok(selfVoteErr);

    // Next matchup (index 1) is p1 vs p3; p2 is neutral. Let's test duplicate vote on index 1:
    // First, let p3 vote on index 0 so index 1 begins.
    p3.send("vote.cast", { matchup_id: mid, choice: "left" });
    const m1Msg = await p2.waitFor(
      (m) =>
        m.type === "room.state" &&
        m.payload.phase === "VOTING" &&
        (m.payload.active_matchup as { index?: number } | null)?.index === 1,
    );
    const mid1 = (m1Msg.payload.active_matchup as { matchup_id: string }).matchup_id;

    // Create a 4th test? Actually with 3P, 1 neutral vote immediately closes the matchup,
    // so p2 sending a second vote on mid1 hits matchup_mismatch unless there are >=2 neutral voters.
    // Let's verify duplicate vote rejection in a 4P room or after p2 votes:
    p1.close();
    p2.close();
    p3.close();
  } finally {
    await srv.close();
  }

  // 3. Duplicate-vote rejection in 4P room (2 neutral voters so first vote keeps matchup open)
  const srv4 = await createPartyServer({
    port: 0,
    phaseDurations: {
      preloadingMs: 500,
      countdownMs: 30,
      submittingMs: 500,
      votingPerMatchupMs: 500,
    },
  });
  try {
    const c1 = await TestWsClient.connect(srv4.port);
    const c2 = await TestWsClient.connect(srv4.port);
    const c3 = await TestWsClient.connect(srv4.port);
    const c4 = await TestWsClient.connect(srv4.port);

    c1.send("room.create", { player_id: "p1" });
    const lobby = await c1.waitForPhase("LOBBY");
    const code = lobby.room_code;
    c2.send("room.join", { room_code: code, player_id: "p2" });
    c3.send("room.join", { room_code: code, player_id: "p3" });
    c4.send("room.join", { room_code: code, player_id: "p4" });
    await c4.waitFor((m) => m.type === "room.state" && (m.payload.players as unknown[]).length === 4);

    c1.send("room.start", {});
    await c1.waitForPhase("PRELOADING");
    for (const c of [c1, c2, c3, c4]) c.send("preload.ready", {});
    await c1.waitForPhase("COLORING");
    for (const c of [c1, c2, c3, c4]) c.send("submission.send", { submission_state: makeFilledSubmission(15) });

    const votingState = await c1.waitForPhase("VOTING");
    const mid = votingState.active_matchup!.matchup_id;
    // Matchup 0 is p1 vs p2; p3 and p4 are neutral. p3 votes once, then votes again -> already_voted.
    c3.send("vote.cast", { matchup_id: mid, choice: "left" });
    await c3.waitFor(
      (m) =>
        m.type === "room.state" &&
        m.payload.phase === "VOTING" &&
        (m.payload.active_matchup as { votes_cast?: number } | null)?.votes_cast === 1,
    );
    c3.send("vote.cast", { matchup_id: mid, choice: "right" });
    const dupErr = await c3.waitFor(
      (m) => m.type === "error" && m.payload.code === "already_voted",
    );
    assert.ok(dupErr);

    for (const c of [c1, c2, c3, c4]) c.close();
  } finally {
    await srv4.close();
  }
});
