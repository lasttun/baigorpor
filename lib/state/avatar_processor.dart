import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Decodes user-uploaded photo bytes, center-crops to a square, and scales
/// down to a lightweight PNG base64 payload (~20-65 KB) safe for Firestore `prefs`.
Future<String?> processProfilePhotoToBase64(Uint8List rawBytes) async {
  if (rawBytes.isEmpty) return null;
  ui.Codec? codec;
  ui.Image? src;
  try {
    codec = await ui.instantiateImageCodec(rawBytes);
    final frame = await codec.getNextFrame();
    src = frame.image;

    for (final targetSize in const [160, 112, 84]) {
      final png = await _renderSquarePng(src, targetSize);
      if (png == null) return null;
      if (png.length <= 72000 || targetSize == 84) {
        return base64Encode(png);
      }
    }
    return null;
  } catch (_) {
    return null;
  } finally {
    src?.dispose();
    codec?.dispose();
  }
}

Future<Uint8List?> _renderSquarePng(ui.Image src, int targetSize) async {
  final side = math.min(src.width, src.height).toDouble();
  final srcLeft = (src.width - side) / 2.0;
  final srcTop = (src.height - side) / 2.0;

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..filterQuality = ui.FilterQuality.high;
  canvas.drawImageRect(
    src,
    ui.Rect.fromLTWH(srcLeft, srcTop, side, side),
    ui.Rect.fromLTWH(0, 0, targetSize.toDouble(), targetSize.toDouble()),
    paint,
  );
  final picture = recorder.endRecording();
  ui.Image? out;
  try {
    out = await picture.toImage(targetSize, targetSize);
    final byteData = await out.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  } finally {
    out?.dispose();
    picture.dispose();
  }
}
