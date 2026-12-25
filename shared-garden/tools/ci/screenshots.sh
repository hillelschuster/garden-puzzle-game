#!/usr/bin/env bash
# Pictures of every screen into build/screens. Run from shared-garden/.
set -euo pipefail
command -v xvfb-run > /dev/null || { sudo apt-get update -qq && sudo apt-get install -y -qq xvfb > /dev/null; }
mkdir -p build/screens
SHOTS_DIR=$PWD/build/screens timeout 300 xvfb-run -a -s "-screen 0 390x844x24" \
  godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 390x844 res://tools/screenshots/screenshots.tscn
# The same screens large, for the store listing.
mkdir -p build/screens/store
SHOTS_DIR=$PWD/build/screens/store timeout 600 xvfb-run -a -s "-screen 0 1170x2532x24" \
  godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1170x2532 res://tools/screenshots/screenshots.tscn
ls build/screens build/screens/store

# TEMPORARY, to look at the pictures from a workspace that cannot download artifacts.
sudo apt-get install -y -qq imagemagick > /dev/null || (sudo apt-get update -qq && sudo apt-get install -y -qq imagemagick > /dev/null)
for n in home new_match collection reward_moment reward_result match result lessons daily; do
  convert build/screens/$n.png -quality 82 /tmp/$n.jpg
  echo "PIC $n $(sha256sum /tmp/$n.jpg | cut -c1-16)"
  base64 -w 3000 /tmp/$n.jpg | sed "s/^/B64 $n /"
done
