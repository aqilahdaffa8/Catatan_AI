import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:ai_offline_notepad/core/utils/backup_codec.dart';
import 'package:ai_offline_notepad/core/utils/pdf_delta_builder.dart';
import 'package:ai_offline_notepad/features/notes/domain/entities/note.dart';
import 'package:ai_offline_notepad/features/notes/domain/repositories/note_repository.dart';
import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_bloc.dart';
import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_event.dart';

class _FakeBackupRepository implements NoteRepository {
  final List<Note> notes;
  List<Note>? incoming;

  _FakeBackupRepository({List<Note>? initial, this.incoming})
      : notes = initial ?? [];

  @override
  Future<List<Note>> getNotes() async => List<Note>.from(notes);

  @override
  Future<List<Note>> searchNotes(String query, {String? tag}) async =>
      List<Note>.from(notes);

  @override
  Future<void> saveNote(Note note) async {
    final idx = notes.indexWhere((n) => n.id == note.id);
    if (idx == -1) {
      notes.add(note);
    } else {
      notes[idx] = note;
    }
  }

  @override
  Future<List<Note>?> pickBackupNotesFromJson() async => incoming;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  group('backup_codec', () {
    test('encodeNotesBackup menyertakan contentDelta dan tidak menyertakan API key', () {
      final notes = [
        Note(
          id: 'n1',
          title: 'Catatan 1',
          content: 'Halo dunia',
          contentDelta: '[{"insert":"Halo dunia\\n"}]',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 2),
          tags: const ['kerja'],
          isPinned: true,
        ),
      ];

      final jsonStr = encodeNotesBackup(notes);
      expect(jsonStr.toLowerCase(), isNot(contains('apikey')));
      expect(jsonStr.toLowerCase(), isNot(contains('gemini_api_key')));

      final restored = decodeNotesBackup(jsonStr);
      expect(restored.length, 1);
      expect(restored.single.contentDelta, '[{"insert":"Halo dunia\\n"}]');
      expect(restored.single.isPinned, isTrue);
      expect(restored.single.tags, ['kerja']);
    });

    test('decodeNotesBackup mendukung backup format lama (objek & array tanpa contentDelta)', () {
      final legacyObject = jsonEncode({
        'notes': [
          {
            'id': 'old-1',
            'title': 'Lama',
            'content': 'Isi teks biasa',
            'createdAt': '2026-01-01T10:00:00.000',
            'updatedAt': '2026-01-01T11:00:00.000',
            'tags': ['harian'],
            'isPinned': false,
          }
        ],
      });
      final fromObj = decodeNotesBackup(legacyObject);
      expect(fromObj.single.id, 'old-1');
      expect(fromObj.single.content, 'Isi teks biasa');
      expect(fromObj.single.contentDelta, isNull);

      final legacyArray = jsonEncode([
        {'id': 'old-2', 'title': 'Array', 'content': 'Dari array'},
      ]);
      final fromArr = decodeNotesBackup(legacyArray);
      expect(fromArr.single.id, 'old-2');
      expect(fromArr.single.contentDelta, isNull);
    });

    test('decodeNotesBackup melempar FormatException jika format tidak valid', () {
      expect(() => decodeNotesBackup('{"foo": 123}'), throwsFormatException);
      expect(
        () => decodeNotesBackup('[{"title":"Tanpa ID"}]'),
        throwsFormatException,
      );
    });

    test('partitionBackupConflicts mendeteksi catatan lokal yang lebih baru', () {
      final localNewer = Note(
        id: '1',
        title: 'Lokal Baru',
        content: 'baru',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 5),
      );
      final incomingOlder = Note(
        id: '1',
        title: 'Backup Lama',
        content: 'lama',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 2),
      );
      final incomingNew = Note(
        id: '2',
        title: 'Catatan Baru',
        content: 'isi baru',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 3),
      );

      final result = partitionBackupConflicts(
        existing: [localNewer],
        incoming: [incomingOlder, incomingNew],
      );

      expect(result.conflicts.map((e) => e.id), ['1']);
      expect(result.safeToApply.map((e) => e.id), ['2']);
    });
  });

  group('NoteBloc restore konflik', () {
    test('tidak menimpa catatan lebih baru tanpa konfirmasi dan bisa skip/timpa', () async {
      final localNewer = Note(
        id: '1',
        title: 'Versi Lokal Terbaru',
        content: 'lokal',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 10),
      );
      final backupOlder = Note(
        id: '1',
        title: 'Versi Backup Lama',
        content: 'backup',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 2),
      );
      final backupNew = Note(
        id: '2',
        title: 'Catatan Tambahan',
        content: 'baru',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 3),
      );

      final repo = _FakeBackupRepository(
        initial: [localNewer],
        incoming: [backupOlder, backupNew],
      );
      final bloc = NoteBloc(repository: repo);
      addTearDown(bloc.close);

      final pendingFuture = bloc.stream
          .firstWhere((s) => (s.pendingRestoreConflicts?.length ?? 0) == 1);
      bloc.add(RestoreNotesEvent());
      await pendingFuture;

      // Belum ada yang ditimpa sebelum konfirmasi.
      expect(repo.notes.firstWhere((n) => n.id == '1').title, 'Versi Lokal Terbaru');
      expect(repo.notes.length, 1);

      // Pilih lewati yang lebih baru.
      final skippedFuture = bloc.stream
          .firstWhere((s) => s.pendingRestoreConflicts == null && s.notes.length == 2);
      bloc.add(const ResolveRestoreConflictsEvent(overwriteConflicts: false));
      await skippedFuture;

      expect(repo.notes.firstWhere((n) => n.id == '1').title, 'Versi Lokal Terbaru');
      expect(repo.notes.any((n) => n.id == '2'), isTrue);

      // Uji ulang dan pilih timpa semua.
      final pendingAgain = bloc.stream
          .firstWhere((s) => (s.pendingRestoreConflicts?.length ?? 0) == 1);
      bloc.add(RestoreNotesEvent());
      await pendingAgain;

      final overwrittenFuture = bloc.stream
          .firstWhere((s) => s.pendingRestoreConflicts == null && s.successMessage != null);
      bloc.add(const ResolveRestoreConflictsEvent(overwriteConflicts: true));
      await overwrittenFuture;

      expect(repo.notes.firstWhere((n) => n.id == '1').title, 'Versi Backup Lama');
    });
  });

  group('pdf_delta_builder', () {
    test('membangun widget PDF berformat dari Delta dan menghasilkan bytes valid', () async {
      final deltaJson = jsonEncode([
        {'insert': 'Tebal', 'attributes': {'bold': true, 'size': '20'}},
        {'insert': ' '},
        {'insert': 'Miring', 'attributes': {'italic': true, 'size': '12'}},
        {'insert': '\nItem poin'},
        {'insert': '\n', 'attributes': {'list': 'bullet'}},
        {'insert': 'Item satu'},
        {'insert': '\n', 'attributes': {'list': 'ordered'}},
        {'insert': 'Item dua'},
        {'insert': '\n', 'attributes': {'list': 'ordered'}},
        {'insert': 'Selesai'},
        {'insert': '\n', 'attributes': {'list': 'checked'}},
        {'insert': 'Belum'},
        {'insert': '\n', 'attributes': {'list': 'unchecked'}},
      ]);

      final widgets = buildPdfWidgetsFromNoteContent(
        plainText: 'fallback',
        contentDelta: deltaJson,
      );
      expect(widgets, isNotEmpty);

      final doc = pw.Document()..addPage(pw.MultiPage(build: (_) => widgets));
      final bytes = await doc.save();
      expect(bytes, isNotEmpty);
    });
  });
}
