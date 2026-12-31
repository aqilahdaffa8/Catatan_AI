/// Mengubah teks "#kerja, ide" menjadi ['kerja', 'ide'].
List<String> parseTags(String input) => input
    .split(',')
    .map((tag) => tag.trim().replaceFirst(RegExp(r'^[#\s]+'), ''))
    .where((tag) => tag.isNotEmpty)
    .toSet()
    .toList();
