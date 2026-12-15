#!/bin/bash
# Builds Clibsodium.xcframework for iPhone and the iPhone simulator only. Run by build.sh from
# the libsodium source folder.
#
# libsodium's own dist-build/apple-xcframework.sh also builds for macOS, Apple Watch, Apple TV
# and Vision Pro, and stops on the 32-bit watch with Xcode 27. The compiler settings here are
# the ones from that script. sodium.h stays at the top of Headers, as in libsodium 1.0.21.
set -euo pipefail

IOS_VERSION_MIN=${IOS_VERSION_MIN:-15.1.0}
out="$(pwd)/libsodium-apple"
developer="$(xcode-select -p)"
jobs=$(getconf _NPROCESSORS_ONLN)

# name, processor, platform, minimum-version flag, configure host
build() {
  local sdk="$developer/Platforms/$3.platform/Developer/SDKs/$3.sdk"
  local flags="-arch $2 -isysroot $sdk $4=$IOS_VERSION_MIN"
  make distclean >/dev/null 2>&1 || true
  # The simulator's programs must not run while configuring, so cross-compiling is forced.
  cross_compiling=yes CFLAGS="-O3 $flags" LDFLAGS="$flags" \
    ./configure --host="$5" --prefix="$out/tmp/$1" --enable-minimal --disable-shared
  make -j"$jobs" install
}

mkdir -p "$out/tmp/simulator"
build device arm64 iPhoneOS -mios-version-min aarch64-apple-darwin23
build sim-arm64 arm64 iPhoneSimulator -mios-simulator-version-min aarch64-apple-darwin23
build sim-x86_64 x86_64 iPhoneSimulator -mios-simulator-version-min x86_64-apple-darwin23

lipo -create "$out/tmp/sim-arm64/lib/libsodium.a" "$out/tmp/sim-x86_64/lib/libsodium.a" \
  -output "$out/tmp/simulator/libsodium.a"

# Lets Swift import it as Clibsodium.
printf 'module Clibsodium {\n    header "sodium.h"\n    export *\n}\n' \
  | tee "$out/tmp/device/include/module.modulemap" >"$out/tmp/sim-arm64/include/module.modulemap"

xcodebuild -create-xcframework \
  -library "$out/tmp/device/lib/libsodium.a" -headers "$out/tmp/device/include" \
  -library "$out/tmp/simulator/libsodium.a" -headers "$out/tmp/sim-arm64/include" \
  -output "$out/Clibsodium.xcframework"
rm -r "$out/tmp"
