import 'dart:io';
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
  Future<List<NoteModel>> getNotes() => hiveDataSource.getNotes();

  @override
  Future<NoteModel> getNoteById(String id) => hiveDataSource.getNoteById(id);

  @override
  Future<void> saveNote(NoteModel note) => hiveDataSource.saveNote(note);

  @override
  Future<void> deleteNote(String id) => hiveDataSource.deleteNote(id);

  @override
  Future<List<NoteModel>> searchNotes(String query, {String? tag}) =>
      hiveDataSource.searchNotes(query, tag: tag);

  @override
  Future<Map<String, String>?> importFile() => fileDataSource.importFile();

  @override
  Future<File> exportToTxt(NoteModel note) => fileDataSource.exportToTxt(note);

  @override
  Future<File> exportToPdf(NoteModel note) => fileDataSource.exportToPdf(note);

  @override
  Future<String?> saveNoteAsTxt(NoteModel note) =>
      fileDataSource.saveNoteAsTxt(note);

  @override
  Future<String?> saveNoteAsPdf(NoteModel note) =>
      fileDataSource.saveNoteAsPdf(note);

  @override
  Future<void> shareFile(File file, String title) => fileDataSource.shareNoteFile(file, title);

  @override
  Future<void> shareText(NoteModel note) => fileDataSource.shareNoteText(note);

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