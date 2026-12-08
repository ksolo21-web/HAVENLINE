"""Run after w1_gateway.sql on the same disposable database."""
import concurrent.futures
import json
import os
import subprocess
import time

PLAYER = "00000000-0000-4000-8000-000000000003"
CROSS_FLOW_PLAYER = "00000000-0000-4000-8000-000000000006"
PSQL = ["psql", "-XAtq", "-v", "ON_ERROR_STOP=1"]


def sql(query, app_name="w1_gateway_test"):
    output = subprocess.check_output(
        PSQL,
        text=True,
        input=query,
        env={**os.environ, "PGAPPNAME": app_name},
    )
    return [line for line in output.splitlines() if line]


def quote(offer, player=PLAYER):
    return json.loads(sql(
        f"SET ROLE service_role; SELECT public.quote_plot_gems('{player}', '{{\"offer_id\":\"{offer}\"}}');"
    )[0])


def buy(offer, quoted, player=PLAYER):
    document = json.dumps({
        "offer_id": offer,
        "quote_id": quoted["quote_id"],
        "gems": quoted["gems"],
        "idempotency_key": f"plot_gems:{player}:{offer}",
    })
    return json.loads(sql(
        f"BEGIN; SET LOCAL lock_timeout='12s'; SET LOCAL ROLE service_role;"
        f"SELECT public.confirm_plot_gems('{player}', '{document}'); SELECT pg_sleep(0.3); COMMIT;",
        app_name="w1_gateway_confirm",
    )[0])


sql(f"""
INSERT INTO public.players VALUES ('{PLAYER}');
INSERT INTO havenline_internal.fixture_progress VALUES ('{PLAYER}',1,0,NULL,true,true);
INSERT INTO havenline_internal.fixture_balances VALUES ('{PLAYER}','gems',6);
""")
offers = ["fixture_plot", "fixture_plot_two"]
quotes = {offer: quote(offer) for offer in offers}
assert all(row["status"] == "ok" for row in quotes.values())
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as executor:
    results = list(executor.map(lambda offer: buy(offer, quotes[offer]), offers))
assert sorted(reply["status"] for reply in results) == ["ok", "rejected"], results
assert [reply["error"] for reply in results if reply["status"] == "rejected"] == ["quote_stale"], results
other_offer = offers[next(index for index, reply in enumerate(results) if reply["status"] == "rejected")]
updated_quote = quote(other_offer)
assert updated_quote["gems"] == 5, updated_quote
assert buy(other_offer, updated_quote)["error"] == "ledger_declined"
assert sql(f"SELECT count(*) FROM public.owned_asset_ledger WHERE user_id='{PLAYER}' AND delta=-4;") == ["1"]
assert sql(f"SELECT balance FROM havenline_internal.fixture_balances WHERE user_id='{PLAYER}' AND asset_key='gems';") == ["2"]
print("Competing sessions settled one purchase; the stale quote was refreshed to 5 and could not overdraw Gems.")

sql(f"""
INSERT INTO public.players VALUES ('{CROSS_FLOW_PLAYER}');
INSERT INTO havenline_internal.fixture_progress VALUES ('{CROSS_FLOW_PLAYER}',8,0,NULL,true,true);
INSERT INTO havenline_internal.fixture_balances VALUES ('{CROSS_FLOW_PLAYER}','gems',20);
""")
shore = "shore_approach"
base_quote = quote(shore, CROSS_FLOW_PLAYER)
assert base_quote["gems"] == 4

# Hold a verified axe purchase uncommitted, then verify the plot confirmation
# actually waits for that transaction before deciding whether its quote is stale.
with subprocess.Popen(PSQL, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) as axe:
    with concurrent.futures.ThreadPoolExecutor(max_workers=1) as executor:
        try:
            axe.stdin.write(
                f"BEGIN; SELECT havenline_internal.fixture_gem_purchase('{CROSS_FLOW_PLAYER}',8,'axe',"
                "'00000000-0000-4000-8000-000000000092',1); SELECT 'axe_locked';\n"
            )
            axe.stdin.flush()
            assert next(line.strip() for line in axe.stdout if line.strip()) == "axe_locked"
            purchase = executor.submit(buy, shore, base_quote, CROSS_FLOW_PLAYER)
            deadline = time.monotonic() + 5
            while not sql("SELECT 1 FROM pg_stat_activity WHERE application_name='w1_gateway_confirm' AND wait_event_type='Lock';"):
                assert time.monotonic() < deadline, "plot confirmation did not wait for the axe transaction"
                time.sleep(0.05)
            axe.stdin.write("COMMIT;\n\\q\n")
            axe.stdin.flush()
            assert purchase.result()["error"] == "quote_stale"
        finally:
            axe.stdin.close()
assert axe.returncode == 0
assert quote(shore, CROSS_FLOW_PLAYER)["gems"] == 5
assert sql(f"SELECT balance FROM havenline_internal.fixture_balances WHERE user_id='{CROSS_FLOW_PLAYER}' AND asset_key='gems';") == ["19"]
print("Plot confirmation waited behind an in-flight Gem axe checkout and invalidated its old quote.")
