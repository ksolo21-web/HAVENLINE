#!/usr/bin/env python3
"""Rubber chain overlay for draft PR #149 (design sim only).

Runs the UNCHANGED published sim (sim/economy_sim.py + sim/economy_w1.json, rev 7) and patches an
in-memory copy of the model after it is built:
  1. Option A chain time: +X s of attended work per rubber bundle (resin collection visit + attended
     smokehouse-rack cure). Applied to the handling seconds of every item that shows rubber bundles
     (L27 snow_truck, L31-50 bills). Bills, splits and the L1-10 pins are not touched.
  2. L31-40 rubber share delta: half of each L31-40 level's rubber bundles move back to fuel
     (item by item, displayed total unchanged). L27 and L41-50 untouched.
Usage: python3 sim/rubber_chain/rubber_chain_overlay.py --extra 5 --share 0.5 --runs 20 --seed 8501
"""
import argparse, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SIM = os.path.dirname(HERE)
sys.path.insert(0, SIM)
import economy_sim as es  # noqa: E402

DELTA_LEVELS = range(31, 41)


def rubber_by_level(m):
    return {lv["level"]: sum(v.get("rubber", 0) for _, v in lv["items"]) for lv in m.levels}


def apply_overlay(m, extra_s, share, resin_wood_eq=True):
    before = rubber_by_level(m)
    moved = {}
    for lv in m.levels:
        L = lv["level"]
        items = lv["items"]
        # 2. share delta
        if L in DELTA_LEVELS and before[L] > 0:
            target = int(round(before[L] * share))
            # spread the removal over items proportionally (largest remainder)
            idx = [i for i, (_, v) in enumerate(items) if v.get("rubber", 0) > 0]
            raw = {i: items[i][1]["rubber"] * share for i in idx}
            take = {i: int(math.floor(raw[i])) for i in idx}
            left = target - sum(take.values())
            for i in sorted(idx, key=lambda i: -(raw[i] - take[i])):
                if left <= 0:
                    break
                if take[i] < items[i][1]["rubber"]:
                    take[i] += 1
                    left -= 1
            new_items = []
            for i, (n, v) in enumerate(items):
                v = dict(v)
                t = take.get(i, 0)
                if t:
                    v["rubber"] -= t
                    if v["rubber"] == 0:
                        del v["rubber"]
                    v["fuel"] = v.get("fuel", 0) + t
                new_items.append((n, v))
            lv["items"] = items = new_items
            moved[L] = target
        # rebuild raw items and handling seconds from display items
        raw_items = []
        for name, v in items:
            raw, secs = {}, 0.0
            for k, q in v.items():
                r2, s2 = m.expand(k, q)
                secs += s2
                for kk, x in r2.items():
                    raw[kk] = raw.get(kk, 0) + x
            secs += extra_s * v.get("rubber", 0)
            raw_items.append((name, raw, secs))
        lv["raw_items"] = raw_items
        lv["bill"] = {k: sum(v.get(k, 0) for _, v in items) for k in es.DISPLAY}
        # NG1 / M1 effort metrics: add the chain's extra seconds to rubber's wood-equivalent
        if extra_s and resin_wood_eq:
            wspd = m.secs_per_display("wood", L)
            lv["wood_eq"] += sum(v.get("rubber", 0) for _, v in items) * extra_s / wspd
            cnames = lv.get("content", [])
            lv["content_wood_eq"] += sum(v.get("rubber", 0) for n, v in items if n in cnames or n.split("_step")[0] in cnames) * extra_s / wspd
            lv["gross_min"] += sum(v.get("rubber", 0) for _, v in items) * extra_s / 60
    after = rubber_by_level(m)
    return before, after, moved


# ---- raid exposure of the resin taps (Kaleb pick 3) ----
# From L26 (tap kit built) the resin taps outside the palisade take TAP_SHARE of the raid's gate-side
# damage. The slice is moved off the gate, so total raid damage is unchanged. The gate keeps its own failed
# rule, evaluated on the damage it still takes. A broken tap (0 HP) is repaired, never rebought, and is NOT
# a W3 failed-raid site. Tap repair = ceil(0.35 x tap kit price x missing/max) per material, no free repair.
# This is a verbatim copy of Run.apply_damage (rev 7) with only the tap block added.
TAP_KIT_PRICE = {"wood": 20, "stone": 10}
TAP_HP = 24.0          # tap set (3 taps), same HP as the saw
TAP_SHARE = 0.10       # of the gate-side damage
TAP_FROM = 26
RAID_STATS = {"raids_l26plus": 0, "tap_hit": 0, "tap_broken": 0, "tap_repair_b": 0.0}


def install_tap_raids(tap_share=TAP_SHARE):
    def apply_damage(self, dmg, forced, st):
        m, c, rp = self.m, self.m.c, self.m.p["raid"]
        maxhp = dict(c["site_max_hp"])
        for row in rp.get("gate_hp_by_band", []):
            if self.level >= row["from_level"]:
                maxhp["gate"] = row["hp"]
        bonus = sum(e["effect"].get("gate_hp_pct", 0) for l2 in range(11, 51) for e in m.content_at(l2) if e["name"] in self.built)
        if bonus:
            maxhp["gate"] = int(round(maxhp["gate"] * (1 + bonus / 100)))
        gs = rp["gate_share"]
        if not self.det and rp.get("gate_share_jitter"):
            gs += self.rng.uniform(-rp["gate_share_jitter"], rp["gate_share_jitter"])
        gate_dmg = dmg * gs
        inner = dmg - gate_dmg
        bills, rebuys, failed = [], [], False
        tap_on = self.level >= TAP_FROM and tap_share > 0
        tap_dmg = gate_dmg * tap_share if tap_on else 0.0
        gate_dmg_left = gate_dmg - tap_dmg
        gate_missing = min(maxhp["gate"], round(gate_dmg_left))
        if forced:
            gate_missing = maxhp["gate"]
        if gate_missing >= maxhp["gate"]:
            failed = True
        if gate_missing > 0:
            bills.append(("gate", {"wood": math.ceil(gate_missing / 4), "stone": math.ceil(gate_missing / 12)}))
        if tap_on:
            RAID_STATS["raids_l26plus"] += 1
            tmiss = min(TAP_HP, round(tap_dmg))
            if tmiss > 0:
                f = m.r["repair_fraction"] * tmiss / TAP_HP
                tb = {k: math.ceil(f * v) for k, v in TAP_KIT_PRICE.items()}
                bills.append(("resin_taps", tb))
                RAID_STATS["tap_hit"] += 1
                RAID_STATS["tap_repair_b"] += sum(tb.values())
                if tmiss >= TAP_HP:
                    RAID_STATS["tap_broken"] += 1
        targets = [e for e in es.EQUIP if e in self.owned and e not in self.destroyed and (e != "truck" or st["truck"])]
        hit = {}
        if targets and inner > 0:
            if self.det:
                for e in targets:
                    hit[e] = inner / len(targets)
            else:
                for _ in range(int(round(inner / 4))):
                    e = self.rng.choice(targets)
                    hit[e] = hit.get(e, 0) + 4
        if forced:
            self.forced_done = True
            for e in ("hearth", "tower", "cooker", "truck"):
                if e in targets:
                    hit[e] = 10 ** 6
        for e, h in hit.items():
            mx = c["truck_max_hp"] if e == "truck" else maxhp[e]
            missing = min(mx, round(h))
            if missing >= mx:
                failed = True
                self.destroyed.add(e)
                rebuys.append((e, m.raw_price(m.r["rebuy_l1"][e])))
            elif missing / mx > m.r["repair_free_at_or_below"]:
                price = m.tower_level_price(st["tower_level"]) if e == "tower" else m.r["rebuy_l1"][e]
                hook = m.p.get("equipment_level_hook", {})
                if hook.get("enabled") and e != "tower":
                    lvl = hook["equipment_level_by_level"][min(self.level, 50) - 1]
                    price = hook["upgrade_price_by_item_level"][e][lvl - 1]
                f = m.r["repair_fraction"] * missing / mx
                bills.append((e, m.raw_price({k: math.ceil(f * v) for k, v in price.items() if v})))
        gone = {e for e, _ in rebuys}
        self.last_wipe = bool(targets) and ({"hearth", "tower"} <= gone or gone >= set(targets))
        return {"failed": failed, "bills": bills, "rebuys": rebuys}

    es.Run.apply_damage = apply_damage


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--extra", type=float, default=0.0, help="extra attended seconds per rubber bundle")
    ap.add_argument("--share", type=float, default=0.0, help="fraction of L31-40 rubber bundles moved to fuel")
    ap.add_argument("--runs", type=int, default=20)
    ap.add_argument("--seed", type=int, default=8501)
    ap.add_argument("--tap-share", type=float, default=TAP_SHARE)
    ap.add_argument("--tap-raids", action="store_true", help="raids can hit the resin taps (10%% of gate-side damage moved to the taps)")
    a, rest = ap.parse_known_args()
    orig_init = es.Model.__init__
    report = {}

    def init(self, d):
        orig_init(self, d)
        report["ba"] = apply_overlay(self, a.extra, a.share)

    es.Model.__init__ = init
    if a.tap_raids:
        install_tap_raids(a.tap_share)
    sys.argv = [os.path.join(SIM, "economy_sim.py")] + rest + ["--runs", str(a.runs), "--seed", str(a.seed)]
    rc = es.main()
    if a.tap_raids:
        print("TAP RAID STATS", RAID_STATS)
    if "ba" in report:
        b, af, mv = report["ba"]
        print(f"OVERLAY extra={a.extra:g}s share={a.share:g}")
        print("L  rubber_before rubber_after moved_to_fuel")
        for L in range(27, 51):
            if b[L] or af[L]:
                print(L, b[L], af[L], mv.get(L, 0))
    return rc


if __name__ == "__main__":
    sys.exit(main())
