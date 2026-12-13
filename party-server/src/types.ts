export type Phase =
  | "LOBBY"
  | "PRELOADING"
  | "COUNTDOWN"
  | "COLORING"
  | "SUBMITTING"
  | "VOTING"
  | "GALLERY_REVEAL"
  | "PODIUM";

export type ModifierName =
  | "limited_4_palette"
  | "speed_60s"
  | "blind_theme"
  | "mystery_ink"
  | "no_undo";

export const VALID_MODIFIERS: readonly ModifierName[] = [
  "limited_4_palette",
  "speed_60s",
  "blind_theme",
  "mystery_ink",
  "no_undo",
] as const;

export const VALID_DURATIONS_S = [60, 120, 180, 240] as const;
export type RoundDurationS = (typeof VALID_DURATIONS_S)[number];

export interface RegionFillEntry {
  hex: string | null;
  tex: number;
  ts?: number;
}

export interface SubmissionState {
  canvas_id?: string;
  mode?: string;
  region_state: Record<string, RegionFillEntry>;
  [key: string]: unknown;
}

export interface PlayerRecord {
  player_id: string;
  display_name: string;
  reconnect_token: string;
  connected: boolean;
  joined_at_ms: number;
  entitled_packs: string[];
  preload_ready: boolean;
  submitted: boolean;
  submission_state: SubmissionState | null;
  is_spectator: boolean;
  is_ghost: boolean;
}

export interface PublicPlayerView {
  player_id: string;
  display_name: string;
  connected: boolean;
  is_host: boolean;
  preload_ready: boolean;
  submitted: boolean;
  is_spectator: boolean;
  is_ghost: boolean;
}

export interface ModifierState {
  allowed_palette?: string[];
  effective_duration_s?: number;
  mystery_ink_tex?: 1 | 2 | 3;
  theme_redacted?: boolean;
  no_undo?: boolean;
}

export interface Matchup {
  matchup_id: string;
  left_player_id: string;
  right_player_id: string;
  left_state: SubmissionState;
  right_state: SubmissionState;
  votes: Map<string, "left" | "right">;
}

export interface PublicMatchupView {
  matchup_id: string;
  index: number;
  total: number;
  left_state: SubmissionState;
  right_state: SubmissionState;
  votes_cast: number;
  eligible_voters: number;
}

export interface MatchupResult {
  matchup_id: string;
  left_player_id: string;
  right_player_id: string;
  left_votes: number;
  right_votes: number;
  left_points: number;
  right_points: number;
}

export interface PodiumEntry {
  rank: number;
  player_id: string;
  display_name: string;
  is_ghost: boolean;
  wins: number;
  vote_margin: number;
  votes_for: number;
  votes_against: number;
}

export interface GalleryEntry {
  player_id: string;
  display_name: string;
  is_ghost: boolean;
  submission_state: SubmissionState;
}

export interface RoomStatePayload {
  room_code: string;
  host_player_id: string;
  phase: Phase;
  phase_ends_at_ms: number | null;
  pack_id: string;
  canvas_id: string;
  region_count: number;
  round_duration_s: number;
  theme_prompt: string | null;
  modifiers: ModifierName[];
  modifier_state: ModifierState;
  add_ghosts: boolean;
  players: PublicPlayerView[];
  active_matchup: PublicMatchupView | null;
  gallery_entries: GalleryEntry[];
  podium: PodiumEntry[];
}

export interface ClientEnvelope {
  type: string;
  payload?: Record<string, unknown>;
}
