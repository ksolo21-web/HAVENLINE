#!/bin/bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
src="${1:-$d/x11}"
test "$(cat "$src/godot.exit")" = 0
test "$(find "$src" -maxdepth 1 -type f -name 'frame-*.jpg' | wc -l)" = 26
ffmpeg -hide_banner -loglevel error -threads 1 -filter_threads 1 -n -framerate 15 -start_number 0 -i "$src/frame-%03d.jpg" -frames:v 26 -c:v libx264 -threads 1 -crf 17 -pix_fmt yuv420p -color_range tv -movflags +faststart -an "$src/T11-reinforced-construction-native-preview.mp4"
ffmpeg -hide_banner -loglevel error -threads 1 -i "$src/T11-reinforced-construction-native-preview.mp4" -f null -
ffprobe -v error -count_frames -show_entries stream=codec_name,codec_type,width,height,r_frame_rate,duration,nb_read_frames -of json "$src/T11-reinforced-construction-native-preview.mp4" > "$src/codec.json"
sha256sum "$src/T11-reinforced-construction-native-preview.mp4" > "$src/video.sha256"
