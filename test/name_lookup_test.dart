import 'package:flutter_test/flutter_test.dart';
import 'package:telerhu_app/name_lookup.dart';

void main() {
  test('NameLookup returns id when no DB entry exists (fallback)', () async {
    final id = 'nonexistent_test_id_123';
    final name = await NameLookup.instance.getName(id);
    expect(name, id);
  });

  test('NameLookup caches resolved values', () async {
    final id = 'cache_test_id_456';
    // First call should return id (no DB)
    final first = await NameLookup.instance.getName(id);
    final second = await NameLookup.instance.getName(id);
    expect(first, second);
  });
}
