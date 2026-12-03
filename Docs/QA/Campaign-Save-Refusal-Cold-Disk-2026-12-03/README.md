# Campaign save refusal: cold reload

Target #137 at b3a9aaa8d551e41bd4d81b04aa0e76a88c1a62b2. Run `bash verify.sh /path/to/pinned-checkout/HavenlineLevel1` with Godot 4.7.2.

Baseline poll: live 35, cold 36. Candidate poll: live 35, cold 35.
Baseline flush: live 35, cold 36. Candidate flush: live 36, cold 36.

Eight engine launches. The actual journal writes, hashes and publishes the file; a separate process reads it. The harness injects ERR_CANT_CREATE before the selected write and uses stand-ins for inventory and host rollback. It does not model an OS crash or full gameplay. The poll candidate stops the queued write; the flush candidate restores from the latest committed state reported by the save worker. Neither is integrated into the game. Next: repeat with normal Level 2 payment in the full scene and check the visual and audio cues on refusal.
