#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dest=ClipShelf.app/Contents
mkdir -p "$dest/MacOS" .build
flags=(-whole-module-optimization -module-cache-path "${SWIFT_MODULE_CACHE_PATH:-$PWD/.build/cache}")
swiftc "${flags[@]}" -target "$(uname -m)-apple-macosx13.0" Archive.swift Tests.swift -o .build/tests
.build/tests
for arch in arm64 x86_64; do
  swiftc -O "${flags[@]}" -target "$arch-apple-macosx13.0" Archive.swift Hotkey.swift main.swift -o ".build/ClipShelf-$arch"
done
lipo -create .build/ClipShelf-arm64 .build/ClipShelf-x86_64 -output "$dest/MacOS/ClipShelf"
cp Info.plist "$dest/"
codesign --force --sign - ClipShelf.app
codesign --verify --strict ClipShelf.app
lipo -verify_arch arm64 x86_64 "$dest/MacOS/ClipShelf"
echo "Ready: $PWD/ClipShelf.app"
