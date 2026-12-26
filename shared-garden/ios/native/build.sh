#!/usr/bin/env bash
# Compiles garden_native.m into ios_native/ inside the project. Needs Xcode. Run from shared-garden/
# after the Godot editor is on the PATH (it writes the C header the code is built against).
set -euo pipefail
OUT=ios_native
WORK=$(mktemp -d)
rm -rf "$OUT" && mkdir -p "$OUT"
(cd "$WORK" && godot --headless --dump-gdextension-interface > /dev/null)
test -s "$WORK/gdextension_interface.h"

compile() { # sdk, output, clang flags...
  local sdk=$1 out=$2; shift 2
  # -fmodules makes the object file ask the linker for SafariServices itself.
  xcrun --sdk "$sdk" clang -fobjc-arc -fmodules -O2 -Wall -Wno-unused-parameter -I "$WORK" "$@" \
    -c ios/native/garden_native.m -o "$out.o"
  xcrun libtool -static -o "$out" "$out.o"
}
mkdir -p "$WORK/device" "$WORK/simulator"
compile iphoneos "$WORK/device/libgarden_native.a" -arch arm64 -miphoneos-version-min=15.0
compile iphonesimulator "$WORK/simulator/libgarden_native.a" -arch arm64 -arch x86_64 -mios-simulator-version-min=15.0
xcodebuild -create-xcframework -library "$WORK/device/libgarden_native.a" \
  -library "$WORK/simulator/libgarden_native.a" -output "$OUT/garden_native.xcframework" > /dev/null
# A copy for the Mac itself, so the editor can load the extension while it exports.
xcrun --sdk macosx clang -fobjc-arc -dynamiclib -arch arm64 -arch x86_64 -I "$WORK" \
  -framework Foundation ios/native/garden_native.m -o "$OUT/libgarden_native.dylib"
cp ios/native/garden_native.gdextension "$OUT/"
rm -rf "$WORK"
