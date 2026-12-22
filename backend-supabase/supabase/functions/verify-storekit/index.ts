import { handleCors, jsonResponse } from "../_shared/cors.ts";
import { createAdminClient, requireUser } from "../_shared/supabase.ts";

function decodeBase64UrlJson(segment: string): Record<string, unknown> | null {
  try {
    const padded = segment.replace(/-/g, "+").replace(/_/g, "/") + "===".slice((segment.length + 3) % 4);
    const decoded = atob(padded);
    return JSON.parse(decoded);
  } catch {
    return null;
  }
}

Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  const auth = await requireUser(req);
  if ("errorResponse" in auth) return auth.errorResponse;
  const { userId } = auth;

  try {
    const body = await req.json();
    const devMode = (Deno.env.get("STOREKIT_DEV_MODE") ?? "false").toLowerCase() === "true";

    let appleSku: string = body?.product_id ?? "";
    let originalTransactionId: string = body?.original_transaction_id ?? "";
    const signedTransactionJws: string = body?.signed_transaction_info ?? "";

    if (!devMode) {
      // Production StoreKit 2 JWS requires cryptographic x5c chain + Apple Root CA G3 verification
      // via @apple/app-store-server-library (enabled in Phase 6 after Apple Developer enrollment).
      if (!signedTransactionJws) {
        return jsonResponse({ error: "signed_transaction_info JWS is required in production" }, 400);
      }
      const parts = signedTransactionJws.split(".");
      if (parts.length !== 3) {
        return jsonResponse({ error: "Invalid StoreKit JWS format" }, 400);
      }
      const header = decodeBase64UrlJson(parts[0]);
      const payload = decodeBase64UrlJson(parts[1]);
      if (!header || !payload) {
        return jsonResponse({ error: "Malformed StoreKit JWS payload" }, 400);
      }
      if (!Array.isArray(header.x5c) || header.x5c.length === 0) {
        return jsonResponse({ error: "Missing Apple x5c certificate chain in JWS header" }, 400);
      }
      const expectedBundleId = Deno.env.get("APPLE_BUNDLE_ID") ?? "com.omergruia.chalkin";
      if (typeof payload.bundleId !== "string" || payload.bundleId !== expectedBundleId) {
        return jsonResponse({ error: "Bundle ID missing or mismatch" }, 403);
      }
      const expectedEnv = Deno.env.get("APPLE_STOREKIT_ENV") ?? "Production";
      if (typeof payload.environment !== "string" || payload.environment !== expectedEnv) {
        return jsonResponse({ error: "StoreKit environment mismatch" }, 403);
      }
      if (payload.revocationDate !== undefined && payload.revocationDate !== null) {
        return jsonResponse({ error: "Transaction has been revoked" }, 403);
      }
      // Fail closed until Apple Root CA G3 x5c signature verification is wired in Phase 6
      return jsonResponse(
        { error: "Production Apple JWS cryptographic verification is not yet enabled (set STOREKIT_DEV_MODE=true for local .storekit testing)" },
        501,
      );
    }

    if (signedTransactionJws) {
      const parts = signedTransactionJws.split(".");
      if (parts.length !== 3) {
        return jsonResponse({ error: "Invalid StoreKit JWS format" }, 400);
      }
      const payload = decodeBase64UrlJson(parts[1]);
      if (!payload) {
        return jsonResponse({ error: "Malformed StoreKit JWS payload" }, 400);
      }
      appleSku = typeof payload.productId === "string" ? payload.productId : appleSku;
      originalTransactionId =
        typeof payload.originalTransactionId === "string"
          ? payload.originalTransactionId
          : originalTransactionId;
    }

    if (!appleSku || !originalTransactionId) {
      return jsonResponse({ error: "Missing product_id or original_transaction_id" }, 400);
    }

    const admin = createAdminClient();
    const { data, error } = await admin.rpc("grant_storekit_entitlement", {
      p_user_id: userId,
      p_apple_sku: appleSku,
      p_original_transaction_id: originalTransactionId,
    });

    if (error) {
      return jsonResponse({ error: error.message }, 500);
    }

    const status = Number(data?.status ?? 200);
    return jsonResponse(data, status);
  } catch (err) {
    return jsonResponse({ error: String(err) }, 500);
  }
});
