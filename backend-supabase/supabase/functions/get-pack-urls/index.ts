import { handleCors, jsonResponse } from "../_shared/cors.ts";
import { createR2PresignedGetUrl } from "../_shared/r2_signer.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";

const CANVAS_ASSET_FILES = ["meta.json", "lineart.png", "id_map.png", "thumb.webp"] as const;

Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  const auth = await requireUser(req);
  if ("errorResponse" in auth) return auth.errorResponse;
  const { userId } = auth;

  try {
    const body = await req.json();
    const packId: string = body?.pack_id ?? "";
    const canvasId: string | null = body?.canvas_id ?? null;

    if (!packId || typeof packId !== "string" || !/^[a-zA-Z0-9_-]{1,128}$/.test(packId)) {
      return jsonResponse({ error: "Invalid or missing pack_id" }, 400);
    }
    if (canvasId !== null && (typeof canvasId !== "string" || !/^[a-zA-Z0-9_-]{1,128}$/.test(canvasId))) {
      return jsonResponse({ error: "Invalid canvas_id" }, 400);
    }

    const admin = createAdminClient();
    const { data: pack, error: packErr } = await admin
      .from("packs")
      .select("id, is_free, r2_prefix, version")
      .eq("id", packId)
      .single();

    if (packErr || !pack) {
      return jsonResponse({ error: "Pack not found" }, 404);
    }

    let hasFullAccess = pack.is_free === true;
    if (!hasFullAccess) {
      const { data: ent } = await admin
        .from("user_entitlements")
        .select("pack_id")
        .eq("user_id", userId)
        .eq("pack_id", packId)
        .maybeSingle();
      hasFullAccess = Boolean(ent);
    }

    let dailyCanvasBypass = false;
    if (!hasFullAccess && canvasId) {
      const { data: daily } = await admin
        .from("daily_battles")
        .select("canvas_id")
        .eq("pack_id", packId)
        .eq("canvas_id", canvasId)
        .in("status", ["open", "closed"])
        .limit(1)
        .maybeSingle();
      dailyCanvasBypass = Boolean(daily);
    }

    if (!hasFullAccess && !dailyCanvasBypass) {
      return jsonResponse({ error: "Entitlement required for pack" }, 403);
    }

    const cfg = {
      accountId: Deno.env.get("R2_ACCOUNT_ID") ?? "",
      bucket: Deno.env.get("R2_BUCKET") ?? "chalkin-packs",
      accessKeyId: Deno.env.get("R2_ACCESS_KEY_ID") ?? "",
      secretAccessKey: Deno.env.get("R2_SECRET_ACCESS_KEY") ?? "",
    };
    if (!cfg.accountId || !cfg.accessKeyId || !cfg.secretAccessKey) {
      return jsonResponse({ error: "R2 signing credentials are not configured" }, 500);
    }

    const expiresSeconds = 900; // 15 minutes
    const prefix = pack.r2_prefix.replace(/^\/+|\/+$/g, "");

    if (dailyCanvasBypass && canvasId) {
      const files: Record<string, string> = {};
      for (const fname of CANVAS_ASSET_FILES) {
        const key = `${prefix}/canvases/${canvasId}/${fname}`;
        files[fname] = await createR2PresignedGetUrl(cfg, key, expiresSeconds);
      }
      return jsonResponse({
        pack_id: pack.id,
        canvas_id: canvasId,
        scope: "daily_canvas_bypass",
        expires_in_seconds: expiresSeconds,
        urls: files,
      });
    }

    const manifestKey = `${prefix}/pack_manifest.json`;
    const manifestUrl = await createR2PresignedGetUrl(cfg, manifestKey, expiresSeconds);

    const canvasUrls: Record<string, string> = {};
    if (canvasId) {
      for (const fname of CANVAS_ASSET_FILES) {
        const key = `${prefix}/canvases/${canvasId}/${fname}`;
        canvasUrls[fname] = await createR2PresignedGetUrl(cfg, key, expiresSeconds);
      }
    }

    return jsonResponse({
      pack_id: pack.id,
      version: pack.version,
      scope: "full_pack",
      expires_in_seconds: expiresSeconds,
      manifest_url: manifestUrl,
      urls: canvasUrls,
    });
  } catch (err) {
    return jsonResponse({ error: String(err) }, 500);
  }
});
