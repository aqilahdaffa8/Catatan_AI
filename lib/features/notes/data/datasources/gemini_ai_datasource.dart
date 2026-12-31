import 'package:google_generative_ai/google_generative_ai.dart';
import '../../../../core/constants/app_constants.dart';

abstract class GeminiAiDataSource {
  /// Menghasilkan judul singkat (maks 6 kata) berdasarkan isi catatan
  Future<String> generateTitle(String content);

  /// Merangkum poin-poin penting dari catatan panjang ke dalam format *bullet points*
  Future<String> summarizeNote(String content);

  /// Merapikan tata bahasa, tanda baca, dan struktur teks tanpa mengubah makna
  Future<String> polishText(String content);

  /// Menjawab pertanyaan pengguna berdasarkan konteks isi catatan yang sedang dibuka
  Future<String> askAi(String content, String question);
}

class GeminiAiDataSourceImpl implements GeminiAiDataSource {
  /// Dibuat setiap kali dipakai agar key yang baru disimpan langsung berlaku.
  GenerativeModel _buildModel() {
    final apiKey = AppConstants.geminiApiKey;
    if (apiKey.isEmpty) {
      throw Exception(
          'API key Gemini belum diisi. Ketuk ikon kunci di halaman utama.');
    }
    return GenerativeModel(
      model: AppConstants.geminiModel,
      apiKey: apiKey,
      // Mengatur temperatur rendah agar respons AI lebih analitis, fokus, dan konsisten
      generationConfig: GenerationConfig(
        temperature: 0.3,
        // Cukup besar untuk merapikan catatan panjang tanpa terpotong.
        maxOutputTokens: 8192,
      ),
    );
  }

  @override
  Future<String> generateTitle(String content) async {
    _validateContent(content);
    try {
      final prompt = '''
Kamu adalah asisten editor yang sangat ahli dalam membuat judul.
Tugasmu: Buatkan SATU judul yang sangat menarik, padat, dan relevan untuk catatan di bawah ini.

ATURAN KETAT:
1. Maksimal 6 kata.
2. Gunakan bahasa yang SAMA dengan bahasa yang digunakan pada catatan.
3. JANGAN gunakan tanda kutip, markdown, atau titik di akhir kalimat.
4. JANGAN berikan kata pengantar atau penjelasan apa pun. LANGSUNG tuliskan judulnya saja.

Isi Catatan:
"$content"
''';

      final response = await _generateWithRetry(prompt);
      return _cleanResponse(response.text);
    } catch (e) {
      throw Exception('Gagal membuat judul otomatis: ${_handleError(e)}');
    }
  }

  @override
  Future<String> summarizeNote(String content) async {
    _validateContent(content);
    try {
      final prompt = '''
Kamu adalah asisten produktivitas yang ahli dalam merangkum informasi kompleks.
Tugasmu: Buat rangkuman eksekutif dari catatan di bawah ini menggunakan format *bullet points*.

ATURAN KETAT:
1. Ambil poin-poin paling penting saja (maksimal 5 poin utama).
2. Gunakan bahasa yang SAMA dengan bahasa yang digunakan pada isi catatan.
3. Gunakan format Markdown untuk penekanan (bold pada kata kunci).
4. JANGAN berikan kalimat pembuka seperti "Berikut adalah rangkuman:" atau penutup. LANGSUNG berikan daftar poinnya.

Isi Catatan:
"$content"
''';

      final response = await _generateWithRetry(prompt);
      return _cleanResponse(response.text);
    } catch (e) {
      throw Exception('Gagal merangkum catatan: ${_handleError(e)}');
    }
  }

  @override
  Future<String> polishText(String content) async {
    _validateContent(content);
    try {
      final prompt = '''
Kamu adalah editor naskah profesional.
Tugasmu: Rapikan teks catatan di bawah ini agar memiliki tata bahasa yang benar, struktur paragraf yang rapi, tanda baca yang tepat, dan alur baca yang profesional.

ATURAN KETAT:
1. JANGAN mengubah makna, fakta, atau informasi asli dari teks.
2. Pertahankan bahasa asal (jika santai jadikan santai terstruktur, jika formal jadikan formal baku).
3. JANGAN berikan komentar, intro, atau outro. LANGSUNG kembalikan teks yang sudah dirapikan.

Teks Asli:
"$content"
''';

      final response = await _generateWithRetry(prompt);
      return _cleanResponse(response.text);
    } catch (e) {
      throw Exception('Gagal merapikan teks: ${_handleError(e)}');
    }
  }

  @override
  Future<String> askAi(String content, String question) async {
    if (question.trim().isEmpty) {
      throw Exception('Pertanyaan tidak boleh kosong.');
    }
    try {
      final prompt = '''
Kamu adalah asisten AI pintar di dalam aplikasi catatan. 
Tugasmu: Jawab pertanyaan pengguna secara akurat BERDASARKAN konteks isi catatan yang diberikan di bawah ini.

ATURAN KETAT:
1. Jika jawaban ada di dalam catatan, jawab dengan jelas, ramah, dan ringkas.
2. Jika jawaban TIDAK ADA di dalam catatan, katakan dengan sopan: "Maaf, informasi tersebut tidak ditemukan di dalam catatan ini." lalu berikan jawaban umum jika relevan dengan menandainya sebagai "[Informasi Umum]".
3. Gunakan bahasa yang sama dengan pertanyaan pengguna.

--- KONTEKS CATATAN ---
"$content"
-----------------------

Pertanyaan Pengguna: "$question"
''';

      final response = await _generateWithRetry(prompt);
      return _cleanResponse(response.text);
    } catch (e) {
      throw Exception('Gagal memproses jawaban AI: ${_handleError(e)}');
    }
  }

  // --- PRIVATE UTILITY METHODS ---

  /// Membungkus pemanggilan Gemini API dengan retry + exponential backoff.
  /// Menangani error 503 "model overloaded" / high demand yang sering terjadi
  /// pada jam sibuk, terutama di free tier.
  Future<GenerateContentResponse> _generateWithRetry(
    String prompt, {
    int maxRetries = 3,
  }) async {
    final model = _buildModel();
    int attempt = 0;
    while (true) {
      try {
        return await model.generateContent([Content.text(prompt)]);
      } catch (e) {
        final errString = e.toString().toLowerCase();
        final isOverloaded = errString.contains('503') ||
            errString.contains('overloaded') ||
            errString.contains('unavailable') ||
            errString.contains('high demand');

        attempt++;
        if (!isOverloaded || attempt > maxRetries) {
          rethrow;
        }
        // Exponential backoff: 1s, 2s, 4s sebelum mencoba lagi
        final delaySeconds = 1 << (attempt - 1);
        await Future.delayed(Duration(seconds: delaySeconds));
      }
    }
  }

  /// Mencegah API call sia-sia jika catatan kosong atau terlalu pendek
  void _validateContent(String content) {
    if (content.trim().isEmpty) {
      throw Exception('Isi catatan masih kosong. Tulis sesuatu terlebih dahulu agar AI bisa bekerja!');
    }
    if (content.trim().split(RegExp(r'\s+')).length < 3) {
      throw Exception('Isi catatan terlalu pendek (minimal 3 kata) untuk diproses oleh AI.');
    }
  }

  /// Membersihkan sisa *whitespace* atau spasi yang tidak perlu dari output AI
  String _cleanResponse(String? rawText) {
    if (rawText == null || rawText.trim().isEmpty) {
      throw Exception('AI mengembalikan respons kosong. Silakan coba lagi.');
    }
    return rawText.trim();
  }

  /// Menangani pesan error HTTP/API agar lebih mudah dibaca oleh pengguna di UI
  String _handleError(Object error) {
    final errString = error.toString().toLowerCase();
    if (errString.contains('api_key') || errString.contains('invalid api key')) {
      return 'API Key Gemini tidak valid atau salah. Periksa lewat ikon kunci.';
    } else if (errString.contains('socketexception') || errString.contains('network') || errString.contains('failed host lookup')) {
      return 'Tidak ada koneksi internet. Fitur AI membutuhkan koneksi internet aktif.';
    } else if (errString.contains('quota') || errString.contains('429')) {
      return 'Batas harian penggunaan AI (Quota) telah habis. Coba beberapa saat lagi.';
    } else if (errString.contains('503') ||
        errString.contains('overloaded') ||
        errString.contains('unavailable') ||
        errString.contains('high demand')) {
      return 'Server AI sedang sibuk (high demand). Sudah dicoba beberapa kali, silakan coba lagi dalam beberapa saat.';
    }
    return error.toString();
  }
}