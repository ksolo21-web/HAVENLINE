# T10 playground 0.10.6

## Fuel

Harvest crude oil at the well northeast of camp. Unload the oil beside the starter storehouse. Its built-in refinery consumes one drum to produce one can of fuel per 1.65 seconds of active play. The fuel goes onto the normal warehouse shelf. Owners can withdraw it through the existing shelf interaction.

Fuel already owned in an older save is preserved. Loose fuel salvage from the previous build is restored as crude oil. The refinery resumes a saved in-progress batch. Its input debit, output credit and receipt share a single save transaction.

## Truck blades

The combined cutting area covers both discs and the center while the mounted truck is outside camp. Individual hostiles have their own damage interval, so a hit cannot prevent the next resource from being struck. A quarry broken by the blades loads six stone bundles into the truck, with bounded pickup visuals. Mineral load and quarry depletion commit together. The garage banks the cargo through its existing storehouse transfer.

## Playtest and evidence

[Download the signed beta APK](https://havenline-t01-t10-download.ksolo21.chatgpt.site/Havenline-T10-0.10.6.apk)

The Android overlay targets signed 0.10.5 package `com.kaleb.havenline.playground10` with the pinned SHA-256 in `package_oil.py`. Apply the included `overrides.zip`, then align and sign with the same authorized key. The pack index is regenerated for all changed entries. The release was verified against all 993 packaged asset entries and the exact bytes of the desktop-tested pack.

The focused gameplay tests passed 17 fuel checks and 67 truck checks on Godot 4.7.2 using the Android asset index. Coverage includes extraction, unloading, mid-cycle reload, one-to-one fuel receipts, center contact, consecutive rocks, drive-through collection and garage delivery. Physical Galaxy Z Fold7 verification and critic ratings are pending.
