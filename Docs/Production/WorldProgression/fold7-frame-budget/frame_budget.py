"""Grade timing in a normalized capture, not device/build or gameplay provenance."""
import argparse
import csv
from decimal import Decimal, InvalidOperation
import hashlib
import io
import json
from pathlib import Path

HEADER = ["frame", "time_from_control_ms", "frame_ms"]
BUDGET = Decimal("16.6667")
HARD = Decimal("50.000")
# End timestamps and durations independently rounded to a microsecond.
CONTINUITY_TOLERANCE_MS = Decimal("0.002")


def timing(path):
    n = budget_miss = hard_miss = 0
    maximum = previous_end = Decimal(0)
    raw = Path(path).read_bytes()
    with io.StringIO(raw.decode("utf-8"), newline="") as f:
        reader = csv.DictReader(f, strict=True)
        if reader.fieldnames != HEADER:
            raise ValueError("expected " + ",".join(HEADER))
        for row in reader:
            if None in row or any(v is None for v in row.values()):
                raise ValueError("wrong number of columns")
            if row["frame"] != str(n):
                raise ValueError(f"missing, repeated or out-of-order frame {n}")
            try:
                end = Decimal(row["time_from_control_ms"])
                duration = Decimal(row["frame_ms"])
            except InvalidOperation as exc:
                raise ValueError(f"non-numeric timestamp or duration at frame {n}") from exc
            if not end.is_finite() or not duration.is_finite() or end <= previous_end or duration <= 0:
                raise ValueError(f"non-finite or non-positive interval at frame {n}")
            if abs(end - previous_end - duration) > CONTINUITY_TOLERANCE_MS:
                raise ValueError(f"timestamp/duration gap at frame {n}")
            maximum = max(maximum, duration)
            budget_miss += duration > BUDGET
            hard_miss += duration > HARD
            previous_end = end
            n += 1
    if not n:
        raise ValueError("capture has no playable frames")
    return {
        "result": "HARD_FRAME_CAP_FAIL" if hard_miss else "HARD_FRAME_CAP_PASS",
        "frames": n,
        "over_16_6667_ms": budget_miss,
        "share_over_16_6667_ms": str(Decimal(budget_miss) / Decimal(n)),
        "over_50_000_ms": hard_miss,
        "max_ms": str(maximum),
        "elapsed_ms": str(previous_end),
        "csv_sha256": hashlib.sha256(raw).hexdigest(),
        "not_verified": ["device/signed build", "first controllable frame", "video", "complete capture interval", "resolution", "10 wolves and 6 survivors", "level/zero spend/pad evidence", "physical-device acceptance"],
    }


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("csv", type=Path)
    a = p.parse_args()
    try:
        result = timing(a.csv)
    except (ValueError, OSError, ArithmeticError, csv.Error) as exc:
        print(json.dumps({"result": "INVALID_CAPTURE", "reason": str(exc)}))
        return 2
    print(json.dumps(result, indent=2))
    return int(result["over_50_000_ms"] > 0)


if __name__ == "__main__":
    raise SystemExit(main())
