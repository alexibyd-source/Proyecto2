import { administerAccount } from "./index.ts";

Deno.test("account actions are gated by the user's active admin session", async () => {
  const env = {
    SUPABASE_URL: "https://example.supabase.co",
    SUPABASE_ANON_KEY: "public-test",
    SUPABASE_SERVICE_ROLE_KEY: "backend-test",
  };
  const previous = Object.entries(env).map(([name]) =>
    [name, Deno.env.get(name)] as const
  );
  const originalFetch = globalThis.fetch;
  const actor = "12345678-0000-4000-8000-012345678901";
  const target = "23456789-0000-4000-8000-012345678901";
  const updates: unknown[] = [];
  const audits: unknown[] = [];
  const check = (condition: boolean, message: string) => {
    if (!condition) throw new Error(message);
  };
  try {
    for (const [name, value] of Object.entries(env)) Deno.env.set(name, value);
    globalThis.fetch = async (input, init) => {
      const request = new Request(input, init);
      if (request.url.endsWith("/rpc/admin_account_actor")) {
        check(
          request.headers.get("apikey") === env.SUPABASE_ANON_KEY,
          "The authorization RPC must use the caller's permissions.",
        );
        const { p_user } = await request.json();
        return request.headers.get("authorization") === "Bearer admin" &&
            p_user === target
          ? Response.json(actor)
          : Response.json({}, { status: 403 });
      }
      check(
        request.headers.get("apikey") === env.SUPABASE_SERVICE_ROLE_KEY,
        "An account update requires server credentials.",
      );
      if (request.url.endsWith("/admin/users/" + target)) {
        updates.push((await request.json()).ban_duration);
        return Response.json({});
      }
      audits.push(await request.json());
      return Response.json({});
    };
    const call = (token: string, userId: string, block: boolean) =>
      administerAccount(
        new Request("https://example.com", {
          method: "POST",
          headers: { authorization: `Bearer ${token}` },
          body: JSON.stringify({ userId, block }),
        }),
      );
    check(
      (await call("normal", target, true)).status === 403,
      "User without role must be rejected.",
    );
    check(
      (await call("admin", actor, true)).status === 403,
      "Admin cannot block themself.",
    );
    check(
      updates.length === 0 && audits.length === 0,
      "Unauthorized requests must never reach an administrative operation.",
    );
    check((await call("admin", target, true)).ok, "Admin can block account.");
    check(
      (await call("admin", target, false)).ok,
      "Admin can unblock account.",
    );
    check(
      JSON.stringify(updates) === '["876000h","none"]',
      "Send both operations to Supabase Auth.",
    );
    check(
      JSON.stringify(audits[0]) ===
        JSON.stringify({ p_actor: actor, p_user: target, p_block: true }),
      "Audit must use the verified actor.",
    );
  } finally {
    globalThis.fetch = originalFetch;
    for (const [name, value] of previous) {
      if (value === undefined) Deno.env.delete(name);
      else Deno.env.set(name, value);
    }
  }
});
