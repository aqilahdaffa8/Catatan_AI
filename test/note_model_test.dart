import 'package:flutter_test/flutter_test.dart';

import 'package:ai_offline_notepad/features/notes/data/models/note_model.dart';
import 'package:ai_offline_notepad/features/notes/domain/entities/note.dart';

void main() {
  group('NoteModel', () {
    final createdAt = DateTime(2026, 1, 1);
    final updatedAt = DateTime(2026, 1, 2);

    NoteModel buildNote() => NoteModel(
          id: 'note-1',
          title: 'Belanja',
          content: 'Beli apel dan jeruk',
          createdAt: createdAt,
          updatedAt: updatedAt,
          tags: const ['harian'],
          isPinned: false,
        );

    test('copyWith hanya mengubah field yang diberikan', () {
      final note = buildNote();
      final updated = note.copyWith(title: 'Belanja Mingguan', isPinned: true);

      expect(updated.id, note.id);
      expect(updated.title, 'Belanja Mingguan');
      expect(updated.content, note.content);
      expect(updated.createdAt, note.createdAt);
      expect(updated.updatedAt, note.updatedAt);
      expect(updated.tags, note.tags);
      expect(updated.isPinned, isTrue);
    });

    test('konversi NoteModel <-> Note mempertahankan data', () {
      final model = buildNote();
      final entity = model.toEntity();

      expect(entity.id, model.id);
      expect(entity.title, model.title);
      expect(entity.content, model.content);
      expect(entity.tags, model.tags);

      final converted = NoteModel.fromEntity(entity);
      expect(converted.toEntity(), entity);
    });

    test('fromEntity menyalin semua field entity', () {
      final entity = Note(
        id: 'note-2',
        title: 'Ide',
        content: 'Ide aplikasi baru',
        createdAt: createdAt,
        updatedAt: updatedAt,
        tags: const ['ide', 'proyek'],
        isPinned: true,
      );

      final model = NoteModel.fromEntity(entity);

      expect(model.id, entity.id);
      expect(model.title, entity.title);
      expect(model.content, entity.content);
      expect(model.createdAt, entity.createdAt);
      expect(model.updatedAt, entity.updatedAt);
      expect(model.tags, entity.tags);
      expect(model.isPinned, isTrue);
    });
  });
}
