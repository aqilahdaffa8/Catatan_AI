import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'core/constants/hive_constants.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/tag_parser.dart';
import 'features/notes/data/models/note_model.dart';
import 'features/notes/presentation/bloc/note_bloc.dart';
import 'features/notes/presentation/bloc/note_event.dart';
import 'features/notes/presentation/pages/home_page.dart';
import 'injection_container.dart' as di;

void main() async {
  // 1. Pastikan binding Flutter terinisialisasi
  WidgetsFlutterBinding.ensureInitialized();

  // 3. Inisialisasi Hive untuk Flutter
  await Hive.initFlutter();

  // 4. Daftarkan TypeAdapter yang sudah di-generate oleh build_runner
  Hive.registerAdapter(NoteModelAdapter());

  // 5. Buka Box untuk penyimpanan Notes
  await Hive.openBox<NoteModel>(HiveConstants.notesBox);

  await Hive.openBox<String>(HiveConstants.settingsBox);

  // Bersihkan tanda '#' pada tag catatan lama
  final notes = Hive.box<NoteModel>(HiveConstants.notesBox);
  for (final note in notes.values.toList()) {
    if (note.tags.any((t) => t.startsWith('#'))) {
      await notes.put(note.id, note.copyWith(tags: parseTags(note.tags.join(','))));
    }
  }

  // 6. Inisialisasi Dependency Injection (Service Locator get_it)
  await di.init();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Bungkus MaterialApp dengan BlocProvider agar NoteBloc bisa diakses di seluruh aplikasi
    return BlocProvider(
      create: (_) => di.sl<NoteBloc>()..add(LoadNotesEvent()),
      child: MaterialApp(
        title: 'AI Offline Notepad',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.system, // Otomatis mengikuti tema gelap/terang sistem HP
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          FlutterQuillLocalizations.delegate,
        ],
        supportedLocales: FlutterQuillLocalizations.supportedLocales,
        home: const HomePage(),
      ),
    );
  }
}