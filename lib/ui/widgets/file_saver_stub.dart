import 'dart:typed_data';

import 'file_saver.dart';

Future<FileSaveResult> savePngToDevice(Uint8List bytes, String fileName) async {
  return const FileSaveResult(saved: false);
}
