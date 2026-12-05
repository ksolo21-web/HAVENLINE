"""Report the World 1 scale gate from complete same-worker profile receipts."""
import argparse
import csv
from pathlib import Path
from statistics import median

from run_level_profiles import HERE, WALL, compare, read_json, replay

# Repeat known budget misses even after a favorable first round.
PRIOR_BUDGET_MISSES = {
    "W1-L03/Ultra/inner",
    "W1-L09/High/cover", "W1-L09/High/inner", "W1-L09/Low/inner", "W1-L09/Ultra/inner",
    "W1-L10/High/cover",
}
BUDGET = HERE / "perf_budget.json"


def delta(base, head):
    return 100 * (head / base - 1)


def paired(base_path, head_path, budget_path):
    base_report = replay(base_path)
    head_report = replay(head_path)
    (key,) = head_report["cells"]
    base = base_report["cells"][key]
    head = head_report["cells"][key]
    if len(base["samples"]) != 3 or len(head["samples"]) != 3:
        raise ValueError(f"{key} needs three samples per side")
    comparison = compare(head, read_json(budget_path), key, base_report)
    metrics = {}
    for name, score in comparison.items():
        mode = "median" if name in WALL else "max"
        metrics[name] = {
            "base": base["spread"][name][mode],
            "head": score["actual"],
            "budget": score["budget"],
            "status": score["status"],
        }
    return key, base["host_key"], metrics


def p95_delta(metrics):
    values = metrics["wall_p95_ms"]
    return delta(values["base"], values["head"])


def needs_rounds(key, metrics):
    return key in PRIOR_BUDGET_MISSES or any(value["status"] == "BREACH" for value in metrics.values())


def write_csv(path, table):
    with path.open("w", newline="") as output:
        writer = csv.DictWriter(output, fieldnames=list(table[0]))
        writer.writeheader()
        writer.writerows(table)


def aggregate(artifacts, output):
    expected = set(read_json(BUDGET)["cells"])
    matrix = {}
    rounds = []
    incomplete = []
    for folder in sorted(artifacts.glob("perf-l*")):
        budget = folder / "perf-reviewed-budget.json"
        try:
            key, worker, first = paired(folder / "perf-base-results/perf-report.json",
                                        folder / "perf-results/perf-report.json", budget)
        except (OSError, ValueError, KeyError) as error:
            incomplete.append(f"{folder.name}: {error}")
            continue
        if key in matrix:
            raise ValueError(f"Duplicate matrix cell {key}")
        measurements = [first]
        require_repeats = needs_rounds(key, first)
        if require_repeats:
            for round_number in (2, 3):
                receipt = folder / "perf-rounds" / str(round_number)
                try:
                    round_key, round_worker, data = paired(receipt / "base/perf-report.json",
                                                           receipt / "head/perf-report.json", budget)
                    if (round_key, round_worker) != (key, worker):
                        raise ValueError("receipt moved to another cell or worker")
                except (OSError, ValueError, KeyError) as error:
                    incomplete.append(f"{key} round {round_number}: {error}")
                    break
                measurements.append(data)
        deltas = [p95_delta(data) for data in measurements]
        median_delta = median(deltas)
        complete = not require_repeats or len(measurements) == 3
        consistent = len({(value > 0) - (value < 0) for value in deltas}) == 1
        breaches = [
            metric for metric in first
            if any(round_metrics[metric]["status"] not in ("PASS", "WARN") for round_metrics in measurements)
        ]
        row = {
            "cell": key, "paired_rounds": len(measurements),
            "median_p95_delta_pct": round(median_delta, 3),
            "p95_sign_agrees": consistent if require_repeats and complete else "",
            "budget_breaches": " ".join(breaches),
            "passes": complete and not breaches,
        }
        for name, values in first.items():
            row.update({f"{name}_{label}": value for label, value in values.items()})
        matrix[key] = row
        if len(measurements) > 1:
            rounds.extend({
                "cell": key, "round": i, "samples_per_side": 3, "worker": worker,
                "base_p95_ms": samples["wall_p95_ms"]["base"], "head_p95_ms": samples["wall_p95_ms"]["head"],
                "base_draw_calls": samples["draw_calls"]["base"], "head_draw_calls": samples["draw_calls"]["head"],
                "base_peak_process_ms": samples["process_ms"]["base"], "head_peak_process_ms": samples["process_ms"]["head"],
                "base_peak_physics_ms": samples["physics_process_ms"]["base"], "head_peak_physics_ms": samples["physics_process_ms"]["head"],
                "p95_delta_pct": round(p95_delta(samples), 3), "median_p95_delta_pct": round(median_delta, 3),
                "sign_agrees": consistent if complete else "",
            } for i, samples in enumerate(measurements, 1))

    output.mkdir(parents=True, exist_ok=True)
    if matrix:
        write_csv(output / "matrix.csv", [matrix[key] for key in sorted(matrix)])
    if rounds:
        write_csv(output / "paired-rounds.csv", sorted(rounds, key=lambda row: (row["cell"], row["round"])))
    missing = sorted(expected - matrix.keys())
    unexpected = sorted(matrix.keys() - expected)
    failures = [key for key, row in sorted(matrix.items()) if not row["passes"]]
    summary = f"Measured {len(matrix)}/{len(expected)} cells. Recorded {len(rounds)} repeat-round rows."
    if missing:
        summary += "\nMissing cells: " + ", ".join(missing)
    if unexpected:
        summary += "\nUnexpected cells: " + ", ".join(unexpected)
    if incomplete:
        summary += "\nIncomplete receipts:\n" + "\n".join(incomplete)
    if failures:
        summary += "\nCells outside the reviewed limits or missing paired evidence: " + ", ".join(failures)
    (output / "summary.txt").write_text(summary + "\n")
    print(summary)
    return int(bool(missing or unexpected or failures or incomplete))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    check = sub.add_parser("needs-rounds")
    for name in ("base", "head", "budget"):
        check.add_argument(name, type=Path)
    report = sub.add_parser("aggregate")
    report.add_argument("artifacts", type=Path)
    report.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.command == "needs-rounds":
        key, _, metrics = paired(args.base, args.head, args.budget)
        print("true" if needs_rounds(key, metrics) else "false")
        return 0
    return aggregate(args.artifacts, args.output)


if __name__ == "__main__":
    raise SystemExit(main())
