extends RefCounted

static func banner(status: String) -> String:
	return status+"\n\n"+("**model-uncalibrated, not evidence**\n\n" if status!="CALIBRATED" else "")

static func cell(value: Variant) -> String:
	return JSON.stringify(value).replace("|","\\|")

static func calibration(receipt: Dictionary) -> String:
	var out := banner(receipt.status)
	out += "# Archived calibration\n\nNative cells show passes, worst HP, and failing tickets. C01 cells show pass, worst HP, milliseconds, and failure gate.\n\n"
	out += "| Tier A | Expected | Recorded by simulator | Match |\n|---|---|---|---|\n"
	for row: Dictionary in receipt.calibration.tier_a:
		out += "| %s | %s | %s | %s |\n" % [row.case,cell(row.expected),cell(row.got),row.match]
	out += "\n| Tier B mode and ticket | Field | Expected | Got | Delta | Match | Timing close |\n|---|---|---|---|---|---|---|\n"
	for row: Dictionary in receipt.calibration.tier_b:
		out += "| %s %s | %s | %s | %s | %s | %s | %s |\n" % [row.mode,row.ticket,row.field,cell(row.expected),cell(row.got),cell(row.delta),row.match,row.close]
	return out

static func summary(status: String, variant: String, rows: Array, screen: Dictionary) -> String:
	var out := banner(status)
	var failed_cells := {}
	out += "# %s\n\nCells show native / chain passes with help enabled. N01–N15 and C01/R/S tickets are listed individually in results.json. Flight results are uncalibrated.\n\n" % variant
	out += "| LOS | Timing | Normal | Poor | Worst HP and ticket/gate | South min / strike / tick | Longest wave / chain (s) | Help / declines |\n|---|---|---:|---:|---|---:|---:|---:|\n"
	for los: String in ["assumed_clear","blocked","geometry"]:
		for timing: String in ["at_shot","flight"]:
			var rows_at := rows.filter(func(r):return r.los==los and r.timing==timing and r.help)
			var counts := [[0,0],[0,0]]
			var south := [0,0,0]
			var worst: Dictionary = rows_at[0]
			var wave := 0
			var chain := 0
			var help := 0
			var declined := 0
			var failing := [[[],[]],[[],[]]]
			for row: Dictionary in rows_at:
				var aim := 0 if row.contact>.1 else 1
				var panel := 0 if row.panel=="native" else 1
				counts[aim][panel] += int(row.passed)
				if not row.passed: failing[aim][panel].append(row.ticket_id)
				if row.floor<worst.floor: worst=row
				south[0] = mini(south[0],row.south_delta.floor)
				south[1] = mini(south[1],row.south_delta.at_strikes)
				south[2] = mini(south[2],row.south_delta.per_tick)
				wave = maxi(wave,row.wave_ms.max())
				if row.panel=="chains": chain = maxi(chain,row.time_ms)
				help += row.help_shots
				declined += row.declines
			var fails := []
			for aim in 2:
				for panel in 2:
					var ids: Array = failing[aim][panel]
					fails.append("all" if ids.size()==(15 if panel==0 else 24) else ("none" if ids.is_empty() else ", ".join(ids)))
			var failure_key := "normal %s / %s, poor %s / %s" % fails
			if not failed_cells.has(failure_key): failed_cells[failure_key] = []
			failed_cells[failure_key].append(los+" "+timing)
			out += "| %s | %s | %d/15, %d/24 | %d/15, %d/24 | %d %s/%s | %d / %d / %d | %.2f / %.2f | %d / %d |\n" % [
				los,timing,counts[0][0],counts[0][1],counts[1][0],counts[1][1],worst.floor,worst.ticket_id,worst.worst_gate,
				south[0],south[1],south[2],wave/1000.0,chain/1000.0,help,declined]
	out += "\nTime limit 105 s. Breached or timed-out runs end early, so their times are not completion times.\n"
	for failed: String in failed_cells:
		out += "
Failed native / chain tickets, %s: %s.
" % [", ".join(failed_cells[failed]),failed]
	for arm: Dictionary in screen.survivors:
		if arm.id != variant: continue
		out += "\n| Levels | Clear/in range | Padded / unpadded margin (m) | Downward pitch | Kiln overlap |\n|---|---|---|---|---|\n"
		for band: Dictionary in arm.bands:
			out += "| %d–%d | %d/%d | %s / %s | %.2f° | %s |\n" % [
				band.from,band.to,band.clear,band.in_range,cell(band.margin_m),cell(band.margin_unpadded_m),band.pitch_deg,band.kiln_overlap]
	return out
