// Updates for the Android app installed from the APK: on start it asks GitHub for the latest release and, if it is
// newer, offers to download it (Android never updates an APK by itself; the website is always fresh anyway).
part of 'cards.dart';

const appVersion = '1.4.0'; // keep equal to the version in pubspec.yaml (a test checks it)
const apkUrl = 'https://github.com/nurelrp/summa/releases/latest/download/numo.apk';
const _latest = 'https://api.github.com/repos/nurelrp/summa/releases/latest';

/// true when version a (like "1.10.0" or "v1.10.0") is newer than b
bool isNewer(String a, String b) {
  List<int> p(String v) => [for (final x in v.replaceFirst(RegExp('^v'), '').split('.')) int.tryParse(x) ?? 0];
  final x = p(a), y = p(b);
  for (var i = 0; i < 3; i++) {
    final m = i < x.length ? x[i] : 0, n = i < y.length ? y[i] : 0;
    if (m != n) return m > n;
  }
  return false;
}

/// The newer version, or null (also on any network problem: the check is never in the way).
Future<String?> newerVersion() async {
  try {
    final r = await http.get(Uri.parse(_latest), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return null;
    final tag = '${(jsonDecode(r.body) as Map)['tag_name']}';
    return isNewer(tag, appVersion) ? tag.replaceFirst('v', '') : null;
  } catch (_) {
    return null;
  }
}

bool _askedUpdate = false; // once per app start

Future<void> checkForUpdate(BuildContext context) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || _askedUpdate) return;
  _askedUpdate = true;
  final v = await newerVersion();
  if (v == null || !context.mounted) return;
  await showCard(context, baseTheme, updateCard(context, baseTheme, v));
}

Widget updateCard(BuildContext context, ChapterTheme th, String v) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _modeIcon('🎁', ok, const Color(0xFF2A8A2A), size: 30),
      _h2(tr('Вышла версия $v', 'Version $v is out', '$v версиясы чыкты'), th),
      _p(tr('Нажмите «Обновить»: файл скачается, потом откройте его и нажмите «Установить». Прогресс сохранится.',
          'Tap «Update»: the file downloads, then open it and tap «Install». Your progress stays.', '«Жаңыртуу» баскычын басыңыз: файл жүктөлөт, анан аны ачып, «Орнотуу» баскычын басыңыз. Прогресс сакталат.'), th),
      BigButton(tr('Обновить', 'Update', 'Жаңыртуу'), () {
        Navigator.of(context).pop();
        launchUrl(Uri.parse(apkUrl), mode: LaunchMode.externalApplication);
      }, th: th),
      const SizedBox(height: 10),
      BigButton(tr('Позже', 'Later', 'Кийинчерээк'), () => Navigator.of(context).pop(), ghost: true, small: true, th: th),
    ]);
