# Two attacks by the same wolf

In the [first attack](Warning-through-missed-bite.mkv), the player runs out of the bite while the warning is visible. The wolf launches 28 physics ticks after it braces. The player keeps all 30 HP through recovery.

In the [second attack](Warning-through-landed-bite.mkv), the wolf braces at tick 123, launches at tick 151 and lands its bite at tick 164. The player has about 0.68 seconds from the brace to contact. The player loses four HP, the localized mark returns to its pursuit shape, and the HUD shows 26 HP.

The clips contain 34 and 38 consecutive frames from the recorded gameplay. Each clip preserves the decoded image and stereo samples of the corresponding viewing-copy interval. The normal camera runs at 30 frames per second and the simulation at 60 ticks per second. The raw state trace identifies the same wolf as actor 854 throughout both attempts. [Timing and movement receipts](Exact-attack-chronology.json) · [Watch the entire forest route](../Routes/south/South-forest-to-warehouse.mp4)
