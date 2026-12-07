import 'package:flutter_test/flutter_test.dart';

import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_state.dart';

void main() {
  group('NoteState.copyWith', () {
    test('clearMessages membersihkan pesan sukses, error, dan error AI', () {
      const state = NoteState(
        successMessage: 'Berhasil',
        errorMessage: 'Gagal',
        aiStatus: AiStatus.error,
        aiErrorMessage: 'AI gagal',
        importedData: {'title': 'Judul', 'content': 'Isi'},
      );

      final cleared = state.copyWith(
        clearMessages: true,
        clearImportedData: true,
      );

      expect(cleared.successMessage, isNull);
      expect(cleared.errorMessage, isNull);
      expect(cleared.aiErrorMessage, isNull);
      expect(cleared.importedData, isNull);
    });

    test('reset AI membersihkan hasil dan error tanpa pesan lain', () {
      const state = NoteState(
        successMessage: 'Pesan lain',
        aiStatus: AiStatus.success,
        aiResult: 'Hasil lama',
        aiErrorMessage: 'Error lama',
      );

      final reset = state.copyWith(
        aiStatus: AiStatus.idle,
        clearAiResult: true,
        clearAiError: true,
      );

      expect(reset.aiStatus, AiStatus.idle);
      expect(reset.aiResult, isNull);
      expect(reset.aiErrorMessage, isNull);
      // Pesan non-AI tidak ikut terhapus.
      expect(reset.successMessage, 'Pesan lain');
    });
  });
}
