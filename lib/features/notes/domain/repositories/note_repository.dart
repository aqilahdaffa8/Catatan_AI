import 'dart:io';
import '../entities/note.dart';

abstract class NoteRepository {
  // Database (Hive)
  Future<List<Note>> getNotes();
  Future<Note> getNoteById(String id);
  Future<void> saveNote(Note note);
  Future<void> deleteNote(String id);
  Future<List<Note>> searchNotes(String query, {String? tag});

  // File I/O & Share
  Future<Map<String, String>?> importFile();
  Future<File> exportToTxt(Note note);
  Future<File> exportToPdf(Note note);
  Future<String?> saveNoteAsTxt(Note note);
  Future<String?> saveNoteAsPdf(Note note);
  Future<void> shareFile(File file, String title);
  Future<void> shareText(Note note);
  Future<String?> backupNotesToJson(List<Note> notes);
  Future<List<Note>?> pickBackupNotesFromJson();

  // Gemini AI
  Future<String> generateAiTitle(String content);
  Future<String> summarizeAiNote(String content);
  Future<String> polishAiText(String content);
  Future<String> askAiQuestion(String content, String question);
}