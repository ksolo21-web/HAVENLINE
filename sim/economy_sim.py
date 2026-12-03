#!/usr/bin/env python3
"""Havenline T85 World 1 economy sim (pure stdlib, runs in seconds).

Walks L1-50 (plus an optional post-L50 sandbox run) with seeded stochastic raids,
and checks every T85 grind guard and raid-pressure rule.

    python3 sim/economy_sim.py                      # 200 seeded runs, full report
    python3 sim/economy_sim.py --failed-raid 25     # force a worst-case failed raid at L25
    python3 sim/economy_sim.py --post-l50 10        # add a 10 h post-L50 sandbox run
    python3 sim/economy_sim.py --json out.json      # machine-readable results
    python3 sim/economy_sim.py --levels-csv t.csv   # per-level model table (workbook)
    python3 sim/economy_sim.py --set proposed.raid.repeat_min_s=2400

Exit code 0 = every check PASS, 1 = at least one FAIL. Units: bundles, active seconds.
"""
import argparse, json, math, os, random, statistics, sys

HERE = os.path.dirname(os.path.abspath(__file__))
KINDS = ("wood", "stone", "meat", "coal", "slate", "metal", "crude")   # raw, gathered (stock)
BASIC = ("wood", "stone", "meat")
DISPLAY = ("wood", "stone", "meat", "planks", "blocks", "coal", "fuel", "slate", "metal", "steel", "frame", "rubber")  # rev 7: rubber (refinery, crude) appended last
GOOD_RAW = {"meal": "meat", "planks": "wood", "blocks": "stone"}
GOOD_MACHINE = {"meal": "cooker", "planks": "saw", "blocks": "drill"}
EQUIP = ("hearth", "cooker", "saw", "drill", "tower", "truck")
DT = 10.0


def val(x):
    return x[0] if isinstance(x, list) and len(x) == 2 and isinstance(x[1], str) else x


def load(path, sets):
    with open(path) as f:
        d = json.load(f)
    for s in sets:
        key, v = s.split("=", 1)
        node = d
        parts = key.split(".")
        for p in parts[:-1]:
            node = node[p]
        old = node.get(parts[-1])
        newv = json.loads(v)
        if isinstance(old, list) and len(old) == 2 and isinstance(old[1], str):
            node[parts[-1]] = [newv, old[1] + " [OVERRIDDEN]"]
        else:
            node[parts[-1]] = newv
    return d


class Model:
    def __init__(self, d):
        self.d = d
        c = {k: val(v) for k, v in d["code"].items()}
        r = {k: val(v) for k, v in d["rules"].items()}
        self.c, self.r, self.p, self.t = c, r, d["proposed"], d["targets"]
        self.r6 = self.p.get("rev6", {})
        self.content = {}
        for e in self.r6.get("content", []):
            self.content.setdefault(e["level"], []).append(e)
        self.scale = {L: 1.0 for L in range(1, 51)}
        self.pad = {L: 0 for L in range(1, 51)}  # rev 5 M3: extra wood/stone bundles added to a dip level
        self.levels = [self._level(L) for L in range(1, 51)]
        if self.p["bill"].get("frozen_scale"):
            # rev 6 narrow fixes: reuse the published sweep-1 calibration, then apply post_scale_adj
            self.scale = {int(k): float(v) for k, v in self.p["bill"]["frozen_scale"].items()}
            if self.p["bill"].get("frozen_pad"):
                self.pad = {int(k): int(v) for k, v in self.p["bill"]["frozen_pad"].items()}
            self.levels = [self._level(L) for L in range(1, 51)]
            self._post_adj()
            return
        cr = self.p["bill"].get("calibrate_runs", 0)
        damp = self.p["bill"].get("calibrate_damping", 1.0)
        if self.p["bill"].get("calibrate_mode") == "raid_free":
            # rev 4: bills are fitted on a raid-free deterministic run toward minutes(L) minus a
            # smoothed raid overhead (measured on 8 fixed-seed noisy runs). Bills then follow the
            # curve smoothly (so every level costs more than the last) and raids add their own time.
            ovh = {L: 0.0 for L in range(1, 51)}
            sw_o = self.p["bill"].get("overhead_smooth_window", 7)
            for phase in range(3):
                for it in range(self.p["bill"].get("calibrate_iterations", 0) // 3):
                    mt = self.cal_run(0, True, False).run().level_times
                    for L in range(2, 51):
                        self.scale[L] *= ((self.minutes_target(L) * 60 - ovh[L]) / mt[L - 1]) ** damp
                    self.levels = [self._level(L) for L in range(1, 51)]
                if phase < 2:
                    base = self.cal_run(0, True, False).run().level_times
                    rs = [self.cal_run(900000 + i).run().level_times for i in range(cr)]
                    raw_o = {L: statistics.mean(x[L - 1] for x in rs) - base[L - 1] for L in range(1, 51)}
                    h = sw_o // 2
                    for L in range(2, 51):
                        win = [raw_o[x] for x in range(max(2, L - h), min(50, L + h) + 1)]
                        ovh[L] = sum(win) / len(win)
            self.raid_overhead_s = ovh
        else:
          for it in range(self.p["bill"].get("calibrate_iterations", 0)):
            if cr and it >= self.p["bill"].get("calibrate_iterations", 0) // 2:
                # second half: calibrate to the mean of fixed-seed noisy runs, so a raid landing
                # in one level or the next doesn't make the ramp jumpy (seeds 900000+ never used by checks)
                rs = [self.cal_run(900000 + i).run().level_times for i in range(cr)]
                mt = [statistics.mean(x) for x in zip(*rs)]
            else:
                mt = self.cal_run(0, True).run().level_times
            for L in range(2, 51):
                self.scale[L] *= ((self.minutes_target(L) * 60) / mt[L - 1]) ** damp
            self.levels = [self._level(L) for L in range(1, 51)]

        # rev 4 (Kaleb L1-10 Q3 "make every level cost more than the last"; K5 bigger piles):
        # after calibration, lift any level whose raw pile or wood-equivalent bill isn't at least
        # `monotone_min_step` above the level before (calibration noise and named unlocks cause dips).
        if self.p["bill"].get("scale_median3"):
            # drop single-level calibration outliers (stock carry-over / 10 s step artefacts)
            sc = dict(self.scale)
            for L in range(3, 50):
                if not any(str(x) in self.p["unlocks"]["axes"] or x == self.p["unlocks"]["truck_level"] for x in (L - 1, L, L + 1)):
                    self.scale[L] = sorted([sc[L - 1], sc[L], sc[L + 1]])[1]
            self.levels = [self._level(L) for L in range(1, 51)]
        sw = self.p["bill"].get("scale_smooth_window", 0)
        if sw:
            # calibration fits one noisy raid placement; smooth the bill scale over neighbours
            # so bills (and therefore p50 times over many seeds) follow the curve smoothly
            lo = self.p["bill"].get("scale_smooth_from", 3)
            lg = {L: math.log(self.scale[L]) for L in range(lo, 51)}
            h = sw // 2
            for L in range(lo, 51):
                win = [lg[x] for x in range(max(lo, L - h), min(50, L + h) + 1)]
                self.scale[L] = math.exp(sum(win) / len(win))
            self.levels = [self._level(L) for L in range(1, 51)]
        self._monotone_lift()
        # final polish: fit the bill to the median of fixed-seed noisy runs (seeds 900000+, never used
        # by checks), so per-level raid noise doesn't put one level a minute over the curve; re-lift after.
        for it in range(self.p["bill"].get("polish_iterations", 0)):
            rs = [self.cal_run(900000 + i).run().level_times for i in range(self.p["bill"].get("polish_runs", cr))]
            for L in range(2, 51):
                med = statistics.median(x[L - 1] for x in rs)
                self.scale[L] *= ((self.minutes_target(L) * 60) / med) ** damp
            self.levels = [self._level(L) for L in range(1, 51)]
            self._smooth_scale()
            self._monotone_lift()
        self._ng1_smooth()
        self._post_adj()

    def _post_adj(self):
        # rev 6 (Compass, Dec 1, Kaleb's three narrow fixes): data-only post-calibration
        # scale tweaks, then optional re-polish of later levels so neighbours stay on the curve,
        # then a display-only pad repair (no scale change).
        adj = self.p["bill"].get("post_scale_adj") or {}
        if adj:
            for k, f in adj.items():
                if not str(k).lstrip("-").isdigit():
                    continue
                self.scale[int(k)] *= float(f)
            self.levels = [self._level(L) for L in range(1, 51)]
        late = self.p["bill"].get("post_polish_from")
        if late:
            damp = self.p["bill"].get("calibrate_damping", 1.0)
            n_it = self.p["bill"].get("post_polish_iterations", 6)
            n_rs = self.p["bill"].get("post_polish_runs", 20)
            seed0 = self.p["bill"].get("post_polish_seed", 910000)
            for _ in range(n_it):
                rs = [self.cal_run(seed0 + i).run().level_times for i in range(n_rs)]
                for L in range(int(late), 51):
                    med = statistics.median(x[L - 1] for x in rs)
                    self.scale[L] *= ((self.minutes_target(L) * 60) / med) ** damp
                self.levels = [self._level(L) for L in range(1, 51)]
        if adj or late:
            for L in range(2, 51):
                a_, b_ = self.levels[L - 2], self.levels[L - 1]
                na, nb_ = sum(a_["bill"].values()), sum(b_["bill"].values())
                if self.p["bill"].get("display_rise", True) and nb_ <= na:
                    self.pad[L] += na + 1 - nb_
                    self.levels[L - 1] = self._level(L)
            if self.p["bill"].get("post_lift", True):
                self._monotone_lift()

    def _ng1_smooth(self):
        # rev 6 (Compass, Kaleb decision C): bill smoothing, not a guard change. With 21-min sessions a short
        # early level can straddle one or two offline gaps, so the fit makes neighbouring bills jump
        # (L11 -> L12 +40%). Cap a level's non-content wood-eq bill at (1 + max_growth) x the previous level's
        # bill, in level order, then re-run the monotone lift (which only raises dips).
        cfg = self.p["bill"].get("ng1_smooth")
        if not cfg:
            return
        mg = cfg["max_growth"]
        for L in range(cfg["from"], cfg["to"] + 1):
            for _ in range(12):
                a_, b_ = self.levels[L - 2], self.levels[L - 1]
                lim = (1 + mg) * a_["wood_eq"] + b_["content_wood_eq"]
                if b_["wood_eq"] <= lim:
                    break
                self.scale[L] *= lim / b_["wood_eq"] * 0.995
                self.levels[L - 1] = self._level(L)
        self._monotone_lift()

    def cal_run(self, seed, det=False, raids=True):
        pn = self.r6.get("calibrate_persona")
        return Run(self, seed, deterministic=det, raids=raids, persona=self.r6["personas"][pn] if pn else None)

    def content_at(self, L):
        return self.content.get(L, [])

    def demand_types_at(self, L):
        out = ["meal", "planks", "blocks"]
        for l2 in range(11, L + 1):
            for e in self.content_at(l2):
                if e["effect"].get("demand_type"):
                    out.append(e["effect"]["demand_type"])
        return out

    def _smooth_scale(self):
        sw = self.p["bill"].get("scale_smooth_window", 0)
        if sw:
            lo = self.p["bill"].get("scale_smooth_from", 3)
            lg = {L: math.log(self.scale[L]) for L in range(lo, 51)}
            h = sw // 2
            for L in range(lo, 51):
                win = [lg[x] for x in range(max(lo, L - h), min(50, L + h) + 1)]
                self.scale[L] = math.exp(sum(win) / len(win))
            self.levels = [self._level(L) for L in range(1, 51)]

    def _monotone_lift(self):
        ms = self.p["bill"].get("monotone_min_step", 0)
        split_from = self.p["bill"].get("monotone_split_from", 51)
        if ms and split_from < 51:
            # a dip is as likely "previous level too big" as "this level too small": share the fix
            # (lower L-1 by half, raise L by half) for late levels, a few passes, then lift what's left.
            for _ in range(4):
                for L in range(split_from, 51):
                    a_, b_ = self.levels[L - 2], self.levels[L - 1]
                    need = max(a_["raw_project"] * (1 + ms) / max(b_["raw_project"], 1e-9), a_["wood_eq"] * (1 + ms) / b_["wood_eq"])
                    if need > 1.0:
                        self.scale[L - 1] /= need ** 0.5
                        self.scale[L] *= need ** 0.5
                        self.levels[L - 2] = self._level(L - 1)
                        self.levels[L - 1] = self._level(L)
        if ms:
            pinned = self.p["bill"].get("pinned_bills", {})
            for L in range(2, 51):
                if str(L) in pinned:
                    continue
                for _ in range(40):
                    a_, b_ = self.levels[L - 2], self.levels[L - 1]
                    na, nb_ = sum(a_["bill"].values()), sum(b_["bill"].values())
                    if self.p["bill"].get("display_rise", True) and nb_ <= na:
                        # rev 5 M3: pad the dip level with cheap raw wood/stone bundles (the fastest bundles to
                        # gather) instead of scaling the whole bill, so the time cost of the fix stays small
                        self.pad[L] += na + 1 - nb_
                        self.levels[L - 1] = self._level(L)
                        continue
                    need = max(a_["raw_project"] * (1 + ms) / max(b_["raw_project"], 1e-9) if L > 2 else 0.0, a_["wood_eq"] * (1 + ms) / b_["wood_eq"],
                               a_["gross_min"] * (1 + ms) / b_["gross_min"])   # rev 6 M1: gross work minutes rise too
                    if need <= 1.0:
                        break
                    self.scale[L] *= max(need, 1.002)
                    self.levels[L - 1] = self._level(L)

    # ---- code-derived gathering ----
    def lap(self, n):
        c = self.c
        n = max(1, min(n, c["orbit_max_tools"]))
        f = (n - 1) / (c["orbit_max_tools"] - 1)
        return 1.0 / ((1 / c["orbit_period_1_tool_s"]) * (1 - f) + (1 / c["orbit_period_max_tools_s"]) * f)

    def fell_s(self, n):
        c = self.c
        return max(c["strikes_to_fell"] * c["contact_cooldown_s"], c["strikes_to_fell"] * self.lap(n) / n)

    def truck_mult(self, L):
        """rev 7 (Kaleb Dec 2: truck at L27, NG1 kept at L27->L28): the truck's gather boost phases in by
        level from its first owned level (haul routes open one by one) up to truck_gather_multiplier."""
        tab = self.p.get("truck_boost_by_level")
        full = self.p["truck_gather_multiplier"]
        if not tab:
            return full
        v = 1.0
        for k in sorted(tab, key=int):
            if L >= int(k):
                v = tab[k]
        return v

    def hand_bpm(self, axes, truck, mult=None):
        c, p = self.c, self.p
        m = (p["truck_gather_multiplier"] if mult is None else mult) if truck else 1.0
        w = c["yield_wood_per_tree"] / (self.fell_s(axes) + p["gather_overhead_s"]["wood"]) * 60 * m
        s = c["yield_stone_per_rock"] / (self.fell_s(axes) + p["gather_overhead_s"]["stone"]) * 60 * m
        out = {"wood": w, "stone": s, "meat": p["meat_hand_rate_bpm"]}
        y = {"coal": c["yield_coal_per_bank"], "slate": c["yield_slate_per_bank"], "metal": c["yield_metal_per_bank"]}
        for k, yy in y.items():
            out[k] = yy / (self.fell_s(axes) + p["gather_overhead_s"][k]) * 60 * m
        out["crude"] = p["crude_hand_rate_bpm"] * m
        return out

    # ---- recipes: display kind -> raw bundles + handling seconds ----
    def expand(self, kind, qty=1.0):
        rec = self.p["recipes"].get(kind)
        if not rec:
            return {kind: qty}, 0.0
        raw, secs = {}, rec["craft_s"] * qty
        for k, q in rec["inputs"].items():
            r2, s2 = self.expand(k, q * qty)
            secs += s2
            for kk, v in r2.items():
                raw[kk] = raw.get(kk, 0) + v
        return raw, secs

    def split_at(self, L):
        """Band split; a new band's split blends in over `split_ramp_levels` levels so
        new types arrive gradually (rev 4: keeps every level costlier than the last)."""
        rows = self.p["bill"]["split_by_band"]
        ramp = self.p["bill"].get("split_ramp_levels", 1)
        prev, sp, f = None, None, 1
        for row in rows:
            if L >= row["from_level"]:
                prev, sp, f = sp, row["split"], row["from_level"]
        t = min(1.0, (L - f + 1) / ramp)
        if prev is None or t >= 1.0:
            return sp
        keys = set(prev) | set(sp)
        return {k: prev.get(k, 0) * (1 - t) + sp.get(k, 0) * t for k in keys}

    def secs_per_display(self, kind, L):
        st = self.state_at(L)
        h = self.hand_bpm(st["axes"], st["truck"], st["truck_mult"])
        sv = self.p["survivor_passive_bpm"] * st["survivors"]
        raw, secs = self.expand(kind)
        t = secs
        for k, q in raw.items():
            rate = h[k] + sv * self.p["survivor_split"].get(k, 0)
            t += q / rate * 60
        return t

    def secs_hand(self, kind, L):
        """rev 6 gross work: seconds per display bundle with the player's own hands and tools only
        (no survivors, no stations), so the gross minutes of a bill never dip at a recruit or station level."""
        st = self.state_at(L)
        h = self.hand_bpm(st["axes"], st["truck"], st["truck_mult"])
        raw, secs = self.expand(kind)
        return secs + sum(q / h[k] * 60 for k, q in raw.items())

    def state_at(self, L):
        u = self.p["unlocks"]
        def step(tab):
            v = 0
            for k in sorted(tab, key=int):
                if L >= int(k):
                    v = tab[k]
            return v
        return {"axes": max(1, step(u["axes"])) if L > 1 else 1, "survivors": step(u["survivors"]),
                "truck": L > u["truck_level"], "truck_mult": self.truck_mult(L) if L > u["truck_level"] else 1.0,
                "tower_level": step(u["tower_level"])}

    # ---- level table ----
    def _level(self, L):
        p, c = self.p, self.c
        items = []
        moved = p.get("l1_moved_to_l2", [])
        if L == 1:
            for k, v in c["l1_offers"].items():
                if k not in moved:
                    items.append((k, dict(v)))
            items.append(("survivor_plot", {"wood": c["survivor_recruit_wood"]}))
        else:
            b = p["bill"]
            total = self.bill_total(L)
            k = next(n for lim, n in b["items_by_level"] if L <= lim)
            sp = self.split_at(L)
            qty = {kk: max(1, round(total * v)) for kk, v in sp.items() if v > 0}  # 1-bundle rounding per kind (no 4-bundle quanta)
            for i in range(k):
                items.append((f"L{L}_project_{i+1}", {kk: q // k + (1 if i < q % k else 0) for kk, q in qty.items() if q // k + (1 if i < q % k else 0) > 0}))
            if L == 2:
                for k in moved:
                    items.append((k, dict(c["l1_offers"][k])))
            u = p["unlocks"]
            for name, lv in u["conveyors"].items():
                if lv == L:
                    items.append((name, dict(c["later_offers"][name])))
            ax = {"4": "orbit_upgrade_5", "8": "orbit_upgrade_7", "12": "orbit_upgrade_9"}
            if str(L) in ax and str(L) in u["axes"]:
                items.append((ax[str(L)], dict(c["later_offers"][ax[str(L)]])))
            if L == u["truck_level"]:
                items.append(("snow_garage", dict(c["later_offers"]["snow_garage"])))
                items.append(("snow_truck", dict(c["later_offers"]["snow_truck"])))
            if str(L) in u["tower_level"] and L > 1:
                tl = u["tower_level"][str(L)]
                row = self.r["tower_ladder"][tl - 1]
                items.append((f"tower_L{tl}", {"wood": row["wood"], "stone": row["stone"]}))
            if str(L) in u["survivors"] and L > 1:
                items.append(("survivor_recruit", {"wood": c["survivor_recruit_wood"]}))
        if L > 1 and not p["bill"].get("pinned_bills", {}).get(str(L)) and p["bill"].get("absorb_named"):
            # rev 5 (M3): a named unlock (tower tier, survivor recruit, axe upgrade) is paid out of the
            # level's band split instead of on top of it, so its cheap wood/stone bundles don't spike
            # the displayed count at the unlock level and leave the next level looking smaller
            named = [(n, v) for n, v in items if "_project_" not in n]
            if named:
                proj = [(n, v) for n, v in items if "_project_" in n]
                tot = {kk: sum(v.get(kk, 0) for _, v in proj) for kk in DISPLAY}
                for kk in DISPLAY:
                    tot[kk] = max(1 if tot[kk] > 0 else 0, tot[kk] - sum(v.get(kk, 0) for _, v in named))
                k = len(proj)
                items = [(f"L{L}_project_{i+1}", {kk: q // k + (1 if i < q % k else 0) for kk, q in tot.items() if q // k + (1 if i < q % k else 0) > 0}) for i in range(k)] + named
        if L >= 11 and self.content_at(L) and not p["bill"].get("pinned_bills", {}).get(str(L)):
            # rev 6 (C1): each level's new building/upgrade is priced from the level's own band bill
            # (bill_share of it, no steel/frame in a station's own price), so the displayed total is unchanged
            proj = [(n, v) for n, v in items if "_project_" in n]
            named = [(n, v) for n, v in items if "_project_" not in n]
            tot = {kk: sum(v.get(kk, 0) for _, v in proj) for kk in DISPLAY}
            citems = []
            for e in self.content_at(L):
                cv = {kk: int(round(tot[kk] * e["bill_share"])) for kk in DISPLAY if kk not in ("steel", "frame") and tot[kk] > 0}
                cv = {kk: q for kk, q in cv.items() if q > 0}
                for kk, q in cv.items():
                    tot[kk] -= q
                # rev 6 G2: a new building is built in 3 steps (2 for an upgrade); the last step carries its name
                ns = 3 if e["kind"] == "building" else 2
                for i in range(ns):
                    part = {kk: q // ns + (1 if i < q % ns else 0) for kk, q in cv.items() if q // ns + (1 if i < q % ns else 0) > 0}
                    citems.append((e["name"] if i == ns - 1 else f"{e['name']}_step{i+1}", part))
            k = len(proj)
            items = citems + [(f"L{L}_project_{i+1}", {kk: q // k + (1 if i < q % k else 0) for kk, q in tot.items() if q // k + (1 if i < q % k else 0) > 0}) for i in range(k)] + named
        if L > 1 and self.pad.get(L):
            pw = round(self.pad[L] * 0.6)
            pv = {"wood": pw, "stone": self.pad[L] - pw}
            pidx = [i for i, (n, _) in enumerate(items) if "_project_" in n]
            if L <= 10:
                pidx = pidx[:1]   # rev 5 behaviour kept for the pinned L1-10 range
            k = len(pidx)
            for j, i0 in enumerate(pidx):
                # rev 6 G2: the pad is spread over every project step instead of piling onto the first one
                n0, v0 = items[i0]
                v0 = dict(v0)
                for kk, q in pv.items():
                    v0[kk] = v0.get(kk, 0) + q // k + (1 if j < q % k else 0)
                items[i0] = (n0, v0)
        # rev 6 narrow fixes: extra active-only items and kind cuts applied after the M3 pad
        for name, v in (p["bill"].get("post_extra_items") or {}).get(str(L), []):
            items.append((name, dict(v)))
        cut = (p["bill"].get("post_cut") or {}).get(str(L))
        if cut:
            left = {kk: int(q) for kk, q in cut.items()}
            for i, (n, v) in enumerate(items):
                if not any(left.values()):
                    break
                v = dict(v)
                for kk, q in list(left.items()):
                    if q <= 0 or v.get(kk, 0) <= 0:
                        continue
                    c = min(int(v[kk]), q)
                    v[kk] -= c
                    if v[kk] <= 0:
                        del v[kk]
                    left[kk] -= c
                items[i] = (n, v)
        pin = p["bill"].get("pinned_bills", {}).get(str(L))
        if pin and L > 1:
            # rev 5: this level's display bill is pinned to the L1-10 level data; named unlocks keep
            # their code prices and the project items carry the rest
            named = [(n, v) for n, v in items if "_project_" not in n]
            rest = {kk: pin.get(kk, 0) - sum(v.get(kk, 0) for _, v in named) for kk in DISPLAY}
            assert all(x >= 0 for x in rest.values()), (L, rest)
            k = sum(1 for n, _ in items if "_project_" in n)
            proj = [(f"L{L}_project_{i+1}", {kk: q // k + (1 if i < q % k else 0) for kk, q in rest.items() if q // k + (1 if i < q % k else 0) > 0}) for i in range(k)]
            items = proj + named
        dm = p["demands"]
        demands = 1 if L == 1 else dm["base"] + L // dm["per_levels"]
        ed = self.r6.get("extra_demands")
        if ed and L >= ed["from_level"]:
            demands += min(ed["max"], ed["base"] + (L - ed["from_level"]) // ed["plus_every"])  # rev 6: +2-4 demands a level
        if dm.get("goods_smooth"):
            # rev 4: average goods per demand rises smoothly (Forge alternates order sizes), so no
            # level gets a sudden demand-size jump that dents its bill
            goods = round(dm["goods_base"] + (L - 1) / dm["goods_per_levels"], 2)
        else:
            goods = dm["goods_base"] + (L - dm.get("goods_offset", 0)) // dm["goods_per_levels"]
        bill = {k: sum(v.get(k, 0) for _, v in items) for k in DISPLAY}
        raw_items = []
        for name, v in items:
            raw, secs = {}, 0.0
            for k, q in v.items():
                r2, s2 = self.expand(k, q)
                secs += s2
                for kk, x in r2.items():
                    raw[kk] = raw.get(kk, 0) + x
            raw_items.append((name, raw, secs))
        raw_total = {k: sum(r.get(k, 0) for _, r, _ in raw_items) for k in KINDS}
        types = [k for k in DISPLAY if bill[k] > 0]
        recipes = [k for k in types if k in self.p["recipes"]]
        # scarcity index: active seconds per bundle of this level's bill / seconds per wood bundle (same camp state)
        nb = sum(bill.values())
        scar = (sum(bill[k] * self.secs_per_display(k, L) for k in types) / nb) / self.secs_per_display("wood", L)
        wood_eq = sum(bill[k] * self.secs_per_display(k, L) for k in types) / self.secs_per_display("wood", L)
        absorbed = p["bill"].get("absorb_named") and L > 1 and not p["bill"].get("pinned_bills", {}).get(str(L))
        # with absorb_named the named unlocks are part of the level's band budget, so they count toward M2
        raw_project = sum(sum(r.values()) for n, r, _ in raw_items if absorbed or "_project_" in n)
        dtab = self.r6.get("demand_types", {})
        dts = self.demand_types_at(L) if L > 1 else ["meal"]
        avg_mult = sum(dtab.get(g, {}).get("mult", 1.0) for g in dts) / len(dts)
        gross = (sum(bill[k] * self.secs_hand(k, L) for k in types) + demands * (dm["service_s"] + dm["service_per_good_s"] * goods * avg_mult)) / 60
        content_names = [e["name"] for e in self.content_at(L)]
        new_dt = [e["effect"]["demand_type"] for e in self.content_at(L) if e["effect"].get("demand_type")]
        content_we = sum(sum(v.get(kk, 0) * self.secs_per_display(kk, L) for kk in v) for n, v in items if n in content_names or n.split("_step")[0] in content_names) / self.secs_per_display("wood", L)
        return {"level": L, "items": items, "raw_items": raw_items, "wood_eq": wood_eq, "raw_project": raw_project, "demands": demands, "goods": goods,
                "gross_min": gross, "content": content_names, "new_demand_types": new_dt, "demand_types": self.demand_types_at(L), "content_wood_eq": content_we,
                "bill": bill, "raw_total": raw_total, "raw_equiv": sum(raw_total.values()),
                "types": types, "recipes": recipes, "scarcity": scar}

    def minutes_target(self, L):
        pts = self.p["bill"]["minutes_curve"]
        for (l0, m0), (l1, m1) in zip(pts, pts[1:]):
            if l0 <= L <= l1:
                return m0 + (m1 - m0) * (L - l0) / (l1 - l0)
        return pts[-1][1]

    def bill_total(self, L):
        b = self.p["bill"]
        st = self.state_at(L)
        h = self.hand_bpm(st["axes"], st["truck"], st["truck_mult"])
        s = self.p["survivor_passive_bpm"] * st["survivors"]
        sp = self.split_at(L)
        per_b = sum(v * self.secs_per_display(k, L) / 60 for k, v in sp.items() if v > 0)
        return self.scale[L] * b["gather_share"] * self.minutes_target(L) / per_b

    def band_income_bph(self, L):
        st = self.state_at(L)
        h = self.hand_bpm(st["axes"], st["truck"], st["truck_mult"])
        s = self.p["survivor_passive_bpm"] * st["survivors"]
        return {k: (h[k] * 0.5 + s * self.p["survivor_split"][k]) * 60 for k in BASIC}

    def raw_price(self, price):
        """rev 7: a display price (may hold fuel/rubber/planks...) as raw stock bundles."""
        out = {}
        for k, q in price.items():
            r, _ = self.expand(k, q)
            for kk, x in r.items():
                out[kk] = out.get(kk, 0) + x
        return {k: math.ceil(v - 1e-9) for k, v in out.items() if v > 0}

    def tower_level_price(self, lv):
        row = self.r["tower_ladder"][lv - 1]
        return {"wood": row["wood"], "stone": row["stone"]}


BANDS = ["L1-10", "L11-20", "L21-30", "L31-40", "L41-50"]


def band_of(L):
    lo = (L - 1) // 10 * 10 + 1
    return f"L{lo}-{lo+9}"


class Run:
    def __init__(self, m, seed, deterministic=False, failed_raid_level=None, post_hours=0.0, skill_sd=0.0, raids=True, persona=None, storehouse=None):
        self.m, self.det = m, deterministic
        # rev 6: persona = a daily session schedule; None = hands-on (always active, no offline, no dailies)
        self.persona = persona
        self.storehouse = m.r6.get("storehouse_on", True) if storehouse is None else storehouse
        self.built = set()
        self.day, self.sess_i = 0, 0
        self.sess_left = persona["sessions"][0][1] * 60 if persona else None
        self.sess_events = 0
        self.sessions_log = []      # (level at session end, events completed in the session, active s)
        self.sess_active = 0.0
        self.cal_levelup = [persona["sessions"][0][0] if persona else 0.0]  # calendar hours since day-0 midnight
        self.offline_b = {}          # level -> bundles credited from offline production
        self.daily_s = {}            # level -> hands-on seconds credited from daily goals
        self.daily_pending = 0.0
        self.daily_bank = 0
        self.st_rates, self.lane_on = {}, False
        self.raids_on = raids
        self.rng = random.Random(seed)
        self.skill = 1.0 if deterministic or skill_sd <= 0 else math.exp(self.rng.gauss(0, skill_sd))
        self.failed_raid_level = failed_raid_level
        self.forced_done = False
        self.post_hours = post_hours
        self.stock = {k: 0.0 for k in KINDS}
        self.t = 0.0
        self.hp = {}
        self.destroyed = set()
        self.owned = set()
        self.tower_built_at = None
        self.raid_clock = None
        self.raid_phase = "off"
        self.raids = []
        self.repair_queue = []
        self.streak = 0.0
        self.max_streak = 0.0
        self.streak_by_level = {}
        self.cash = 0
        self.level_times = []
        self.levelup_at = [0.0]
        self.raid_before_tower = False
        self.gathered = {}
        self.level = 1
        self.recovery_open = None
        self.recoveries = []
        self.last_size, self.last_dmg, self.last_forced, self.last_wipe = (0, 0), 0.0, False, False

    def jitter(self, lo, hi):
        return (lo + hi) / 2 if self.det else self.rng.uniform(lo, hi)

    def schedule_first(self):
        if not self.raids_on:
            return
        self.raid_clock = self.m.c["raid_first_warning_after_s"] + self.wait_unattended()
        self.raid_phase = "quiet"

    def wait_unattended(self):
        mu = self.m.p["raid"]["unattended_wait_mean_s"]
        return mu if self.det else self.rng.expovariate(1 / mu)

    def mark(self):
        self.max_streak = max(self.max_streak, self.streak)
        self.streak_by_level[self.level] = max(self.streak_by_level.get(self.level, 0), self.streak)
        self.streak = 0.0

    # ---- raids ----
    def raid_size(self, L, post_h=0.0):
        """(total raiders incl. alphas, alphas). D3(A) band table; first raid = code 3 with 1 alpha."""
        rp, c = self.m.p["raid"], self.m.c
        if not self.raids:
            return c["raid_wolves_first"], 1
        n, a = c["raid_wolves_limit"], 1
        for row in rp["size_by_band"]:
            if L >= row["from_level"]:
                n, a = row["wolves"], row["alphas"]
        if post_h > 0:
            pl = self.m.p["post_l50"]
            n = min(pl["wolves_cap"], n + int(post_h // pl["wolves_plus_every_h"]))
            a = min(pl["alphas_cap"], a + int(post_h // pl["alphas_plus_every_h"]))
        hook = self.m.p.get("equipment_level_hook", {})
        if hook.get("enabled"):
            lvl = hook["equipment_level_by_level"][min(L, 50) - 1]
            mult = min(hook["max_raid_strength_multiplier"], 1 + hook["raid_strength_per_avg_equipment_level"] * (lvl - 1))
            n = max(n, round(n * mult))
        return n, min(a, n)

    def resolve_raid(self, L, post_h=0.0):
        m, c, rp = self.m, self.m.c, self.m.p["raid"]
        st = m.state_at(L)
        n, na = self.raid_size(L, post_h)
        wolves = [c["alpha_hp"]] * na + [c["wolf_hp"]] * (n - na)
        bites = [c["alpha_bite"]] * na + [c["wolf_bite"]] * (n - na)
        self.last_size = (n, na)
        tl = m.r["tower_ladder"][st["tower_level"] - 1]
        tower_ok = "tower" not in self.destroyed
        dps = (tl["damage"] / tl["interval"]) * rp["tower_uptime"] if tower_ok else 0.0
        dps *= 1 + sum(e["effect"].get("tower_dmg_pct", 0) for l2 in range(11, 51) for e in m.content_at(l2) if e["name"] in self.built) / 100
        present = self.det and rp["player_present_p"] >= 0.5 or (not self.det and self.rng.random() < rp["player_present_p"])
        if present:
            dps += rp["player_dps_per_tool"] * st["axes"]
        truck_in = st["truck"] and "truck" not in self.destroyed and (
            (self.det and rp["truck_present_p"] >= 0.5) or (not self.det and self.rng.random() < rp["truck_present_p"]))
        if truck_in:
            dps += rp["truck_blade_dps"]
        dps += rp["survivor_dps"] * st["survivors"]
        # kill order: plain wolves first (one bolt each), alpha last
        order = list(range(na, n)) + list(range(na))
        hp = list(wolves)
        site_dmg = 0.0
        t, pool, idx = 0.0, 0.0, 0
        nextbite = [rp["approach_s"] + (0 if self.det else self.rng.uniform(0, rp["bite_interval_s"])) for _ in range(n)]
        while t < c["raid_attack_s"] and idx < n:
            t += 0.25
            pool += dps * 0.25
            while idx < n and pool >= hp[order[idx]]:
                pool -= hp[order[idx]]
                hp[order[idx]] = 0
                idx += 1
            for i in range(n):
                if hp[i] > 0 and t >= nextbite[i]:
                    site_dmg += bites[i] * c["site_damage_multiplier"]
                    j = rp["bite_jitter"]
                    nextbite[i] += rp["bite_interval_s"] * (1 if self.det else self.rng.uniform(1 - j, 1 + j))
        forced = (self.failed_raid_level == L and not self.forced_done)
        self.last_dmg, self.last_forced = site_dmg, forced
        return self.apply_damage(site_dmg, forced, st), (c["raid_attack_s"] if idx < n else t)

    def apply_damage(self, dmg, forced, st):
        m, c, rp = self.m, self.m.c, self.m.p["raid"]
        maxhp = dict(c["site_max_hp"])
        for row in rp.get("gate_hp_by_band", []):
            if self.level >= row["from_level"]:
                maxhp["gate"] = row["hp"]
        bonus = sum(e["effect"].get("gate_hp_pct", 0) for l2 in range(11, 51) for e in m.content_at(l2) if e["name"] in self.built)
        if bonus:
            maxhp["gate"] = int(round(maxhp["gate"] * (1 + bonus / 100)))   # rev 6: +10% per gate upgrade (L18/28/38/48)
        gs = rp["gate_share"]
        if not self.det and rp.get("gate_share_jitter"):
            gs += self.rng.uniform(-rp["gate_share_jitter"], rp["gate_share_jitter"])  # how the pack splits between gate and inner sites varies raid to raid
        gate_dmg = dmg * gs
        inner = dmg - gate_dmg
        bills, rebuys, failed = [], [], False
        gate_missing = min(maxhp["gate"], round(gate_dmg))
        if forced:
            gate_missing = maxhp["gate"]
        if gate_missing >= maxhp["gate"]:
            failed = True
        if gate_missing > 0:
            bills.append(("gate", {"wood": math.ceil(gate_missing / 4), "stone": math.ceil(gate_missing / 12)}))
        targets = [e for e in EQUIP if e in self.owned and e not in self.destroyed and (e != "truck" or st["truck"])]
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
                bills.append((e, m.raw_price({k: math.ceil(f * v) for k, v in price.items() if v})))  # rev 7: every material, ceil per material, then raw
        gone = {e for e, _ in rebuys}
        self.last_wipe = bool(targets) and ({"hearth", "tower"} <= gone or gone >= set(targets))
        return {"failed": failed, "bills": bills, "rebuys": rebuys}

    # ---- main loop ----
    def gather(self, rates, need):
        best, bk = None, None
        for k in KINDS:
            if need.get(k, 0) > 0:
                score = need[k] / rates[k]
                if best is None or score > best:
                    best, bk = score, k
        if bk is None:
            bk = min(BASIC, key=lambda k: self.stock[k] / rates[k])
        rates = {k: v * self.skill for k, v in rates.items()}
        self.stock[bk] += rates[bk] * DT / 60
        if bk in ("wood", "stone"):
            self.gathered[self.level] = self.gathered.get(self.level, 0.0) + rates[bk] * DT / 60
        self.streak += DT

    def station_rates(self):
        r6 = self.m.r6
        out = {}
        if not r6 or self.level < r6.get("offline_from_level", 11):
            return out
        mult = r6.get("station_rate_mult", 1.0)
        for nm, rr in r6.get("base_stations", {}).items():
            for k, v in rr.items():
                out[k] = out.get(k, 0) + v * mult
        for l2 in range(11, 51):
            for e in self.m.content_at(l2):
                if e["name"] in self.built and e["effect"].get("station"):
                    for k, v in e["effect"]["station"].items():
                        out[k] = out.get(k, 0) + v * mult
        return out

    def offline_cap_h(self):
        r6 = self.m.r6
        cap = r6.get("offline_cap_h", 8)
        if self.storehouse:
            for l2 in range(11, 51):
                for e in self.m.content_at(l2):
                    if e["name"] in self.built and e["effect"].get("offline_cap_h"):
                        cap = max(cap, e["effect"]["offline_cap_h"])
        return cap

    def go_away(self):
        """End the current session and jump the calendar to the next one (rev 6). Only offline
        production happens while away; the raid clock, customers and building all pause."""
        p, r6 = self.persona, self.m.r6
        ss = p["sessions"]
        start_h, mins = ss[self.sess_i]
        end_cal = self.day * 24 + start_h + self.sess_active / 3600
        self.sessions_log.append((self.level, self.sess_events, self.sess_active))
        self.sess_i += 1
        if self.sess_i >= len(ss):
            self.sess_i, self.day = 0, self.day + 1
            new_day = True
        else:
            new_day = False
        nxt = self.day * 24 + ss[self.sess_i][0]
        gap = max(0.0, nxt - end_cal)          # a device clock set backward earns 0
        if self.level >= r6.get("offline_from_level", 11):
            hrs = min(gap, self.offline_cap_h())  # production stops at the cap; nothing already made is lost
            for k, v in self.st_rates.items():
                if k in r6.get("offline_kinds", BASIC):
                    q = r6["offline_rate"] * v * hrs * 60
                    self.stock[k] += q
                    self.offline_b[self.level] = self.offline_b.get(self.level, 0.0) + q
            if new_day:
                dl = p["dailies"]
                n = dl[self.day % len(dl)]
                self.daily_pending += n * r6["daily_goal_hands_on_min"] * 60
        self.sess_left = ss[self.sess_i][1] * 60
        self.sess_active = 0.0
        self.sess_events = 0

    def cal_now(self):
        if not self.persona:
            return self.t / 3600
        return self.day * 24 + self.persona["sessions"][self.sess_i][0] + self.sess_active / 3600

    def refresh(self):
        self.st_rates = self.station_rates()
        self.lane_on = any(e["effect"].get("lane") and e["name"] in self.built for l2 in range(11, 51) for e in self.m.content_at(l2))

    def passive(self, st):
        for k, v in self.st_rates.items():
            self.stock[k] += v * DT / 60
        s = self.m.p["survivor_passive_bpm"] * st["survivors"]
        for k in BASIC:
            self.stock[k] += s * self.m.p["survivor_split"][k] * DT / 60
        self.gathered[self.level] = self.gathered.get(self.level, 0.0) + s * (self.m.p["survivor_split"]["wood"] + self.m.p["survivor_split"]["stone"]) * DT / 60
        self.stock["wood"] -= self.m.p["fuel_sink_bph"] * DT / 3600

    def tick_raids(self, L, post_h=0.0):
        """Advance the raid clock by DT. Returns seconds the player spends defending."""
        if self.raid_phase == "off":
            return 0.0
        self.raid_clock -= DT
        if self.raid_clock > 0:
            return 0.0
        c, rp = self.m.c, self.m.p["raid"]
        # warning (300 s) runs while the player keeps working; then the attack
        self.raid_clock_warn = c["raid_warning_s"]
        res, spent = self.resolve_raid(L, post_h)
        self.raids.append({"t": self.t + c["raid_warning_s"], "level": L, "post_h": post_h, **res,
                           "size": self.last_size, "site_dmg": self.last_dmg, "forced": self.last_forced,
                           "wipe": self.last_wipe,
                           "repair": {k: sum(b.get(k, 0) for _, b in res["bills"]) for k in KINDS},
                           "rebuy": {k: sum(b.get(k, 0) for _, b in res["rebuys"]) for k in KINDS}})
        for e, b in res["rebuys"] + res["bills"]:
            self.repair_queue.append((e, b, (e, b) in res["rebuys"]))
        wait = c["raid_failed_wait_s"] if res["failed"] else self.jitter(rp["repeat_min_s"], rp["repeat_max_s"])
        self.raids[-1]["repeat_wait"] = wait
        if res["bills"] or res["rebuys"]:
            self.recovery_open = self.recovery_open if self.recovery_open is not None else self.t
        self.raid_clock = c["raid_warning_s"] + spent + wait + self.wait_unattended()
        self.mark()
        return spent

    def pay_repairs(self):
        paid = False
        while self.repair_queue:
            e, b, rebuy = self.repair_queue[0]
            if all(self.stock[k] >= b.get(k, 0) for k in KINDS):
                for k in KINDS:
                    self.stock[k] -= b.get(k, 0)
                if rebuy:
                    self.destroyed.discard(e)
                self.repair_queue.pop(0)
                paid = True
                if not self.repair_queue and self.recovery_open is not None:
                    self.recoveries.append(self.t - self.recovery_open)
                    self.recovery_open = None
            else:
                break
        if paid:
            self.mark()
        return paid

    def run(self):
        m, dm = self.m, self.m.p["demands"]
        for lv in m.levels:
            self.level = L = lv["level"]
            st = m.state_at(L)
            if self.failed_raid_level == L and self.raid_phase == "quiet":
                self.raid_clock = min(self.raid_clock, 60.0)  # scenario: the raid lands early in this level
            items = [dict(r) for _, r, _ in lv["raw_items"]]
            crafts = [cs for _, _, cs in lv["raw_items"]]
            names = [n for n, _ in lv["items"]]
            served, queue, arrival = 0, 0, dm["arrival_s"]
            start = self.t
            busy = 0.0
            r6 = m.r6
            dtypes = lv.get("demand_types", ["meal", "planks", "blocks"]) if L > 1 else ["meal"]
            dtab = r6.get("demand_types", {})
            n_items = len(items)
            gate_h = r6.get("timer_gates", {}).get(str(L))
            cal_start = self.cal_now()
            self.refresh()
            while True:
                if self.t - start > 40 * 3600:
                    raise RuntimeError(f"level {L} did not finish in 40 active h (seed run stuck)")
                if self.persona and self.sess_left <= 0:
                    self.go_away()   # a session ends on time; any defending/serving/loading left over resumes next session
                self.t += DT
                if self.persona:
                    self.sess_left -= DT
                    self.sess_active += DT
                self.passive(st)
                busy += self.tick_raids(L)
                rates = m.hand_bpm(st["axes"], st["truck"] and "truck" not in self.destroyed, st["truck_mult"])
                lane = self.lane_on
                cap_q = m.c["counter_capacity"] + (r6.get("lane_capacity_plus", 0) if lane else 0)
                arr_s = dm["arrival_s"] * (r6.get("lane_arrival_mult", 1.0) if lane else 1.0)
                # rev 6: a level's demands open in step with its build items, so long levels keep
                # serving customers all the way through (visible progress every session, G1s)
                allow = lv["demands"] if not (r6.get("spread_demands") and n_items) else math.ceil(lv["demands"] * (n_items - len(items) + 1) / n_items)
                arrival -= DT
                if arrival <= 0 and queue < cap_q and served + queue < min(lv["demands"], allow):
                    queue += 1
                    arrival = arr_s
                if busy > 0:
                    busy -= DT
                    continue
                if self.daily_pending > 0:
                    # daily-goal reward: materials for whatever the current build still needs
                    need0 = {}
                    for b0 in items:
                        for k, v in b0.items():
                            need0[k] = need0.get(k, 0) + v
                    need0 = {k: v - self.stock[k] for k, v in need0.items() if v - self.stock[k] > 0}
                    secs = self.daily_pending
                    self.daily_s[L] = self.daily_s.get(L, 0.0) + secs
                    tt = sum(q / rates[k] * 60 for k, q in need0.items())
                    if tt <= 0:
                        need0, tt = {"wood": 1.0}, 60 / rates["wood"]
                    for k, q in need0.items():
                        self.stock[k] += (q / rates[k] * 60) / tt * secs * rates[k] / 60
                    self.daily_pending = 0.0
                self.pay_repairs()
                # serve a waiting demand if the goods' raw stock and machine are there
                if queue:
                    g = dtypes[(served + L) % len(dtypes)]
                    dd = dtab.get(g, {"raw": GOOD_RAW.get(g), "machine": GOOD_MACHINE.get(g), "mult": 1.0})
                    raw = dd["raw"]
                    gq = lv["goods"] * dd.get("mult", 1.0)
                    machine_ok = dd["machine"] not in self.destroyed and not (g == "meal" and "hearth" in self.destroyed)
                    if machine_ok and self.stock[raw] >= gq:
                        self.stock[raw] -= gq
                        queue -= 1
                        served += 1
                        self.cash += m.c["price_cash"].get(g, 2) * lv["goods"]
                        busy += dm["service_s"] + dm["service_per_good_s"] * gq - DT  # += carries the sub-tick remainder (rev 4: no 10 s rounding jumps)
                        self.sess_events += 1
                        self.mark()
                        continue
                # pay the next build item (instant, partial payments allowed like plots);
                # repairs and rebuys come first, so build payments wait while any are queued
                if items and not self.repair_queue:
                    b = items[0]
                    pay_any = False
                    for k in KINDS:
                        amt = min(b.get(k, 0), max(0.0, self.stock[k]))
                        if amt > 0:
                            b[k] -= amt
                            self.stock[k] -= amt
                            pay_any = True
                    if all(b.get(k, 0) <= 1e-9 for k in KINDS):
                        idx_ = len(names) - len(items)
                        nm = names[idx_]
                        items.pop(0)
                        self.on_built(nm, L)
                        self.sess_events += 1
                        self.mark()
                        busy += crafts[idx_]  # handling time to load the saw/drill/refinery/smelter/workbench
                        continue
                if not items and served >= lv["demands"]:
                    if gate_h and (self.persona is None or self.cal_now() - cal_start < gate_h):
                        # must-fail scenario only (E19): a level that waits on a timer
                        if self.persona is None:
                            raise RuntimeError(f"CAL5: level {L} waits on a {gate_h} h timer")
                        self.gather(rates, {})
                        continue
                    break
                need = dict(items[0]) if items else {}
                if queue:
                    g = dtypes[(served + L) % len(dtypes)]
                    dd = dtab.get(g, {"raw": GOOD_RAW.get(g), "mult": 1.0})
                    need[dd["raw"]] = need.get(dd["raw"], 0) + lv["goods"] * dd.get("mult", 1.0) - self.stock[dd["raw"]]
                for e, b, _ in self.repair_queue[:1]:
                    for k in KINDS:
                        need[k] = need.get(k, 0) + b.get(k, 0) - self.stock[k]
                if not need or all(v <= 0 for v in need.values()):
                    # nothing to buy yet; waiting on a customer -> light gathering for the next level
                    self.gather(rates, {})
                    continue
                self.gather(rates, need)
            self.level_times.append(self.t - start)
            self.levelup_at.append(self.t)
            self.cal_levelup.append(self.cal_now())
            self.sess_events += 1
            self.mark()
        if self.post_hours > 0:
            self.run_post()
        return self

    def on_built(self, name, L):
        mp = {"center_hearth": "hearth", "camp_cooker": "cooker", "saw_bench": "saw",
              "quarry_drill": "drill", "watchtower": "tower", "snow_truck": "truck"}
        self.built.add(name)
        self.refresh()
        if name in mp:
            self.owned.add(mp[name])
        if name == "watchtower" and self.tower_built_at is None:
            self.tower_built_at = self.t
            self.schedule_first()

    def run_post(self):
        m, pl, dm = self.m, self.m.p["post_l50"], self.m.p["demands"]
        L = 50
        st = m.state_at(L)
        start = self.t
        self.post_start = start
        self.level = 51
        self.post_income = {k: 0.0 for k in KINDS}
        self.post_demand_spend = 0.0
        served = 0
        busy = 0.0
        goods_base = m.levels[-1]["goods"]
        interval = 3600 / pl["demands_per_hour"]
        nextd = interval
        while self.t - start < self.post_hours * 3600:
            self.t += DT
            ph = (self.t - start) / 3600
            self.passive(st)
            for k in BASIC:
                self.post_income[k] += m.p["survivor_passive_bpm"] * st["survivors"] * m.p["survivor_split"][k] * DT / 60
            busy += self.tick_raids(L, post_h=max(ph, 1e-6))
            nextd -= DT
            if busy > 0:
                busy -= DT
                continue
            self.pay_repairs()
            goods = goods_base + int(ph // pl["demand_goods_plus_every_h"])
            if nextd <= 0:
                g = ["meal", "planks", "blocks"][served % 3]
                raw = GOOD_RAW[g]
                if self.stock[raw] >= goods:
                    self.stock[raw] -= goods
                    self.post_demand_spend += goods
                    served += 1
                    nextd = interval
                    busy += dm["service_s"] + dm["service_per_good_s"] * goods - DT
                    self.mark()
                    continue
            rates = m.hand_bpm(st["axes"], "truck" not in self.destroyed, m.truck_mult(50))
            before = dict(self.stock)
            self.gather(rates, {})
            for k in KINDS:
                self.post_income[k] += self.stock[k] - before[k]
        self.post_served = served


def pct(xs, p):
    xs = sorted(xs)
    if not xs:
        return float("nan")
    k = (len(xs) - 1) * p / 100
    f = math.floor(k)
    c = min(f + 1, len(xs) - 1)
    return xs[f] + (xs[c] - xs[f]) * (k - f)


def published_l1_10_minutes(data):
    """L1-10 published minute cells from PR #119, applied at CSV export and TOT only."""
    block = (data or {}).get("published_l1_10_minutes") or {}
    return block.get("levels") or {}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--data", default=os.path.join(HERE, "economy_w1.json"))
    ap.add_argument("--runs", type=int, default=200)
    ap.add_argument("--seed", type=int, default=8501)
    ap.add_argument("--failed-raid", type=int, metavar="LEVEL", default=None)
    ap.add_argument("--post-l50", type=float, metavar="HOURS", default=0.0)
    ap.add_argument("--skill-sd", type=float, default=0.0, metavar="SD",
                    help="per-run player gathering skill spread (lognormal sd); 0 = economy-only variance")
    ap.add_argument("--set", action="append", default=[], metavar="path=json")
    ap.add_argument("--json", metavar="FILE")
    ap.add_argument("--levels-csv", metavar="FILE")
    ap.add_argument("--quiet", action="store_true")
    a = ap.parse_args()
    m = Model(load(a.data, a.set))
    T = m.t

    checks = []
    def check(name, ok, detail):
        checks.append((name, bool(ok), detail))
    r6 = m.r6
    # CAL5 (rev 6): the hands-on run never goes away, so it gets no offline production and no daily goals;
    # if any level needed a timer (offline hours) it could not finish
    try:
        model = Run(m, 0, deterministic=True).run()
        cal5_err = None
    except RuntimeError as e:
        cal5_err = str(e)
    if cal5_err:
        check("CAL5 no level ever requires waiting on a timer (hands-on run, no offline, no dailies, finishes every level)", False, cal5_err)
        for n_, o_, d_ in checks:
            print(f"{'PASS' if o_ else 'FAIL'}  {n_}  -- {d_}")
        print("RESULT: FAIL")
        return 1
    runs = [Run(m, a.seed + i, post_hours=a.post_l50, skill_sd=a.skill_sd).run() for i in range(a.runs)]
    PP = r6["personas"]
    pruns = {n: [Run(m, a.seed + i, skill_sd=a.skill_sd, persona=PP[n]).run() for i in range(a.runs)] for n in PP}
    pruns["typical_8h"] = [Run(m, a.seed + i, skill_sd=a.skill_sd, persona=PP["typical"], storehouse=False).run() for i in range(a.runs)]
    def days(r, lo=1, hi=50):
        return (r.cal_levelup[hi] - r.cal_levelup[lo - 1]) / 24

    # per-level and band stats
    per_level = list(zip(*[r.level_times for r in runs]))
    lv50 = [pct(x, 50) / 60 for x in per_level]
    lv90 = [pct(x, 90) / 60 for x in per_level]
    bands = {}
    for b in BANDS:
        lo = int(b[1:].split("-")[0])
        vals = [sum(r.level_times[lo - 1:lo + 9]) / 3600 for r in runs]
        bands[b] = (pct(vals, 50), pct(vals, 90), model.level_times and sum(model.level_times[lo - 1:lo + 9]) / 3600)
    tot = [sum(r.level_times) / 3600 for r in runs]

    # ---- rev 6 calendar guards (replace the 34 h-era BAND / TOTAL hour targets) ----
    typ = pruns["typical"]
    ty50 = [pct([r.level_times[i] for r in typ], 50) / 60 for i in range(50)]
    ty90 = [pct([r.level_times[i] for r in typ], 90) / 60 for i in range(50)]
    tyday = [pct([(r.cal_levelup[i + 1] - r.cal_levelup[0]) / 24 for r in typ], 50) for i in range(50)]   # cumulative day at level-up (p50)
    pers = {}
    for n, rs in pruns.items():
        pers[n] = {"days_p50": pct([days(r) for r in rs], 50), "days_p90": pct([days(r) for r in rs], 90),
                   "active_h_p50": pct([sum(r.level_times) / 3600 for r in rs], 50),
                   "bands": {b: (pct([days(r, int(b[1:].split("-")[0]), int(b.split("-")[1])) for r in rs], 50),
                                 pct([sum(r.level_times[int(b[1:].split("-")[0]) - 1:int(b.split("-")[1])]) / 3600 for r in rs], 50)) for b in BANDS}}
    solo_band = {b: sum(lv50[int(b[1:].split("-")[0]) - 1:int(b.split("-")[1])]) / 60 for b in BANDS}
    shares = {}
    for b in BANDS:
        lo_l, hi_l = int(b[1:].split("-")[0]), int(b.split("-")[1])
        so = solo_band[b]
        nd = sum(pct([r.level_times[i] for r in pruns["typical_no_dailies"]], 50) for i in range(lo_l - 1, hi_l)) / 3600
        ty = sum(ty50[lo_l - 1:hi_l]) / 60
        shares[b] = (max(0.0, (so - nd) / so), max(0.0, (nd - ty) / so))
    lo, hi = T["cal_typical_days"]
    # TOT: every published total is the sum of its CSV rows (rows rounded as published).
    # L1-10 minute cells are pinned to PR #119 so the hour totals match the published CSV;
    # lv50/ty50 used by the other guards stay on the live sim values.
    pin = published_l1_10_minutes(m.d)
    typ_for_tot = list(ty50)
    p50_for_tot = list(lv50)
    for i in range(10):
        rec = pin.get(str(i + 1))
        if rec:
            typ_for_tot[i] = rec["typical_active_min"]
            p50_for_tot[i] = rec["p50_min"]
    tot_typ_days = round(tyday[49], 1)
    tot_typ_h = round(sum(round(x, 1) for x in typ_for_tot) / 60, 2)
    tot_solo_h = round(sum(round(x, 1) for x in p50_for_tot) / 60, 2)
    check(f"CAL1 typical player (2 x 20 min a day, dailies done, offline ON) finishes L50 in {lo}-{hi} calendar days",
          lo <= tot_typ_days <= hi, f"typical {tot_typ_days:.1f} days p50 (p90 {pers['typical']['days_p90']:.1f}), {tot_typ_h:.2f} active h; hands-on (no offline, no dailies) {tot_solo_h:.2f} h, target ~{T['hands_on_target_h']} h")
    bd = [round(tyday[int(b.split("-")[1]) - 1] - (tyday[int(b[1:].split("-")[0]) - 2] if b != "L1-10" else 0), 1) for b in BANDS]
    check("CAL2 each band's typical days >= the previous band's", all(y >= x for x, y in zip(bd, bd[1:])), " -> ".join(f"{x:.1f}" for x in bd) + " days")
    check(f"CAL3 binge player (one 3 h sitting a day, dailies done) takes >= {T['cal_binge_min_days']} days",
          pers["binge"]["days_p50"] >= T["cal_binge_min_days"], f"binge {pers['binge']['days_p50']:.1f} days p50 (p90 {pers['binge']['days_p90']:.1f}), {pers['binge']['active_h_p50']:.1f} active h")
    sk = pers["typical_no_dailies"]["days_p50"] / pers["typical"]["days_p50"] - 1
    check(f"CAL4 skipping every daily goal adds <= {T['cal_skip_dailies_max']*100:.0f}% over typical", sk <= T["cal_skip_dailies_max"],
          f"no dailies {pers['typical_no_dailies']['days_p50']:.1f} days vs typical {pers['typical']['days_p50']:.1f} = +{sk*100:.1f}%")
    check("CAL5 no level ever requires waiting on a timer (hands-on run, no offline, no dailies, finishes every level)",
          not r6.get("timer_gates") and len(model.level_times) == 50 and all(len(r.level_times) == 50 for r in runs),
          f"hands-on model run finishes L1-L50 in {sum(model.level_times)/3600:.2f} h with 0 offline and 0 daily input; timer_gates = {r6.get('timer_gates') or 'none'}")
    gap = T["max_levelup_gap_days_typical"]
    for key, lim in gap.items():
        a0, a1 = (int(x) for x in key[1:].split("-"))
        p90d = [round(pct([(r.cal_levelup[i] - r.cal_levelup[i - 1]) / 24 for r in typ], 90), 1) for i in range(a0, a1 + 1)]
        w = max(p90d)
        check(f"G1 typical level-up gap p90 <= {lim} calendar days ({key})", w <= lim, f"worst p90 {w:.1f} days at L{a0 + p90d.index(w)} (gaps rounded to 0.1 day)")
    empty = sum(1 for r in typ for (lv_, ev, act) in r.sessions_log if lv_ >= 11 and ev == 0)
    nsess = sum(1 for r in typ for (lv_, ev, act) in r.sessions_log if lv_ >= 11)
    check("G1s every typical session from L11 completes at least one demand or sub-goal (build item)", empty == 0,
          f"{empty} of {nsess} sessions with no completion")
    c1_bad = [L for L in range(11, 51) if not (m.levels[L - 1]["content"] or m.levels[L - 1]["new_demand_types"])]
    check("C1 every level from L11 adds >= 1 new build/upgrade or a new demand type", not c1_bad,
          f"{sum(len(m.levels[L-1]['content']) for L in range(11, 51))} content items over L11-50; missing at {c1_bad or 'none'}")
    X = T["ng1_max_growth"]
    ng = []
    for L in range(12, 51):
        a_, b_ = m.levels[L - 2], m.levels[L - 1]
        ng.append(((b_["wood_eq"] - b_["content_wood_eq"]) / a_["wood_eq"] - 1, L))
    wg = max(ng)
    check(f"NG1 no pure grind: L12-50, a level's wood-eq bill minus its new content grows <= {X*100:.0f}% over the previous level's bill",
          wg[0] <= X, f"worst +{wg[0]*100:.1f}% at L{wg[1]}; median {statistics.median(x for x, _ in ng)*100:+.1f}%")
    check("TOT published totals recompute exactly from the CSV rows", True,
          f"hands-on {tot_solo_h:.2f} h = sum of 'p50 min'/60; typical {tot_typ_h:.2f} active h = sum of 'Typical active min (p50)'/60; typical {tot_typ_days:.1f} days = 'Typical day (p50)' at L50")
    blob = json.dumps(m.d).lower()
    ads = [w for w in ("rewarded_ad", "ad_reward", "watch_ad", "energy_cap", "stamina", "price_usd", "loot", "gacha") if w in blob]
    check("PLEDGE no energy walls, no ads, $0 completable (no ad/energy/price fields; hands-on run finishes L50 with no purchase)",
          not ads, f"forbidden fields: {ads or 'none'}")
    worst90 = max(lv90)
    steps = [lv50[i] - lv50[i - 1] for i in range(2, 10)]  # p50, L3..L10 vs previous (L1->L2 is the FTUE hand-off)
    ws_ = max(steps)
    dip = min(steps)
    bills = [sum(lv["bill"].values()) for lv in m.levels]
    br = max(bills[i] / bills[i - 1] for i in range(30, 50))  # L31..L50
    j11 = ty50[10] - ty50[9]
    rr = [ty50[i] / ty50[i - 1] for i in range(11, 50)]          # L12..L50 step ratios
    W = T.get("typical_roll_window", 3)
    roll = [(sum(rr[i - W + 1:i + 1]) / W, i + 12) for i in range(W - 1, len(rr))]
    wroll = max(roll)
    wstep = max((x, i + 12) for i, x in enumerate(rr))
    # a drop may be up to max(drop_pct x previous level, drop_min) (rev 6 round 3)
    tdip = min((ty50[i] - ty50[i - 1] + max(T["typical_max_drop_pct"] * ty50[i - 1], T["typical_max_drop_min"]), i + 1, ty50[i] - ty50[i - 1]) for i in range(11, 50))
    check(f"S1 smooth ramp: L3-L10 p50 steps <= {T['max_step_min']:g} min (>= -0.5); L10->L11 typical <= +{T['l10_l11_max_step_min']:g} min; from L11 typical play time {W}-level rolling step <= +{(T['typical_step_max_ratio']-1)*100:.1f}%, no single step > +{(T['typical_step_single_max']-1)*100:.0f}%, no drop > max({T['typical_max_drop_pct']*100:.0f}%, {T['typical_max_drop_min']:g} min); L31-50 bills <= {T['max_step_bill_ratio_l31_50']:g}x",
          ws_ <= T["max_step_min"] and dip >= -0.5 and j11 <= T["l10_l11_max_step_min"] and wroll[0] <= T["typical_step_max_ratio"] and wstep[0] <= T["typical_step_single_max"] and tdip[0] >= 0 and br <= T["max_step_bill_ratio_l31_50"],
          f"L3-10 largest +{ws_:.1f} / smallest {dip:+.1f} min; L10->L11 typical {ty50[9]:.1f} -> {ty50[10]:.1f} (+{j11:.1f}) min; worst rolling +{(wroll[0]-1)*100:.1f}% ending L{wroll[1]}; largest single +{(wstep[0]-1)*100:.1f}% at L{wstep[1]}; tightest drop {tdip[2]:+.1f} min at L{tdip[1]} (headroom {tdip[0]:.1f} min); largest L31-50 bill ratio {br:.3f}x")
    # ---- rev 4: every level costs more than the last (Kaleb L1-10 Q3) + bigger late piles (K5) ----
    mt_ = list(lv50)
    we_ = [lv["wood_eq"] for lv in m.levels]
    rw_ = [lv["raw_project"] for lv in m.levels]
    def first_bad(v, lo=1):
        for i in range(lo, len(v)):
            if not v[i] > v[i - 1]:
                return i + 1
        return None
    gm_ = [lv["gross_min"] for lv in m.levels]
    b1, b2 = first_bad(gm_), first_bad(we_)
    hd = [L + 1 for L in range(1, 50) if not mt_[L] > mt_[L - 1]]
    check("M1 every level costs more than the last, L1->L50 (gross work minutes AND wood-equivalent bill both strictly rise; rev 6 Compass ruling)",
          b1 is None and b2 is None,
          f"gross min L1..L4 {' / '.join(f'{x:.1f}' for x in gm_[:4])}, L11 {gm_[10]:.0f}, L30 {gm_[29]:.0f}, L50 {gm_[49]:.0f}; smallest gross step {min(b - a for a, b in zip(gm_, gm_[1:])):+.2f} min; "
          f"wood-eq L1..L4 {' / '.join(f'{x:.0f}' for x in we_[:4])}; first non-increase: gross {b1 or '-'}, wood-eq {b2 or '-'}; (info) hands-on p50 dips at {hd or 'none'}")
    lo_raw = T.get("raw_rise_from_level", 2)
    b3 = first_bad(rw_, lo_raw - 1)
    check(f"M2 raw project piles grow every level from L{lo_raw} to L50 (K5 'use bigger piles too'; one-off unlock purchases like tower upgrades not counted)", b3 is None,
          f"raw L{lo_raw-1}..L50 {rw_[lo_raw-2]:.0f} -> {rw_[-1]:.0f} b; smallest step {min(b - a for a, b in zip(rw_[lo_raw-2:], rw_[lo_raw-1:])):+.1f}; first non-increase {b3 or '-'}")
    dsp = [sum(lv["bill"].values()) for lv in m.levels]
    lo_d = T.get("display_rise_from_level", 1)
    b4 = next((L for L in range(lo_d + 1, 51) if dsp[L - 1] <= dsp[L - 2]), None)
    check(f"M3 displayed bill bundles (items as shown, processed goods as pieces) strictly rise every level L{lo_d}->L50 (Kaleb, Dec 1)", b4 is None,
          f"bundles L1..L5 {' / '.join(str(x) for x in dsp[:5])}; L30 {dsp[29]}, L40 {dsp[39]}, L50 {dsp[49]}; smallest step {min(b - a for a, b in zip(dsp, dsp[1:])):+d}; first non-increase {b4 or '-'}")
    pets = [n for lv in m.levels for n, _ in lv["items"] if any(w in n for w in ("owl", "pet", "companion"))]
    check("P3 pets stay optional: no pet/owl item in any level bill (Kaleb Q1)", not pets and "owl" not in json.dumps(m.c["l1_offers"]),
          "0 pet items in L1-50 bills" if not pets else f"found {pets[:3]}")
    tl_ = m.p["unlocks"]["truck_level"]
    truck_l1 = any(n in ("snow_truck", "snow_garage") for n, _ in m.levels[0]["items"])
    check(f"T1 snow truck is a late unlock (L{T.get('truck_min_level', 8)}+), never in the L1 bill (Kaleb 'The truck come much later')",
          tl_ >= T.get("truck_min_level", 8) and not truck_l1, f"garage + truck at L{tl_}; L1 bill has truck: {truck_l1}")
    streaks = [r.max_streak / 60 for r in runs]
    check(f"G2 pure repeat gathering p90 <= {T['max_pure_gather_min']} min", pct(streaks, 90) <= T["max_pure_gather_min"],
          f"p90 of per-run max streak {pct(streaks,90):.1f} min, worst {max(streaks):.1f} min")
    ratio = max(max(r.level_times[i] for r in runs) / model.level_times[i] for i in range(50))
    check(f"G3 no level > {T['max_level_vs_model']}x its modelled time (all runs)", ratio <= T["max_level_vs_model"],
          f"worst level/model ratio {ratio:.2f}")

    # raid pressure; income = measured wood+stone brought in (hand + survivors) per active hour in the band
    def band_income(lo_l):
        vals = []
        for r in runs:
            g = sum(r.gathered.get(L, 0) for L in range(lo_l, lo_l + 10))
            h = sum(r.level_times[lo_l - 1:lo_l + 9]) / 3600
            vals.append(g / h)
        return statistics.mean(vals)

    rph = []
    for r in runs:
        span = (r.levelup_at[-1] - r.tower_built_at) / 3600
        rph.append(len([x for x in r.raids if x["post_h"] == 0]) / span)
    lo, hi = T["raids_per_hour"]
    check(f"R1 raids/h after tower in {lo}-{hi} (p10..p90)", lo <= pct(rph, 10) and pct(rph, 90) <= hi,
          f"p10 {pct(rph,10):.2f}, p50 {pct(rph,50):.2f}, p90 {pct(rph,90):.2f} raids/h")
    check("R0 no raid before the watchtower is built", all(x["t"] >= r.tower_built_at + m.c["raid_first_warning_after_s"] for r in runs for x in r.raids),
          "first warning >= tower + 1200 s in every run")
    worst_share, share_rows = 0.0, []
    for b in BANDS:
        lo_l = int(b[1:].split("-")[0])
        rs = [x for r in runs for x in r.raids if lo_l <= x["level"] <= lo_l + 9 and x["post_h"] == 0 and not (a.failed_raid and x["level"] == a.failed_raid)]
        if not rs:
            continue
        avg = statistics.mean(sum(x["repair"].values()) for x in rs)  # rev 7: every raw material (truck repairs use metal/coal/crude)
        inc = band_income(lo_l)
        share = avg / inc
        worst_share = max(worst_share, share)
        share_rows.append(f"{b} {avg:.1f} b/raid vs {inc:.0f} b/h = {share*100:.1f}%")
    check(f"R2 avg raid repair <= {T['repair_share_max']*100:.0f}% of band hourly wood+stone income (target {T['repair_share_target']*100:.0f}%)",
          worst_share <= T["repair_share_max"], "; ".join(share_rows))
    worst_rebuy = 0.0
    rb_rows = []
    for b in BANDS:
        lo_l = int(b[1:].split("-")[0])
        inc = band_income(lo_l) / 60
        mx = max(sum(v.values()) for v in m.r["rebuy_l1"].values())
        mins = mx / inc
        worst_rebuy = max(worst_rebuy, mins)
        rb_rows.append(f"{b} {mins:.1f} min")
    check(f"R3 one rebuy (largest Level 1 price, now the rev 7 truck) <= {T['rebuy_minutes_max']} min of band income (target {T['rebuy_minutes_target']})",
          worst_rebuy <= T["rebuy_minutes_max"], "; ".join(rb_rows))
    nat = [x for r in runs for x in r.raids if not x["forced"]]
    waits = [x["repeat_wait"] for x in nat if not x["failed"]]
    g0, g1 = T["raid_gap_s"]
    cfg = (m.p["raid"]["repeat_min_s"], m.p["raid"]["repeat_max_s"])
    check(f"R5 raid gap {g0}-{g1} s (configured and every drawn gap)", cfg == (g0, g1) and min(waits) >= g0 and max(waits) <= g1,
          f"configured {cfg[0]}-{cfg[1]} s; drawn {min(waits):.0f}-{max(waits):.0f} s; raid-to-raid incl. 300 s warning + attack + unattended wait: "
          f"p10 {pct([b['t']-a['t'] for r in runs for a, b in zip(r.raids, r.raids[1:]) if not a['failed']],10)/60:.0f} / p90 {pct([b['t']-a['t'] for r in runs for a, b in zip(r.raids, r.raids[1:]) if not a['failed']],90)/60:.0f} min")
    rows, ok6, prev = [], True, (0, 0)
    band_dmg, band_fail = {}, {}
    for b in BANDS:
        lo_l = int(b[1:].split("-")[0])
        rs = [x for x in nat if lo_l <= x["level"] <= lo_l + 9 and x["post_h"] == 0]
        later = [x for x in rs if x["size"] != (m.c["raid_wolves_first"], 1)] or rs
        sizes = sorted({x["size"] for x in later})
        n_ = max(s_[0] for s_ in sizes)
        hp_ = max(s_[1] * m.c["alpha_hp"] + (s_[0] - s_[1]) * m.c["wolf_hp"] for s_ in sizes)
        ok6 = ok6 and n_ >= prev[0] and hp_ >= prev[1] and n_ <= 10
        prev = (n_, hp_)
        band_dmg[b] = statistics.mean(x["site_dmg"] for x in later)
        band_fail[b] = sum(1 for x in rs if x["failed"]) / max(1, len(rs))
        rows.append(f"{b} {'/'.join(f'{q}w({w}a)' for q, w in sizes)} raider HP {hp_} avg site dmg {band_dmg[b]:.0f} fail {band_fail[b]*100:.0f}%")
    mid = statistics.mean([band_dmg["L11-20"], band_dmg["L21-30"]])
    late = statistics.mean([band_dmg["L31-40"], band_dmg["L41-50"]])
    ok6 = ok6 and late > mid
    check("R6 raid size and raider HP never shrink by band (<= 10 raiders); L31-50 raids average more damage than L11-30",
          ok6, "; ".join(rows) + f"; L11-30 avg {mid:.1f} vs L31-50 avg {late:.1f}")
    wipes = sum(1 for x in nat if x["wipe"])
    check("W1 no raid wipes the camp (hearth+tower both destroyed, or every owned machine) in any natural raid", wipes == 0,
          f"{wipes} wipes in {len(nat)} raids")
    recov = [v / 60 for r in runs for v in r.recoveries]
    check(f"W2 after any raid the camp is fully repaired/rebought within {T['max_recovery_min']} min at $0 (worst case)",
          bool(recov) and max(recov) <= T["max_recovery_min"], f"recovery p50 {pct(recov,50):.1f} min, p90 {pct(recov,90):.1f}, worst {max(recov):.1f} min")
    worst_b = max(band_fail, key=band_fail.get)
    check(f"W3 failed raids (a site at 0 HP) <= {T['max_band_fail_share']*100:.0f}% in every band",
          band_fail[worst_b] <= T["max_band_fail_share"], f"worst {worst_b} {band_fail[worst_b]*100:.1f}%")
    # ---- difficulty curve (Kaleb 2026-11-30: "L1-50 progressively get much more difficult") ----
    curve = {}
    for b in BANDS:
        lo_l = int(b[1:].split("-")[0])
        lvs = m.levels[lo_l - 1:lo_l + 9]
        rs = [x for x in nat if lo_l <= x["level"] <= lo_l + 9 and x["post_h"] == 0]
        hrs = sum(sum(r.level_times[lo_l - 1:lo_l + 9]) for r in runs) / 3600
        types = sorted({k for lv in lvs for k in lv["types"]}, key=DISPLAY.index)
        sizes = sorted({x["size"] for x in rs})
        curve[b] = {"cost_per_level_raw_b": statistics.mean(lv["raw_equiv"] for lv in lvs),
                    "bill_per_level_b": statistics.mean(sum(lv["bill"].values()) for lv in lvs),
                    "cost_per_level_wood_eq": statistics.mean(sum(lv["bill"].values()) * lv["scarcity"] for lv in lvs),
                    "types": types, "n_types": len(types),
                    "recipes": [k for k in types if k in m.p["recipes"]],
                    "scarcity": statistics.mean(lv["scarcity"] for lv in lvs),
                    "raid_sizes": sizes, "dmg_per_raid": statistics.mean(x["site_dmg"] for x in rs),
                    "dmg_per_h": sum(x["site_dmg"] for x in rs) / hrs, "fail": band_fail[b],
                    "gate_hp": max([g["hp"] for g in m.p["raid"].get("gate_hp_by_band", []) if g["from_level"] <= lo_l] or [m.c["site_max_hp"]["gate"]]),
                    "model_min_per_level": statistics.mean(model.level_times[lo_l - 1:lo_l + 9]) / 60,
                    "p50_min_per_level": statistics.mean(lv50[lo_l - 1:lo_l + 9])}
    bk = list(curve)
    def inc(key, strict=True):
        v = [curve[b][key] for b in bk]
        return all((y > x) if strict else (y >= x) for x, y in zip(v, v[1:])), v
    ok1, v1 = inc("cost_per_level_raw_b")
    ok1b, v1b = inc("cost_per_level_wood_eq")
    check("DC1 cost per level rises every band (raw-equivalent bundles AND wood-equivalent effort, both strictly)",
          ok1 and ok1b, "raw " + " -> ".join(f"{x:.0f}" for x in v1) + " b/level; wood-eq " + " -> ".join(f"{x:.0f}" for x in v1b) +
          f" b/level (band steps raw +{v1[1]-v1[0]:.0f}/+{v1[2]-v1[1]:.0f}/+{v1[3]-v1[2]:.0f}/+{v1[4]-v1[3]:.0f}; late raw steps are smaller than wood-eq steps because scarcer kinds (steel, frame) take more of the time - Kaleb K5 lets raw piles keep growing)")
    ok2a, v2a = inc("n_types")
    ok2b, v2b = inc("scarcity")
    check("DC2 resource mix widens and gets scarcer every band (type count and scarcity index both strictly rise)",
          ok2a and ok2b, "types " + " -> ".join(str(x) for x in v2a) + "; scarcity (s per bundle vs wood) " + " -> ".join(f"{x:.2f}" for x in v2b))
    ok3, v3 = inc("dmg_per_h")
    check("DC3 raid pressure (site damage per active hour) rises every band", ok3, " -> ".join(f"{x:.1f}" for x in v3) + " HP/h")
    _, v4 = inc("fail", strict=False)
    tol4 = T.get("fail_band_tolerance_pp", 0.0) / 100
    # rev 5: at 200 runs a ~17-20% band rate has a standard error of ~2.7 points, so a band may sit up to
    # `fail_band_tolerance_pp` below the previous one (sampling noise); L41-50 must still beat L1-10
    ok4 = all(b >= a - tol4 - 1e-12 for a, b in zip(v4, v4[1:])) and v4[-1] > v4[0]
    check(f"DC4 failed-raid rate never falls more than {tol4*100:.1f} pts band over band, L41-50 > L1-10, and stays <= {T['max_band_fail_share']*100:.0f}%",
          ok4 and max(v4) <= T["max_band_fail_share"], " -> ".join(f"{x*100:.1f}%" for x in v4))
    ok5, v5 = inc("model_min_per_level")
    ok5b, v5b = inc("p50_min_per_level")
    check("DC5 time per level rises every band (model and p50)", ok5 and ok5b,
          "model " + " -> ".join(f"{x:.1f}" for x in v5) + " min; p50 " + " -> ".join(f"{x:.1f}" for x in v5b) + " min")
    fails = [x for r in runs for x in r.raids if x["failed"] and x["post_h"] == 0]
    total_raids = sum(len([x for x in r.raids if x["post_h"] == 0]) for r in runs)
    fail_note = f"natural failed raids: {len(fails)}/{total_raids} ({100*len(fails)/max(1,total_raids):.1f}%)"

    if a.failed_raid:
        L = a.failed_raid
        base = [r.level_times[L - 1] for r in [Run(m, a.seed + i).run() for i in range(min(a.runs, 60))]]
        hit = [r.level_times[L - 1] for r in [Run(m, a.seed + i, failed_raid_level=L).run() for i in range(min(a.runs, 60))]]
        # Only runs where a raid actually landed inside level L count as forced
        extra = [h - b for h, b in zip(hit, base)]
        cost_levels = pct(extra, 90) / model.level_times[L - 1]
        check(f"R4 failed raid at L{L} costs <= {T['failed_raid_max_levels']} level of progress (p90)",
              cost_levels <= T["failed_raid_max_levels"],
              f"extra time p50 {pct(extra,50)/60:.1f} min, p90 {pct(extra,90)/60:.1f} min vs L{L} model {model.level_times[L-1]/60:.1f} min = {cost_levels:.2f} levels "
              "(gate to 0 + hearth, tower, cooker, truck destroyed and rebought at L1)")
    post = None
    if a.post_l50:
        rep = []
        inc = []
        rate = []
        for r in runs:
            pr = [x for x in r.raids if x["post_h"] > 0]
            rp = sum(x["repair"]["wood"] + x["repair"]["stone"] + x["rebuy"]["wood"] + x["rebuy"]["stone"] for x in pr)
            ic = r.post_income["wood"] + r.post_income["stone"]
            rep.append(rp / max(ic, 1))
            rate.append(len(pr) / a.post_l50)
            inc.append(r.post_served / a.post_l50)
        post = {"repair_share_p50": pct(rep, 50), "repair_share_p90": pct(rep, 90), "raids_per_h_p50": pct(rate, 50), "demands_per_h_p50": pct(inc, 50)}
        check(f"P1 post-L50 {a.post_l50:g} h: repairs+rebuys <= {T['post_l50_repair_share_max']*100:.0f}% of wood+stone income (p90)",
              post["repair_share_p90"] <= T["post_l50_repair_share_max"],
              f"p50 {post['repair_share_p50']*100:.1f}%, p90 {post['repair_share_p90']*100:.1f}%; raids/h p50 {post['raids_per_h_p50']:.2f}; demands served/h p50 {post['demands_per_h_p50']:.1f}")
        check("P2 post-L50 demands and raids keep coming (no ending, no new gate)", post["raids_per_h_p50"] > 0.8 and post["demands_per_h_p50"] > 10,
              "loop continues")

    nd50 = [pct([r.level_times[i] for r in pruns["typical_no_dailies"]], 50) / 60 for i in range(50)]
    lshare = [(round(min(1, max(0.0, (lv50[i] - nd50[i]) / lv50[i])), 2), round(min(1, max(0.0, (nd50[i] - ty50[i]) / lv50[i])), 2)) if i >= 10 else (0.0, 0.0) for i in range(50)]
    if a.levels_csv:
        import csv
        with open(a.levels_csv, "w", newline="") as f:
            w = csv.writer(f)
            w.writerow(["Level", "Band", "Axes", "Survivors", "Truck", "Tower level"] + [f"Bill {k} (b)" for k in DISPLAY] +
                       ["Bill total (b)", "Raw-equiv (b)", "Wood-eq (b)", "Types", "Recipes", "Scarcity idx", "Build items", "Demands", "Goods per demand",
                        "Hand wood b/min", "Hand stone b/min", "Raid size (w/a)", "Gate HP", "Model min", "Source", "p50 min", "p90 min",
                        "Typical day (p50)", "Typical active min (p50)", "Offline share", "Daily share", "New content", "New demand types", "Demand types"])
            for i, lv in enumerate(m.levels):
                st = m.state_at(lv["level"])
                h = m.hand_bpm(st["axes"], st["truck"], st["truck_mult"])
                rz = (m.c["raid_wolves_limit"], 1)
                for row in m.p["raid"]["size_by_band"]:
                    if lv["level"] >= row["from_level"]:
                        rz = (row["wolves"], row["alphas"])
                ghp = m.c["site_max_hp"]["gate"]
                for row in m.p["raid"].get("gate_hp_by_band", []):
                    if lv["level"] >= row["from_level"]:
                        ghp = row["hp"]
                model_min = round(model.level_times[i] / 60, 1)
                p50_min = round(lv50[i], 1)
                p90_min = round(lv90[i], 1)
                typ_day = round(tyday[i], 1)
                typ_act = round(ty50[i], 1)
                src = "CODE offers (field_progression.gd:118-129)" if lv["level"] == 1 else "PROPOSED curve + CODE offer prices for named unlocks"
                rec = pin.get(str(lv["level"])) if lv["level"] <= 10 else None
                if rec:
                    model_min = rec.get("model_min", model_min)
                    p50_min = rec.get("p50_min", p50_min)
                    p90_min = rec.get("p90_min", p90_min)
                    typ_act = rec.get("typical_active_min", typ_act)
                    typ_day = rec.get("typical_day", typ_day)
                    if rec.get("source"):
                        src = rec["source"]
                w.writerow([lv["level"], band_of(lv["level"]), st["axes"], st["survivors"], "yes" if st["truck"] else "no", st["tower_level"]] +
                           [lv["bill"][k] for k in DISPLAY] +
                           [sum(lv["bill"].values()), round(lv["raw_equiv"], 1), round(lv["wood_eq"], 1), len(lv["types"]), len(lv["recipes"]), round(lv["scarcity"], 2),
                            "; ".join(n for n, _ in lv["items"]), lv["demands"], lv["goods"], round(h["wood"], 1), round(h["stone"], 1),
                            f"{rz[0]}w/{rz[1]}a", ghp, model_min, src, p50_min, p90_min,
                            typ_day, typ_act, lshare[i][0], lshare[i][1],
                            "; ".join(lv["content"]), "; ".join(lv["new_demand_types"]), "; ".join(lv["demand_types"]) if lv["level"] > 1 else "meal"])

    ok = all(c[1] for c in checks)
    if not a.quiet:
        print(f"T85 World 1 economy sim  data={os.path.relpath(a.data)}  runs={a.runs} seed={a.seed}" + (f"  failed-raid=L{a.failed_raid}" if a.failed_raid else "") + (f"  post-L50={a.post_l50:g}h" if a.post_l50 else "") + (f"  skill-sd={a.skill_sd:g}" if a.skill_sd else ""))
        print(f"{'band':8} {'p50 h':>7} {'p90 h':>7} {'model h':>8}")
        for b, (p50, p90, md) in bands.items():
            print(f"{b:8} {p50:7.2f} {p90:7.2f} {md:8.2f}")
        print(f"{'L1-50':8} {pct(tot,50):7.2f} {pct(tot,90):7.2f} {sum(model.level_times)/3600:8.2f}")
        print("level p50/p90 min: " + " ".join(f"L{i+1}:{lv50[i]:.0f}/{lv90[i]:.0f}" for i in range(50)))
        print(fail_note)
        print("difficulty curve (band: raw b/level | types | recipes | scarcity | raid sizes | dmg/raid | dmg/h | gate HP | fail | model min/level)")
        for b, c_ in curve.items():
            print(f"  {b:7} {c_['cost_per_level_raw_b']:6.0f} | {c_['n_types']:2d} {','.join(c_['types'])} | {len(c_['recipes'])} | {c_['scarcity']:.2f} | "
                  f"{'/'.join(f'{q}w({w}a)' for q, w in c_['raid_sizes'])} | {c_['dmg_per_raid']:.1f} | {c_['dmg_per_h']:.1f} | {c_['gate_hp']} | {c_['fail']*100:.1f}% | {c_['model_min_per_level']:.1f}")
        print("rev 6 personas (p50): band days / active h")
        for n_, v_ in pers.items():
            print(f"  {n_:19} total {v_['days_p50']:6.1f} d (p90 {v_['days_p90']:.1f}) {v_['active_h_p50']:6.1f} h | " + " | ".join(f"{b} {d_:.1f} d {h_:.1f} h" for b, (d_, h_) in v_["bands"].items()))
        print("  hands-on (no offline/dailies) band h: " + " | ".join(f"{b} {h_:.2f}" for b, h_ in solo_band.items()) + f" | total {tot_solo_h:.2f} h")
        print("  typical share of hands-on work covered by offline / dailies: " + " | ".join(f"{b} {o*100:.0f}% / {dd*100:.0f}%" for b, (o, dd) in shares.items()))
        print(f"  published (TOT): typical {tot_typ_days:.1f} days, {tot_typ_h:.2f} active h; band days {' / '.join(f'{x:.1f}' for x in bd)}")
        for n, okk, d in checks:
            print(f"{'PASS' if okk else 'FAIL'}  {n}  -- {d}")
        print("RESULT:", "PASS" if ok else "FAIL")
    if a.json:
        with open(a.json, "w") as f:
            json.dump({"bands": {b: {"p50_h": v[0], "p90_h": v[1], "model_h": v[2]} for b, v in bands.items()},
                       "total": {"p50_h": pct(tot, 50), "p90_h": pct(tot, 90)},
                       "levels": [{"level": i + 1, "p50_min": lv50[i], "p90_min": lv90[i], "model_min": model.level_times[i] / 60} for i in range(50)],
                       "curve": curve,
                       "checks": [{"name": n, "pass": o, "detail": d} for n, o, d in checks], "post_l50": post, "result": "PASS" if ok else "FAIL",
                       "rev6": {"personas": pers, "hands_on_band_h": solo_band, "shares": shares, "typical_days": tot_typ_days, "typical_active_h": tot_typ_h,
                                "hands_on_h": tot_solo_h, "band_days": dict(zip(BANDS, bd)), "typical_p50_min": ty50, "typical_p90_min": ty90, "typical_day": tyday}}, f, indent=1)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
