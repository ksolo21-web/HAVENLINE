# T11 defeat guard also covers keyboard confirmation

With a legal cooker placement preview and no captured touch, send Enter in the same frame as a controlled lethal hit marks the player defeated. Exact PR #117 `2d0dc4932bfaf3694cb1fc43d467539c094297b3` still moves the cooker and persists it (5/5 assertions). The existing combined local candidate closes Camp Move and leaves the original cooker position and construction receipt intact, including after restart (6/6).

Godot 4.7.2 headless, two disposable profiles, four launches. Run `bash run.sh /path/to/imported/HavenlineLevel1` on the exact baseline, or add `--fixed` on the local candidate fingerprinted in the combined placement receipt. This extends coverage beyond held touch. It neither applies the candidate to PR #117 nor certifies physical keyboard/assistive-technology behavior.
