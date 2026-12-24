import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'file_saver.dart';

Future<FileSaveResult> savePngToDevice(Uint8List bytes, String fileName) async {
  if (Platform.isIOS || Platform.isAndroid) {
    return const FileSaveResult(saved: false, preferOsShareOnMobile: true);
  }
  final dir = await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  final sep = Platform.pathSeparator;
  final file = File('${dir.path}$sep$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return FileSaveResult(saved: true, locationLabel: file.path);
}
