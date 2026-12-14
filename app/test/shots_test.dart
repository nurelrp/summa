// Screens of the new chapters lay out on a phone without overflow errors.
// With --update-goldens it also writes pictures to test/shots/ for a look by eye.
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summa/cards.dart';
import 'package:summa/ctor.dart';
import 'package:summa/game_screen.dart';
import 'package:summa/save.dart';
import 'package:summa/shop.dart';
import 'package:summa/theme.dart';

Future<void> _font(String family, String path) async {
  final l = FontLoader(family)..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await l.load();
}

Future<void> shot(WidgetTester t, Widget w, String name) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 3;
  await t.pumpWidget(PrefsScope(
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Nunito', colorScheme: ColorScheme.fromSeed(seedColor: acc, brightness: isDark ? Brightness.dark : Brightness.light)),
      home: w,
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 300));
  }
  if (autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
}

void main() {
  setUpAll(() async {
    await _font('Nunito', 'fonts/Nunito.ttf');
    await _font('Manrope', 'fonts/Manrope.ttf');
    final mi = '${Platform.environment['FLUTTER_ROOT'] ?? ''}/bin/cache/artifacts/material_fonts/materialicons-regular.otf';
    if (File(mi).existsSync()) await _font('MaterialIcons', mi);
  });

  for (final theme in ['light', 'dark']) {
    testWidgets('new chapters, $theme', (t) async {
      SharedPreferences.setMockInitialValues({});
      await t.runAsync(save.load);
      save.theme = theme;
      save.seen.addAll(List.generate(15, (i) => i));
      save.sound = false;
      addTearDown(t.view.reset);
      for (final n in [113, 125, 134, 146]) {
        await shot(t, GameScreen(key: ValueKey(n), n: n), 'card$n-$theme');
        await t.tap(find.text('START'));
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 300));
        }
        if (autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/level$n-$theme.png'));
      }
      save
        ..coins = 260
        ..skins.add('pastel')
        ..stats.addAll({'chains': 1234, 'longest': 9, 'levelsWon': 57, 'w12': 9, 'w3': 4, 'coinsEarned': 640});
      Widget page(Widget Function(BuildContext) b) => Builder(builder: (c) => Scaffold(backgroundColor: baseTheme.bg, body: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: b(c)))));
      await shot(t, page((c) => ShopCard(baseTheme)), 'shop-$theme');
      await shot(t, page((c) => statsCard(c, baseTheme)), 'stats-$theme');
      await shot(t, page((c) => AccountCard(baseTheme)), 'account-$theme');
      await shot(t, page((c) => LeagueCard(baseTheme)), 'league-$theme');
      await shot(t, const ConstructorScreen(), 'ctor-$theme');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  }
  testWidgets('kyrgyz', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(save.load);
    save
      ..theme = 'light'
      ..lang = 'ky'
      ..sound = false;
    addTearDown(t.view.reset);
    await shot(t, GameScreen(key: const ValueKey(3), n: 3), 'ky-intro');
    await t.tap(find.text('БАШТОО'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    if (autoUpdateGoldenFiles) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/ky-level.png'));
    await shot(t, const ConstructorScreen(), 'ky-ctor');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });
}
