import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

/// Exception thrown when PDF file creation or sharing fails.
class PdfReportIOException implements Exception {
  final String message;
  final Object? innerException;
  final StackTrace? innerStackTrace;

  PdfReportIOException(
    this.message, {
    this.innerException,
    this.innerStackTrace,
  });

  @override
  String toString() {
    return '$message${innerException != null ? ': $innerException' : ''}';
  }
}

/// Common PDF file I/O and sharing utilities used by report generators.
class PdfReportIO {
  static Future<void> saveAndSharePdf(
    pw.Document pdf,
    String fileName,
    String shareTitle,
  ) async {
    try {
      final bytes = await pdf.save();
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/$fileName');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)], text: shareTitle);
    } catch (error, stackTrace) {
      throw PdfReportIOException(
        'Failed to save or share PDF file "$fileName"',
        innerException: error,
        innerStackTrace: stackTrace,
      );
    }
  }
}
