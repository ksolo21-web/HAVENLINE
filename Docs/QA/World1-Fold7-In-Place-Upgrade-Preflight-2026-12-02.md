# Fold7 QA: preserve the played save during an APK update

**Status: preflight only.** No APK bytes, signer, installation, or physical save state have been inspected for this receipt. Prior desktop component checks do not count as a device update.

## 1. Before installing anything

- Use a dedicated test device/profile with an existing **played v17 camp**, not a tester's only copy of progress. Record baseline/candidate source revisions and APK file SHA-256. Verify the currently installed package and version against the tested baseline artifact; don't infer either from the filename.
- For each signed APK, use `apkanalyzer manifest application-id <apk>`, `apkanalyzer manifest version-code <apk>`, and `apksigner verify --verbose --print-certs <apk>`. Record only the signer SHA-256 and verification verdict in the restricted release receipt. Require the same application ID, compatible signer (same digest or validated proof of rotation on the target Android version), and a candidate version code at least as high as installed. Treat unverified metadata, a mismatch, or ambiguous multi-signer/rotation as a stop, not a reason to uninstall.
- Confirm from a known v17 baseline writer and a read-only diagnostic that the existing journal is v17. Record read-only gameplay evidence: level, carried/stored balances, paid purchases, survivor/counter/plank receipts, and truck ownership/quote only if testing that grandfathering case. Preserve a verified recoverable test copy where authorized. Do not export journals, device identifiers, saved receipts, or signing material to the public repo.
- A different signer is not a migration result. Keep the old installation intact. A clean install on a separate test device or separate test identity can prove first boot only. An uninstall clears app-specific files and invalidates the in-place migration test. An installed-app signer is public-key metadata, not a signing key; never request, transmit, or commit keys.

## 2. Controlled test, in place

1. Record the baseline state on the test device before update. Ensure a known clean-install track has separate evidence and cannot reuse or overwrite this test profile.
2. Install the approved candidate as an update without uninstall, data clear, backup restore, or debug downgrade. If Android refuses the update, stop and preserve the old installation.
3. Cold-launch the candidate. Verify v18, the same level, balances, ownership, earned receipts, and expected placement state, without a playground-reset notice. Close the app normally, then cold-launch again to verify the migrated result persists unchanged. Verify one repeated completion action cannot charge, award, or advance twice.
4. Capture both cold-launch outcomes, build digests, and the exact tested source. Pass only if all checks were observed. Label 4K/60, TalkBack, and other physical acceptance separately.

## 3. Source distinction

- #125's [native storage and migration logic](https://github.com/ksolo21-web/HAVENLINE/blob/ba312608ccf6ba166401f16f201eafa64f7342ed/HavenlineLevel1/field_save.gd) uses app-specific user data. It moves staged v2–v16 playground saves aside under a prior intentional-reset rule; v17 is the migration baseline. A baseline below v17 is a policy/fixture question, not evidence of an Android install error.
- The [prior 26-launch desktop run](https://github.com/ksolo21-web/HAVENLINE/tree/cafbacf6fa2763aa1d7692ba38e942a9a414ef9d/Docs/QA/World1-Exit-Save18-Guard-2026-12-02) tested migration in an isolated source tree; it did not perform a package upgrade. The older review APK verifier has release-specific package/version expectations and is not evidence for current APKs.
- Android references: [update compatibility](https://developer.android.com/google/play/app-updates), [app-specific storage](https://developer.android.com/training/data-storage/app-specific), [APK manifest analyzer](https://developer.android.com/tools/apkanalyzer), and [signer verification](https://developer.android.com/tools/apksigner).
