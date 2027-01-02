import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:hive/src/binary/binary_reader_impl.dart';
import 'package:hive/src/binary/binary_writer_impl.dart';
import 'package:hive/src/hive_impl.dart';

import 'package:ai_offline_notepad/core/utils/note_content_codec.dart';
import 'package:ai_offline_notepad/features/notes/data/models/note_model.dart';
import 'package:ai_offline_notepad/features/notes/domain/entities/note.dart';
import 'package:ai_offline_notepad/features/notes/domain/repositories/note_repository.dart';
import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_bloc.dart';
import 'package:ai_offline_notepad/features/notes/presentation/pages/note_editor_page.dart';

class _StubRepo implements NoteRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  group('note_content_codec', () {
    test('catatan lama teks polos dikonversi ke Document tanpa kehilangan isi', () {
      const legacyText = 'Baris pertama\nBaris kedua';
      final doc = documentFromNoteContent(plainText: legacyText);
      expect(extractPlainText(doc), legacyText);
    });

    test('Delta JSON valid mempertahankan format tebal dan ukuran', () {
      final deltaJson = jsonEncode([
        {
          'insert': 'Judul',
          'attributes': {'bold': true, 'size': '20'},
        },
        {'insert': '\n'},
      ]);

      final doc = documentFromNoteContent(
        plainText: 'fallback',
        contentDelta: deltaJson,
      );

      expect(extractPlainText(doc), 'Judul');
      expect(encodeDocumentDelta(doc), deltaJson);
    });

    test('Delta rusak jatuh kembali ke plainText dengan aman', () {
      final doc = documentFromNoteContent(
        plainText: 'Teks aman',
        contentDelta: '{bukan json valid',
      );
      expect(extractPlainText(doc), 'Teks aman');
    });

    test('fontSizeLevelIndex memetakan 4 tingkat ukuran dengan benar', () {
      expect(fontSizeLevelIndex('12'), 0);
      expect(fontSizeLevelIndex(null), 1);
      expect(fontSizeLevelIndex('20'), 2);
      expect(fontSizeLevelIndex('26'), 3);
      expect(fontSizeLevelIndex('small'), 0);
      expect(fontSizeLevelIndex('large'), 2);
      expect(fontSizeLevelIndex('huge'), 3);
    });
  });

  group('NoteModelAdapter kompatibilitas Hive', () {
    test('membaca record lama 7 field dengan contentDelta null', () {
      final createdAt = DateTime(2026, 1, 1);
      final updatedAt = DateTime(2026, 1, 2);

      // Tulis format binary lama (hanya field 0..6).
      final writer = BinaryWriterImpl(HiveImpl());
      writer
        ..writeByte(7)
        ..writeByte(0)
        ..write('old-1')
        ..writeByte(1)
        ..write('Judul Lama')
        ..writeByte(2)
        ..write('Isi lama')
        ..writeByte(3)
        ..write(createdAt)
        ..writeByte(4)
        ..write(updatedAt)
        ..writeByte(5)
        ..write(['kerja'])
        ..writeByte(6)
        ..write(true);

      final bytes = writer.toBytes();
      final reader = BinaryReaderImpl(Uint8List.fromList(bytes), HiveImpl());
      final restored = NoteModelAdapter().read(reader);

      expect(restored.id, 'old-1');
      expect(restored.title, 'Judul Lama');
      expect(restored.content, 'Isi lama');
      expect(restored.contentDelta, isNull);
      expect(restored.tags, ['kerja']);
      expect(restored.isPinned, isTrue);
    });

    test('menulis dan membaca record baru dengan contentDelta', () {
      const delta = '[{"insert":"Halo\\n"}]';
      final model = NoteModel(
        id: 'new-1',
        title: 'Baru',
        content: 'Halo',
        contentDelta: delta,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 2),
      );

      final writer = BinaryWriterImpl(HiveImpl());
      NoteModelAdapter().write(writer, model);
      final reader = BinaryReaderImpl(Uint8List.fromList(writer.toBytes()), HiveImpl());
      final restored = NoteModelAdapter().read(reader);

      expect(restored.contentDelta, delta);
      expect(restored.content, 'Halo');
    });
  });

  testWidgets('toolbar editor menampilkan tombol wajib dan batas A-/A+',
      (tester) async {
    final bloc = NoteBloc(repository: _StubRepo());
    addTearDown(bloc.close);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          FlutterQuillLocalizations.delegate,
        ],
        supportedLocales: FlutterQuillLocalizations.supportedLocales,
        home: BlocProvider.value(
          value: bloc,
          child: NoteEditorPage(
            note: Note(
              id: 'n-1',
              title: 'Catatan Lama',
              content: 'Isi plain text lama',
              createdAt: DateTime(2026, 1, 1),
              updatedAt: DateTime(2026, 1, 1),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(QuillEditor), findsOneWidget);
    expect(find.byIcon(Icons.format_bold), findsOneWidget);
    expect(find.byIcon(Icons.format_italic), findsOneWidget);
    expect(find.text('A-'), findsOneWidget);
    expect(find.text('A+'), findsOneWidget);
    expect(find.byIcon(Icons.format_list_bulleted), findsOneWidget);
    expect(find.byIcon(Icons.format_list_numbered), findsOneWidget);
    expect(find.byIcon(Icons.checklist), findsOneWidget);
    expect(find.byIcon(Icons.undo), findsOneWidget);
    expect(find.byIcon(Icons.redo), findsOneWidget);

    // Dari Normal (1) -> Kecil (0): A- harus menjadi nonaktif.
    await tester.tap(find.text('A-'));
    await tester.pump();
    final shrinkButton = tester.widget<TextButton>(
      find.ancestor(of: find.text('A-'), matching: find.byType(TextButton)),
    );
    expect(shrinkButton.onPressed, isNull);

    // Naik 3x: Kecil (0) -> Normal (1) -> Besar (2) -> Sangat Besar (3): A+ nonaktif.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('A+'));
      await tester.pump();
    }
    final growButton = tester.widget<TextButton>(
      find.ancestor(of: find.text('A+'), matching: find.byType(TextButton)),
    );
    expect(growButton.onPressed, isNull);
  });
}
