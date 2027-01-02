import 'package:equatable/equatable.dart';
import '../../domain/entities/note.dart';

enum NoteStatus { initial, loading, success, error }
enum AiStatus { idle, loading, success, error }

class NoteState extends Equatable {
  final NoteStatus status;
  final List<Note> notes;
  final List<Note> filteredNotes;
  final String? errorMessage;
  final String? successMessage;
  
  // State khusus untuk operasi AI
  final AiStatus aiStatus;
  final String? aiResult;
  final String? aiErrorMessage;

  // State khusus untuk hasil import file
  final Map<String, String>? importedData;

  // State khusus untuk konfirmasi restore jika ada catatan lokal lebih baru
  final List<Note>? pendingRestoreNotes;
  final List<Note>? pendingRestoreConflicts;

  const NoteState({
    this.status = NoteStatus.initial,
    this.notes = const [],
    this.filteredNotes = const [],
    this.errorMessage,
    this.successMessage,
    this.aiStatus = AiStatus.idle,
    this.aiResult,
    this.aiErrorMessage,
    this.importedData,
    this.pendingRestoreNotes,
    this.pendingRestoreConflicts,
  });

  NoteState copyWith({
    NoteStatus? status,
    List<Note>? notes,
    List<Note>? filteredNotes,
    String? errorMessage,
    String? successMessage,
    AiStatus? aiStatus,
    String? aiResult,
    String? aiErrorMessage,
    Map<String, String>? importedData,
    List<Note>? pendingRestoreNotes,
    List<Note>? pendingRestoreConflicts,
    bool clearMessages = false,
    bool clearAiResult = false,
    bool clearAiError = false,
    bool clearImportedData = false,
    bool clearPendingRestore = false,
  }) {
    return NoteState(
      status: status ?? this.status,
      notes: notes ?? this.notes,
      filteredNotes: filteredNotes ?? this.filteredNotes,
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
      successMessage: clearMessages ? null : (successMessage ?? this.successMessage),
      aiStatus: aiStatus ?? this.aiStatus,
      aiResult: clearAiResult ? null : (aiResult ?? this.aiResult),
      aiErrorMessage: clearMessages || clearAiError
          ? null
          : (aiErrorMessage ?? this.aiErrorMessage),
      importedData: clearImportedData ? null : (importedData ?? this.importedData),
      pendingRestoreNotes: clearPendingRestore
          ? null
          : (pendingRestoreNotes ?? this.pendingRestoreNotes),
      pendingRestoreConflicts: clearPendingRestore
          ? null
          : (pendingRestoreConflicts ?? this.pendingRestoreConflicts),
    );
  }

  @override
  List<Object?> get props => [
        status,
        notes,
        filteredNotes,
        errorMessage,
        successMessage,
        aiStatus,
        aiResult,
        aiErrorMessage,
        importedData,
        pendingRestoreNotes,
        pendingRestoreConflicts,
      ];
}