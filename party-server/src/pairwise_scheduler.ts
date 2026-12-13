import type {
  Matchup,
  MatchupResult,
  PodiumEntry,
  SubmissionState,
} from "./types.js";

export interface EligibleEntry {
  player_id: string;
  display_name: string;
  is_ghost: boolean;
  submission_state: SubmissionState;
}

/**
 * Generates all N*(N-1)/2 round-robin pairwise matchups for eligible entries.
 * Matchups are interleaved deterministically so consecutive matchups avoid repeating
 * the same pair back-to-back when possible.
 */
export function generateRoundRobinMatchups(entries: EligibleEntry[]): Matchup[] {
  const matchups: Matchup[] = [];
  let seq = 1;
  for (let i = 0; i < entries.length; i++) {
    for (let j = i + 1; j < entries.length; j++) {
      const left = entries[i];
      const right = entries[j];
      matchups.push({
        matchup_id: `m_${seq++}`,
        left_player_id: left.player_id,
        right_player_id: right.player_id,
        left_state: left.submission_state,
        right_state: right.submission_state,
        votes: new Map(),
      });
    }
  }
  return matchups;
}

/**
 * Tallies a single matchup. If 0 votes were cast (e.g. timeout with no votes)
 * or votes are tied, both sides receive 0.5 points.
 */
export function tallyMatchup(matchup: Matchup): MatchupResult {
  let leftVotes = 0;
  let rightVotes = 0;
  for (const choice of matchup.votes.values()) {
    if (choice === "left") {
      leftVotes += 1;
    } else if (choice === "right") {
      rightVotes += 1;
    }
  }

  let leftPoints = 0.5;
  let rightPoints = 0.5;
  if (leftVotes > rightVotes) {
    leftPoints = 1;
    rightPoints = 0;
  } else if (rightVotes > leftVotes) {
    leftPoints = 0;
    rightPoints = 1;
  }

  return {
    matchup_id: matchup.matchup_id,
    left_player_id: matchup.left_player_id,
    right_player_id: matchup.right_player_id,
    left_votes: leftVotes,
    right_votes: rightVotes,
    left_points: leftPoints,
    right_points: rightPoints,
  };
}

/**
 * Computes deterministic podium rankings from completed matchup results.
 * Tie-break order:
 *   1. Total wins (points: 1 win, 0.5 tie/0-vote) descending
 *   2. Head-to-head result between the two tied players
 *   3. Total vote margin (votes_for - votes_against) descending
 *   4. Shared rank when all three are equal
 */
export function computePodium(
  entries: EligibleEntry[],
  results: MatchupResult[],
): PodiumEntry[] {
  const stats = new Map<
    string,
    {
      player_id: string;
      display_name: string;
      is_ghost: boolean;
      wins: number;
      votes_for: number;
      votes_against: number;
    }
  >();

  for (const e of entries) {
    stats.set(e.player_id, {
      player_id: e.player_id,
      display_name: e.display_name,
      is_ghost: e.is_ghost,
      wins: 0,
      votes_for: 0,
      votes_against: 0,
    });
  }

  // h2h.get(a)?.get(b) > 0 means a beat b; < 0 means b beat a; 0 means tie.
  const h2h = new Map<string, Map<string, number>>();
  const recordH2h = (a: string, b: string, delta: number) => {
    let row = h2h.get(a);
    if (!row) {
      row = new Map<string, number>();
      h2h.set(a, row);
    }
    row.set(b, (row.get(b) ?? 0) + delta);
  };

  for (const r of results) {
    const left = stats.get(r.left_player_id);
    const right = stats.get(r.right_player_id);
    if (left) {
      left.wins += r.left_points;
      left.votes_for += r.left_votes;
      left.votes_against += r.right_votes;
    }
    if (right) {
      right.wins += r.right_points;
      right.votes_for += r.right_votes;
      right.votes_against += r.left_votes;
    }
    if (r.left_points !== r.right_points) {
      const diff = r.left_points - r.right_points;
      recordH2h(r.left_player_id, r.right_player_id, diff);
      recordH2h(r.right_player_id, r.left_player_id, -diff);
    }
  }

  const marginOf = (e: { votes_for: number; votes_against: number }): number =>
    e.votes_for - e.votes_against;

  // Group players by wins (descending) so h2h is applied ONLY to 2-way ties
  // (strictly transitive) and 3+-way ties fall back to vote_margin.
  const winGroups = new Map<
    number,
    Array<{
      player_id: string;
      display_name: string;
      is_ghost: boolean;
      wins: number;
      votes_for: number;
      votes_against: number;
    }>
  >();
  for (const entry of stats.values()) {
    let group = winGroups.get(entry.wins);
    if (!group) {
      group = [];
      winGroups.set(entry.wins, group);
    }
    group.push(entry);
  }

  const sortedWins = Array.from(winGroups.keys()).sort((a, b) => b - a);
  const podium: PodiumEntry[] = [];

  for (const w of sortedWins) {
    const group = winGroups.get(w)!;
    const baseRank = podium.length + 1;

    if (group.length === 1) {
      const cur = group[0];
      podium.push({
        rank: baseRank,
        player_id: cur.player_id,
        display_name: cur.display_name,
        is_ghost: cur.is_ghost,
        wins: cur.wins,
        vote_margin: marginOf(cur),
        votes_for: cur.votes_for,
        votes_against: cur.votes_against,
      });
      continue;
    }

    if (group.length === 2) {
      const [first, second] = group;
      const head = h2h.get(first.player_id)?.get(second.player_id) ?? 0;
      const ordered = [...group].sort((a, b) => {
        const abHead = h2h.get(a.player_id)?.get(b.player_id) ?? 0;
        if (abHead !== 0) {
          return abHead > 0 ? -1 : 1;
        }
        const mDiff = marginOf(b) - marginOf(a);
        if (mDiff !== 0) {
          return mDiff;
        }
        return a.player_id.localeCompare(b.player_id);
      });
      const tiedAll = head === 0 && marginOf(ordered[0]) === marginOf(ordered[1]);
      for (let i = 0; i < ordered.length; i++) {
        const cur = ordered[i];
        podium.push({
          rank: tiedAll ? baseRank : baseRank + i,
          player_id: cur.player_id,
          display_name: cur.display_name,
          is_ghost: cur.is_ghost,
          wins: cur.wins,
          vote_margin: marginOf(cur),
          votes_for: cur.votes_for,
          votes_against: cur.votes_against,
        });
      }
      continue;
    }

    // 3+-way tie: sort strictly by vote_margin descending, then player_id
    const ordered = [...group].sort((a, b) => {
      const mDiff = marginOf(b) - marginOf(a);
      if (mDiff !== 0) {
        return mDiff;
      }
      return a.player_id.localeCompare(b.player_id);
    });
    for (let i = 0; i < ordered.length; i++) {
      const cur = ordered[i];
      const curMargin = marginOf(cur);
      const rank =
        i > 0 && marginOf(ordered[i - 1]) === curMargin
          ? podium[podium.length - 1].rank
          : baseRank + i;
      podium.push({
        rank,
        player_id: cur.player_id,
        display_name: cur.display_name,
        is_ghost: cur.is_ghost,
        wins: cur.wins,
        vote_margin: curMargin,
        votes_for: cur.votes_for,
        votes_against: cur.votes_against,
      });
    }
  }

  return podium;
}
