#!/bin/bash
# Links what `blood build --emit ir --target aarch64-apple-darwin` left in DIR into a program for Apple silicon, on any Mac.
#   link-mac.sh DIR OUT
set -euo pipefail
dir=$1 out=$2; cd "$dir"; cc=$(xcrun -f clang); mkdir -p .obj
export SDKROOT=$(xcrun --sdk macosx --show-sdk-path)
target=--target=arm64-apple-macosx15.0
"$cc" --version | head -1; echo "SDK $(xcrun --sdk macosx --show-sdk-version)"
export cc CFLAGS="$(sed -n 's/^cflags: //p' MANIFEST.txt)"
sed -n 's/^\([0-9]*-[^ ]*\.ll\) [0-9].*/\1/p' MANIFEST.txt | xargs -P "$(sysctl -n hw.ncpu)" -I {} sh -c '"$cc" -c $CFLAGS "$1" -o ".obj/$1.o"' _ {}
n=0; flags=
while IFS= read -r line; do
  case "$line" in
    "native-cflags: "*) flags=${line#native-cflags: };;
    "native-src: "*)
      src=$(echo "$line" | cut -d' ' -f2); pkg=$(echo "$src" | cut -d/ -f1-2); n=$((n + 1))
      "$cc" -c $flags -I"$pkg" -I"$pkg/mac" "$src" -o ".obj/native-$n.o";;
  esac
done < MANIFEST.txt
frameworks=
for f in AppKit AudioToolbox Carbon Cocoa CoreAudio CoreFoundation CoreGraphics CoreText CoreVideo Foundation IOSurface ImageIO MediaPlayer Metal QuartzCore Security UniformTypeIdentifiers; do frameworks="$frameworks -framework $f"; done
"$cc" $target -Wl,-dead_strip -o "$out" .obj/*.o -lobjc -lsqlite3 $frameworks
strip -x "$out"; file "$out"; lipo -archs "$out" | grep -qx arm64
