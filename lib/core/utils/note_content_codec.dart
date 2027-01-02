import 'dart:convert';
import 'package:flutter_quill/flutter_quill.dart';

/// 4 tingkat ukuran teks editor: Kecil, Normal, Besar, Sangat Besar.
/// Nilai null berarti Normal (menggunakan ukuran default editor).
const List<String?> noteFontSizeLevels = ['12', null, '20', '26'];

/// Konversi aman antara teks polos dan Delta JSON untuk flutter_quill.
Document documentFromNoteContent({
  required String plainText,
  String? contentDelta,
}) {
  if (contentDelta != null && contentDelta.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(contentDelta);
      if (decoded is List && decoded.isNotEmpty) {
        return Document.fromJson(decoded);
      }
    } catch (_) {
      // Fallback ke plainText jika Delta rusak atau bukan format valid.
    }
  }
  return documentFromPlainText(plainText);
}

Document documentFromPlainText(String text) {
  final normalized = text.replaceAll('\r\n', '\n');
  if (normalized.isEmpty) return Document();
  return Document()..insert(0, normalized);
}

String encodeDocumentDelta(Document document) =>
    jsonEncode(document.toDelta().toJson());

String extractPlainText(Document document) => document.toPlainText().trimRight();

/// Mengembalikan indeks tingkat ukuran (0..3) dari nilai atribut `size`.
int fontSizeLevelIndex(Object? sizeValue) {
  if (sizeValue == null) return 1; // Normal
  final raw = sizeValue.toString().toLowerCase();
  final exact = noteFontSizeLevels.indexOf(raw);
  if (exact != -1) return exact;
  return switch (raw) {
    'small' => 0,
    'large' => 2,
    'huge' => 3,
    _ => () {
        final parsed = double.tryParse(raw);
        if (parsed == null) return 1;
        if (parsed <= 13) return 0;
        if (parsed <= 17) return 1;
        if (parsed <= 22) return 2;
        return 3;
      }(),
  };
}
