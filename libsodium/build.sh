#!/bin/bash

# get current dir of the build script
script_dir=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
cd $script_dir

source_file='libsodium-1.0.22.tar.gz'
source_dir='libsodium-1.0.22'
build_dir='build'

# download and verify the source
rm -f $source_file
curl https://download.libsodium.org/libsodium/releases/$source_file > $source_file
minisign -Vm $source_file -p libsodium.org.minisign.pub || exit 1

# extract source from previous builds
rm -rf $source_dir
# extract tar
tar -xzf $source_file
cd $source_dir

current_platform=`uname`

if [ "$current_platform" == 'Darwin' ]; then
  IOS_VERSION_MIN=15.1.0 ../build-ios.sh || exit 1
fi

# The NDK's own archive tools: the Mac's ar and ranlib silently make empty archives from Android
# code, and libsodium.so then misses functions and cannot be loaded on the phone.
# --no-undefined stops the build if anything is missing.
(
  host_tag="$(uname | tr '[:upper:]' '[:lower:]')-x86_64"
  ndk_bin="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/$host_tag/bin"
  export AR="$ndk_bin/llvm-ar" RANLIB="$ndk_bin/llvm-ranlib" NM="$ndk_bin/llvm-nm" STRIP="$ndk_bin/llvm-strip"
  export LDFLAGS="-Wl,--no-undefined" NDK_PLATFORM=android-21
  for arch in armv7-a armv8-a x86 x86_64
  do
    dist-build/android-$arch.sh || exit 1
  done
) || exit 1

cd ..

# move compiled libraries
mkdir -p $build_dir
rm -rf $build_dir/*

if [ "$current_platform" == 'Darwin' ]; then
  mv $source_dir/libsodium-apple $build_dir/
fi

for dir in $source_dir/libsodium-android-*
do
  mv $dir $build_dir/
done

# create library archive
tar -cvzf build.tgz $build_dir

# cleanup downloaded source
rm $source_file
rm -rf $source_dir