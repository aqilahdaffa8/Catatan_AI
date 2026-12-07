import 'dart:io';
import '../../data/models/note_model.dart';

abstract class NoteRepository {
  // Database (Hive)
  Future<List<NoteModel>> getNotes();
  Future<NoteModel> getNoteById(String id);
  Future<void> saveNote(NoteModel note);
  Future<void> deleteNote(String id);
  Future<List<NoteModel>> searchNotes(String query, {String? tag});

  // File I/O & Share
  Future<Map<String, String>?> importFile();
  Future<File> exportToTxt(NoteModel note);
  Future<File> exportToPdf(NoteModel note);
  Future<String?> saveNoteAsTxt(NoteModel note);
  Future<String?> saveNoteAsPdf(NoteModel note);
  Future<void> shareFile(File file, String title);
  Future<void> shareText(NoteModel note);

  // Gemini AI
  Future<String> generateAiTitle(String content);
  Future<String> summarizeAiNote(String content);
  Future<String> polishAiText(String content);
  Future<String> askAiQuestion(String content, String question);
}