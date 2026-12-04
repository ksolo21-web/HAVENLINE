# Conveyor render cleanup — December 1, 2026

Kaleb requested: “if there are old renders that we dont use thats rejected, we need to remove them.”

The current package removes **28 unused PNG versions**: 24 rejected candidates, three industrial R3 candidates whose earlier passes were invalidated, and one separately identified superseded partial-view preview. That last preview is unused, but is not mislabeled as a rejected review. The removed PNGs total **60,054,736 bytes**.

The **11 selected renders**, their 11 matching source-attempt PNGs, the selected manifest, source references and original review receipts are unchanged. The source-attempt copies remain because the manifest directly binds them to the reviewed selections.

## Current selection and evidence

- [Current gallery](../GALLERY.md)
- [Exact selected manifest](../SELECTED_RENDER_MANIFEST.json)
- [Bot implementation handoff](../handoff/BOT_HANDOFF.md)
- [Exact removal inventory and reasons](INDEPENDENT_REMOVAL_INVENTORY.json)
- [Bounded audit of older conveyor references](OLDER_CONVEYOR_SCOPE_AUDIT.json)
- [Independent cleanup review](INDEPENDENT_CLEANUP_REVIEW.json)

The older conveyor archive contains a historically selected reference, so no image there is removed by this cleanup. A candidate filename or an older date alone does not establish rejection. This work changes no gameplay files, active gameplay branches, source-reference choice, recipe, resource scale or visual acceptance score.

## Historical review scope and recovery

The original review receipts, invalidations, prompts and provenance remain historical records. Their removed-image paths, original package counts and earlier gallery or handoff hashes describe the package before this cleanup. Resolve those historical paths at [pre-cleanup commit 63b91a2451fedbb7fdb556c669e79414c2243f2d](https://github.com/ksolo21-web/HAVENLINE/tree/63b91a2451fedbb7fdb556c669e79414c2243f2d/Docs/Design/ConveyorReferences/2026-12-01-equipment-updates). The removal inventory gives every original path, hash and decisive review record.

The selected image approvals still bind the same exact image bytes. The cleanup review covers the changed documentation, deletion scope, selected-file preservation and current links; it does not replace or inflate the original visual review.

The removed PNGs are absent from the current branch files. Ordinary Git history retains the previous bytes for recovery. History is not rewritten, so this cleanup does not claim to erase historical copies or shrink the entire repository history.

## Cleanup acceptance

The independent cleanup review must verify the exact deletion set, the rejection or supersession evidence, unchanged selected and source-reference bytes, intact manifest paths, usable current gallery and handoff links, clear historical scope, and absence of unrelated changes. Publication must use a normal fast-forward from the verified current branch head and confirm the same file tree remotely.

Native geometry, collision, motion, inventory and save behavior remain separate implementation gates. Repository availability does not assert that a bot has acknowledged or implemented the handoff.
