import 'dart:convert';
import '../../features/notes/domain/entities/note.dart';

class BackupConflictResult {
  final List<Note> safeToApply;
  final List<Note> conflicts;

  const BackupConflictResult({
    required this.safeToApply,
    required this.conflicts,
  });
}

/// Membuat JSON backup semua catatan. API key TIDAK pernah disertakan.
String encodeNotesBackup(List<Note> notes) {
  final payload = {
    'version': 2,
    'exportedAt': DateTime.now().toIso8601String(),
    'notes': notes.map(_noteToJson).toList(),
  };
  return const JsonEncoder.withIndent('  ').convert(payload);
}

Map<String, dynamic> _noteToJson(Note note) => {
      'id': note.id,
      'title': note.title,
      'content': note.content,
      if (note.contentDelta != null) 'contentDelta': note.contentDelta,
      'createdAt': note.createdAt.toIso8601String(),
      'updatedAt': note.updatedAt.toIso8601String(),
      'tags': note.tags,
      'isPinned': note.isPinned,
    };

/// Membaca JSON backup format baru maupun format lama (tanpa `contentDelta`).
/// Mendukung bentuk `{ "notes": [...] }` maupun array langsung `[...]`.
List<Note> decodeNotesBackup(String rawJson) {
  final decoded = jsonDecode(rawJson);
  final dynamic rawList;

  if (decoded is Map<String, dynamic> && decoded['notes'] is List) {
    rawList = decoded['notes'];
  } else if (decoded is List) {
    rawList = decoded;
  } else {
    throw const FormatException(
      'Format file backup JSON tidak valid (daftar catatan tidak ditemukan).',
    );
  }

  return (rawList as List).map((item) {
    if (item is! Map<String, dynamic>) {
      throw const FormatException('Entri catatan di dalam backup tidak valid.');
    }
    return _noteFromJson(item);
  }).toList();
}

Note _noteFromJson(Map<String, dynamic> map) {
  final id = map['id']?.toString().trim() ?? '';
  if (id.isEmpty) {
    throw const FormatException('Catatan di dalam backup tidak memiliki ID.');
  }

  final now = DateTime.now();
  final createdAt = _parseDate(map['createdAt']) ?? now;
  final updatedAt = _parseDate(map['updatedAt']) ?? createdAt;

  final rawTags = map['tags'];
  final tags = rawTags is List
      ? rawTags.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
      : <String>[];

  final deltaValue = map['contentDelta'];
  final contentDelta = deltaValue is String && deltaValue.trim().isNotEmpty
      ? deltaValue
      : null;

  return Note(
    id: id,
    title: map['title']?.toString() ?? '',
    content: map['content']?.toString() ?? '',
    contentDelta: contentDelta,
    createdAt: createdAt,
    updatedAt: updatedAt,
    tags: tags,
    isPinned: map['isPinned'] == true,
  );
}

DateTime? _parseDate(Object? value) {
  if (value is String) return DateTime.tryParse(value);
  return null;
}

/// Memisahkan catatan backup yang aman langsung disimpan vs yang akan
/// menimpa catatan lokal yang lebih baru.
BackupConflictResult partitionBackupConflicts({
  required List<Note> existing,
  required List<Note> incoming,
}) {
  final existingById = {for (final n in existing) n.id: n};
  final safeToApply = <Note>[];
  final conflicts = <Note>[];

  for (final note in incoming) {
    final local = existingById[note.id];
    if (local != null && local.updatedAt.isAfter(note.updatedAt)) {
      conflicts.add(note);
    } else {
      safeToApply.add(note);
    }
  }

  return BackupConflictResult(
    safeToApply: safeToApply,
    conflicts: conflicts,
  );
}
