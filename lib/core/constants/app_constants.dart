import 'package:hive/hive.dart';
import 'hive_constants.dart';

class AppConstants {
  static const String _apiKeyField = 'gemini_api_key';

  // API Key diisi pengguna di aplikasi dan disimpan di perangkatnya sendiri.
  // Jangan pernah menaruh key di kode atau asset, karena ikut masuk ke APK.
  static String get geminiApiKey =>
      Hive.box<String>(HiveConstants.settingsBox).get(_apiKeyField) ?? '';

  static Future<void> saveGeminiApiKey(String key) =>
      Hive.box<String>(HiveConstants.settingsBox).put(_apiKeyField, key.trim());

  // Model yang cepat dan efisien untuk pemrosesan teks notepad
  static const String geminiModel = 'gemini-3.5-flash';
}
