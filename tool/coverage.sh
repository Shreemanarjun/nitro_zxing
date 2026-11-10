#!/usr/bin/env bash
# Line coverage of the hand-written code, failing below 100 %:
#   Dart  lib/ minus nitro's generated *.g.dart
#   C++   src/HybridNitroZxing.cpp
# macOS with Xcode's clang only. The C++ part rebuilds the build hook's own
# CMake dir with coverage flags, runs the Dart tests and the C++ check against
# it, then deletes that dir so the next build is a clean one.
#   tool/coverage.sh
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=build/cov
COV="-fprofile-instr-generate -fcoverage-mapping"
HOOKS=.dart_tool/hooks_runner/shared/nitro_zxing
rm -rf "$OUT" coverage && mkdir -p "$OUT"
trap 'rm -rf "$HOOKS" .dart_tool/lib' EXIT

dart test >/dev/null # the hook builds its CMake dir on first run
HOOK=$(ls -td "$HOOKS"/build/*/cmake | head -1)
cmake -S src -B "$HOOK" -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_FLAGS="$COV" -DCMAKE_CXX_FLAGS="$COV" \
  -DCMAKE_SHARED_LINKER_FLAGS=-fprofile-instr-generate >/dev/null
cmake --build "$HOOK" --parallel >/dev/null

# Dart tests: Dart coverage, plus C++ coverage through the instrumented library.
LLVM_PROFILE_FILE="$PWD/$OUT/dart-%p%c.profraw" dart test --coverage=coverage | tail -1
dart pub global activate coverage >/dev/null
dart pub global run coverage:format_coverage --lcov --in=coverage --out="$OUT/lcov.info" --report-on=lib

# C++ check: the raw invalid inputs the Dart API can't send.
clang -c -O2 $COV -DDART_SHARED_LIB -Isrc/native src/dart_api_dl.c -o "$OUT/dart_api_dl.o"
clang++ -std=c++20 -O2 $COV -DDART_SHARED_LIB -Ilib/src/generated/cpp -Isrc -Isrc/native -Isrc/zxing-cpp/core/src \
  -I"$HOOK/zxing-cpp" test/native/decode_check.cpp src/HybridNitroZxing.cpp src/nitro_zxing.cpp \
  lib/src/generated/cpp/nitro_zxing.bridge.g.cpp "$OUT/dart_api_dl.o" "$HOOK/zxing-cpp/libZXing.a" \
  -o "$OUT/decode_check" 2>/dev/null
LLVM_PROFILE_FILE="$OUT/cpp.profraw" "$OUT/decode_check" test/native/qr_nitro_256_stride272.luma | tail -1

xcrun llvm-profdata merge -sparse "$OUT"/*.profraw -o "$OUT/all.profdata"
xcrun llvm-cov export "$HOOK/libnitro_zxing.dylib" -object "$OUT/decode_check" -instr-profile="$OUT/all.profdata" \
  -summary-only src/HybridNitroZxing.cpp >"$OUT/cpp.json"
xcrun llvm-cov show "$HOOK/libnitro_zxing.dylib" -object "$OUT/decode_check" -instr-profile="$OUT/all.profdata" \
  --show-branches=count src/HybridNitroZxing.cpp >"$OUT/HybridNitroZxing.cpp.txt"

python3 - "$OUT" <<'EOF'
import json, sys
out = sys.argv[1]
hit = total = 0
missed = []
for line in open(f"{out}/lcov.info"):
    line = line.strip()
    if line.startswith("SF:"):
        name = line[3:]
        ours = not name.endswith(".g.dart")
    elif line.startswith("DA:") and ours:
        number, count = line[3:].split(",")[:2]
        total += 1
        hit += count != "0"
        if count == "0":
            missed.append(f"{name}:{number}")
t = json.load(open(f"{out}/cpp.json"))["data"][0]["totals"]
cpp = {k: (t[k]["covered"], t[k]["count"]) for k in ("lines", "functions", "branches")}
print(f"Dart lib/ (hand-written)    lines {hit}/{total}")
print("C++ HybridNitroZxing.cpp    " + "  ".join(f"{k} {c}/{n}" for k, (c, n) in cpp.items()))
print(f"annotated C++ source: {out}/HybridNitroZxing.cpp.txt")
for m in missed:
    print("uncovered:", m)
sys.exit(hit != total or cpp["lines"][0] != cpp["lines"][1] or cpp["functions"][0] != cpp["functions"][1])
EOF
