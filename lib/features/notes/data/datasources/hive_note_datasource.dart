import 'package:hive_flutter/hive_flutter.dart';
import '../../../../core/constants/hive_constants.dart';
import '../models/note_model.dart';

abstract class HiveNoteDataSource {
  Future<List<NoteModel>> getNotes();
  Future<NoteModel> getNoteById(String id);
  Future<void> saveNote(NoteModel note);
  Future<void> deleteNote(String id);
  Future<List<NoteModel>> searchNotes(String query, {String? tag});
}

class HiveNoteDataSourceImpl implements HiveNoteDataSource {
  final Box<NoteModel> noteBox;

  HiveNoteDataSourceImpl({required this.noteBox});

  @override
  Future<List<NoteModel>> getNotes() async {
    try {
      final notes = noteBox.values.toList();
      // Urutkan: Pinned notes di atas, lalu berdasarkan waktu update terbaru
      notes.sort((a, b) {
        if (a.isPinned && !b.isPinned) return -1;
        if (!a.isPinned && b.isPinned) return 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });
      return notes;
    } catch (e) {
      throw Exception('Gagal mengambil daftar catatan dari database lokal: $e');
    }
  }

  @override
  Future<NoteModel> getNoteById(String id) async {
    try {
      final note = noteBox.get(id);
      if (note != null) {
        return note;
      } else {
        throw Exception('Catatan dengan ID $id tidak ditemukan.');
      }
    } catch (e) {
      throw Exception('Gagal membaca catatan: $e');
    }
  }

  @override
  Future<void> saveNote(NoteModel note) async {
    try {
      // Kita menggunakan ID catatan sebagai key di Hive Box
      await noteBox.put(note.id, note);
    } catch (e) {
      throw Exception('Gagal menyimpan catatan: $e');
    }
  }

  @override
  Future<void> deleteNote(String id) async {
    try {
      await noteBox.delete(id);
    } catch (e) {
      throw Exception('Gagal menghapus catatan: $e');
    }
  }

  @override
  Future<List<NoteModel>> searchNotes(String query, {String? tag}) async {
    try {
      final allNotes = await getNotes();
      final keyword = query.trim().toLowerCase();
      final tagKeyword = keyword.replaceFirst(RegExp(r'^#+'), '');
      return allNotes.where((note) {
        final matchesQuery = keyword.isEmpty ||
            note.title.toLowerCase().contains(keyword) ||
            note.content.toLowerCase().contains(keyword) ||
            (tagKeyword.isNotEmpty &&
                note.tags.any((t) => t.toLowerCase().contains(tagKeyword)));
        
        final matchesTag = tag == null || tag.isEmpty || note.tags.contains(tag);

        return matchesQuery && matchesTag;
      }).toList();
    } catch (e) {
      throw Exception('Gagal melakukan pencarian: $e');
    }
  }
}