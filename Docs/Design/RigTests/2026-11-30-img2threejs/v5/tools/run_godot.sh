#!/bin/bash
# usage: run_godot.sh '<json spec>' logname
cd /workspace/c1-rig-test/handfix-loom && venv/bin/python scripts/make_cfg.py "$1" && cd godot && timeout 3000 xvfb-run -a -s "-screen 0 ${SCREEN:-1280x1024x24}" /home/box/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --path . --rendering-driver opengl3 -s handfix.gd > ../work/$2.log 2>&1; echo "EXIT $?" >> ../work/$2.log
