#!/bin/zsh
set -eu
cd "${0:A:h}"
case "$*" in
    '') archs=($(uname -m)) ;;
    --package-arm64) archs=(arm64) ;;
    --all) archs=(x86_64 arm64) ;;
    *) echo "Usage: ./build.sh [--all | --package-arm64]" >&2; exit 2 ;;
esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for test in ShiftTap SlashKey; do
    swiftc -warnings-as-errors "Sources/$test.swift" "Tests/${test}Tests.swift" -o "$work/$test"
    "$work/$test"
done

version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
mkdir -p dist
binary="双拼标点.app/Contents/MacOS/PunctuationLock"
package_app() {
    local folder="$work/$1" archive="dist/PunctuationLock-$version-macOS-$1.zip"
    local app="$folder/双拼标点.app"
    mkdir -p "$app/Contents/MacOS"
    cp Info.plist "$app/Contents/"
    if [[ $1 == universal ]]; then
        lipo -create "$work/x86_64/$binary" "$work/arm64/$binary" -output "$folder/$binary"
        lipo "$folder/$binary" -verify_arch x86_64 arm64
    else
        swiftc -O -warnings-as-errors -target "$1-apple-macosx13.0" Sources/*.swift -o "$folder/$binary"
        lipo "$folder/$binary" -verify_arch "$1"
    fi
    codesign --force --sign - "$app"
    codesign --verify --strict --all-architectures "$app"
    cp 安装说明.txt "$folder/"
    ditto -c -k --norsrc "$folder" "$work/build.zip"
    mv "$work/build.zip" "$archive"
    echo "$archive"
}

for arch in "${archs[@]}"; do
    package_app "$arch"
done
if [[ "$*" == --all ]]; then
    package_app universal
fi
