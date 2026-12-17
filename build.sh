#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dest="${1:-$PWD/build}"
mkdir -p "$dest"
dest="$(cd "$dest" && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/pangwen-build.XXXXXXXX")"
product="$dest/旁问.app"
flags=(-target arm64-apple-macosx14.0 -module-cache-path "${MODULE_CACHE:-$tmp/Modules}")
sources=(Sources/*.swift)
if [[ "${QA_BUILD:-0}" == 1 ]]; then
  flags+=(-D QA)
  sources+=(Tests/QA.swift)
  product="$dest/PangwenTest.app"
else
  flags+=(-O)
fi
mkdir -p "$tmp/assembly.app/Contents/MacOS" "$tmp/assembly.app/Contents/Resources"
cp Info.plist "$tmp/assembly.app/Contents/"
if [[ "${QA_BUILD:-0}" == 1 ]]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier local.pangwen.SideChatQA" "$tmp/assembly.app/Contents/Info.plist"
fi
cp -R Resources/. "$tmp/assembly.app/Contents/Resources/"
mkdir -p "$tmp/Pangwen.iconset"
xcrun swiftc -module-cache-path "${MODULE_CACHE:-$tmp/Modules}" Icon.swift -o "$tmp/MakeIcon"
"$tmp/MakeIcon" "$tmp/Pangwen.iconset" "$tmp/assembly.app/Contents/Resources/Pangwen.icns"
xcrun swiftc "${flags[@]}" "${sources[@]}" -o "$tmp/assembly.app/Contents/MacOS/Pangwen"
codesign --force --sign - --timestamp=none "$tmp/assembly.app"
codesign --verify --strict --deep "$tmp/assembly.app"
if [[ -e "$product" ]]; then
  echo "目标已存在，请换一个输出目录。Existing product at $product" >&2
  exit 1
fi
ditto --noextattr --norsrc "$tmp/assembly.app" "$product"
codesign --verify --deep "$product"
echo "$product"
