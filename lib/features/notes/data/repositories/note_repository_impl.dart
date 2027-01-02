import 'dart:io';
import '../../domain/entities/note.dart';
import '../../domain/repositories/note_repository.dart';
import '../datasources/gemini_ai_datasource.dart';
import '../datasources/hive_note_datasource.dart';
import '../datasources/local_file_datasource.dart';
import '../models/note_model.dart';

class NoteRepositoryImpl implements NoteRepository {
  final HiveNoteDataSource hiveDataSource;
  final LocalFileDataSource fileDataSource;
  final GeminiAiDataSource aiDataSource;

  NoteRepositoryImpl({
    required this.hiveDataSource,
    required this.fileDataSource,
    required this.aiDataSource,
  });

  @override
  Future<List<Note>> getNotes() async {
    final models = await hiveDataSource.getNotes();
    return models.map((m) => m.toEntity()).toList();
  }

  @override
  Future<Note> getNoteById(String id) async {
    final model = await hiveDataSource.getNoteById(id);
    return model.toEntity();
  }

  @override
  Future<void> saveNote(Note note) =>
      hiveDataSource.saveNote(NoteModel.fromEntity(note));

  @override
  Future<void> deleteNote(String id) => hiveDataSource.deleteNote(id);

  @override
  Future<List<Note>> searchNotes(String query, {String? tag}) async {
    final models = await hiveDataSource.searchNotes(query, tag: tag);
    return models.map((m) => m.toEntity()).toList();
  }

  @override
  Future<Map<String, String>?> importFile() => fileDataSource.importFile();

  @override
  Future<File> exportToTxt(Note note) =>
      fileDataSource.exportToTxt(NoteModel.fromEntity(note));

  @override
  Future<File> exportToPdf(Note note) =>
      fileDataSource.exportToPdf(NoteModel.fromEntity(note));

  @override
  Future<String?> saveNoteAsTxt(Note note) =>
      fileDataSource.saveNoteAsTxt(NoteModel.fromEntity(note));

  @override
  Future<String?> saveNoteAsPdf(Note note) =>
      fileDataSource.saveNoteAsPdf(NoteModel.fromEntity(note));

  @override
  Future<void> shareFile(File file, String title) =>
      fileDataSource.shareNoteFile(file, title);

  @override
  Future<void> shareText(Note note) =>
      fileDataSource.shareNoteText(NoteModel.fromEntity(note));

  @override
  Future<String?> backupNotesToJson(List<Note> notes) =>
      fileDataSource.backupNotesToJson(notes.map(NoteModel.fromEntity).toList());

  @override
  Future<List<Note>?> pickBackupNotesFromJson() async {
    final models = await fileDataSource.pickBackupNotesFromJson();
    return models?.map((m) => m.toEntity()).toList();
  }

  @override
  Future<String> generateAiTitle(String content) => aiDataSource.generateTitle(content);

  @override
  Future<String> summarizeAiNote(String content) => aiDataSource.summarizeNote(content);

  @override
  Future<String> polishAiText(String content) => aiDataSource.polishText(content);

  @override
  Future<String> askAiQuestion(String content, String question) =>
      aiDataSource.askAi(content, question);
}