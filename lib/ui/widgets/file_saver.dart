import 'dart:typed_data';

import 'file_saver_stub.dart'
    if (dart.library.js_interop) 'file_saver_web.dart'
    if (dart.library.io) 'file_saver_io.dart' as impl;

class FileSaveResult {
  const FileSaveResult({
    required this.saved,
    this.locationLabel,
    this.preferOsShareOnMobile = false,
  });

  final bool saved;
  final String? locationLabel;
  final bool preferOsShareOnMobile;
}

/// Saves PNG bytes directly to Downloads on Web and Desktop OS, or signals
/// OS Share sheet on mobile platforms.
Future<FileSaveResult> savePngToDevice(Uint8List bytes, String fileName) =>
    impl.savePngToDevice(bytes, fileName);
