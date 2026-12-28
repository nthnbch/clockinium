#!/bin/sh
# Builds a universal (arm64 + x86_64) build/Clockinium.saver.
# To install it: open build/Clockinium.saver
set -eu
cd "$(dirname "$0")"

SAVER=build/Clockinium.saver
rm -rf build
mkdir -p "$SAVER/Contents/MacOS"
cp Info.plist "$SAVER/Contents/"
cp -R Resources "$SAVER/Contents/"

for arch in arm64 x86_64; do
    swiftc -O -emit-library -module-name Clockinium -target "$arch-apple-macosx13.0" \
        Sources/*.swift -o "build/Clockinium-$arch"
done
lipo -create build/Clockinium-arm64 build/Clockinium-x86_64 -output "$SAVER/Contents/MacOS/Clockinium"
rm build/Clockinium-*

codesign --force --sign - "$SAVER"
echo "Built $SAVER"
