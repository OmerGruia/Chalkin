import { handleCors, jsonResponse } from "../_shared/cors.ts";
import { requireUser } from "../_shared/supabase.ts";

Deno.serve(async (req: Request) => {
  const cors = handleCors(req);
  if (cors) return cors;

  const auth = await requireUser(req);
  if ("errorResponse" in auth) return auth.errorResponse;
  const { userClient } = auth;

  try {
    const body = await req.json();
    const ticketId: string = body?.ticket_id ?? "";
    const choice: string = body?.choice ?? "";

    if (!ticketId || (choice !== "left" && choice !== "right")) {
      return jsonResponse({ error: "Invalid ticket_id or choice (must be 'left' or 'right')" }, 400);
    }

    const { data, error } = await userClient.rpc("record_pairwise_vote", {
      p_ticket_id: ticketId,
      p_choice: choice,
    });

    if (error) {
      return jsonResponse({ error: error.message }, 400);
    }

    return jsonResponse(data);
  } catch (err) {
    return jsonResponse({ error: String(err) }, 500);
  }
});
