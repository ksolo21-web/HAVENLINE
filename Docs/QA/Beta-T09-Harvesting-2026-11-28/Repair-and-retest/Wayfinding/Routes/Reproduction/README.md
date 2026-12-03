# Reproducing the routes

Each movie folder contains its exact Recorded-controller.gd, Git source receipts, route ledger and original game frames and PCM. The controller is an external Godot test script that opens res://field_opening.tscn and plays the ordinary touch joystick and HUD. It does not change source files.

The capture ran with Godot 4.7.2 (ed1daf0bf), OpenGL Compatibility and Mesa llvmpipe. Check out the exact Git revision in Source-before.json, import the game normally, and copy the supplied earned-input.save.json into a new, disposable XDG data directory at Havenline-Level-1-Settlement-Trial/world-one/field-inventory-v1.json. Start on a dedicated X display or leave the game focused to preserve the live mixer.

Set ROUTE_ID to south or east, ROUTE_DIR to a fresh writable folder, and XDG_DATA_HOME, XDG_CONFIG_HOME and HOME to the disposable profile. Run the engine:

    godot --windowed --path <checkout>/HavenlineLevel1 --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 30 --write-movie <output>/Native.avi --script <route-folder>/Recorded-controller.gd

The baseline is backed up from a paid-camp checkpoint earned before this review. The test normally unloads old supplies before preparing the exterior start. On completion, Route.json records every two physics ticks; the entire native AVI includes setup. Movie frame numbers and PCM sample bounds are in AV-and-native-originals.json. The shell scripts include the producing lab’s absolute paths and credential-free display settings, which must be adapted on another computer.

The public MP4 is the uninterrupted interval from the first exterior approach through the final physical shelf and storage readback. Each Native-originals/Part file retains the original JPEGs and PCM in chronological order.
