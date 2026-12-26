#!/usr/bin/env bash
# Pictures of every screen into build/screens. Run from shared-garden/.
set -euo pipefail
# The pictures show friend matches as a test server would; nothing here calls the live server.
export SHARED_GARDEN_SERVER=off
command -v xvfb-run > /dev/null || { sudo apt-get update -qq && sudo apt-get install -y -qq xvfb > /dev/null; }
mkdir -p build/screens
SHOTS_DIR=$PWD/build/screens timeout 300 xvfb-run -a -s "-screen 0 390x844x24" \
  godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 390x844 res://tools/screenshots/screenshots.tscn
# The same screens at the sizes the two stores take: Google Play (9:16) and the App Store
# (6.3 inch iPhone, the one size Apple requires).
for store in play:1080x1920 apple:1206x2622; do
  dir=build/screens/store/${store%:*}
  size=${store#*:}
  mkdir -p "$dir"
  SHOTS_DIR=$PWD/$dir timeout 600 xvfb-run -a -s "-screen 0 ${size}x24" \
    godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution "$size" res://tools/screenshots/screenshots.tscn
done
ls build/screens build/screens/store/*
