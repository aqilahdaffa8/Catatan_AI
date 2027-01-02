import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'note_content_codec.dart';

/// Ukuran font PDF (pt) untuk 4 tingkat editor: Kecil, Normal, Besar, Sangat Besar.
const List<double> _pdfFontSizes = [10, 12, 16, 21];

class _DeltaRun {
  final String text;
  final Map<String, dynamic> attributes;

  const _DeltaRun(this.text, this.attributes);
}

/// Mengubah konten Delta (atau fallback teks polos) menjadi widget PDF
/// dengan mempertahankan tebal, miring, 4 ukuran teks, bullet, angka, dan checklist.
List<pw.Widget> buildPdfWidgetsFromNoteContent({
  required String plainText,
  String? contentDelta,
}) {
  final document = documentFromNoteContent(
    plainText: plainText,
    contentDelta: contentDelta,
  );
  final ops = document.toDelta().toJson();

  final lines = <List<_DeltaRun>>[[]];
  final lineAttrs = <Map<String, dynamic>>[{}];

  for (final op in ops) {
    final insert = op['insert'];
    if (insert is! String) continue;
    final attrs = (op['attributes'] as Map?)?.cast<String, dynamic>() ?? const {};

    final parts = insert.split('\n');
    for (var i = 0; i < parts.length; i++) {
      final chunk = parts[i];
      if (chunk.isNotEmpty) {
        lines.last.add(_DeltaRun(chunk, attrs));
      }
      if (i < parts.length - 1) {
        lineAttrs[lineAttrs.length - 1] = attrs;
        lines.add([]);
        lineAttrs.add({});
      }
    }
  }

  // Buang baris kosong trailing yang otomatis ditambahkan oleh Quill Delta.
  while (lines.isNotEmpty &&
      lines.last.isEmpty &&
      lineAttrs.last.isEmpty) {
    lines.removeLast();
    lineAttrs.removeLast();
  }

  final widgets = <pw.Widget>[];
  var orderedCounter = 0;

  for (var i = 0; i < lines.length; i++) {
    final runs = lines[i];
    final attrs = lineAttrs[i];
    final listType = attrs['list']?.toString();

    if (listType == 'ordered') {
      orderedCounter++;
    } else {
      orderedCounter = 0;
    }

    final prefix = switch (listType) {
      'bullet' => '• ',
      'ordered' => '$orderedCounter. ',
      'checked' => '☑ ',
      'unchecked' => '☐ ',
      _ => null,
    };

    if (runs.isEmpty && prefix == null) {
      widgets.add(pw.SizedBox(height: 8));
      continue;
    }

    final spans = runs
        .map((r) => pw.TextSpan(
              text: r.text,
              style: _styleFromAttrs(r.attributes),
            ))
        .toList();

    final textWidget = pw.RichText(
      text: pw.TextSpan(
        style: const pw.TextStyle(fontSize: 12, lineSpacing: 4),
        children: spans,
      ),
    );

    if (prefix != null) {
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 12, bottom: 4),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: listType == 'ordered' ? 20 : 14,
                child: pw.Text(
                  prefix,
                  style: const pw.TextStyle(
                    fontSize: 12,
                    color: PdfColors.grey800,
                  ),
                ),
              ),
              pw.Expanded(child: textWidget),
            ],
          ),
        ),
      );
    } else {
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 4),
          child: textWidget,
        ),
      );
    }
  }

  return widgets;
}

pw.TextStyle _styleFromAttrs(Map<String, dynamic> attrs) {
  final isBold = attrs['bold'] == true;
  final isItalic = attrs['italic'] == true;
  final sizeIndex = fontSizeLevelIndex(attrs['size']);

  return pw.TextStyle(
    fontSize: _pdfFontSizes[sizeIndex],
    fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
    fontStyle: isItalic ? pw.FontStyle.italic : pw.FontStyle.normal,
    lineSpacing: 4,
  );
}
