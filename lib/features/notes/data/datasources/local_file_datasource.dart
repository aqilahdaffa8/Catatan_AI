import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart' as pdfrx;
import 'package:share_plus/share_plus.dart';
import '../../../../core/utils/backup_codec.dart';
import '../../../../core/utils/note_content_codec.dart';
import '../../../../core/utils/pdf_delta_builder.dart';
import '../models/note_model.dart';

abstract class LocalFileDataSource {
  /// Mengimpor file .txt atau .pdf dan mengembalikan Map berisi 'title' dan 'content'
  Future<Map<String, String>?> importFile();

  /// Mengekspor catatan menjadi file .txt di direktori sementara (untuk share)
  Future<File> exportToTxt(NoteModel note);

  /// Mengekspor catatan menjadi file .pdf di direktori sementara (untuk share)
  Future<File> exportToPdf(NoteModel note);

  /// Membuka dialog simpan agar user memilih lokasi file .txt.
  /// Mengembalikan null jika user membatalkan.
  Future<String?> saveNoteAsTxt(NoteModel note);

  /// Membuka dialog simpan agar user memilih lokasi file .pdf.
  /// Mengembalikan null jika user membatalkan.
  Future<String?> saveNoteAsPdf(NoteModel note);

  /// Membagikan berkas (file .txt atau .pdf) menggunakan Native Share Sheet
  Future<void> shareNoteFile(File file, String title);

  /// Membagikan teks catatan secara langsung ke aplikasi lain
  Future<void> shareNoteText(NoteModel note);

  /// Menyimpan backup seluruh catatan ke file JSON (tanpa API key).
  /// Mengembalikan null jika user membatalkan.
  Future<String?> backupNotesToJson(List<NoteModel> notes);

  /// Memilih file JSON backup dan membaca daftar catatan di dalamnya.
  /// Mengembalikan null jika user membatalkan.
  Future<List<NoteModel>?> pickBackupNotesFromJson();
}

class LocalFileDataSourceImpl implements LocalFileDataSource {
  /// Inisialisasi PDFium cukup sekali, saat PDF pertama kali diimpor.
  static Future<void>? _pdfrxInit;

  /// Cache tema font TTF untuk ekspor PDF agar tidak memuat ulang aset.
  static Future<pw.ThemeData>? _pdfTheme;

  Future<void> _ensurePdfrxInitialized() =>
      _pdfrxInit ??= pdfrx.pdfrxFlutterInitialize();

  Future<pw.ThemeData> _loadPdfTheme() {
    return _pdfTheme ??= () async {
      final results = await Future.wait([
        rootBundle.load('assets/fonts/NotoSans-Regular.ttf'),
        rootBundle.load('assets/fonts/NotoSans-Bold.ttf'),
        rootBundle.load('assets/fonts/NotoSans-Italic.ttf'),
        rootBundle.load('assets/fonts/NotoSans-BoldItalic.ttf'),
        rootBundle.load('assets/fonts/DejaVuSans.ttf'),
      ]);
      return pw.ThemeData.withFont(
        base: pw.Font.ttf(results[0]),
        bold: pw.Font.ttf(results[1]),
        italic: pw.Font.ttf(results[2]),
        boldItalic: pw.Font.ttf(results[3]),
        fontFallback: [pw.Font.ttf(results[4])],
      );
    }();
  }

  @override
  Future<Map<String, String>?> importFile() async {
    try {
      // 1. Buka dialog pemilihan file khusus .txt dan .pdf
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'pdf'],
      );

      if (result == null || result.files.isEmpty) {
        return null; // Pengguna membatalkan pemilihan file
      }

      final pickedFile = result.files.single;
      final path = pickedFile.path;
      if (path == null) {
        throw Exception('File yang dipilih tidak memiliki path yang valid.');
      }

      final file = File(path);
      final fileName = pickedFile.name;
      final fileExtension = fileName.split('.').last.toLowerCase();

      // Gunakan nama file (tanpa ekstensi) sebagai judul default
      final title = fileName.replaceAll(RegExp(r'\.(txt|pdf)$', caseSensitive: false), '');
      String content = '';

      if (fileExtension == 'txt') {
        // 2a. Ekstraksi file .txt secara langsung
        content = await file.readAsString();
      } else if (fileExtension == 'pdf') {
        // 2b. Ekstraksi teks PDF menggunakan PDFium (pdfrx), termasuk
        // PDF dengan stream terkompresi.
        content = await _extractTextFromPdf(file);
        if (content.trim().isEmpty) {
          content = '[Gagal mengekstrak teks dari PDF ini. Format PDF mungkin berupa gambar/hasil scan.]';
        }
      }

      return {
        'title': title,
        'content': content,
        'contentDelta': encodeDocumentDelta(documentFromPlainText(content)),
      };
    } catch (e) {
      throw Exception('Gagal mengimpor file: $e');
    }
  }

  @override
  Future<File> exportToTxt(NoteModel note) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final sanitizedTitle = _sanitizeFileName(note.title);
      final file = File('${tempDir.path}/$sanitizedTitle.txt');
      await file.writeAsString(_buildTxtContent(note));
      return file;
    } catch (e) {
      throw Exception('Gagal mengekspor ke TXT: $e');
    }
  }

  @override
  Future<File> exportToPdf(NoteModel note) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final sanitizedTitle = _sanitizeFileName(note.title);
      final file = File('${tempDir.path}/$sanitizedTitle.pdf');
      final bytes = await _buildPdfBytes(note);
      await file.writeAsBytes(bytes);
      return file;
    } catch (e) {
      throw Exception('Gagal mengekspor ke PDF: $e');
    }
  }

  @override
  Future<String?> saveNoteAsTxt(NoteModel note) async {
    try {
      final bytes = Uint8List.fromList(utf8.encode(_buildTxtContent(note)));
      return await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan catatan sebagai TXT',
        fileName: '${_sanitizeFileName(note.title)}.txt',
        type: FileType.custom,
        allowedExtensions: ['txt'],
        bytes: bytes,
      );
    } catch (e) {
      throw Exception('Gagal menyimpan file TXT: $e');
    }
  }

  @override
  Future<String?> saveNoteAsPdf(NoteModel note) async {
    try {
      final bytes = await _buildPdfBytes(note);
      return await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan catatan sebagai PDF',
        fileName: '${_sanitizeFileName(note.title)}.pdf',
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        bytes: bytes,
      );
    } catch (e) {
      throw Exception('Gagal menyimpan file PDF: $e');
    }
  }

  @override
  Future<void> shareNoteFile(File file, String title) async {
    try {
      final xFile = XFile(file.path);
      await Share.shareXFiles(
        [xFile],
        text: 'Bagikan Catatan: $title',
        subject: title,
      );
    } catch (e) {
      throw Exception('Gagal membagikan file: $e');
    }
  }

  @override
  Future<void> shareNoteText(NoteModel note) async {
    try {
      final textToShare = '${note.title}\n\n${note.content}';
      await Share.share(
        textToShare,
        subject: note.title,
      );
    } catch (e) {
      throw Exception('Gagal membagikan teks catatan: $e');
    }
  }

  @override
  Future<String?> backupNotesToJson(List<NoteModel> notes) async {
    try {
      final jsonText = encodeNotesBackup(notes);
      final bytes = Uint8List.fromList(utf8.encode(jsonText));
      final timestamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      return await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan backup catatan (JSON)',
        fileName: 'catatan_ai_backup_$timestamp.json',
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes,
      );
    } catch (e) {
      throw Exception('Gagal membuat backup JSON: $e');
    }
  }

  @override
  Future<List<NoteModel>?> pickBackupNotesFromJson() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result == null || result.files.isEmpty) return null;

      final path = result.files.single.path;
      if (path == null) {
        throw Exception('File backup yang dipilih tidak memiliki path yang valid.');
      }

      final rawJson = await File(path).readAsString();
      final notes = decodeNotesBackup(rawJson);
      return notes.map(NoteModel.fromEntity).toList();
    } catch (e) {
      throw Exception('Gagal membaca file backup JSON: $e');
    }
  }

  // --- PDF GENERATION HELPERS ---

  String _buildTxtContent(NoteModel note) {
    final formattedDate = DateFormat('dd MMM yyyy, HH:mm').format(note.updatedAt);
    final tagsString = note.tags.isNotEmpty ? '\nTags: ${note.tags.join(', ')}' : '';

    return '''
=========================================
JUDUL   : ${note.title}
TANGGAL : $formattedDate
=========================================

${note.content}
$tagsString
''';
  }

  Future<Uint8List> _buildPdfBytes(NoteModel note) async {
    final doc = pw.Document();
    final pdfTheme = await _loadPdfTheme();
    final formattedDate = DateFormat('dd MMMM yyyy, HH:mm').format(note.updatedAt);

    // Desain tata letak PDF profesional menggunakan pdf/widgets
    doc.addPage(
      pw.MultiPage(
        theme: pdfTheme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            // Judul Catatan
            pw.Text(
              note.title.isEmpty ? 'Tanpa Judul' : note.title,
              style: pw.TextStyle(
                fontSize: 24,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.deepPurple800,
              ),
            ),
            pw.SizedBox(height: 4),

            // Metadata Tanggal & Pin Status
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Terakhir diperbarui: $formattedDate',
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
                if (note.isPinned)
                  pw.Text(
                    '[PINNED NOTE]',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.red600,
                    ),
                  ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Divider(thickness: 1, color: PdfColors.grey400),
            pw.SizedBox(height: 16),

            // Isi Catatan (mempertahankan format Delta)
            ...buildPdfWidgetsFromNoteContent(
              plainText: note.content,
              contentDelta: note.contentDelta,
            ),

            // Footer Tags (Jika Ada)
            if (note.tags.isNotEmpty) ...[
              pw.SizedBox(height: 24),
              pw.Divider(thickness: 0.5, color: PdfColors.grey300),
              pw.SizedBox(height: 8),
              pw.Text(
                'Tags: ${note.tags.map((e) => '#$e').join('  ')}',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontStyle: pw.FontStyle.italic,
                  color: PdfColors.deepPurple600,
                ),
              ),
            ],
          ];
        },
      ),
    );

    return doc.save();
  }

  // --- UTILITY HELPER METHODS ---

  /// Membersihkan karakter ilegal agar aman digunakan sebagai nama file sistem
  String _sanitizeFileName(String title) {
    if (title.trim().isEmpty) return 'catatan_${DateTime.now().millisecondsSinceEpoch}';
    return title
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_') // Ganti karakter ilegal Windows/POSIX
        .replaceAll(' ', '_')
        .toLowerCase();
  }

  /// Mengambil teks dari seluruh halaman PDF menggunakan PDFium.
  Future<String> _extractTextFromPdf(File file) async {
    await _ensurePdfrxInitialized();

    final bytes = await file.readAsBytes();
    final document = await pdfrx.PdfDocument.openData(bytes);

    try {
      final buffer = StringBuffer();
      for (final page in document.pages) {
        final text = await page.loadText();
        final pageText = text?.fullText.trim() ?? '';
        if (pageText.isEmpty) continue;

        if (buffer.isNotEmpty) buffer.writeln();
        buffer.write(pageText);
      }
      return buffer.toString().trim();
    } finally {
      await document.dispose();
    }
  }
}
