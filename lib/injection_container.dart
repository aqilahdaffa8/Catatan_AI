import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
import 'core/constants/hive_constants.dart';
import 'features/notes/data/datasources/gemini_ai_datasource.dart';
import 'features/notes/data/datasources/hive_note_datasource.dart';
import 'features/notes/data/datasources/local_file_datasource.dart';
import 'features/notes/data/models/note_model.dart';
import 'features/notes/data/repositories/note_repository_impl.dart';
import 'features/notes/domain/repositories/note_repository.dart';
import 'features/notes/presentation/bloc/note_bloc.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // --- BLOC ---
  // Gunakan registerFactory untuk BLoC agar selalu membuat instance baru (atau kelola di level UI menggunakan BlocProvider)
  sl.registerFactory(() => NoteBloc(repository: sl()));

  // --- REPOSITORIES ---
  sl.registerLazySingleton<NoteRepository>(() => NoteRepositoryImpl(
        hiveDataSource: sl(),
        fileDataSource: sl(),
        aiDataSource: sl(),
      ));

  // --- DATA SOURCES ---
  sl.registerLazySingleton<HiveNoteDataSource>(
      () => HiveNoteDataSourceImpl(noteBox: sl()));
  sl.registerLazySingleton<LocalFileDataSource>(
      () => LocalFileDataSourceImpl());
  sl.registerLazySingleton<GeminiAiDataSource>(
      () => GeminiAiDataSourceImpl());

  // --- EXTERNAL / HIVE BOX ---
  // Ambil Box yang sudah dibuka di main.dart
  final noteBox = Hive.box<NoteModel>(HiveConstants.notesBox);
  sl.registerLazySingleton<Box<NoteModel>>(() => noteBox);
}