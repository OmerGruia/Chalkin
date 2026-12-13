import {
  computePodium,
  generateRoundRobinMatchups,
  tallyMatchup,
  type EligibleEntry,
} from "./pairwise_scheduler.js";
import {
  VALID_DURATIONS_S,
  VALID_MODIFIERS,
  type GalleryEntry,
  type Matchup,
  type MatchupResult,
  type ModifierName,
  type ModifierState,
  type Phase,
  type PlayerRecord,
  type PodiumEntry,
  type PublicMatchupView,
  type PublicPlayerView,
  type RoomStatePayload,
  type SubmissionState,
} from "./types.js";

export interface PhaseDurationsConfig {
  preloadingMs?: number;
  countdownMs?: number;
  submittingMs?: number;
  votingPerMatchupMs?: number;
  galleryRevealMs?: number;
  coloringMsOverride?: number;
}

const CONTRASTING_PALETTE_SETS: readonly string[][] = [
  ["#D64550", "#2B5B84", "#E9B44C", "#3A7D44"],
  ["#8B4513", "#2E86AB", "#F26419", "#5C8001"],
  ["#6A4C93", "#FFCA3A", "#1982C4", "#8AC926"],
  ["#9B2226", "#005F73", "#EE9B00", "#0A9396"],
];

const DEFAULT_THEME_PROMPTS: readonly string[] = [
  "Sunlit Conservatory",
  "Midnight Terrarium",
  "Coastal Lanterns",
  "Autumn Herbarium",
  "Brass Observatory",
];

export class PartyRoom {
  readonly roomCode: string;
  hostPlayerId: string;
  phase: Phase = "LOBBY";
  phaseEndsAtMs: number | null = null;

  packId = "starter_conservatory";
  canvasId = "demo_conservatory_60";
  regionCount = 60;
  roundDurationS = 120;
  themePrompt: string;
  modifiers: ModifierName[] = [];
  modifierState: ModifierState = {};
  addGhosts = false;

  readonly players = new Map<string, PlayerRecord>();
  matchups: Matchup[] = [];
  activeMatchupIndex = -1;
  matchupResults: MatchupResult[] = [];
  galleryEntries: GalleryEntry[] = [];
  podium: PodiumEntry[] = [];

  private phaseTimer: ReturnType<typeof setTimeout> | null = null;
  private readonly durations: Required<Omit<PhaseDurationsConfig, "coloringMsOverride">> & {
    coloringMsOverride?: number;
  };
  private readonly onStateChange: (room: PartyRoom) => void;
  private readonly nowFn: () => number;

  constructor(options: {
    roomCode: string;
    hostPlayerId: string;
    durations?: PhaseDurationsConfig;
    onStateChange: (room: PartyRoom) => void;
    nowFn?: () => number;
  }) {
    this.roomCode = options.roomCode;
    this.hostPlayerId = options.hostPlayerId;
    this.onStateChange = options.onStateChange;
    this.nowFn = options.nowFn ?? (() => Date.now());
    this.themePrompt =
      DEFAULT_THEME_PROMPTS[
        Math.floor(Math.random() * DEFAULT_THEME_PROMPTS.length)
      ];
    this.durations = {
      preloadingMs: options.durations?.preloadingMs ?? 15_000,
      countdownMs: options.durations?.countdownMs ?? 3_000,
      submittingMs: options.durations?.submittingMs ?? 3_000,
      votingPerMatchupMs: options.durations?.votingPerMatchupMs ?? 10_000,
      galleryRevealMs: options.durations?.galleryRevealMs ?? 8_000,
      coloringMsOverride: options.durations?.coloringMsOverride,
    };
  }

  destroy(): void {
    this.clearPhaseTimer();
  }

  private clearPhaseTimer(): void {
    if (this.phaseTimer !== null) {
      clearTimeout(this.phaseTimer);
      this.phaseTimer = null;
    }
  }

  private schedulePhaseTimeout(ms: number, fn: () => void): void {
    this.clearPhaseTimer();
    const clamped = Math.max(10, ms);
    this.phaseEndsAtMs = this.nowFn() + clamped;
    this.phaseTimer = setTimeout(() => {
      this.phaseTimer = null;
      fn();
    }, clamped);
  }

  configure(
    actorPlayerId: string,
    payload: Record<string, unknown>,
  ): { ok: true } | { ok: false; error: string } {
    if (actorPlayerId !== this.hostPlayerId) {
      return { ok: false, error: "only_host_can_configure" };
    }
    if (this.phase !== "LOBBY") {
      return { ok: false, error: "configure_only_allowed_in_lobby" };
    }

    let nextModifiers = this.modifiers;
    if (payload.modifiers !== undefined) {
      if (!Array.isArray(payload.modifiers)) {
        return { ok: false, error: "modifiers_must_be_array" };
      }
      if (payload.modifiers.length > 2) {
        return { ok: false, error: "max_2_modifiers_allowed" };
      }
      const unique = new Set<ModifierName>();
      for (const m of payload.modifiers) {
        if (typeof m !== "string" || !VALID_MODIFIERS.includes(m as ModifierName)) {
          return { ok: false, error: `invalid_modifier:${String(m)}` };
        }
        if (unique.has(m as ModifierName)) {
          return { ok: false, error: `duplicate_modifier:${m}` };
        }
        unique.add(m as ModifierName);
      }
      nextModifiers = Array.from(unique);
    }

    let nextRoundDurationS = this.roundDurationS;
    if (payload.round_duration_s !== undefined) {
      const dur = Number(payload.round_duration_s);
      if (!VALID_DURATIONS_S.includes(dur as (typeof VALID_DURATIONS_S)[number])) {
        return { ok: false, error: "invalid_round_duration" };
      }
      nextRoundDurationS = dur;
    }

    let nextPackId = this.packId;
    if (payload.pack_id !== undefined) {
      if (typeof payload.pack_id !== "string" || payload.pack_id.length === 0) {
        return { ok: false, error: "invalid_pack_id" };
      }
      const host = this.players.get(this.hostPlayerId);
      if (
        payload.pack_id !== "starter_conservatory" &&
        (!host || !host.entitled_packs.includes(payload.pack_id))
      ) {
        return { ok: false, error: "host_not_entitled_to_pack" };
      }
      nextPackId = payload.pack_id;
    }

    const nextCanvasId =
      typeof payload.canvas_id === "string" && payload.canvas_id.length > 0
        ? payload.canvas_id
        : this.canvasId;
    const nextRegionCount =
      typeof payload.region_count === "number" &&
      Number.isInteger(payload.region_count) &&
      payload.region_count >= 1
        ? payload.region_count
        : this.regionCount;
    const nextAddGhosts =
      typeof payload.add_ghosts === "boolean" ? payload.add_ghosts : this.addGhosts;
    const nextThemePrompt =
      typeof payload.theme_prompt === "string" && payload.theme_prompt.trim().length > 0
        ? payload.theme_prompt.trim()
        : this.themePrompt;

    this.modifiers = nextModifiers;
    this.roundDurationS = nextRoundDurationS;
    this.packId = nextPackId;
    this.canvasId = nextCanvasId;
    this.regionCount = nextRegionCount;
    this.addGhosts = nextAddGhosts;
    this.themePrompt = nextThemePrompt;

    this.modifierState = this.buildLobbyModifierState();
    this.onStateChange(this);
    return { ok: true };
  }

  private buildLobbyModifierState(): ModifierState {
    const state: ModifierState = {};
    if (this.modifiers.includes("speed_60s")) {
      state.effective_duration_s = 60;
    } else {
      state.effective_duration_s = this.roundDurationS;
    }
    if (this.modifiers.includes("blind_theme")) {
      state.theme_redacted = true;
    }
    if (this.modifiers.includes("no_undo")) {
      state.no_undo = true;
    }
    return state;
  }

  private rollRoundModifierState(): ModifierState {
    const state = this.buildLobbyModifierState();
    if (this.modifiers.includes("limited_4_palette")) {
      const idx = Math.floor(Math.random() * CONTRASTING_PALETTE_SETS.length);
      state.allowed_palette = [...CONTRASTING_PALETTE_SETS[idx]];
    }
    if (this.modifiers.includes("mystery_ink")) {
      const inkOptions: Array<1 | 2 | 3> = [1, 2, 3];
      state.mystery_ink_tex =
        inkOptions[Math.floor(Math.random() * inkOptions.length)];
    }
    return state;
  }

  startRound(
    actorPlayerId: string,
  ): { ok: true } | { ok: false; error: string } {
    if (actorPlayerId !== this.hostPlayerId) {
      return { ok: false, error: "only_host_can_start" };
    }
    if (this.phase !== "LOBBY") {
      return { ok: false, error: "room_not_in_lobby" };
    }
    const connectedCount = this.getConnectedHumanPlayers().length;
    if (connectedCount < 2) {
      return { ok: false, error: "need_at_least_2_players" };
    }

    this.resetRoundPlayerFlags();
    this.matchups = [];
    this.activeMatchupIndex = -1;
    this.matchupResults = [];
    this.galleryEntries = [];
    this.podium = [];
    this.modifierState = this.rollRoundModifierState();

    this.phase = "PRELOADING";
    this.schedulePhaseTimeout(this.durations.preloadingMs, () => {
      if (this.phase === "PRELOADING") {
        this.enterCountdown();
      }
    });
    this.onStateChange(this);
    return { ok: true };
  }

  markPreloadReady(
    playerId: string,
  ): { ok: true } | { ok: false; error: string } {
    if (this.phase !== "PRELOADING") {
      return { ok: false, error: "not_in_preloading_phase" };
    }
    const player = this.players.get(playerId);
    if (!player) {
      return { ok: false, error: "player_not_found" };
    }
    player.preload_ready = true;

    const allReady = this.getConnectedHumanPlayers().every((p) => p.preload_ready);
    if (allReady) {
      this.enterCountdown();
    } else {
      this.onStateChange(this);
    }
    return { ok: true };
  }

  private enterCountdown(): void {
    this.clearPhaseTimer();
    this.phase = "COUNTDOWN";
    if (this.modifiers.includes("blind_theme")) {
      this.modifierState.theme_redacted = false;
    }
    this.schedulePhaseTimeout(this.durations.countdownMs, () => {
      if (this.phase === "COUNTDOWN") {
        this.enterColoring();
      }
    });
    this.onStateChange(this);
  }

  private enterColoring(): void {
    this.clearPhaseTimer();
    this.phase = "COLORING";
    const effectiveSec = this.modifiers.includes("speed_60s")
      ? 60
      : this.roundDurationS;
    this.modifierState.effective_duration_s = effectiveSec;
    const ms =
      this.durations.coloringMsOverride !== undefined
        ? this.durations.coloringMsOverride
        : effectiveSec * 1000;

    this.schedulePhaseTimeout(ms, () => {
      if (this.phase === "COLORING") {
        this.enterSubmitting();
      }
    });
    this.onStateChange(this);
  }

  submitCanvas(
    playerId: string,
    submissionState: unknown,
  ): { ok: true } | { ok: false; error: string } {
    if (this.phase !== "COLORING" && this.phase !== "SUBMITTING") {
      return { ok: false, error: "not_accepting_submissions" };
    }
    const player = this.players.get(playerId);
    if (!player) {
      return { ok: false, error: "player_not_found" };
    }

    const validation = this.validateSubmission(submissionState);
    if (!validation.ok) {
      return validation;
    }

    player.submitted = true;
    player.submission_state = validation.state;

    if (
      this.phase === "COLORING" &&
      this.getConnectedHumanPlayers().every((p) => p.submitted)
    ) {
      this.enterSubmitting();
    } else if (
      this.phase === "SUBMITTING" &&
      this.getConnectedHumanPlayers().every((p) => p.submitted)
    ) {
      this.finalizeSubmissions();
    } else {
      this.onStateChange(this);
    }

    return { ok: true };
  }

  private isPlainObject(val: unknown): val is Record<string, unknown> {
    return val !== null && typeof val === "object" && !Array.isArray(val);
  }

  private validateSubmission(
    raw: unknown,
  ): { ok: true; state: SubmissionState } | { ok: false; error: string } {
    if (!this.isPlainObject(raw)) {
      return { ok: false, error: "invalid_submission_state" };
    }
    let serialized: string;
    try {
      serialized = JSON.stringify(raw);
    } catch {
      return { ok: false, error: "invalid_submission_state" };
    }
    if (Buffer.byteLength(serialized, "utf8") > 65536) {
      return { ok: false, error: "submission_too_large" };
    }

    const state = raw as SubmissionState;
    if (!this.isPlainObject(state.region_state)) {
      return { ok: false, error: "missing_region_state" };
    }

    const allowedSet = this.modifierState.allowed_palette
      ? new Set(this.modifierState.allowed_palette.map((h) => h.toUpperCase()))
      : null;
    const mysteryTex = this.modifierState.mystery_ink_tex;
    const noUndo = this.modifiers.includes("no_undo");

    if (noUndo && Array.isArray((state as Record<string, unknown>).history)) {
      for (const histItem of (state as Record<string, unknown>).history as unknown[]) {
        if (this.isPlainObject(histItem) && histItem.hex === null) {
          return { ok: false, error: "no_undo_violation" };
        }
      }
    }

    for (const [regionId, entry] of Object.entries(state.region_state)) {
      if (!/^[1-9][0-9]*$/.test(regionId)) {
        return { ok: false, error: `invalid_region_id:${regionId}` };
      }
      const rid = Number(regionId);
      if (!Number.isInteger(rid) || rid < 1 || rid > this.regionCount) {
        return { ok: false, error: `region_id_out_of_range:${regionId}` };
      }
      if (!this.isPlainObject(entry)) {
        return { ok: false, error: `invalid_region_entry:${regionId}` };
      }
      if (
        typeof entry.tex !== "number" ||
        !Number.isInteger(entry.tex) ||
        entry.tex < 0 ||
        entry.tex > 3
      ) {
        return { ok: false, error: `invalid_tex:${regionId}` };
      }

      if (entry.hex === null) {
        if (noUndo) {
          return { ok: false, error: "no_undo_violation" };
        }
        continue;
      }

      if (typeof entry.hex !== "string" || !/^#[0-9A-Fa-f]{6}$/.test(entry.hex)) {
        return { ok: false, error: `invalid_hex:${regionId}` };
      }

      if (allowedSet && !allowedSet.has(entry.hex.toUpperCase())) {
        return { ok: false, error: `limited_4_palette_violation:${entry.hex}` };
      }

      if (mysteryTex !== undefined && entry.tex !== mysteryTex) {
        return {
          ok: false,
          error: `mystery_ink_violation:expected_${mysteryTex}_got_${String(entry.tex)}`,
        };
      }
    }

    return { ok: true, state };
  }

  private enterSubmitting(): void {
    this.clearPhaseTimer();
    this.phase = "SUBMITTING";

    if (this.getConnectedHumanPlayers().every((p) => p.submitted)) {
      this.finalizeSubmissions();
      return;
    }

    this.schedulePhaseTimeout(this.durations.submittingMs, () => {
      if (this.phase === "SUBMITTING") {
        this.finalizeSubmissions();
      }
    });
    this.onStateChange(this);
  }

  private countFilledRegions(state: SubmissionState | null): number {
    if (!state || !state.region_state) {
      return 0;
    }
    let count = 0;
    for (const entry of Object.values(state.region_state)) {
      if (entry && typeof entry.hex === "string" && entry.hex.length > 0) {
        count += 1;
      }
    }
    return count;
  }

  private finalizeSubmissions(): void {
    this.clearPhaseTimer();

    const eligibleEntries: EligibleEntry[] = [];
    for (const player of this.players.values()) {
      if (player.is_ghost) {
        continue;
      }
      const filled = this.countFilledRegions(player.submission_state);
      // Exclude < 10% filled submissions (treated as spectators)
      if (!player.submitted || !player.submission_state || filled * 10 < this.regionCount) {
        player.is_spectator = true;
      } else {
        player.is_spectator = false;
        eligibleEntries.push({
          player_id: player.player_id,
          display_name: player.display_name,
          is_ghost: false,
          submission_state: player.submission_state,
        });
      }
    }

    // Ghost synthesis: if add_ghosts == true and submitted_count == 2, synthesize 2 ghosts
    if (this.addGhosts && eligibleEntries.length === 2) {
      const ghosts = this.synthesizeGhosts();
      for (const g of ghosts) {
        eligibleEntries.push(g);
      }
    }

    this.galleryEntries = eligibleEntries.map((e) => ({
      player_id: e.player_id,
      display_name: e.display_name,
      is_ghost: e.is_ghost,
      submission_state: e.submission_state,
    }));

    const eligibleVoters = this.getEligibleVoterCount();
    if (eligibleEntries.length < 3 || eligibleVoters === 0) {
      this.enterGalleryReveal();
      return;
    }

    this.matchups = generateRoundRobinMatchups(eligibleEntries);
    this.matchupResults = [];
    this.activeMatchupIndex = 0;
    this.enterVotingMatchup();
  }

  private synthesizeGhosts(): EligibleEntry[] {
    const palette = this.modifierState.allowed_palette ?? [
      "#D64550",
      "#2B5B84",
      "#E9B44C",
      "#3A7D44",
    ];
    const tex = this.modifierState.mystery_ink_tex ?? 0;
    const fillTarget = Math.max(1, Math.min(this.regionCount, Math.ceil(this.regionCount * 0.75)));

    const buildGhostState = (offset: number): SubmissionState => {
      const region_state: SubmissionState["region_state"] = {};
      for (let r = 1; r <= fillTarget; r++) {
        region_state[String(r)] = {
          hex: palette[(r + offset) % palette.length],
          tex,
          ts: 1,
        };
      }
      return {
        canvas_id: this.canvasId,
        mode: "free_expression",
        region_state,
      };
    };

    return [
      {
        player_id: "ghost_1",
        display_name: "Botanist Ghost I",
        is_ghost: true,
        submission_state: buildGhostState(0),
      },
      {
        player_id: "ghost_2",
        display_name: "Botanist Ghost II",
        is_ghost: true,
        submission_state: buildGhostState(2),
      },
    ];
  }

  private enterGalleryReveal(): void {
    this.clearPhaseTimer();
    this.phase = "GALLERY_REVEAL";
    this.activeMatchupIndex = -1;
    this.podium = this.galleryEntries.map((e, idx) => ({
      rank: idx + 1,
      player_id: e.player_id,
      display_name: e.display_name,
      is_ghost: e.is_ghost,
      wins: 0,
      vote_margin: 0,
      votes_for: 0,
      votes_against: 0,
    }));
    this.schedulePhaseTimeout(this.durations.galleryRevealMs, () => {
      if (this.phase === "GALLERY_REVEAL") {
        this.enterPodium();
      }
    });
    this.onStateChange(this);
  }

  private enterVotingMatchup(): void {
    this.clearPhaseTimer();
    if (this.activeMatchupIndex < 0 || this.activeMatchupIndex >= this.matchups.length) {
      this.enterPodium();
      return;
    }

    this.phase = "VOTING";
    const expectedIdx = this.activeMatchupIndex;
    this.schedulePhaseTimeout(this.durations.votingPerMatchupMs, () => {
      if (this.phase === "VOTING" && this.activeMatchupIndex === expectedIdx) {
        this.completeCurrentMatchup();
      }
    });
    this.onStateChange(this);
  }

  castVote(
    playerId: string,
    matchupId: string,
    choice: unknown,
  ): { ok: true } | { ok: false; error: string } {
    if (this.phase !== "VOTING") {
      return { ok: false, error: "not_in_voting_phase" };
    }
    const player = this.players.get(playerId);
    if (!player || !player.connected || player.is_ghost) {
      return { ok: false, error: "ineligible_voter" };
    }
    const matchup = this.matchups[this.activeMatchupIndex];
    if (!matchup || matchup.matchup_id !== matchupId) {
      return { ok: false, error: "matchup_mismatch" };
    }
    if (matchup.votes.has(playerId)) {
      return { ok: false, error: "already_voted" };
    }
    const connectedHumans = this.getConnectedHumanPlayers();
    const neutralVoters = connectedHumans.filter(
      (p) => p.player_id !== matchup.left_player_id && p.player_id !== matchup.right_player_id,
    );
    if (
      neutralVoters.length > 0 &&
      (playerId === matchup.left_player_id || playerId === matchup.right_player_id)
    ) {
      return { ok: false, error: "cannot_vote_on_own_matchup" };
    }
    if (choice !== "left" && choice !== "right") {
      return { ok: false, error: "invalid_vote_choice" };
    }

    matchup.votes.set(playerId, choice);

    const eligibleVoters = this.getEligibleVotersForMatchup(matchup).length;
    const votesCast = this.countConnectedEligibleVotes(matchup);
    if (eligibleVoters > 0 && votesCast >= eligibleVoters) {
      this.completeCurrentMatchup();
    } else {
      this.onStateChange(this);
    }

    return { ok: true };
  }

  private completeCurrentMatchup(): void {
    this.clearPhaseTimer();
    const matchup = this.matchups[this.activeMatchupIndex];
    if (matchup) {
      this.matchupResults.push(tallyMatchup(matchup));
    }
    this.activeMatchupIndex += 1;
    if (this.activeMatchupIndex >= this.matchups.length) {
      this.enterPodium();
    } else {
      this.enterVotingMatchup();
    }
  }

  private enterPodium(): void {
    this.clearPhaseTimer();
    this.phase = "PODIUM";
    this.phaseEndsAtMs = null;
    this.activeMatchupIndex = -1;

    if (this.matchupResults.length > 0) {
      const entries: EligibleEntry[] = this.galleryEntries.map((g) => ({
        player_id: g.player_id,
        display_name: g.display_name,
        is_ghost: g.is_ghost,
        submission_state: g.submission_state,
      }));
      this.podium = computePodium(entries, this.matchupResults);
    }

    this.onStateChange(this);
  }

  rematch(
    actorPlayerId: string,
  ): { ok: true } | { ok: false; error: string } {
    if (actorPlayerId !== this.hostPlayerId) {
      return { ok: false, error: "only_host_can_rematch" };
    }
    if (this.phase !== "PODIUM" && this.phase !== "GALLERY_REVEAL") {
      return { ok: false, error: "rematch_only_after_round" };
    }

    this.clearPhaseTimer();
    this.phase = "LOBBY";
    this.phaseEndsAtMs = null;

    const host = this.players.get(this.hostPlayerId);
    if (
      this.packId !== "starter_conservatory" &&
      (!host || !host.entitled_packs.includes(this.packId))
    ) {
      this.packId = "starter_conservatory";
      this.canvasId = "demo_conservatory_60";
      this.regionCount = 60;
    }

    this.resetRoundPlayerFlags();
    this.matchups = [];
    this.activeMatchupIndex = -1;
    this.matchupResults = [];
    this.galleryEntries = [];
    this.podium = [];
    this.modifierState = this.buildLobbyModifierState();

    this.onStateChange(this);
    return { ok: true };
  }

  private resetRoundPlayerFlags(): void {
    for (const p of this.players.values()) {
      p.preload_ready = false;
      p.submitted = false;
      p.submission_state = null;
      p.is_spectator = false;
    }
  }

  getConnectedHumanPlayers(): PlayerRecord[] {
    return Array.from(this.players.values()).filter(
      (p) => p.connected && !p.is_ghost,
    );
  }

  getEligibleVoterCount(): number {
    return this.getConnectedHumanPlayers().length;
  }

  private getEligibleVotersForMatchup(matchup: Matchup): PlayerRecord[] {
    const connectedHumans = this.getConnectedHumanPlayers();
    const neutralVoters = connectedHumans.filter(
      (p) => p.player_id !== matchup.left_player_id && p.player_id !== matchup.right_player_id,
    );
    return neutralVoters.length > 0 ? neutralVoters : connectedHumans;
  }

  private countConnectedEligibleVotes(matchup: Matchup): number {
    const eligible = this.getEligibleVotersForMatchup(matchup);
    let count = 0;
    for (const p of eligible) {
      if (matchup.votes.has(p.player_id)) {
        count += 1;
      }
    }
    return count;
  }

  recheckPhaseProgress(): void {
    const connectedHumans = this.getConnectedHumanPlayers();
    if (connectedHumans.length > 0) {
      if (this.phase === "PRELOADING" && connectedHumans.every((p) => p.preload_ready)) {
        this.enterCountdown();
        return;
      }
      if (this.phase === "COLORING" && connectedHumans.every((p) => p.submitted)) {
        this.enterSubmitting();
        return;
      }
      if (this.phase === "SUBMITTING" && connectedHumans.every((p) => p.submitted)) {
        this.finalizeSubmissions();
        return;
      }
      if (this.phase === "VOTING") {
        const matchup = this.matchups[this.activeMatchupIndex];
        if (matchup) {
          const eligibleVoters = this.getEligibleVotersForMatchup(matchup).length;
          const votesCast = this.countConnectedEligibleVotes(matchup);
          if (eligibleVoters > 0 && votesCast >= eligibleVoters) {
            this.completeCurrentMatchup();
            return;
          }
        }
      }
    }
    this.onStateChange(this);
  }

  toStatePayload(): RoomStatePayload {
    const isRedacted =
      this.modifiers.includes("blind_theme") &&
      (this.phase === "LOBBY" || this.phase === "PRELOADING");

    const players: PublicPlayerView[] = Array.from(this.players.values())
      .sort((a, b) => a.joined_at_ms - b.joined_at_ms)
      .map((p) => ({
        player_id: p.player_id,
        display_name: p.display_name,
        connected: p.connected,
        is_host: p.player_id === this.hostPlayerId,
        preload_ready: p.preload_ready,
        submitted: p.submitted,
        is_spectator: p.is_spectator,
        is_ghost: p.is_ghost,
      }));

    let activeMatchup: PublicMatchupView | null = null;
    if (
      this.phase === "VOTING" &&
      this.activeMatchupIndex >= 0 &&
      this.activeMatchupIndex < this.matchups.length
    ) {
      const m = this.matchups[this.activeMatchupIndex];
      activeMatchup = {
        matchup_id: m.matchup_id,
        index: this.activeMatchupIndex,
        total: this.matchups.length,
        left_state: m.left_state,
        right_state: m.right_state,
        votes_cast: this.countConnectedEligibleVotes(m),
        eligible_voters: this.getEligibleVotersForMatchup(m).length,
      };
    }

    return {
      room_code: this.roomCode,
      host_player_id: this.hostPlayerId,
      phase: this.phase,
      phase_ends_at_ms: this.phaseEndsAtMs,
      pack_id: this.packId,
      canvas_id: this.canvasId,
      region_count: this.regionCount,
      round_duration_s: this.roundDurationS,
      theme_prompt: isRedacted ? null : this.themePrompt,
      modifiers: [...this.modifiers],
      modifier_state: { ...this.modifierState },
      add_ghosts: this.addGhosts,
      players,
      active_matchup: activeMatchup,
      gallery_entries: this.galleryEntries,
      podium: this.podium,
    };
  }
}
