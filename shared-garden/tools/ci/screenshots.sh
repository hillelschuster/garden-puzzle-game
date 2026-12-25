#!/usr/bin/env bash
# Pictures of every screen into build/screens. Run from shared-garden/.
set -euo pipefail
command -v xvfb-run > /dev/null || { sudo apt-get update -qq && sudo apt-get install -y -qq xvfb > /dev/null; }
mkdir -p build/screens
SHOTS_DIR=$PWD/build/screens timeout 300 xvfb-run -a -s "-screen 0 390x844x24" \
  godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 390x844 res://tools/screenshots/screenshots.tscn
ls build/screens
