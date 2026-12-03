set -eu
p=/dev/shm/t09-e5-listening
while [ ! -s "$p/east-pcm-comparison.json" ] || [ ! -s "$p/south-pcm-comparison.json" ] || [ ! -s /dev/shm/t09-c4-compass/adaptive-frozen/Source-after.json ]; do sleep 5; done
python "$p/audition.py"
