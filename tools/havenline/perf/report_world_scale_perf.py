"""Report the World 1 scale gate from complete same-worker profile receipts."""
import argparse
import csv
from pathlib import Path
from statistics import median

from run_level_profiles import HERE, WALL, compare, read_json, replay

REQUIRED_ROUNDS = {
    "W1-L01/High/cover", "W1-L01/High/inner",
    "W1-L01/Ultra/cover", "W1-L01/Ultra/inner",
    "W1-L02/Low/inner", "W1-L04/Ultra/inner", "W1-L08/Ultra/cover",
    # Process and physics failures on b21dad0b.
    "W1-L02/High/inner", "W1-L03/Low/inner", "W1-L04/High/inner",
    "W1-L06/Low/cover", "W1-L06/Ultra/inner", "W1-L07/Low/cover", "W1-L10/Low/inner",
    # The three passing cells with the largest paired p95 increases on b21dad0b.
    "W1-L05/High/inner", "W1-L05/High/cover", "W1-L06/High/inner",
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


def opening_l1(key):
    return key.startswith("W1-L01/") and not key.endswith("/paid-camp")


def p95_delta(metrics):
    values = metrics["wall_p95_ms"]
    return delta(values["base"], values["head"])


def needs_rounds(key, metrics):
    return (key in REQUIRED_ROUNDS or any(value["status"] == "BREACH" for value in metrics.values())
            or (opening_l1(key) and p95_delta(metrics) > 10.0))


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
        worse = [
            metric for metric in first
            if median(row[metric]["head"] - max(row[metric]["budget"], row[metric]["base"])
                      for row in measurements) > 0
        ]
        row = {
            "cell": key, "paired_rounds": len(measurements),
            "median_p95_delta_pct": round(median_delta, 3),
            "p95_sign_agrees": consistent if require_repeats and complete else "",
            "above_budget_and_worse": " ".join(worse),
            "passes": complete and not worse and consistent and (not opening_l1(key) or median_delta <= 10.0),
        }
        for name, values in first.items():
            row.update({f"{name}_{label}": value for label, value in values.items()})
        matrix[key] = row
        if len(measurements) > 1:
            rounds.extend({
                "cell": key, "round": i, "samples_per_side": 3, "worker": worker,
                "base_p95_ms": samples["wall_p95_ms"]["base"], "head_p95_ms": samples["wall_p95_ms"]["head"],
                "base_draw_calls": samples["draw_calls"]["base"], "head_draw_calls": samples["draw_calls"]["head"],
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
        summary += "\nCells missing the performance target or with uncertain direction: " + ", ".join(failures)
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
