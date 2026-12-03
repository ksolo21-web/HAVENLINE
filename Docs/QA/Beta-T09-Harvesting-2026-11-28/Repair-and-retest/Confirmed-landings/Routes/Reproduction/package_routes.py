from pathlib import Path
import sys,json,hashlib,shutil
base=Path(__file__).parent
out=Path(sys.argv[1]);out=out/'For-Alfred'
read=lambda p:json.loads(p.read_text())
rows=['# Havenline Level 1 gathering routes','']
controls=out/'Reproduction';controls.mkdir(exist_ok=True)
save=Path('/workspace/shared/downloads/Havenline/camp-production/Gameplay/Replay/earned-input.save.json')
for fn in ('route.gd','native.sh','sim.sh','verify_route.py','bind.py','metrics.py','check-inputs.py','check-layout.py','input_audit_probe.gd','mux.py','package_routes.py'):shutil.copyfile(base/fn,controls/fn)
shutil.copyfile(save,controls/save.name)
(controls/'README.md').write_text('''# Reproducing the routes

Each movie folder contains its exact Recorded-controller.gd, Git source receipts, route ledger and original game frames and PCM. The controller is an external Godot test script that opens res://field_opening.tscn and plays the ordinary touch joystick and HUD. It does not change source files.

The capture ran with Godot 4.7.2 (ed1daf0bf), OpenGL Compatibility and Mesa llvmpipe. Check out the exact Git revision in Source-before.json, import the game normally, and copy the supplied earned-input.save.json into a new, disposable XDG data directory at Havenline-Level-1-Settlement-Trial/world-one/field-inventory-v1.json. Start on a dedicated X display or leave the game focused to preserve the live mixer.

Set ROUTE_ID to south or east, ROUTE_DIR to a fresh writable folder, and XDG_DATA_HOME, XDG_CONFIG_HOME and HOME to the disposable profile. Run the engine:

    godot --windowed --path <checkout>/HavenlineLevel1 --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 30 --write-movie <output>/Native.avi --script <route-folder>/Recorded-controller.gd

The baseline is backed up from a paid-camp checkpoint earned before this review. The test normally unloads old supplies before preparing the exterior start. On completion, Route.json records every two physics ticks; the entire native AVI includes setup. Movie frame numbers and PCM sample bounds are in AV-and-native-originals.json. The shell scripts include the producing lab’s absolute paths and credential-free display settings, which must be adapted on another computer.

The public MP4 is the uninterrupted interval from the first exterior approach through the final physical shelf and storage readback. Each Native-originals/Part file retains the original JPEGs and PCM in chronological order.
''')

for case in ('south','east'):
 folder=out/case
 if not (folder/'AV-and-native-originals.json').is_file():continue
 for name in ('Control-verification.json','HUD-geometry.json'):
  shutil.copyfile(out.parent/case/name,folder/name)
 p=read(folder/'AV-and-native-originals.json');ck=read(folder/'Route-checks.json');src=p['source']
 video=next(folder.glob('*.mp4'));total=p['contiguous_kept_frames']
 if len(rows)==2:
  rows.extend([f"Commit `{src['commit']}`, scene `{src['scene']}`. Verified {src['verified']} tracked project files against Git before and after each take.",''])
 rows.extend([f"## {case.capitalize()} gate",'',f"[Play {video.name}]({case}/{video.name}) · [Viewer board]({case}/Journey-board.jpg) · [Route checks]({case}/Route-checks.json) · [Native frame index]({case}/Keyframes.json)",'',
 f"{total:,} consecutive 1280×720 gameplay frames over {total/30:.2f} s at 30 fps, with the game's original stereo mix. Distance walked {ck['walked_path_m']:.1f} m. "+ ('The lead harvested a pine and the starter quarry while an alpha wolf attacked. While still in the field the lead opens Pack, continues to the quarry, then returns through the open south gate.' if case=='south' else 'The lead mined a naturally streamed eastern metal bank and salvaged one fuel can from the field crate before opening Pack and returning directly through the open east gate.'),'',
 'Warehouse receipts from this trip (game objects): '+', '.join(f"{k} +{v}" for k,v in ck['inventory_bundle_deltas'].items() if v)+'. Wood, stone and metal display ten units per physical bundle. Each fuel can displays as one.','',
 '| Movie time | Event |','|---:|---|'])
 for i, label in p['chapters']:
  if i<total:rows.append(f"| {i//1800}:{i//30%60:02d}.{int(i%30*100/30):02d} | {label} |")
 rows.extend(['',f"Full original MJPEG camera frames and PCM stereo, including setup: [{case}/Native-originals]({case}/Native-originals). Every packet and audio sample was verified after lossless segmentation. [Audio/video verification]({case}/AV-and-native-originals.json).",''])
rows.extend(['## Playback conditions','',
'Each route begins on a private copy of the same player-earned paid-camp save. During setup the lead unloads previously earned goods, starts at the named exterior location with an empty backpack, and, on the south route, encounters a staged live alpha. The paid camp provides working gates and a reinforced storehouse. Each movie follows a different inward crossing. The supplemental four-crossing episode records both exits and entries, including the physical orbit state on the threshold tick. From the first approach through the last shelf receipt the controller uses the ordinary touch joystick and HUD. There are no jumps in position or edits within either interval. Ambient new packs were disabled for repeatability.','',
'Godot MovieWriter renders at a fixed 30 fps with 60 game physics ticks per second on a software renderer. These recordings verify gameplay and synchronization. Physical-device frame rate was not measured. Each movie begins after setup and ends after the real Storage tab and physical shelf readback. The native recordings include both sides of those trims.','',
'The pine and two separate mineral banks returned 300 physics ticks after depletion. The east trip takes one can from a ten-can cache, leaving nine. The return timer for a fully empty fuel cache was not exercised on this trip.','',
'The records distinguish a selected source’s three credited hits from incidental contacts made by the lead’s upgraded orbit. Per-render intervals, actual positions, source events, transfer receipts, shelf counts, and displayed quantities are included as compressed JSON in each route folder.','',
'[Controller and reproduction scripts](Reproduction/) · [Copy of the private test input](Reproduction/earned-input.save.json)',''])
(out/'Gameplay-routes.md').write_text('\n'.join(rows))
def sha(p):
 with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
manifest={str(p.relative_to(out)):{'sha256':sha(p),'bytes':p.stat().st_size} for p in sorted(out.rglob('*')) if p.is_file() and p.name!='Checksums.json'}
(out/'Checksums.json').write_text(json.dumps(manifest,indent=2)+'\n')
