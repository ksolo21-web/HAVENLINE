type Principal = { id: string; linked?: boolean };
type Call = (
  action: string,
  userId: string,
  request: RequestFields,
) => Promise<unknown>;
type RequestFields = Record<string, string | number>;

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const OFFER = /^[a-zA-Z0-9_]{1,80}$/;
const HASH = /^[0-9a-f]{64}$/;
const MAX_BODY = 4096;

const actions = {
  read_replica: [],
  write_replica: ["revision", "checksum", "payload"],
  delete_account: ["confirmation"],
  quote_plot_gems: ["offer_id"],
  confirm_plot_gems: ["offer_id", "quote_id", "gems", "idempotency_key"],
  confirm_level_complete: [
    "level",
    "exit_receipt_hash",
    "client_revision",
    "idempotency_key",
  ],
  admit_next_level: [
    "level",
    "exit_receipt_hash",
    "client_revision",
    "idempotency_key",
  ],
} as const;
type Action = keyof typeof actions;

function json(body: unknown, status = 200): Response {
  return Response.json(body, {
    status,
    headers: {
      "cache-control": "no-store",
      "x-content-type-options": "nosniff",
    },
  });
}

function rejected(error: string, status: number): Response {
  return json({ status: "rejected", ok: false, error }, status);
}

function pending(status: number): Response {
  return json(
    { status: "pending", ok: false, error: "service_unavailable" },
    status,
  );
}

function record(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

async function readJson(request: Request): Promise<unknown> {
  if (
    !request.headers.get("content-type")?.toLowerCase().startsWith(
      "application/json",
    )
  ) {
    throw new Error("Expected JSON");
  }
  const reader = request.body?.getReader();
  if (!reader) throw new Error("Missing body");
  const decoder = new TextDecoder("utf-8", { fatal: true });
  let length = 0;
  let body = "";
  try {
    for (;;) {
      const chunk = await reader.read();
      if (chunk.done) {
        const value = JSON.parse(body + decoder.decode());
        if (length > MAX_BODY && value?.action !== "write_replica") {
          throw new Error("Body exceeds limit");
        }
        return value;
      }
      length += chunk.value.length;
      if (length > 2 * 1048576 + MAX_BODY) {
        await reader.cancel();
        throw new Error("Body exceeds limit");
      }
      body += decoder.decode(chunk.value, { stream: true });
    }
  } finally {
    reader.releaseLock();
  }
}

function validFields(
  action: Action,
  userId: string,
  body: Record<string, unknown>,
): RequestFields | null {
  const keys: readonly string[] = actions[action];
  if (
    Object.keys(body).length !== keys.length + 2 ||
    keys.some((key) => !Object.hasOwn(body, key))
  ) return null;

  if (action === "read_replica") return {};
  if (action === "delete_account") {
    return body.confirmation === "DELETE" ? {} : null;
  }
  if (action === "write_replica") {
    const { revision, checksum, payload } = body;
    if (
      typeof revision !== "number" || !Number.isSafeInteger(revision) ||
      revision < 0 || revision >= Number.MAX_SAFE_INTEGER ||
      typeof checksum !== "string" || !HASH.test(checksum) ||
      typeof payload !== "string" ||
      new TextEncoder().encode(payload).length > 1048576
    ) return null;
    try {
      const snapshot = JSON.parse(payload);
      if (snapshot?.version !== 18 || !record(snapshot.settlement)) return null;
    } catch {
      return null;
    }
    return { revision, checksum, payload };
  }
  if (action === "quote_plot_gems" || action === "confirm_plot_gems") {
    const offer = body.offer_id;
    if (typeof offer !== "string" || !OFFER.test(offer)) return null;
    if (action === "quote_plot_gems") return { offer_id: offer };
    const key = "plot_gems:" + userId + ":" + offer;
    const quote = body.quote_id;
    const gems = body.gems;
    if (
      body.idempotency_key !== key || typeof quote !== "string" ||
      !UUID.test(quote) ||
      typeof gems !== "number" || !Number.isSafeInteger(gems) || gems <= 0 ||
      gems > 2147483647
    ) {
      return null;
    }
    return { offer_id: offer, quote_id: quote, gems, idempotency_key: key };
  }
  const level = body.level;
  const hash = body.exit_receipt_hash;
  const revision = body.client_revision;
  if (
    typeof level !== "number" || !Number.isSafeInteger(level) || level < 1 ||
    level > 50 ||
    typeof hash !== "string" || !HASH.test(hash) ||
    typeof revision !== "number" || !Number.isSafeInteger(revision) ||
    revision < 0
  ) return null;
  const prefix = action === "confirm_level_complete"
    ? "level_complete"
    : "admit_next_level";
  const key = [prefix, userId, level, hash].join(":");
  if (body.idempotency_key !== key) return null;
  return {
    level,
    exit_receipt_hash: hash,
    client_revision: revision,
    idempotency_key: key,
  };
}

export function gateway(
  enabled: () => boolean,
  verify: (token: string) => Promise<Principal | null>,
  call: Call,
  remove?: (id: string) => Promise<boolean>,
): (request: Request) => Promise<Response> {
  return async (request) => {
    if (request.method !== "POST") return rejected("invalid_method", 405);
    if (!enabled()) return pending(503);
    const authorization = request.headers.get("authorization") ?? "";
    const bearer = /^Bearer ([A-Za-z0-9._-]+)$/i.exec(authorization);
    if (!bearer || bearer[1].length > 8192) {
      return rejected("unauthorized", 401);
    }
    let body: unknown;
    try {
      body = await readJson(request);
    } catch {
      return rejected("invalid_request", 400);
    }
    if (
      !record(body) || typeof body.action !== "string" ||
      !Object.hasOwn(actions, body.action)
    ) {
      return rejected("invalid_request", 400);
    }
    try {
      const principal = await verify(bearer[1]);
      if (!principal || !UUID.test(principal.id)) {
        return rejected("unauthorized", 401);
      }
      if (principal.id !== body.account_id) {
        return rejected("account_mismatch", 403);
      }
      const action = body.action as Action;
      const fields = validFields(action, principal.id, body);
      if (!fields) return rejected("invalid_request", 400);
      if (
        action === "delete_account" || action === "read_replica" ||
        action === "write_replica"
      ) {
        if (!principal.linked) return rejected("linked_account_required", 403);
        if (action === "delete_account") {
          const ready = await call(
            "prepare_account_deletion",
            principal.id,
            {},
          );
          if (
            !record(ready) || ready.status !== "ready" ||
            ready.owner !== principal.id || !remove ||
            !await remove(principal.id)
          ) return pending(503);
          return json({
            status: "deleted",
            owner: principal.id,
            receipt: crypto.randomUUID(),
          });
        }
      }
      const result = await call(action, principal.id, fields);
      if (!record(result)) return pending(503);
      if (action === "write_replica" && result.status === "conflict") {
        return json(result, 409);
      }
      if (result.status === "ok") return json(result);
      if (result.status === "rejected") return json(result, 422);
      return pending(503);
    } catch {
      return pending(503);
    }
  };
}
