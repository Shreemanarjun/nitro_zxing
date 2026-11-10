// Assert-based check of the nitro_zxing decoder through the generated interface,
// including the raw invalid inputs the Dart tests can't produce.
// Compiled together with the sources, as the shared library exports only the
// nitro bridge. Run from the package root:
//   cmake -S src -B build/host -DCMAKE_BUILD_TYPE=Release && cmake --build build/host
//   cc -c -O2 -DDART_SHARED_LIB -Isrc/native src/dart_api_dl.c -o build/dart_api_dl.o
//   c++ -std=c++20 -O2 -DDART_SHARED_LIB -Ilib/src/generated/cpp -Isrc -Isrc/native -Isrc/zxing-cpp/core/src \
//     -Ibuild/host/zxing-cpp test/native/decode_check.cpp src/HybridNitroZxing.cpp src/nitro_zxing.cpp \
//     lib/src/generated/cpp/nitro_zxing.bridge.g.cpp build/dart_api_dl.o build/host/zxing-cpp/libZXing.a \
//     -o build/decode_check
//   build/decode_check test/native/qr_nitro_256_stride272.luma
#include "nitro_zxing.native.g.h"
#include <cassert>
#include <climits>
#include <cstdio>
#include <exception>
#include <fstream>
#include <iterator>
#include <vector>

// Reader options as the bridge hands them to the impl: the record payload
// without its 4-byte length prefix. `e` sets every enum option at once.
struct Options {
  NitroCppBuffer full;
  explicit Options(std::vector<ZxingFormat> formats, int e = 0)
      : full(ZxingReadOptions{std::move(formats), false, false, false, false, false, static_cast<ZxingBinarizer>(e),
                              static_cast<ZxingTextMode>(e == 0 ? ZXINGTEXTMODE_HRI : e), 0, true, 0, 0, 0, 0,
                              static_cast<ZxingEanAddOn>(e)}
                 .toNativeBuffer()) {}
  ~Options() { free((void*)full.data); }
  NitroCppBuffer payload() const { return {full.data + 4, full.size - 4}; }
};

static std::vector<ZxingResult> results(NitroCppBuffer buf) {
  NitroRecordReader r(buf.data + 4, buf.size - 4);
  auto out = r.readIndexedList<ZxingResult>([](NitroRecordReader& r) { return ZxingResult::fromReader(r); });
  free((void*)buf.data);
  return out;
}

static std::vector<ZxingResult> decode(const std::vector<uint8_t>& px, int w, int h, int stride,
                                       std::vector<ZxingFormat> formats, int enums = 0,
                                       ZxingPixelFormat pixelFormat = ZXINGPIXELFORMAT_LUMA) {
  return results(nitro_zxing_get_impl()->readBarcodes(px.data(), px.size(), w, h, stride, pixelFormat,
                                                      Options(std::move(formats), enums).payload()));
}

template <typename F>
static bool throws(F f) {
  try {
    f();
  } catch (const std::exception&) {
    return true;
  }
  return false;
}

int main(int, char** argv) {
  std::ifstream file(argv[1], std::ios::binary);
  std::vector<uint8_t> px((std::istreambuf_iterator<char>(file)), {});
  auto hits = decode(px, 256, 256, 272, {ZXINGFORMAT_QR_CODE});
  assert(hits.size() == 1);
  std::printf("text='%s' format=%d corners=%zu\n", hits[0].text.c_str(), (int)hits[0].format, hits[0].corners.size());
  assert(hits[0].text == "https://nitro.shreeman.dev" && hits[0].format == ZXINGFORMAT_QR_CODE && hits[0].corners.size() == 8);
  assert(decode(px, 256, 256, 272, {}).size() == 1);                     // empty = every format
  assert(decode(px, 256, 256, 272, {ZXINGFORMAT_CODE128}).empty());      // Code 128 only: no QR
  std::vector<uint8_t> blank(272 * 256, 200);
  assert(decode(blank, 256, 256, 272, {}).empty());                      // nothing to find
  assert(decode({1, 2, 3}, 256, 256, 272, {}).empty());                  // short buffer rejected

  // Raw values the typed Dart API can't send: the impl must stay safe.
  auto* impl = nitro_zxing_get_impl();
  const auto bad = [](int v) { return static_cast<ZxingFormat>(v); };
  assert(decode(px, 256, 256, 272, {bad(99), bad(-1), ZXINGFORMAT_QR_CODE}).size() == 1);  // unknown formats skipped
  assert(decode(px, 256, 256, 272, {}, 99).size() == 1);                // unknown enum options fall back
  assert(decode(px, 256, 256, 272, {}, -1).size() == 1);
  assert(decode(px, 256, 256, 272, {}, 0, static_cast<ZxingPixelFormat>(99)).empty());
  assert(decode(px, 256, 256, 272, {}, 0, static_cast<ZxingPixelFormat>(-1)).empty());
  const Options any({});
  assert(results(impl->readBarcodes(nullptr, 0, 256, 256, 272, ZXINGPIXELFORMAT_LUMA, any.payload())).empty());
  assert(results(impl->readBarcodesFromImage(nullptr, 0, any.payload())).empty());
  assert(results(impl->readBarcodesFromImage(px.data(), size_t(INT_MAX) + 1, any.payload())).empty());  // not read
  assert(throws([&] { impl->writeBarcode("x", bad(-1), 0, 0, -1, -1); }));
  assert(throws([&] { impl->writeBarcode("x", bad(99), 0, 0, -1, -1); }));
  assert(throws([&] { impl->lumaToPng(nullptr, 0, 4, 4); }));
  std::puts("ok");
}
