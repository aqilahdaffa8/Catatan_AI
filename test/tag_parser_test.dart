import 'package:flutter_test/flutter_test.dart';

import 'package:ai_offline_notepad/core/utils/tag_parser.dart';

void main() {
  test('parseTags membuang #, spasi, tag kosong, dan duplikat', () {
    expect(parseTags('#kerja, ## ide , kerja,, #'), ['kerja', 'ide']);
  });
}
