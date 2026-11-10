# nitro_zxing changes to the vendored zxing-cpp 3.1.1

Re-apply these when updating zxing-cpp.

1. `core/src/pdf417/PDFReader.cpp` (`DoDecode`): report a PDF417 symbol whose
   stop pattern wasn't found as `BarcodeFormat::CompactPDF417` instead of
   `PDF417`. Upstream (3.1.1 and master) never reports Compact PDF417, so
   nitro_zxing couldn't tell the two apart.
