const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Cache-Control": "no-store",
};

function reply(body: object, status = 200) {
  return Response.json(body, { status, headers });
}

export async function administerAccount(request: Request) {
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers });
  }
  if (request.method !== "POST") return reply({ error: "method" }, 405);
  const authorization = request.headers.get("authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return reply({ error: "sign_in" }, 401);
  }

  const body = await request.json().catch(() => null);
  const uuid = /^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i;
  if (
    typeof body?.userId !== "string" || !uuid.test(body.userId) ||
    typeof body.block !== "boolean"
  ) {
    return reply({ error: "invalid_request" }, 400);
  }

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const adminKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !adminKey) {
    return reply({ error: "unavailable" }, 503);
  }
  const post = (path: string, apikey: string, bearer: string, data: object) =>
    fetch(`${url}/rest/v1/rpc/${path}`, {
      method: "POST",
      headers: {
        apikey,
        authorization: bearer,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(data),
    });

  try {
    const allowed = await post("admin_account_actor", anonKey, authorization, {
      p_user: body.userId,
    });
    if (!allowed.ok) {
      return reply({ error: "not_allowed" }, allowed.status >= 500 ? 503 : 403);
    }
    const actor = await allowed.json();
    if (typeof actor !== "string" || !uuid.test(actor)) {
      return reply({ error: "not_allowed" }, 403);
    }

    const systemAuthorization = `Bearer ${adminKey}`;
    const changed = await fetch(`${url}/auth/v1/admin/users/${body.userId}`, {
      method: "PUT",
      headers: {
        apikey: adminKey,
        authorization: systemAuthorization,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ ban_duration: body.block ? "876000h" : "none" }),
    });
    if (!changed.ok) return reply({ error: "account_update_failed" }, 502);

    const audit = await post(
      "admin_log_account_action",
      adminKey,
      systemAuthorization,
      {
        p_actor: actor,
        p_user: body.userId,
        p_block: body.block,
      },
    ).catch(() => null);
    if (!audit?.ok) {
      console.error("Could not save an administrator account action");
    }
    return reply({ auditSaved: audit?.ok ?? false });
  } catch {
    return reply({ error: "unavailable" }, 502);
  }
}

if (import.meta.main) Deno.serve(administerAccount);
