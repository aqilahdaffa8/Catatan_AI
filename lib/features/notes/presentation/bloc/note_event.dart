import 'package:equatable/equatable.dart';
import '../../domain/entities/note.dart';

abstract class NoteEvent extends Equatable {
  const NoteEvent();

  @override
  List<Object?> get props => [];
}

// --- HIVE & CRUD EVENTS ---
class LoadNotesEvent extends NoteEvent {}

/// Membersihkan pesan sementara (snackbar) dan data hasil import setelah
/// keduanya selesai ditangani oleh UI.
class ClearTransientStateEvent extends NoteEvent {}

class SaveNoteEvent extends NoteEvent {
  final Note note;
  final bool silent;
  const SaveNoteEvent(this.note, {this.silent = false});

  @override
  List<Object?> get props => [note, silent];
}

class DeleteNoteEvent extends NoteEvent {
  final String id;
  const DeleteNoteEvent(this.id);

  @override
  List<Object?> get props => [id];
}

class TogglePinNoteEvent extends NoteEvent {
  final Note note;
  const TogglePinNoteEvent(this.note);

  @override
  List<Object?> get props => [note];
}

class SearchNotesEvent extends NoteEvent {
  final String query;
  final String? tag;
  const SearchNotesEvent(this.query, {this.tag});

  @override
  List<Object?> get props => [query, tag];
}

// --- FILE I/O EVENTS ---
class ImportFileEvent extends NoteEvent {}

class ExportFileEvent extends NoteEvent {
  final Note note;
  final bool isPdf; // true = PDF, false = TXT
  const ExportFileEvent(this.note, {required this.isPdf});

  @override
  List<Object?> get props => [note, isPdf];
}

class ShareNoteEvent extends NoteEvent {
  final Note note;
  final bool asFile;
  final bool isPdf;
  const ShareNoteEvent(this.note, {this.asFile = false, this.isPdf = false});

  @override
  List<Object?> get props => [note, asFile, isPdf];
}

class BackupNotesEvent extends NoteEvent {}

class RestoreNotesEvent extends NoteEvent {}

class ResolveRestoreConflictsEvent extends NoteEvent {
  final bool overwriteConflicts;
  const ResolveRestoreConflictsEvent({required this.overwriteConflicts});

  @override
  List<Object?> get props => [overwriteConflicts];
}

class CancelRestoreConflictsEvent extends NoteEvent {}

// --- AI EVENTS ---
class TriggerAiTitleEvent extends NoteEvent {
  final String content;
  const TriggerAiTitleEvent(this.content);

  @override
  List<Object?> get props => [content];
}

class TriggerAiSummarizeEvent extends NoteEvent {
  final String content;
  const TriggerAiSummarizeEvent(this.content);

  @override
  List<Object?> get props => [content];
}

class TriggerAiPolishEvent extends NoteEvent {
  final String content;
  const TriggerAiPolishEvent(this.content);

  @override
  List<Object?> get props => [content];
}

class TriggerAiAskEvent extends NoteEvent {
  final String content;
  final String question;
  const TriggerAiAskEvent(this.content, this.question);

  @override
  List<Object?> get props => [content, question];
}

/// Mengosongkan state AI agar hasil dari catatan sebelumnya tidak ikut
/// terbawa saat modal AI dibuka kembali.
class ResetAiStateEvent extends NoteEvent {}