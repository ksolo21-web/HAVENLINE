import { gateway } from "./gateway.ts";

const owner = "00000000-0000-4000-8000-000000000001";
const other = "00000000-0000-4000-8000-000000000002";
const quoteId = "00000000-0000-4000-8000-000000000003";
const proof = "a".repeat(64);

function assert(condition: unknown): asserts condition {
  if (!condition) throw new Error("Assertion failed");
}
function request(
  body: unknown,
  authorization = "Bearer owner",
  method = "POST",
): Request {
  return new Request("https://gateway.invalid", {
    method,
    body: method === "POST" ? JSON.stringify(body) : undefined,
    headers: { "content-type": "application/json", authorization },
  });
}
function setup(enabled = true, status = "ok") {
  const calls: unknown[][] = [];
  const handle = gateway(
    () => enabled,
    (token) => Promise.resolve(token === "owner" ? { id: owner } : null),
    (...args) => {
      calls.push(args);
      return Promise.resolve({ status, ok: status === "ok" });
    },
  );
  return { handle, calls };
}
const quote = {
  action: "quote_plot_gems",
  account_id: owner,
  offer_id: "fixture_plot",
};

Deno.test("disabled gateway ignores authenticated calls", async () => {
  const { handle, calls } = setup(false);
  const response = await handle(request(quote));
  assert(response.status === 503);
  assert((await response.json()).status === "pending");
  assert(calls.length === 0);
});

Deno.test("authenticated owner reaches exactly the intended RPC", async () => {
  const { handle, calls } = setup();
  const response = await handle(request(quote));
  assert(response.status === 200);
  assert(response.headers.get("cache-control") === "no-store");
  assert(
    JSON.stringify(calls) === JSON.stringify([[
      "quote_plot_gems",
      owner,
      { offer_id: "fixture_plot" },
    ]]),
  );
});

Deno.test("denies unauthenticated callers even with a matching account field", async () => {
  const { handle, calls } = setup();
  assert((await handle(request(quote, ""))).status === 401);
  assert((await handle(request(quote, "Bearer invalid"))).status === 401);
  assert(calls.length === 0);
});

Deno.test("authenticated caller cannot target a different account", async () => {
  const { handle, calls } = setup();
  assert(
    (await handle(request({ ...quote, account_id: other }))).status === 403,
  );
  assert(calls.length === 0);
});

Deno.test("arbitrary RPC, client grants, wrong price key and unsafe numeric input are rejected", async () => {
  const { handle, calls } = setup();
  for (
    const body of [
      { ...quote, action: "apply_verified_asset_delta" },
      { ...quote, action: "__proto__" },
      { ...quote, credit: 500 },
      { ...quote, offer_id: "a".repeat(4100) },
      {
        ...quote,
        action: "confirm_plot_gems",
        quote_id: quoteId,
        gems: 4,
        idempotency_key: "unbound",
      },
      {
        ...quote,
        action: "confirm_plot_gems",
        quote_id: quoteId,
        gems: 9007199254740992,
        idempotency_key: "plot_gems:" + owner + ":fixture_plot",
      },
    ]
  ) assert((await handle(request(body))).status === 400);
  assert((await handle(request(quote, "Bearer owner", "GET"))).status === 405);
  assert(calls.length === 0);
});

Deno.test("each action accepts its exact request and rejects forged completion fields", async () => {
  const { handle, calls } = setup();
  const purchase = {
    ...quote,
    action: "confirm_plot_gems",
    quote_id: quoteId,
    gems: 4,
    idempotency_key: "plot_gems:" + owner + ":fixture_plot",
  };
  const completion = {
    account_id: owner,
    action: "confirm_level_complete",
    level: 1,
    client_revision: 7,
    exit_receipt_hash: proof,
    idempotency_key: "level_complete:" + owner + ":1:" + proof,
  };
  const admission = {
    ...completion,
    action: "admit_next_level",
    idempotency_key: "admit_next_level:" + owner + ":1:" + proof,
  };
  for (const body of [purchase, completion, admission]) {
    assert((await handle(request(body))).status === 200);
  }
  for (
    const body of [
      { ...completion, grants: [{ kind: "gems", qty: 50 }] },
      { ...admission, sequence_seen: { ordinary: true } },
      { ...admission, idempotency_key: completion.idempotency_key },
      { ...completion, exit_receipt_hash: "forged" },
    ]
  ) assert((await handle(request(body))).status === 400);
  assert(
    JSON.stringify(calls.map((call) => call[0])) === JSON.stringify([
      "confirm_plot_gems",
      "confirm_level_complete",
      "admit_next_level",
    ]),
  );
});

Deno.test("server failure stays pending and returns no internal error or token", async () => {
  const handle = gateway(
    () => true,
    () => Promise.resolve({ id: owner }),
    () => Promise.reject(new Error("internal mock failure")),
  );
  const response = await handle(request(quote));
  const text = await response.text();
  assert(
    response.status === 503 && !text.includes("internal") &&
      !text.includes("Bearer"),
  );
  const denied = setup(true, "rejected");
  assert((await denied.handle(request(quote))).status === 422);
});

Deno.test("linked owner only, bounded replica, conflict and confirmed Auth deletion", async () => {
  let removed = 0;
  const handle = gateway(
    () => true,
    () => Promise.resolve({ id: owner, linked: true }),
    (action, id, fields) => {
      assert(id === owner);
      if (action === "prepare_account_deletion") {
        return Promise.resolve({
          status: "ready",
          owner,
        });
      }
      if (action === "read_replica") {
        return Promise.resolve({
          status: "ok",
          owner,
          revision: 2,
        });
      }
      assert(action === "write_replica" && fields.revision === 1);
      return Promise.resolve({ status: "conflict", owner, revision: 2 });
    },
    (id) => {
      assert(id === owner);
      return Promise.resolve(++removed === 2);
    },
  );
  const read = { account_id: owner, action: "read_replica" };
  const write = {
    ...read,
    action: "write_replica",
    revision: 1,
    checksum: "a".repeat(64),
    payload: JSON.stringify({
      version: 18,
      settlement: {},
      text: "a".repeat(6000),
    }),
  };
  assert((await handle(request(read))).status === 200);
  assert((await handle(request(write))).status === 409);
  assert((await handle(request({ ...write, revision: -1 }))).status === 400);
  assert((await handle(request({ ...write, payload: "{}" }))).status === 400);
  const del = { ...read, action: "delete_account", confirmation: "DELETE" };
  assert((await handle(request({ ...del, confirmation: "" }))).status === 400);
  assert(
    (await handle(request({ ...del, account_id: "other" }))).status === 403,
  );
  assert((await handle(request(del))).status === 503);
  const receipt = await (await handle(request(del))).json();
  assert(removed === 2 && receipt.status === "deleted" && receipt.receipt);
  const guest = gateway(
    () => true,
    () => Promise.resolve({ id: owner }),
    () => Promise.reject(),
  );
  for (const body of [read, write, del]) {
    assert((await guest(request(body))).status === 403);
  }
});
