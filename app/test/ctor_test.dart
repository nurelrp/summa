// The constructor's draft turns into the same level code as the level it came from (and as the web version's draft).
import 'package:flutter_test/flutter_test.dart';
import 'package:summa/ctor.dart';
import 'package:summa/logic.dart';

void main() {
  test('every game level goes through the constructor unchanged', () {
    for (final l in levels) {
      final code = encodeLevel(decodeLevel(encodeLevel(l))!);
      expect(encodeLevel(Draft.fromLevel(decodeLevel(code)!).level()), code, reason: 'level ${l.n}');
    }
  });
  test('a draft without goals has no code', () {
    expect(Draft().code(), isNull);
    expect((Draft()..cells[24] = 6).code(), isNotNull);
  });
}
