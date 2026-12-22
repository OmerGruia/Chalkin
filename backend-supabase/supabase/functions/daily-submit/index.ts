import { handleCors, jsonResponse } from "../_shared/cors.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";

Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  const auth = await requireUser(req);
  if ("errorResponse" in auth) return auth.errorResponse;
  const { userId } = auth;

  try {
    const body = await req.json();
    const battleDate: string = body?.battle_date ?? new Date().toISOString().slice(0, 10);
    if (typeof battleDate !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(battleDate)) {
      return jsonResponse({ error: "Invalid battle_date format (expected YYYY-MM-DD)" }, 400);
    }
    const stateJson = body?.state_json;

    if (!stateJson || typeof stateJson !== "object") {
      return jsonResponse({ error: "Missing or invalid state_json" }, 400);
    }

    const serialized = JSON.stringify(stateJson);
    if (new TextEncoder().encode(serialized).length > 65536) {
      return jsonResponse({ error: "Submission exceeds 65536 byte limit" }, 413);
    }

    const admin = createAdminClient();
    const { data: battle, error: battleErr } = await admin
      .from("daily_battles")
      .select("battle_date, canvas_id, region_count, status")
      .eq("battle_date", battleDate)
      .single();

    if (battleErr || !battle) {
      return jsonResponse({ error: "Daily battle not found" }, 404);
    }
    if (battle.status !== "open") {
      return jsonResponse({ error: "Daily battle is closed" }, 409);
    }

    const regionState = stateJson.region_state;
    if (!regionState || typeof regionState !== "object" || Array.isArray(regionState)) {
      return jsonResponse({ error: "Missing or invalid region_state" }, 400);
    }

    const filledRegionIds = new Set<number>();
    const hexPattern = /^#[0-9A-Fa-f]{6}$/;
    for (const [k, val] of Object.entries(regionState)) {
      if (!/^[1-9][0-9]*$/.test(k)) {
        return jsonResponse({ error: `Invalid region_id key: ${k}` }, 400);
      }
      const rid = Number(k);
      if (!Number.isInteger(rid) || rid < 1 || rid > battle.region_count) {
        return jsonResponse({ error: `Invalid region_id: ${k}` }, 400);
      }
      if (val && typeof val === "object" && !Array.isArray(val)) {
        const hex = (val as Record<string, unknown>).hex;
        if (typeof hex === "string" && hexPattern.test(hex)) {
          filledRegionIds.add(rid);
        }
      }
    }
    const filledCount = filledRegionIds.size;

    const minRequired = Math.ceil(battle.region_count * 0.5);
    if (filledCount < minRequired) {
      return jsonResponse({
        error: "Canvas must be at least 50% filled to submit",
        filled: filledCount,
        required: minRequired,
      }, 400);
    }

    const { data: existing } = await admin
      .from("battle_submissions")
      .select("id, matches_played")
      .eq("battle_date", battleDate)
      .eq("user_id", userId)
      .maybeSingle();

    if (existing && existing.matches_played > 0) {
      return jsonResponse({ error: "Cannot edit submission after matches have been played" }, 409);
    }

    let submissionId: string;
    let firstSubmitStamp = 0;

    if (existing) {
      const { data: updatedRows, error: updErr } = await admin
        .from("battle_submissions")
        .update({ state_json: stateJson, submitted_at: new Date().toISOString() })
        .eq("id", existing.id)
        .eq("matches_played", 0)
        .select("id");
      if (updErr) {
        return jsonResponse({ error: updErr.message }, 500);
      }
      if (!updatedRows || updatedRows.length === 0) {
        return jsonResponse({ error: "Cannot edit submission after matches have been played" }, 409);
      }
      submissionId = existing.id;
    } else {
      const { data: inserted, error: insErr } = await admin
        .from("battle_submissions")
        .insert({
          battle_date: battleDate,
          user_id: userId,
          is_seed: false,
          seed_index: null,
          state_json: stateJson,
        })
        .select("id")
        .single();

      if (insErr || !inserted) {
        return jsonResponse({ error: insErr?.message ?? "Insert failed" }, 500);
      }
      submissionId = inserted.id;

      // Award +1 Palette Stamp atomically on first submission for this battle
      const { error: stampErr } = await admin.rpc("increment_palette_stamps", {
        p_user_id: userId,
        p_delta: 1,
      });
      if (!stampErr) {
        firstSubmitStamp = 1;
      }
    }

    return jsonResponse({
      submission_id: submissionId,
      battle_date: battleDate,
      filled_regions: filledCount,
      stamps_awarded: firstSubmitStamp,
    });
  } catch (err) {
    return jsonResponse({ error: String(err) }, 500);
  }
});
