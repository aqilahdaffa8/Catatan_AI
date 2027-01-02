import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_offline_notepad/features/notes/domain/entities/note.dart';
import 'package:ai_offline_notepad/features/notes/domain/repositories/note_repository.dart';
import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_bloc.dart';
import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_event.dart';
import 'package:ai_offline_notepad/features/notes/presentation/pages/note_editor_page.dart';

class _InMemoryNoteRepository implements NoteRepository {
  final List<Note> notes = [];

  @override
  Future<List<Note>> getNotes() async => List<Note>.from(notes);

  @override
  Future<List<Note>> searchNotes(String query, {String? tag}) async =>
      List<Note>.from(notes);

  @override
  Future<void> saveNote(Note note) async {
    final index = notes.indexWhere((n) => n.id == note.id);
    if (index == -1) {
      notes.add(note);
    } else {
      notes[index] = note;
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _wrapEditor(NoteBloc bloc, {Duration delay = const Duration(milliseconds: 50)}) {
  return MaterialApp(
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      FlutterQuillLocalizations.delegate,
    ],
    supportedLocales: FlutterQuillLocalizations.supportedLocales,
    home: BlocProvider.value(
      value: bloc,
      child: NoteEditorPage(autoSaveDelay: delay),
    ),
  );
}

void main() {
  test('SaveNoteEvent silent tidak memicu successMessage', () async {
    final repo = _InMemoryNoteRepository();
    final bloc = NoteBloc(repository: repo);
    addTearDown(bloc.close);

    final note = Note(
      id: 'n1',
      title: 'Tes',
      content: 'Isi catatan',
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

    final savedFuture = bloc.stream.firstWhere((s) => s.notes.length == 1);
    bloc.add(SaveNoteEvent(note, silent: true));
    final state = await savedFuture;

    expect(state.notes.single.title, 'Tes');
    expect(state.successMessage, isNull);
  });

  testWidgets('auto-save menyimpan setelah jeda dan tidak membuat duplikat',
      (tester) async {
    final repo = _InMemoryNoteRepository();
    final bloc = NoteBloc(repository: repo);
    addTearDown(bloc.close);

    await tester.pumpWidget(_wrapEditor(bloc));

    final titleField = find.widgetWithText(TextField, 'Judul Catatan...');
    await tester.enterText(titleField, 'Judul Pertama');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(repo.notes.length, 1);
    expect(repo.notes.single.title, 'Judul Pertama');
    final firstId = repo.notes.single.id;
    expect(find.text('Tersimpan otomatis'), findsOneWidget);

    await tester.enterText(titleField, 'Judul Kedua');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(repo.notes.length, 1);
    expect(repo.notes.single.id, firstId);
    expect(repo.notes.single.title, 'Judul Kedua');
  });

  testWidgets('catatan kosong tidak disimpan saat debounce maupun background',
      (tester) async {
    final repo = _InMemoryNoteRepository();
    final bloc = NoteBloc(repository: repo);
    addTearDown(bloc.close);

    await tester.pumpWidget(_wrapEditor(bloc));

    final tagsField = find.byType(TextField).at(1);
    await tester.enterText(tagsField, 'ide');
    await tester.pump(const Duration(milliseconds: 100));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();

    expect(repo.notes, isEmpty);
  });

  testWidgets('catatan langsung tersimpan saat aplikasi masuk background',
      (tester) async {
    final repo = _InMemoryNoteRepository();
    final bloc = NoteBloc(repository: repo);
    addTearDown(bloc.close);

    // Delay panjang agar yakin penyimpanan datang dari lifecycle event, bukan timer.
    await tester.pumpWidget(
      _wrapEditor(bloc, delay: const Duration(seconds: 30)),
    );

    final titleField = find.widgetWithText(TextField, 'Judul Catatan...');
    await tester.enterText(titleField, 'Simpan Background');
    await tester.pump();
    expect(repo.notes, isEmpty);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();

    expect(repo.notes.length, 1);
    expect(repo.notes.single.title, 'Simpan Background');
  });
}
