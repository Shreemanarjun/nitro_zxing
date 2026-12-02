## 0.0.4 - 2026-12-02

* Requires nitro ^0.9.3 (regenerated bridges).

## 0.0.3 - 2026-11-23

* Requires nitro ^0.9.1 (regenerated bridges). Apps must move every Nitro
  plugin to 0.9 together.

## 0.0.2 - 2026-11-10

* Read Telepen (incl. Alpha / Numeric) and DX Film Edge: 27 formats in all.
* EAN-2 / EAN-5 add-ons: `ZxingReaderOptions(eanAddOn: ZxingEanAddOn.read)`.
* New formats `code32`, `pzn`, `itf14`, `microPdf417`, `compactPdf417` and
  `aztecRune`. These codes used to be reported as their parent (`code39`,
  `itf`, `pdf417`, `aztec`); asking for the parent still returns them.
* Smaller native library with the same API and decode speed: 1.58 MB instead
  of 2.16 MB per Android arm64 app (−27 %), −17 % on Linux, −5 % on iOS.
* `LICENSE` is plain MIT, so pub.dev detects it; bundled third-party licenses
  moved to `THIRD_PARTY_NOTICES.md`.

## 0.0.1 - 2026-11-04

Initial release: zxing-cpp 3.1.1 over nitro FFI for Dart and Flutter on
Android, iOS, macOS, Windows and Linux (build hook; needs CMake).

* Read 19 symbologies from raw pixels (luma, BGRA, RGBA, ARGB, ABGR, RGB, BGR)
  or image files: `decode`, `decodeAll`, `decodeImage`, plus `…Async` variants.
* Live-camera mode, region of interest, reader options with presets, and rich
  results with overlay helpers (`bounds`, `center`, `scale`).
* Write 13 formats to pixels or PNG: `encode`, `encodePng`.
