#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest="$PWD/out/core"
mkdir -p "$dest"

build() {
    local dir="out/$1"
    shift
    cmake -S native -B "$dir" -G Ninja -DCMAKE_BUILD_TYPE=Release "$@"
    cmake --build "$dir" --target ktmbridge --parallel "${JOBS:-3}"
}

case "${1:-}" in
    linux)
        build linux
        cp out/linux/libktmbridge.so "$dest/libktmbridge.linux.x86_64.so"
        ;;
    android)
        for abi in arm64-v8a x86_64; do
            build "android-$abi" -DCMAKE_TOOLCHAIN_FILE="${ANDROID_NDK_HOME:?}/build/cmake/android.toolchain.cmake" \
                -DANDROID_ABI="$abi" -DANDROID_PLATFORM=android-24 -DANDROID_STL=c++_static
            cp "out/android-$abi/libktmbridge.so" "$dest/libktmbridge.android.${abi%-v8a}.so"
        done
        ;;
    web)
        build web-core -DCMAKE_TOOLCHAIN_FILE="${EMSDK:?}/upstream/emscripten/cmake/Modules/Platform/Emscripten.cmake" \
            -DGODOTCPP_THREADS=OFF
        cp out/web-core/libktmbridge.wasm "$dest/"
        ;;
    ios)
        # ktmcore formats numbers with std::to_chars, which Apple ships since iOS 16.3.
        # Keep application/min_ios_version in client/export_presets.cfg in step.
        build mac-host
        cp out/mac-host/libktmbridge.dylib "$dest/"
        for sdk in iphoneos iphonesimulator; do
            arch=arm64
            if [[ $sdk == iphonesimulator ]]; then arch=$(uname -m); fi
            build "$sdk" -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$(xcrun --sdk "$sdk" --show-sdk-path)" \
                -DCMAKE_OSX_ARCHITECTURES="$arch" -DCMAKE_OSX_DEPLOYMENT_TARGET=16.3
        done
        temp=$(mktemp -d)
        trap 'rm -rf "$temp"' EXIT
        xcodebuild -create-xcframework -library out/iphoneos/libktmios.a \
            -library out/iphonesimulator/libktmios.a -output "$temp/ktmbridge.xcframework"
        rm -rf "$dest/ktmbridge.xcframework"
        mv "$temp/ktmbridge.xcframework" "$dest/"
        ;;
    *) echo "Usage: bash native/build.sh linux|android|ios|web" >&2; exit 2 ;;
esac
# The game always carries ktmcore. The editor loads the list at startup, and
# an import run would only find the extension after parsing the scripts.
stage=client/src/infra/platform/ktmcore
for item in "$dest"/libktmbridge.* "$dest"/ktmbridge.xcframework; do
    [[ -e $item ]] || continue
    rm -rf "${stage:?}/$(basename "$item")"
    cp -R "$item" "$stage/"
done
mkdir -p client/.godot
echo "res://src/infra/platform/ktmcore/ktmbridge.gdextension" > client/.godot/extension_list.cfg
echo "PASS build $1"
