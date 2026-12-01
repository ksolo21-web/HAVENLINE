# T11 perimeter repair: independent breaches and exact debit

Detached transaction candidate only, exercised against the unmodified native engine tree `98452ed03810338e1c18132a50ea97e09cb99bc2` on Godot 4.7.2 `ed1daf0bf`. It extends the existing partial-cooker projection (no runtime caller) to perimeter repair. The cooker repair and its destroyed-equipment prohibition are retained. The furnace remains excluded.

A real native raid clock and damage path breached the south gate and northeast fence in the same paid camp. Their native zero-HP repair quotes are 7 wood/3 stone and 8 wood/3 stone, respectively. The gate projection charges only its own bill and clears only the gate's recorded damage. An insufficient pack or competing save lock leaves both breaches and stock unchanged. After retry, the fresh process loads a full-health south gate and still-breached northeast fence. The first gate intent cannot be repeated and the earlier fence intent goes stale even though the fence HP stayed the same. An updated fence quote can prepare a second repair without overwriting the first accounting entry; this test does not commit that second repair.

**Integration boundary:** this candidate does not invoke game UI, heal/rebuild live geometry, change an offer, or alter native persistence. The actual caller must prove the site exists in the current camp stage, check proximity and breach occupancy, capture a coherent current native checkpoint, publish through the native writer, and only refresh visuals after successful acknowledgment. Paid hearth and damage alone do not prove stage or safe occupancy. Candidate is not merge or independent review approval.

## Reproduce

Import the staged project's Godot assets and set isolated XDG config/cache/data. From repository root, run the writer and cold reader against one freshly marked disposable profile. Don't use a player's saved camp.

```sh
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
for phase in write read; do
  godot --headless --path HavenlineLevel1 --fixed-fps 60 \
    --script "$PWD/Docs/Production/T11/perimeter-repair-projection/probe.gd" \
    -- --t11-place-$phase --l1-disposable-profile="$p" || exit $?
done
```

Also rerun both earlier `partial-repair-projection` modes against the expanded candidate; this checks the existing cooker path isn't weakened.

**Recorded result:** 14/14 on perimeter (12 live, 2 cold); 39/39 original cooker checks on the same candidate (16+2 free; 19+2 paid).
