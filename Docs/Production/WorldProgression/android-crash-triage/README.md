# Havenline: offline Android crash triage

Small local tool for the crash-diagnostics handoff. It reads a previously captured Android crash-buffer export in `threadtime` format. It does not connect to a phone, pull logs itself, sign or install an APK, or upload anything. The summary contains the selected package, a file digest, counts, and a bounded set of crash categories. It omits raw messages, paths, address values, stack traces, thread names and PIDs.

```sh
# After an authorized device session has produced a private log file:
python3 crash_summary.py private-crash.txt --package com.havenline.levelonesettlementtrial
python3 -m unittest -v test_crash_summary
```

Use the package from the exact installed test build if it differs. The tool counts explicit Java fatal reports with a same-process `AndroidRuntime` header and `Process` line, and native `DEBUG` reports with a debugger report boundary and exact process name. Package subprocesses match; similarly named apps and incidental text do not. Each recognized report is counted; this is not a count of unique production incidents. A recognized report's category is a lead, not a diagnosis. A truncated or alternate-format report may be missed, and no match does not establish that the game is crash-free. This does not classify ANRs, operating-system process kills, device performance, save integrity or GPU warnings.

Keep the raw capture private. For a real run, log the reproduce steps and local time bounds; preserve APK/build identity, app version, and test fixture separately, then correlate the sanitized summary to that evidence. Use a clean capture window rather than clearing someone else's device log. No actual Android capture was available for this test; all six tests used synthetic records. No PR, game, device or release status changed.
