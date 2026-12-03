set -eu
p=/dev/shm/t09-fresh-opening
w=/dev/shm/t09-c4-wolf
binding=/dev/shm/t09-fix-package/Wolf-candidate-binding.json
while ! test -s "$binding"; do sleep 3; done
rev=$(jq -r .commit "$binding")
out="$p/$rev"
mkdir -p "$out/data/Havenline-Level-1-Settlement-Trial"
test ! -e "$out/data/Havenline-Level-1-Settlement-Trial/world-one/field-inventory-v1.json"
ln -s /tmp/havenline-t01-closure/shader-cache "$out/data/Havenline-Level-1-Settlement-Trial/shader_cache"
python "$w/harness/bind.py" "$w/game" "$out/Source-before.json" "$rev"
OPENING_RENDER=1 DISPLAY=:113 XAUTHORITY=/dev/shm/t09-earned-c4/east-display/auth taskset -c 2,3 bash "$p/run.sh" "$rev" --windowed --resolution 960x540 --write-movie "$out/First-harvest.avi"
python "$w/harness/bind.py" "$w/game" "$out/Source-after.json" "$rev"
ffmpeg -nostdin -loglevel error -i "$out/First-harvest.avi" -c:v libx264 -preset fast -threads 2 -crf 19 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart "$out/First-harvest.mp4"
ffprobe -v error -show_streams -show_format -of json "$out/First-harvest.mp4" > "$out/Record.json"
