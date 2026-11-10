#!/usr/bin/env bash
# Release checks on what users actually receive. Builds the example's release
# APKs and iOS app, then verifies the native library bundled in each:
#   - every symbol the Dart bindings bind is exported;
#   - nothing but the nitro bridge is exported (zxing-cpp / stb stay private);
#   - Android: needs only system libraries, 16 KB page alignment, has a
#     build-id and an entry in AGP's native-debug-symbols.zip;
#   - iOS: a dSYM with the binary's UUID, so crash addresses resolve to names.
# macOS with Xcode and the Android NDK.
#   tool/check_release.sh
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=build/release_check
mkdir -p "$OUT"
NDK_BIN=$(ls -d "${ANDROID_HOME:-$HOME/Library/Android/sdk}"/ndk/*/toolchains/llvm/prebuilt/*/bin | tail -1)
REQUIRED=$(grep -oE "symbol: '[A-Za-z0-9_]+'" lib/src/nitro_zxing.g.dart | sed -E "s/symbol: '(.*)'/\1/" | sort -u)
FAILED=0

check() { # check <what> <problems, empty = pass>
  if [ -z "$2" ]; then echo "  PASS $1"; else echo "  FAIL $1: $2"; FAILED=1; fi
}
check_exports() { # check_exports <exported names, one per line>
  check "all $(echo "$REQUIRED" | wc -l | tr -d ' ') bound symbols exported" \
    "$(comm -23 <(echo "$REQUIRED") <(echo "$1" | sort -u) | tr '\n' ' ')"
  check "only the bridge exported ($(echo "$1" | wc -l | tr -d ' ') symbols)" \
    "$(echo "$1" | grep -vE '^(nitro_zxing_|Dart_|_ZT[IS]NSt)' | head -5 | tr '\n' ' ' || true)"
}

(cd example && flutter build apk --release --split-per-abi >/dev/null)
SYMBOLS=$(unzip -l example/build/app/outputs/native-debug-symbols/release/native-debug-symbols.zip)
for abi in arm64-v8a armeabi-v7a x86_64; do
  echo "Android $abi"
  unzip -o -q "example/build/app/outputs/flutter-apk/app-$abi-release.apk" "lib/$abi/libnitro_zxing.so" -d "$OUT"
  so="$OUT/lib/$abi/libnitro_zxing.so"
  check_exports "$("$NDK_BIN/llvm-nm" -D --defined-only "$so" | awk '{print $3}')"
  check "needs only system libraries" "$("$NDK_BIN/llvm-readelf" -d "$so" | grep NEEDED |
    grep -vE '\[lib(android|log|m|dl|c)\.so\]' | tr '\n' ' ' || true)"
  check "16 KB page alignment" "$("$NDK_BIN/llvm-readelf" -l "$so" | awk '/LOAD/ && $NF != "0x4000" {print $NF}' | tr '\n' ' ')"
  check "has a build-id" "$("$NDK_BIN/llvm-readelf" -n "$so" | grep -q 'Build ID' || echo missing)"
  check "in native-debug-symbols.zip" "$(echo "$SYMBOLS" | grep -q "$abi/libnitro_zxing.so.sym" || echo missing)"
done

echo "iOS arm64"
(cd example && flutter build ios --release --no-codesign >/dev/null)
bin=example/build/ios/iphoneos/Runner.app/Frameworks/nitro_zxing.framework/nitro_zxing
dsym=example/build/ios/Release-iphoneos/nitro_zxing.framework.dSYM/Contents/Resources/DWARF/nitro_zxing
check_exports "$(nm -gU "$bin" | awk '{print $3}' | sed 's/^_//')"
check "dSYM matches the binary" "$([ -f "$dsym" ] && [ "$(dwarfdump --uuid "$bin" | awk '{print $2}')" = \
  "$(dwarfdump --uuid "$dsym" | awk '{print $2}')" ] || echo 'missing or different UUID')"
check "dSYM has function names" "$([ "$(nm "$dsym" 2>/dev/null | grep -c ' [tT] ')" -gt 100 ] || echo none)"

[ "$FAILED" = 0 ] && echo "release checks passed" || { echo "release checks FAILED"; exit 1; }
