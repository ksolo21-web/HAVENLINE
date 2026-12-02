# T11 Camp Move keyboard hint

On exact PR #117 head `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, the Move launcher tooltip attributes `M` to equipment placement, but native keyboard events instead open the World Map with `M` and Camp Move with `L`. Escape returns to normal play.

A local text-only change in `field_layout_hud.gd` put `L` in the tooltip while retaining both bindings. The exact baseline and the local variant each passed five assertions, including fresh-process reopen. These are Godot 4.7.2 headless tests using disposable saves. The tooltip property was inspected, not a screenshot or TalkBack result.

Run `bash run.sh /path/to/imported/HavenlineLevel1` for the baseline; append `--corrected` for a local candidate with the corrected tooltip. This receipt contains no changes to runtime files or pull requests.
