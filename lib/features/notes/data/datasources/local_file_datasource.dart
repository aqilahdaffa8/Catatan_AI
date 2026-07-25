import 'dart:io';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../models/note_model.dart';

abstract class LocalFileDataSource {
  /// Mengimpor file .txt atau .pdf dan mengembalikan Map berisi 'title' dan 'content'
  Future<Map<String, String>?> importFile();

  /// Mengekspor catatan menjadi file .txt di direktori lokal
  Future<File> exportToTxt(NoteModel note);

  /// Mengekspor catatan menjadi file .pdf yang berformat rapi di direktori lokal
  Future<File> exportToPdf(NoteModel note);

  /// Membagikan berkas (file .txt atau .pdf) menggunakan Native Share Sheet
  Future<void> shareNoteFile(File file, String title);

  /// Membagikan teks catatan secara langsung ke aplikasi lain
  Future<void> shareNoteText(NoteModel note);
}

class LocalFileDataSourceImpl implements LocalFileDataSource {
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

      final file = File(result.files.single.path!);
      final fileName = result.files.single.name;
      final fileExtension = fileName.split('.').last.toLowerCase();
      
      // Gunakan nama file (tanpa ekstensi) sebagai judul default
      final title = fileName.replaceAll(RegExp(r'\.(txt|pdf)$', caseSensitive: false), '');
      String content = '';

      if (fileExtension == 'txt') {
        // 2a. Ekstraksi file .txt secara langsung
        content = await file.readAsString();
      } else if (fileExtension == 'pdf') {
        // 2b. Ekstraksi dasar teks dari binary PDF (tanpa OCR berat)
        // Mengekstrak karakter ASCII/UTF-8 yang terbaca di dalam stream PDF
        final bytes = await file.readAsBytes();
        content = _extractTextFromPdfBytes(bytes);
        if (content.trim().isEmpty) {
          content = '[Gagal mengekstrak teks dari PDF ini. Format PDF mungkin berupa gambar/hasil scan.]';
        }
      }

      return {
        'title': title,
        'content': content,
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

      final formattedDate = DateFormat('dd MMM yyyy, HH:mm').format(note.updatedAt);
      final tagsString = note.tags.isNotEmpty ? '\nTags: ${note.tags.join(', ')}' : '';

      final stringContent = '''
=========================================
JUDUL   : ${note.title}
TANGGAL : $formattedDate
=========================================

${note.content}
$tagsString
''';

      await file.writeAsString(stringContent);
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

      final doc = pw.Document();
      final formattedDate = DateFormat('dd MMMM yyyy, HH:mm').format(note.updatedAt);

      // Desain tata letak PDF profesional menggunakan pdf/widgets
      doc.addPage(
        pw.MultiPage(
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

              // Isi Catatan
              pw.Paragraph(
                text: note.content,
                style: const pw.TextStyle(
                  fontSize: 12,
                  lineSpacing: 4,
                ),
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

      final bytes = await doc.save();
      await file.writeAsBytes(bytes);
      return file;
    } catch (e) {
      throw Exception('Gagal mengekspor ke PDF: $e');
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

  // --- UTILITY HELPER METHODS ---

  /// Membersihkan karakter ilegal agar aman digunakan sebagai nama file sistem
  String _sanitizeFileName(String title) {
    if (title.trim().isEmpty) return 'catatan_${DateTime.now().millisecondsSinceEpoch}';
    return title
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_') // Ganti karakter ilegal Windows/POSIX
        .replaceAll(' ', '_')
        .toLowerCase();
  }

  /// Ekstraktor teks dasar dari PDF stream/binary tanpa library OCR berat
  String _extractTextFromPdfBytes(List<int> bytes) {
    try {
      final latin1String = latin1.decode(bytes, allowInvalid: true);
      
      // Mencari teks di dalam operator stream PDF reguler: (Teks) Tj atau (Teks) TJ
      final regExp = RegExp(r'\((.*?)\)\s*T[jJ]');
      final matches = regExp.allMatches(latin1String);
      
      final StringBuffer extractedText = StringBuffer();
      for (final match in matches) {
        final group = match.group(1);
        if (group != null && group.isNotEmpty) {
          // Bersihkan karakter escape PDF seperti \r, \n, \\, \(, \)
          final cleanText = group
              .replaceAll(r'\\', '\\')
              .replaceAll(r'\(', '(')
              .replaceAll(r'\)', ')')
              .replaceAll(r'\n', '\n')
              .replaceAll(r'\r', '');
          
          // Hanya ambil jika mengandung karakter alfanumerik yang wajar
          if (RegExp(r'[a-zA-Z0-9]').hasMatch(cleanText)) {
            extractedText.write('$cleanText ');
          }
        }
      }
      return extractedText.toString().trim();
    } catch (e) {
      return '';
    }
  }
}