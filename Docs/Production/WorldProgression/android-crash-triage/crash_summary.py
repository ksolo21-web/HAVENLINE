"""Summarize explicit, package-attributed crashes without reproducing raw logs."""
import argparse
import hashlib
import json
from pathlib import Path
import re

ROW = re.compile(r"^\d\d-\d\d\s+\d\d:\d\d:\d\d\.\d+\s+(\d+)\s+\d+\s+[VDIWEFA]\s+([^:]+):\s*(.*)$")
PROCESS = re.compile(r"^Process: ([A-Za-z0-9_.:]+), PID: (\d+)(?:\s|$)")
NATIVE = re.compile(r"^pid:\s*(\d+),\s*tid:\s*\d+,.+>>> ([A-Za-z0-9_.:]+) <<<$")
CLASS = re.compile(r"^(?:Caused by: )?((?:[A-Za-z_$][\w$]*\.)+[A-Za-z_$][\w$]*(?:Exception|Error))(?::|$)")
SIGNAL = re.compile(r"^signal\s+(\d+)\s+\((SIG[A-Z0-9]+)\)")
PACKAGE = re.compile(r"[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+")
JAVA_CATEGORIES = {
    "java.lang.OutOfMemoryError": "java_memory",
    "java.lang.IllegalStateException": "java_state",
    "java.lang.NullPointerException": "java_null",
    "java.lang.UnsatisfiedLinkError": "java_native_link",
    "android.os.DeadSystemException": "android_system",
}
SIGNALS = {"SIGABRT", "SIGBUS", "SIGSEGV", "SIGILL", "SIGFPE", "SIGTRAP", "SIGSYS", "SIGKILL"}


def summarize(raw, package):
    if PACKAGE.fullmatch(package) is None:
        raise ValueError("expected an Android package name")

    def belongs(process):
        return process == package or (process.startswith(package + ":") and len(process) > len(package) + 1)

    java, native = {}, {}
    events = []
    lines = reasonable_rows = 0
    for lines, line in enumerate(raw.decode("utf-8", errors="replace").splitlines(), 1):
        row = ROW.match(line)
        if not row:
            continue
        reasonable_rows += 1
        logger_pid, tag, msg = row.groups()
        tag = tag.strip()
        msg = msg.strip()
        if tag == "AndroidRuntime":
            if msg.startswith("FATAL EXCEPTION:"):
                java[logger_pid] = (lines, None)
            elif logger_pid in java:
                start, event = java[logger_pid]
                if lines - start > 200:
                    del java[logger_pid]
                    continue
                proc = PROCESS.match(msg)
                if proc and event is None:
                    if proc[2] == logger_pid and belongs(proc[1]):
                        event = {"kind": "java_fatal", "category": "java_other_or_unknown"}
                        events.append(event)
                    java[logger_pid] = (start, event if event is not None else False)
                elif event and event["category"] == "java_other_or_unknown":
                    klass = CLASS.match(msg)
                    if klass:
                        event["category"] = JAVA_CATEGORIES.get(klass[1], "java_other_or_unknown")
        if tag == "DEBUG":
            if msg.startswith("*** ***"):
                native[logger_pid] = (lines, None)
            elif logger_pid in native:
                start, event = native[logger_pid]
                if lines - start > 200:
                    del native[logger_pid]
                    continue
                proc = NATIVE.match(msg)
                if proc and event is None:
                    if belongs(proc[2]):
                        event = {"kind": "native_signal", "category": "native_unknown_signal"}
                        events.append(event)
                    native[logger_pid] = (start, event if event is not None else False)
                elif event:
                    signal = SIGNAL.match(msg)
                    if signal and signal[2] in SIGNALS:
                        event["category"] = signal[2]
    return {
        "package": package,
        "result": "EXPLICIT_CRASH_REPORTS_FOUND" if events else ("NO_MATCHING_CRASH_REPORTS" if reasonable_rows else "NO_THREADTIME_RECORDS"),
        "reports": events,
        "threadtime_rows_parsed": reasonable_rows,
        "input_sha256": hashlib.sha256(raw).hexdigest(),
        "limits": "Matching reports only. Absence does not establish crash-free operation; no ANR, low-memory exit, build identity, timeline or root cause assessment.",
    }


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("log", type=Path)
    p.add_argument("--package", required=True)
    a = p.parse_args()
    try:
        result = summarize(a.log.read_bytes(), a.package)
    except (ValueError, OSError):
        print(json.dumps({"result": "INVALID_OR_UNREADABLE_INPUT"}))
        return 2
    print(json.dumps(result, indent=2))
    return 0 if result["threadtime_rows_parsed"] else 2


if __name__ == "__main__":
    raise SystemExit(main())
