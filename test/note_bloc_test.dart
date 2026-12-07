import 'package:flutter_test/flutter_test.dart';

import 'package:ai_offline_notepad/features/notes/data/models/note_model.dart';
import 'package:ai_offline_notepad/features/notes/domain/repositories/note_repository.dart';
import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_bloc.dart';
import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_event.dart';
import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_state.dart';

class _FakeNoteRepository implements NoteRepository {
  final List<NoteModel> notes = [];

  @override
  Future<List<NoteModel>> getNotes() async {
    final result = List<NoteModel>.from(notes);
    result.sort((a, b) {
      if (a.isPinned && !b.isPinned) return -1;
      if (!a.isPinned && b.isPinned) return 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return result;
  }

  @override
  Future<List<NoteModel>> searchNotes(String query, {String? tag}) async {
    final all = await getNotes();
    return all.where((note) {
      final matchesQuery = query.isEmpty ||
          note.title.toLowerCase().contains(query.toLowerCase()) ||
          note.content.toLowerCase().contains(query.toLowerCase());
      final matchesTag =
          tag == null || tag.isEmpty || note.tags.contains(tag);
      return matchesQuery && matchesTag;
    }).toList();
  }

  @override
  Future<void> saveNote(NoteModel note) async {
    final index = notes.indexWhere((n) => n.id == note.id);
    if (index == -1) {
      notes.add(note);
    } else {
      notes[index] = note;
    }
  }

  @override
  Future<void> deleteNote(String id) async {
    notes.removeWhere((note) => note.id == id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} belum dipakai di test.');
}

NoteModel _note(
  String id,
  String title, {
  String content = '',
  bool pinned = false,
  int updatedHour = 0,
}) {
  return NoteModel(
    id: id,
    title: title,
    content: content,
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1, updatedHour),
    isPinned: pinned,
  );
}

Future<NoteState> _waitFor(
  NoteBloc bloc,
  bool Function(NoteState state) predicate,
) {
  return bloc.stream
      .firstWhere(predicate)
      .timeout(const Duration(seconds: 3));
}

void main() {
  group('NoteBloc filter pencarian', () {
    late _FakeNoteRepository repository;
    late NoteBloc bloc;

    setUp(() {
      repository = _FakeNoteRepository()
        ..notes.addAll([
          _note('1', 'Belanja Apel', content: 'apel merah', updatedHour: 1),
          _note('2', 'Jadwal Kerja', content: 'rapat jam 9', updatedHour: 2),
        ]);
      bloc = NoteBloc(repository: repository);
    });

    tearDown(() => bloc.close());

    test('hasil pencarian tidak hilang setelah toggle pin', () async {
      final filtered = _waitFor(
        bloc,
        (state) => state.filteredNotes.length == 1,
      );
      bloc.add(const SearchNotesEvent('apel'));
      await filtered;

      final pinned = _waitFor(
        bloc,
        (state) =>
            state.filteredNotes.length == 1 &&
            state.filteredNotes.single.isPinned,
      );
      bloc.add(TogglePinNoteEvent(repository.notes.firstWhere((n) => n.id == '1')));
      final state = await pinned;

      expect(state.notes.length, 2);
      expect(state.filteredNotes.single.id, '1');
    });

    test('hasil pencarian tidak hilang setelah hapus catatan lain', () async {
      final filtered = _waitFor(
        bloc,
        (state) => state.filteredNotes.length == 1,
      );
      bloc.add(const SearchNotesEvent('apel'));
      await filtered;

      final deleted = _waitFor(
        bloc,
        (state) => state.notes.length == 1 && state.filteredNotes.isEmpty,
      );
      bloc.add(const DeleteNoteEvent('1'));
      final state = await deleted;

      expect(state.notes.single.id, '2');
      expect(state.filteredNotes, isEmpty);
    });
  });
}
