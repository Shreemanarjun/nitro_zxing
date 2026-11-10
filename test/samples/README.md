Sample images for the formats nitro_zxing can read but not write, mostly from
zxing-cpp's test corpus (https://github.com/zxing-cpp/zxing-cpp, tag v3.1.1,
test/samples/, Apache-2.0). Each `.txt` holds the expected text in `plain`
text mode.

| File | Source |
| :--- | :--- |
| rmqr.png | rmqrcode-1/R17x139.png |
| maxicode.png | maxicode-1/MODE2.png |
| databar.png | rss14-1/1.png |
| databar_expanded.png | rssexpanded-1/10.png |
| databar_limited.png | databarltd-1/00.png |
| telepen_numeric.png | telepen-1/telepen-numeric-1.png |
| telepen_alpha.png | telepen-1/telepen-alpha-2.png |
| dx_film_edge.png | dxfilmedge-1/2.png |
| code32.png | code39-1/code32-1.png |
| pzn.png | code39-1/pzn-1.png |
| micro_pdf417.png | micropdf417-1/MPDF-0.png |
| aztec_rune.png | aztec-1/rune-1.png |
| ean13_addon.png | ean13-extension-1/1.png (`.txt` = text with `eanAddOn: read`) |
| compact_pdf417.png | generated with zxing-cpp's PDF417 writer (`setCompact(true)`) |
