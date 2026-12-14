import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:summa/cards.dart';

void main() {
  test('the version in the app matches pubspec.yaml', () {
    final v = RegExp(r'^version: ([\d.]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(appVersion, v);
  });
  test('versions compare by numbers', () {
    expect(isNewer('v1.10.0', '1.9.3'), true);
    expect(isNewer('v1.4.0', '1.4.0'), false);
    expect(isNewer('1.3.9', '1.4.0'), false);
  });
}
