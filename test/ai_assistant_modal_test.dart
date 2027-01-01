import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ai_offline_notepad/features/notes/domain/repositories/note_repository.dart';
import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_bloc.dart';
import 'package:ai_offline_notepad/features/notes/presentation/bloc/note_event.dart';
import 'package:ai_offline_notepad/features/notes/presentation/widgets/ai_assistant_modal.dart';

class _ErrorAiRepository implements NoteRepository {
  @override
  Future<String> summarizeAiNote(String content) async =>
      '**Poin penting:** catatan ini ringkas';

  @override
  Future<String> generateAiTitle(String content) async =>
      throw Exception('API key tidak valid');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _wrap(NoteBloc bloc, Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: BlocProvider.value(
        value: bloc,
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets('AiAssistantModal merender Markdown tanpa ** mentah',
      (tester) async {
    final bloc = NoteBloc(repository: _ErrorAiRepository());
    addTearDown(bloc.close);

    await tester.pumpWidget(
      _wrap(
        bloc,
        AiAssistantModal(
          currentContent: 'Ini adalah isi catatan panjang untuk diuji.',
          onApplyResult: (_, __) {},
        ),
      ),
    );

    bloc.add(const TriggerAiSummarizeEvent('Ini adalah isi catatan panjang untuk diuji.'));
    await tester.pumpAndSettle();

    expect(find.byType(MarkdownBody), findsOneWidget);
    expect(find.textContaining('**'), findsNothing);
  });

  testWidgets('AiAssistantModal menampilkan pesan error langsung di dalam sheet',
      (tester) async {
    final bloc = NoteBloc(repository: _ErrorAiRepository());
    addTearDown(bloc.close);

    await tester.pumpWidget(
      _wrap(
        bloc,
        AiAssistantModal(
          currentContent: 'Ini adalah isi catatan panjang untuk diuji.',
          onApplyResult: (_, __) {},
        ),
      ),
    );

    bloc.add(const TriggerAiTitleEvent('Ini adalah isi catatan panjang untuk diuji.'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.textContaining('API key tidak valid'), findsOneWidget);
    // Pastikan tidak lagi mengandalkan SnackBar.
    expect(find.byType(SnackBar), findsNothing);
  });
}
