import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  // API Key diambil dari file .env (JANGAN hardcode key di sini!)
  // Pastikan file .env berisi: GEMINI_API_KEY=xxxxx
  static String get geminiApiKey => dotenv.env['GEMINI_API_KEY'] ?? '';

  // Model yang cepat dan efisien untuk pemrosesan teks notepad
  static const String geminiModel = 'gemini-3.5-flash';
}