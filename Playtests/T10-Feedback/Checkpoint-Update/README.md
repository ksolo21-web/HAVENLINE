# T10 checkpoint update candidate

The owner download page currently serves the original Android playground (0.10.1, version code 11). The 0.10.2 side-by-side beta was withdrawn following a reported startup force-close.

[Original download](https://havenline-t01-t10-download.ksolo21.chatgpt.site/)

## In-place build for the original signer

This directory contains the 0.10.3 candidate (version code 13). The package remains `com.kaleb.havenline.checkpoint10`. The update preserves the original Android resource table, label, native libraries and dex. It begins loading the four fitted conveyor surfaces when materials land on the cooker or conveyor purchase, with on-demand loading for a previously owned route and restores the tower's original synchronous art setup. The archive includes all 22 gameplay script changes and four fitted meshes.

In the **original build environment**, use its checkpoint signing workflow and perform the following checks. The private key stays in that environment.

```sh
python3 build_android.py Original-0.10.1.apk overrides.zip unsigned.apk
zipalign -f -P 16 4 unsigned.apk aligned.apk
apksigner sign --ks "$CHECKPOINT_KEYSTORE" --out Havenline-T10-0.10.3.apk aligned.apk
python3 check_update.py Havenline-T10-0.10.3.apk "$ANDROID_BUILD_TOOLS"
```

The release check rejects the old version and the 0.10.2 review signer. The original certificate SHA-256 is `8be1ef464092d5d6881886bd1eb52fd65edb0f4c4436215f96011cd0b9ad286a`. The public certificate in the first APK cannot sign an update.

Before replacing the download, install 0.10.1 on an Android test device, create a camp save, then install the signed update over it. Verify normal launch, saved camp and inventory, first paid conveyor, already-owned conveyors after restart, and the staffed tower. If Android terminates the process, retain the launch-time exception or native/low-memory exit reason with the package name and timestamp. Physical Android launch and save retention remain open.
