import 'package:hive/hive.dart';
import '../../domain/entities/note.dart';

part 'note_model.g.dart';

@HiveType(typeId: 0)
class NoteModel extends Note {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String title;

  @HiveField(2)
  final String content;

  @HiveField(3)
  final DateTime createdAt;

  @HiveField(4)
  final DateTime updatedAt;

  @HiveField(5)
  final List<String> tags;

  @HiveField(6)
  final bool isPinned;

  @HiveField(7)
  final String? contentDelta;

  const NoteModel({
    required this.id,
    required this.title,
    required this.content,
    this.contentDelta,
    required this.createdAt,
    required this.updatedAt,
    this.tags = const [],
    this.isPinned = false,
  }) : super(
          id: id,
          title: title,
          content: content,
          contentDelta: contentDelta,
          createdAt: createdAt,
          updatedAt: updatedAt,
          tags: tags,
          isPinned: isPinned,
        );

  // Konversi dari Domain Entity ke Data Model
  factory NoteModel.fromEntity(Note note) {
    return NoteModel(
      id: note.id,
      title: note.title,
      content: note.content,
      contentDelta: note.contentDelta,
      createdAt: note.createdAt,
      updatedAt: note.updatedAt,
      tags: note.tags,
      isPinned: note.isPinned,
    );
  }

  // Konversi dari Data Model kembali ke Domain Entity (opsional, tapi bagus untuk penegasan tipe)
  Note toEntity() {
    return Note(
      id: id,
      title: title,
      content: content,
      contentDelta: contentDelta,
      createdAt: createdAt,
      updatedAt: updatedAt,
      tags: tags,
      isPinned: isPinned,
    );
  }

  // Utility method untuk pembuatan salinan (Copy) saat update/edit catatan
  NoteModel copyWith({
    String? id,
    String? title,
    String? content,
    String? contentDelta,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? tags,
    bool? isPinned,
  }) {
    return NoteModel(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      contentDelta: contentDelta ?? this.contentDelta,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      tags: tags ?? this.tags,
      isPinned: isPinned ?? this.isPinned,
    );
  }
}
