// On-device check of the full Flutter → FFI → zxing-cpp path, same cases as
// test/native/decode_check.cpp, plus BGRA, encoding, image files, a region and read-only formats:
//   flutter test integration_test -d <device>   (iOS, Android, macOS, Linux, Windows)
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nitro_zxing/nitro_zxing.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('decodes the QR fixture', (_) async {
    final qr = (await rootBundle.load('assets/qr_nitro_256_stride272.luma'))
        .buffer
        .asUint8List();
    final zxing = NitroZxing.instance;
    ZxingResult? decode(Uint8List px, {Set<ZxingFormat> formats = const {}}) =>
        zxing.decode(
          px,
          width: 256,
          height: 256,
          rowStride: 272,
          formats: formats,
          live: true,
        );

    final hit = decode(qr, formats: {ZxingFormat.qrCode})!;
    expect(hit.text, 'https://nitro.shreeman.dev');
    expect(hit.format, ZxingFormat.qrCode);
    expect(hit.corners, hasLength(8));
    expect(decode(qr, formats: {ZxingFormat.code128}), isNull);
    expect(decode(Uint8List(272 * 256)..fillRange(0, 272 * 256, 200)), isNull);
    expect(decode(Uint8List.fromList([1, 2, 3])), isNull);

    // nitro_camera's default frame layout: BGRA, 4 bytes per pixel.
    final bgra = Uint8List(256 * 4 * 256);
    for (var y = 0; y < 256; y++) {
      for (var x = 0; x < 256; x++) {
        final v = qr[y * 272 + x], o = (y * 256 + x) * 4;
        bgra.setAll(o, [v, v, v, 255]);
      }
    }
    expect(
      zxing
          .decode(
            bgra,
            width: 256,
            height: 256,
            pixelFormat: ZxingPixelFormat.bgra,
          )
          ?.text,
      'https://nitro.shreeman.dev',
    );

    // Writing, PNG output and image-file decoding (zxing writers + stb).
    final png = zxing.encodePng(
      'on-device',
      format: ZxingFormat.qrCode,
      width: 200,
      height: 200,
    );
    expect(zxing.decodeImage(png)?.text, 'on-device');
    expect((await zxing.decodeImageAsync(png))?.text, 'on-device');

    // Region of interest: only the top-left quarter, which holds no code.
    expect(
      zxing.decode(
        qr,
        width: 256,
        height: 256,
        rowStride: 272,
        region: (left: 0, top: 0, width: 64, height: 64),
      ),
      isNull,
    );

    // Read-only formats (zxing-cpp samples bundled as assets).
    Future<ZxingResult?> sample(String name) async => zxing.decodeImage(
      (await rootBundle.load('assets/$name.png')).buffer.asUint8List(),
    );
    expect((await sample('rmqr'))?.format, ZxingFormat.rmqrCode);
    expect((await sample('databar'))?.text, '(01)04412345678909');
    expect((await sample('telepen_alpha'))?.format, ZxingFormat.telepen);
    expect((await sample('dx_film_edge'))?.format, ZxingFormat.dxFilmEdge);
    expect((await sample('aztec_rune'))?.format, ZxingFormat.aztecRune);
    expect((await sample('compact_pdf417'))?.format, ZxingFormat.compactPdf417);
    final addOn = zxing.decodeImage(
      (await rootBundle.load('assets/ean13_addon.png')).buffer.asUint8List(),
      options: const ZxingReaderOptions(eanAddOn: ZxingEanAddOn.read),
    );
    expect(addOn?.text, '978073520044951299');
  });
}
