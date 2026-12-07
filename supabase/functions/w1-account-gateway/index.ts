import { gateway } from "./gateway.ts";

const base = Deno.env.get("SUPABASE_URL");
const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

Deno.serve(gateway(
  () =>
    Boolean(
      base && anonKey && serviceKey &&
        Deno.env.get("HAVENLINE_W1_ACCOUNT_GATEWAY") === "enabled",
    ),
  async (token) => {
    const response = await fetch(base + "/auth/v1/user", {
      headers: { apikey: anonKey!, authorization: "Bearer " + token },
      redirect: "error",
      signal: AbortSignal.timeout(5000),
    });
    if (response.status === 401 || response.status === 403) return null;
    if (!response.ok) throw new Error("Auth unavailable");
    const user = await response.json();
    return typeof user.id === "string" ? { id: user.id } : null;
  },
  async (action, userId, request) => {
    const response = await fetch(base + "/rest/v1/rpc/" + action, {
      method: "POST",
      headers: {
        apikey: serviceKey!,
        authorization: "Bearer " + serviceKey!,
        "content-type": "application/json",
      },
      body: JSON.stringify({ p_user_id: userId, p_request: request }),
      redirect: "error",
      signal: AbortSignal.timeout(6000),
    });
    if (!response.ok) throw new Error("RPC unavailable");
    return await response.json();
  },
));
