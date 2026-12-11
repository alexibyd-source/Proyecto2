import { handleStripeDemo } from "./index.ts";

Deno.test("Stripe demo is sandbox-only and scoped to the signed-in user", async () => {
  const config = {
    STRIPE_DEMO_SECRET_KEY: "sk_test_example",
    STRIPE_DEMO_PUBLISHABLE_KEY: "pk_test_example",
    STRIPE_DEMO_RETURN_URL: "https://example.com/",
    SUPABASE_URL: "https://example.supabase.co",
    SUPABASE_ANON_KEY: "example",
  };
  const previous = Object.fromEntries(
    Object.keys(config).map((key) => [key, Deno.env.get(key)]),
  );
  const originalFetch = globalThis.fetch;
  const create = { action: "create", requestId: "a".repeat(32), amount: 5 };
  const status = { action: "status", sessionId: "cs_test_example" };
  const call = (body: object, token = "user-a") =>
    handleStripeDemo(
      new Request("https://example.com", {
        method: "POST",
        headers: { authorization: `Bearer ${token}` },
        body: JSON.stringify(body),
      }),
    );
  const expect = (condition: boolean, message: string) => {
    if (!condition) throw new Error(message);
  };
  const requests: { request: Request; body: string }[] = [];
  const tripId = "11111111-1111-4111-8111-111111111111";
  const recipientId = "22222222-2222-4222-8222-222222222222";
  let archived = false;
  try {
    for (const [key, value] of Object.entries(config)) Deno.env.set(key, value);
    globalThis.fetch = async (input, init) => {
      const request = new Request(input, init);
      if (request.url.endsWith("/auth/v1/user")) {
        const token = request.headers.get("authorization");
        return token === "Bearer invalid"
          ? Response.json({}, { status: 401 })
          : Response.json({ id: token?.slice(7) });
      }
      if (request.url.endsWith("/rest/v1/rpc/trip_settlement")) {
        expect(
          request.headers.get("authorization")?.startsWith("Bearer user-") ===
            true,
          "Balance lookup uses user permissions",
        );
        expect(
          (await request.json()).p_trip === tripId,
          "Use the requested trip",
        );
        return Response.json({
          archived,
          proposals: [{
            payer_id: "user-a",
            recipient_id: recipientId,
            amount_cents: 10000,
          }],
        });
      }
      requests.push({ request, body: await request.text() });
      return Response.json({
        id: "cs_test_example",
        url: "https://checkout.stripe.com/example",
        client_secret: "test-client-secret",
        livemode: false,
        payment_status: "paid",
        metadata: { demo_user: "user-a" },
      });
    };

    Deno.env.set("STRIPE_DEMO_SECRET_KEY", "sk_live_example");
    expect((await call(create)).status === 503, "Live keys must be rejected");
    expect(requests.length === 0, "Live mode must never call Stripe");
    Deno.env.set("STRIPE_DEMO_SECRET_KEY", config.STRIPE_DEMO_SECRET_KEY);
    expect((await call(create, "invalid")).status === 401, "Auth is required");
    expect((await call(create)).status === 200, "Checkout should start");
    expect((await call(create)).status === 200, "Checkout can be retried");
    const first = requests[0];
    expect(
      new URLSearchParams(first.body).get("allowed_payment_method_types[0]") ===
        "card",
      "Checkout must use the current card-only parameter",
    );
    expect(
      new URLSearchParams(first.body).get(
        "line_items[0][price_data][unit_amount]",
      ) === "100",
      "Amount must be server-owned",
    );
    const idempotencyKey = first.request.headers.get("Idempotency-Key");
    expect(
      idempotencyKey === `viajetogether-demo:user-a:${create.requestId}`,
      "Retry key must be scoped",
    );
    expect(
      requests[1].request.headers.get("Idempotency-Key") === idempotencyKey,
      "Retry must reuse the key",
    );
    const embedded = { ...create, action: "create_embedded" };
    Deno.env.delete("STRIPE_DEMO_PUBLISHABLE_KEY");
    expect(
      (await call(embedded)).status === 503,
      "Embedded Checkout requires a test publishable key",
    );
    Deno.env.set(
      "STRIPE_DEMO_PUBLISHABLE_KEY",
      config.STRIPE_DEMO_PUBLISHABLE_KEY,
    );
    const embeddedResult = await (await call(embedded)).json();
    expect(
      embeddedResult.clientSecret === "test-client-secret",
      "Embedded Checkout gets a session secret",
    );
    expect(
      embeddedResult.publishableKey === "pk_test_example",
      "Embedded Checkout gets only the public key",
    );
    const embeddedParams = new URLSearchParams(requests.at(-1)?.body);
    expect(
      embeddedParams.get("ui_mode") === "embedded_page" &&
        embeddedParams.get("redirect_on_completion") === "never" &&
        !embeddedParams.has("success_url"),
      "Embedded Checkout must complete in the balance",
    );
    const debt = {
      ...create,
      action: "create_embedded_debt",
      tripId,
      recipientId,
    };
    const debtResponse = await call(debt);
    expect(
      debtResponse.ok && (await debtResponse.json()).amountCents === 10000,
      "Use the €100 debt from the balance",
    );
    const checkout = requests.at(-1)!;
    expect(
      new URLSearchParams(checkout.body).get(
        "line_items[0][price_data][unit_amount]",
      ) === "10000",
      "Ignore a client-selected amount",
    );
    expect(
      (await call(debt, "user-b")).status === 409,
      "Reject another traveler's debt",
    );
    archived = true;
    expect((await call(debt)).status === 409, "Reject an archived trip");
    expect(requests.at(-1) === checkout, "Rejected debts never reach Stripe");
    expect(
      (await call(status, "user-b")).status === 404,
      "Status must be private",
    );
    expect(
      (await (await call(status)).json()).status === "paid",
      "Stripe must confirm payment",
    );
  } finally {
    globalThis.fetch = originalFetch;
    for (const [key, value] of Object.entries(previous)) {
      if (value === undefined) Deno.env.delete(key);
      else Deno.env.set(key, value);
    }
  }
});
