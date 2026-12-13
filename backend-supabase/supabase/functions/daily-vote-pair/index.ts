import { handleCors, jsonResponse } from "../_shared/cors.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";

Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  const auth = await requireUser(req);
  if ("errorResponse" in auth) return auth.errorResponse;
  const { userId } = auth;

  try {
    const url = new URL(req.url);
    let battleDate = url.searchParams.get("battle_date");
    if (!battleDate && req.method === "POST") {
      try {
        const body = await req.json();
        battleDate = body?.battle_date ?? null;
      } catch {
        // empty body is fine
      }
    }
    battleDate = battleDate ?? new Date().toISOString().slice(0, 10);

    const admin = createAdminClient();
    const { data: battle, error: battleErr } = await admin
      .from("daily_battles")
      .select("battle_date, canvas_id, theme_prompt, status")
      .eq("battle_date", battleDate)
      .single();

    if (battleErr || !battle) {
      return jsonResponse({ error: "Daily battle not found" }, 404);
    }
    if (battle.status !== "open") {
      return jsonResponse({ error: "Daily battle is closed" }, 409);
    }

    const { data: allSubs, error: subsErr } = await admin
      .from("battle_submissions")
      .select("id, user_id, is_seed, matches_played")
      .eq("battle_date", battleDate)
      .order("matches_played", { ascending: true });

    if (subsErr || !allSubs) {
      return jsonResponse({ error: subsErr?.message ?? "Failed to fetch submissions" }, 500);
    }

    const realCount = allSubs.filter((s) => !s.is_seed).length;
    const eligible = allSubs.filter((s) => {
      if (s.user_id === userId) return false;
      if (realCount >= 20 && s.is_seed) return false;
      return true;
    });

    if (eligible.length < 2) {
      return jsonResponse({ error: "Not enough eligible submissions for a pair" }, 409);
    }

    // Fetch pairs already voted on by this user for this battle
    const { data: votedRows } = await admin
      .from("pairwise_votes")
      .select("submission_a, submission_b")
      .eq("battle_date", battleDate)
      .eq("voter_id", userId);

    const votedSet = new Set<string>(
      (votedRows ?? []).map((r) => `${r.submission_a}|${r.submission_b}`),
    );

    // Prioritize low matches_played, pick first unvoted pair
    let pairA: (typeof eligible)[0] | null = null;
    let pairB: (typeof eligible)[0] | null = null;

    for (let i = 0; i < eligible.length && !pairA; i++) {
      for (let j = i + 1; j < eligible.length; j++) {
        const s1 = eligible[i];
        const s2 = eligible[j];
        const [a, b] = s1.id < s2.id ? [s1, s2] : [s2, s1];
        if (!votedSet.has(`${a.id}|${b.id}`)) {
          pairA = a;
          pairB = b;
          break;
        }
      }
    }

    if (!pairA || !pairB) {
      return jsonResponse({ error: "No unvoted pairs remaining" }, 404);
    }

    // Fetch state_json only for the 2 selected submissions
    const { data: pairStates, error: stateErr } = await admin
      .from("battle_submissions")
      .select("id, state_json")
      .in("id", [pairA.id, pairB.id]);
    if (stateErr || !pairStates || pairStates.length < 2) {
      return jsonResponse({ error: stateErr?.message ?? "Failed to load pair artworks" }, 500);
    }
    const stateById = new Map(pairStates.map((row) => [row.id, row.state_json]));
    const stateA = stateById.get(pairA.id);
    const stateB = stateById.get(pairB.id);

    const leftIsA = Math.random() < 0.5;
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000).toISOString();

    const { data: ticket, error: ticketErr } = await admin
      .from("vote_tickets")
      .insert({
        battle_date: battleDate,
        voter_id: userId,
        submission_a: pairA.id,
        submission_b: pairB.id,
        left_is_a: leftIsA,
        expires_at: expiresAt,
      })
      .select("ticket_id")
      .single();

    if (ticketErr || !ticket) {
      return jsonResponse({ error: ticketErr?.message ?? "Failed to issue vote ticket" }, 500);
    }

    return jsonResponse({
      ticket_id: ticket.ticket_id,
      battle_date: battleDate,
      canvas_id: battle.canvas_id,
      theme_prompt: battle.theme_prompt,
      left_state: leftIsA ? stateA : stateB,
      right_state: leftIsA ? stateB : stateA,
    });
  } catch (err) {
    return jsonResponse({ error: String(err) }, 500);
  }
});
