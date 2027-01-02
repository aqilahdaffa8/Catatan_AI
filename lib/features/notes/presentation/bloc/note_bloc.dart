import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/utils/backup_codec.dart';
import '../../domain/repositories/note_repository.dart';
import 'note_event.dart';
import 'note_state.dart';

class NoteBloc extends Bloc<NoteEvent, NoteState> {
  final NoteRepository repository;

  NoteBloc({required this.repository}) : super(const NoteState()) {
    // Register event handlers
    on<LoadNotesEvent>(_onLoadNotes);
    on<ClearTransientStateEvent>(_onClearTransientState);
    on<SaveNoteEvent>(_onSaveNote);
    on<DeleteNoteEvent>(_onDeleteNote);
    on<TogglePinNoteEvent>(_onTogglePinNote);
    on<SearchNotesEvent>(_onSearchNotes);
    on<ImportFileEvent>(_onImportFile);
    on<ExportFileEvent>(_onExportFile);
    on<ShareNoteEvent>(_onShareNote);
    on<BackupNotesEvent>(_onBackupNotes);
    on<RestoreNotesEvent>(_onRestoreNotes);
    on<ResolveRestoreConflictsEvent>(_onResolveRestoreConflicts);
    on<CancelRestoreConflictsEvent>(_onCancelRestoreConflicts);
    on<ResetAiStateEvent>(_onResetAiState);
    on<TriggerAiTitleEvent>(_onTriggerAiTitle);
    on<TriggerAiSummarizeEvent>(_onTriggerAiSummarize);
    on<TriggerAiPolishEvent>(_onTriggerAiPolish);
    on<TriggerAiAskEvent>(_onTriggerAiAsk);
  }

  /// ID permintaan AI terakhir. Dipakai agar respons lama yang datang
  /// terlambat tidak menimpa state AI yang lebih baru.
  int _aiRequestId = 0;

  /// Filter pencarian aktif. Disimpan agar daftar hasil filter tidak hilang
  /// setelah operasi simpan/hapus/pin.
  String _searchQuery = '';
  String? _searchTag;

  // --- CRUD HANDLERS ---
  Future<void> _onLoadNotes(LoadNotesEvent event, Emitter<NoteState> emit) async {
    emit(state.copyWith(status: NoteStatus.loading, clearMessages: true));
    try {
      final notes = await repository.getNotes();
      final filteredNotes =
          await repository.searchNotes(_searchQuery, tag: _searchTag);
      emit(state.copyWith(
        status: NoteStatus.success,
        notes: notes,
        filteredNotes: filteredNotes,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: NoteStatus.error,
        errorMessage: e.toString(),
      ));
    }
  }

  void _onClearTransientState(
    ClearTransientStateEvent event,
    Emitter<NoteState> emit,
  ) {
    emit(state.copyWith(clearMessages: true, clearImportedData: true));
  }

  Future<void> _onSaveNote(SaveNoteEvent event, Emitter<NoteState> emit) async {
    try {
      await repository.saveNote(event.note);
      final notes = await repository.getNotes();
      final filteredNotes =
          await repository.searchNotes(_searchQuery, tag: _searchTag);
      emit(state.copyWith(
        status: NoteStatus.success,
        notes: notes,
        filteredNotes: filteredNotes,
        successMessage: event.silent ? null : 'Catatan berhasil disimpan!',
      ));
    } catch (e) {
      emit(state.copyWith(
        status: NoteStatus.error,
        errorMessage: 'Gagal menyimpan catatan: $e',
      ));
    }
  }

  Future<void> _onDeleteNote(DeleteNoteEvent event, Emitter<NoteState> emit) async {
    try {
      await repository.deleteNote(event.id);
      final notes = await repository.getNotes();
      final filteredNotes =
          await repository.searchNotes(_searchQuery, tag: _searchTag);
      emit(state.copyWith(
        status: NoteStatus.success,
        notes: notes,
        filteredNotes: filteredNotes,
        successMessage: 'Catatan berhasil dihapus!',
      ));
    } catch (e) {
      emit(state.copyWith(
        status: NoteStatus.error,
        errorMessage: 'Gagal menghapus catatan: $e',
      ));
    }
  }

  Future<void> _onTogglePinNote(TogglePinNoteEvent event, Emitter<NoteState> emit) async {
    try {
      final updatedNote = event.note.copyWith(isPinned: !event.note.isPinned);
      await repository.saveNote(updatedNote);
      final notes = await repository.getNotes();
      final filteredNotes =
          await repository.searchNotes(_searchQuery, tag: _searchTag);
      emit(state.copyWith(
        status: NoteStatus.success,
        notes: notes,
        filteredNotes: filteredNotes,
      ));
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal mengubah status pin: $e'));
    }
  }

  Future<void> _onSearchNotes(SearchNotesEvent event, Emitter<NoteState> emit) async {
    _searchQuery = event.query;
    _searchTag = event.tag;
    try {
      final results = await repository.searchNotes(event.query, tag: event.tag);
      emit(state.copyWith(filteredNotes: results));
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal melakukan pencarian: $e'));
    }
  }

  // --- FILE I/O HANDLERS ---
  Future<void> _onImportFile(ImportFileEvent event, Emitter<NoteState> emit) async {
    try {
      final importedData = await repository.importFile();
      if (importedData != null) {
        emit(state.copyWith(
          importedData: importedData,
          successMessage: 'File berhasil diimpor ke dalam editor!',
        ));
      }
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal mengimpor file: $e'));
    }
  }

  Future<void> _onExportFile(ExportFileEvent event, Emitter<NoteState> emit) async {
    try {
      final savedPath = event.isPdf
          ? await repository.saveNoteAsPdf(event.note)
          : await repository.saveNoteAsTxt(event.note);

      // User membatalkan dialog simpan.
      if (savedPath == null) return;

      emit(state.copyWith(
        successMessage:
            'File ${event.isPdf ? "PDF" : "TXT"} berhasil disimpan.',
      ));
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal mengekspor file: $e'));
    }
  }

  Future<void> _onShareNote(ShareNoteEvent event, Emitter<NoteState> emit) async {
    try {
      if (event.asFile) {
        final file = event.isPdf
            ? await repository.exportToPdf(event.note)
            : await repository.exportToTxt(event.note);
        await repository.shareFile(file, event.note.title);
      } else {
        await repository.shareText(event.note);
      }
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal membagikan catatan: $e'));
    }
  }

  Future<void> _onBackupNotes(
    BackupNotesEvent event,
    Emitter<NoteState> emit,
  ) async {
    try {
      final notes = await repository.getNotes();
      if (notes.isEmpty) {
        emit(state.copyWith(errorMessage: 'Belum ada catatan untuk di-backup.'));
        return;
      }
      final savedPath = await repository.backupNotesToJson(notes);
      if (savedPath == null) return; // User membatalkan dialog simpan.

      emit(state.copyWith(
        successMessage: 'Backup ${notes.length} catatan berhasil disimpan.',
      ));
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal membuat backup: $e'));
    }
  }

  Future<void> _onRestoreNotes(
    RestoreNotesEvent event,
    Emitter<NoteState> emit,
  ) async {
    try {
      final incoming = await repository.pickBackupNotesFromJson();
      if (incoming == null) return; // User membatalkan pilihan file.

      final existing = await repository.getNotes();
      final partition = partitionBackupConflicts(
        existing: existing,
        incoming: incoming,
      );

      if (partition.conflicts.isNotEmpty) {
        emit(state.copyWith(
          pendingRestoreNotes: partition.safeToApply,
          pendingRestoreConflicts: partition.conflicts,
        ));
        return;
      }

      for (final note in partition.safeToApply) {
        await repository.saveNote(note);
      }
      final notes = await repository.getNotes();
      final filteredNotes =
          await repository.searchNotes(_searchQuery, tag: _searchTag);
      emit(state.copyWith(
        status: NoteStatus.success,
        notes: notes,
        filteredNotes: filteredNotes,
        clearPendingRestore: true,
        successMessage:
            'Restore selesai: ${partition.safeToApply.length} catatan dipulihkan.',
      ));
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal me-restore backup: $e'));
    }
  }

  Future<void> _onResolveRestoreConflicts(
    ResolveRestoreConflictsEvent event,
    Emitter<NoteState> emit,
  ) async {
    final safe = state.pendingRestoreNotes ?? const [];
    final conflicts = state.pendingRestoreConflicts ?? const [];
    final toApply = event.overwriteConflicts ? [...safe, ...conflicts] : safe;

    try {
      for (final note in toApply) {
        await repository.saveNote(note);
      }
      final notes = await repository.getNotes();
      final filteredNotes =
          await repository.searchNotes(_searchQuery, tag: _searchTag);
      emit(state.copyWith(
        status: NoteStatus.success,
        notes: notes,
        filteredNotes: filteredNotes,
        clearPendingRestore: true,
        successMessage: 'Restore selesai: ${toApply.length} catatan dipulihkan.',
      ));
    } catch (e) {
      emit(state.copyWith(
        clearPendingRestore: true,
        errorMessage: 'Gagal me-restore backup: $e',
      ));
    }
  }

  void _onCancelRestoreConflicts(
    CancelRestoreConflictsEvent event,
    Emitter<NoteState> emit,
  ) {
    emit(state.copyWith(clearPendingRestore: true));
  }

  // --- AI HANDLERS ---
  void _onResetAiState(ResetAiStateEvent event, Emitter<NoteState> emit) {
    // Invalidasi respons AI yang mungkin masih berjalan.
    _aiRequestId++;
    emit(state.copyWith(
      aiStatus: AiStatus.idle,
      clearAiResult: true,
      clearAiError: true,
    ));
  }

  Future<void> _onTriggerAiTitle(TriggerAiTitleEvent event, Emitter<NoteState> emit) async {
    final requestId = ++_aiRequestId;
    emit(state.copyWith(aiStatus: AiStatus.loading, clearAiResult: true, clearAiError: true));
    try {
      final title = await repository.generateAiTitle(event.content);
      if (requestId != _aiRequestId) return;
      emit(state.copyWith(aiStatus: AiStatus.success, aiResult: title));
    } catch (e) {
      if (requestId != _aiRequestId) return;
      emit(state.copyWith(aiStatus: AiStatus.error, aiErrorMessage: e.toString()));
    }
  }

  Future<void> _onTriggerAiSummarize(TriggerAiSummarizeEvent event, Emitter<NoteState> emit) async {
    final requestId = ++_aiRequestId;
    emit(state.copyWith(aiStatus: AiStatus.loading, clearAiResult: true, clearAiError: true));
    try {
      final summary = await repository.summarizeAiNote(event.content);
      if (requestId != _aiRequestId) return;
      emit(state.copyWith(aiStatus: AiStatus.success, aiResult: summary));
    } catch (e) {
      if (requestId != _aiRequestId) return;
      emit(state.copyWith(aiStatus: AiStatus.error, aiErrorMessage: e.toString()));
    }
  }

  Future<void> _onTriggerAiPolish(TriggerAiPolishEvent event, Emitter<NoteState> emit) async {
    final requestId = ++_aiRequestId;
    emit(state.copyWith(aiStatus: AiStatus.loading, clearAiResult: true, clearAiError: true));
    try {
      final polishedText = await repository.polishAiText(event.content);
      if (requestId != _aiRequestId) return;
      emit(state.copyWith(aiStatus: AiStatus.success, aiResult: polishedText));
    } catch (e) {
      if (requestId != _aiRequestId) return;
      emit(state.copyWith(aiStatus: AiStatus.error, aiErrorMessage: e.toString()));
    }
  }

  Future<void> _onTriggerAiAsk(TriggerAiAskEvent event, Emitter<NoteState> emit) async {
    final requestId = ++_aiRequestId;
    emit(state.copyWith(aiStatus: AiStatus.loading, clearAiResult: true, clearAiError: true));
    try {
      final answer = await repository.askAiQuestion(event.content, event.question);
      if (requestId != _aiRequestId) return;
      emit(state.copyWith(aiStatus: AiStatus.success, aiResult: answer));
    } catch (e) {
      if (requestId != _aiRequestId) return;
      emit(state.copyWith(aiStatus: AiStatus.error, aiErrorMessage: e.toString()));
    }
  }
}