import 'dart:io';
import 'package:pdfrx/pdfrx.dart';
import 'parsers.dart';

Future<ImportBatch> readStatement(String path, String account, {String? password}) async {
  final file = File(path);
  if (await file.length() > 25 * 1024 * 1024) throw const FormatException('Statement exceeds 25 MB.');
  if (path.toLowerCase().endsWith('.csv')) return parseCsv(await file.readAsString(),account);
  if (path.toLowerCase().endsWith('.txt')) return parseStatementText(await file.readAsString(),account);
  if (!path.toLowerCase().endsWith('.pdf')) throw const FormatException('Choose PDF, CSV or TXT.');
  var attempted = false;
  final doc = await PdfDocument.openFile(path, passwordProvider: () async {
    if (attempted) return null;
    attempted = true; return password;
  });
  try {
    if (doc.pages.length > 150) throw const FormatException('PDF exceeds 150 pages.');
    final text = StringBuffer();
    for (final page in doc.pages) {
      final result = await page.loadText();
      if (result != null) text.writeln(result.fullText);
      if (text.length > 1500000) throw const FormatException('Statement text exceeds limit.');
    }
    return parseStatementText(text.toString(),account);
  } finally { await doc.dispose(); }
}
