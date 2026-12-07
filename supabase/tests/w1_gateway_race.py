"""Run after w1_gateway.sql on the same disposable database."""
import concurrent.futures
import json
import subprocess

PLAYER = "00000000-0000-4000-8000-000000000003"


def sql(query):
    output = subprocess.check_output(
        ["psql", "-XAtq", "-v", "ON_ERROR_STOP=1"],
        text=True,
        input=query,
    )
    return [line for line in output.splitlines() if line]


def quote(offer):
    return json.loads(sql(
        f"SET ROLE service_role; SELECT public.quote_plot_gems('{PLAYER}', '{{\"offer_id\":\"{offer}\"}}');"
    )[0])


def buy(offer, quote_id):
    document = json.dumps({
        "offer_id": offer,
        "quote_id": quote_id,
        "gems": 4,
        "idempotency_key": f"plot_gems:{PLAYER}:{offer}",
    })
    return json.loads(sql(
        f"BEGIN; SET LOCAL ROLE service_role; SELECT public.confirm_plot_gems('{PLAYER}', '{document}'); "
        "SELECT pg_sleep(0.3); COMMIT;"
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
    results = list(executor.map(lambda offer: buy(offer, quotes[offer]["quote_id"]), offers))
assert sorted(reply["status"] for reply in results) == ["ok", "rejected"], results
assert sql(f"SELECT count(*) FROM public.owned_asset_ledger WHERE user_id='{PLAYER}' AND delta=-4;") == ["1"]
assert sql(f"SELECT balance FROM havenline_internal.fixture_balances WHERE user_id='{PLAYER}' AND asset_key='gems';") == ["2"]
print("Two sessions competing for an insufficient joint balance settled exactly one purchase.")
