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

export async function handleStripeDemo(request: Request) {
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers });
  }
  if (request.method !== "POST") return reply({ error: "method" }, 405);

  const stripeKey = Deno.env.get("STRIPE_DEMO_SECRET_KEY") ?? "";
  const returnUrl = Deno.env.get("STRIPE_DEMO_RETURN_URL") ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (
    !/^(sk|rk)_test_/.test(stripeKey) || !returnUrl.startsWith("https://") ||
    !supabaseUrl || !supabaseKey
  ) {
    return reply({ error: "demo_unavailable" }, 503);
  }
  const authorization = request.headers.get("authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return reply({ error: "sign_in" }, 401);
  }

  const body = await request.json().catch(() => null);
  const debt = body?.action === "create_debt" ||
    body?.action === "create_embedded_debt";
  const embedded = body?.action === "create_embedded" ||
    body?.action === "create_embedded_debt";
  const create = body?.action === "create" || embedded || debt;
  const check = body?.action === "status";
  const uuid = /^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i;
  if (
    !(create && typeof body.requestId === "string" &&
      /^[0-9a-f]{32}$/.test(body.requestId) &&
      (!debt || (typeof body.tripId === "string" && uuid.test(body.tripId) &&
        typeof body.recipientId === "string" &&
        uuid.test(body.recipientId)))) &&
    !(check && typeof body.sessionId === "string" &&
      /^cs_test_[a-zA-Z0-9]+$/.test(body.sessionId))
  ) {
    return reply({ error: "invalid_request" }, 400);
  }

  try {
    const auth = await fetch(`${supabaseUrl}/auth/v1/user`, {
      headers: { authorization, apikey: supabaseKey },
    });
    if (!auth.ok) {
      return reply({ error: "sign_in" }, auth.status >= 500 ? 503 : 401);
    }
    const { id } = await auth.json();
    if (typeof id !== "string" || !id) return reply({ error: "sign_in" }, 401);
    const publishableKey = Deno.env.get("STRIPE_DEMO_PUBLISHABLE_KEY") ?? "";
    if (embedded && !/^pk_test_[a-zA-Z0-9_-]+$/.test(publishableKey)) {
      return reply({ error: "embedded_unavailable" }, 503);
    }

    let amount = 100;
    if (debt) {
      // The same plan drives the balance and enforces membership under this token.
      const balance = await fetch(
        `${supabaseUrl}/rest/v1/rpc/trip_settlement`,
        {
          method: "POST",
          headers: {
            authorization,
            apikey: supabaseKey,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({ p_trip: body.tripId }),
        },
      );
      if (!balance.ok) {
        return reply(
          { error: "balance_unavailable" },
          balance.status >= 500 ? 503 : 403,
        );
      }
      const plan = await balance.json();
      const proposal = plan.proposals?.find((row: Record<string, unknown>) =>
        row.payer_id === id && row.recipient_id === body.recipientId
      );
      if (plan.archived || !proposal || !(proposal.amount_cents > 0)) {
        return reply({ error: "debt_unavailable" }, 409);
      }
      amount = proposal.amount_cents;
      if (!Number.isSafeInteger(amount) || amount < 50 || amount > 999999999) {
        return reply({ error: "amount_unsupported" }, 422);
      }
    }

    const stripeHeaders = new Headers({ Authorization: `Bearer ${stripeKey}` });
    const endpoint = "https://api.stripe.com/v1/checkout/sessions";
    let response: Response;
    if (create) {
      const modePrefix = embedded
        ? "viajetogether-demo:embedded"
        : "viajetogether-demo";
      const debtSuffix = debt
        ? `:${body.tripId}:${body.recipientId}:${amount}`
        : "";
      stripeHeaders.set(
        "Idempotency-Key",
        `${modePrefix}:${id}:${body.requestId}${debtSuffix}`,
      );
      stripeHeaders.set("Content-Type", "application/x-www-form-urlencoded");
      response = await fetch(endpoint, {
        method: "POST",
        headers: stripeHeaders,
        body: new URLSearchParams({
          mode: "payment",
          "allowed_payment_method_types[0]": "card",
          "line_items[0][price_data][currency]": "eur",
          "line_items[0][price_data][unit_amount]": String(amount),
          "line_items[0][price_data][product_data][name]":
            "ViajeTogether · demostración académica",
          "line_items[0][quantity]": "1",
          ...(debt ? { "adaptive_pricing[enabled]": "false" } : {}),
          ...(embedded
            ? { ui_mode: "embedded_page", redirect_on_completion: "never" }
            : { success_url: returnUrl, cancel_url: returnUrl }),
          "metadata[demo_user]": id,
        }),
      });
    } else {
      response = await fetch(`${endpoint}/${body.sessionId}`, {
        headers: stripeHeaders,
      });
      if (response.status === 404) return reply({ error: "not_found" }, 404);
    }

    if (!response.ok) {
      const failure = await response.json().catch(() => null);
      const code = failure?.error?.code ?? failure?.error?.type;
      return reply({
        error: "stripe_unavailable",
        providerStatus: response.status,
        ...(typeof code === "string" && /^[a-z_]{1,60}$/.test(code)
          ? { providerCode: code }
          : {}),
      }, 502);
    }
    const session = await response.json();
    if (session.livemode !== false || session.metadata?.demo_user !== id) {
      return reply({ error: "not_found" }, 404);
    }
    if (embedded) {
      return reply({
        id: session.id,
        clientSecret: session.client_secret,
        publishableKey,
        amountCents: amount,
      });
    }
    if (create) {
      return reply({ id: session.id, url: session.url, amountCents: amount });
    }
    return reply({
      status: session.payment_status === "paid"
        ? "paid"
        : session.status === "expired"
        ? "expired"
        : "pending",
    });
  } catch {
    return reply({ error: "stripe_unavailable" }, 502);
  }
}

if (import.meta.main) Deno.serve(handleStripeDemo);
