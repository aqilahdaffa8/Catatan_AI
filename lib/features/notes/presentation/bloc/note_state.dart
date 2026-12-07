import 'package:equatable/equatable.dart';
import '../../data/models/note_model.dart';

enum NoteStatus { initial, loading, success, error }
enum AiStatus { idle, loading, success, error }

class NoteState extends Equatable {
  final NoteStatus status;
  final List<NoteModel> notes;
  final List<NoteModel> filteredNotes;
  final String? errorMessage;
  final String? successMessage;
  
  // State khusus untuk operasi AI
  final AiStatus aiStatus;
  final String? aiResult;
  final String? aiErrorMessage;

  // State khusus untuk hasil import file
  final Map<String, String>? importedData;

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
  });

  NoteState copyWith({
    NoteStatus? status,
    List<NoteModel>? notes,
    List<NoteModel>? filteredNotes,
    String? errorMessage,
    String? successMessage,
    AiStatus? aiStatus,
    String? aiResult,
    String? aiErrorMessage,
    Map<String, String>? importedData,
    bool clearMessages = false,
    bool clearAiResult = false,
    bool clearAiError = false,
    bool clearImportedData = false,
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
      ];
}