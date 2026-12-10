// فَلَق | FALAQ — الحالة والإعدادات والنصوص والتنسيق (نفس منطق app.js في الويب)
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'astro.dart' as A;

const appVersion = String.fromEnvironment('VER', defaultValue: '1.0.0');
const appUrl = 'https://falaq.wamdarc.com/';
const appMail = 'falaq@wamdarc.com';

/* ---------- المدن [عربي، إنجليزي، عرض، طول، منطقة زمنية] ---------- */
const cities = <(String, String, double, double, String)>[
  ('الرياض', 'Riyadh', 24.7136, 46.6753, 'Asia/Riyadh'), ('مكة المكرمة', 'Makkah', 21.4225, 39.8262, 'Asia/Riyadh'), ('المدينة المنورة', 'Madinah', 24.4672, 39.6111, 'Asia/Riyadh'),
  ('جدة', 'Jeddah', 21.4858, 39.1925, 'Asia/Riyadh'), ('الدمام', 'Dammam', 26.4207, 50.0888, 'Asia/Riyadh'), ('الخبر', 'Khobar', 26.2172, 50.1971, 'Asia/Riyadh'),
  ('الأحساء', 'Al-Ahsa', 25.3833, 49.5864, 'Asia/Riyadh'), ('الطائف', 'Taif', 21.2703, 40.4158, 'Asia/Riyadh'), ('بريدة', 'Buraydah', 26.3592, 43.9818, 'Asia/Riyadh'),
  ('عنيزة', 'Unaizah', 26.0840, 43.9940, 'Asia/Riyadh'), ('حائل', 'Hail', 27.5114, 41.7208, 'Asia/Riyadh'), ('تبوك', 'Tabuk', 28.3835, 36.5662, 'Asia/Riyadh'),
  ('أبها', 'Abha', 18.2164, 42.5053, 'Asia/Riyadh'), ('خميس مشيط', 'Khamis Mushait', 18.3000, 42.7333, 'Asia/Riyadh'), ('جازان', 'Jazan', 16.8892, 42.5511, 'Asia/Riyadh'),
  ('نجران', 'Najran', 17.5650, 44.2289, 'Asia/Riyadh'), ('الباحة', 'Al-Baha', 20.0129, 41.4677, 'Asia/Riyadh'), ('سكاكا', 'Sakaka', 29.9697, 40.2064, 'Asia/Riyadh'),
  ('عرعر', 'Arar', 30.9753, 41.0381, 'Asia/Riyadh'), ('حفر الباطن', 'Hafar Al-Batin', 28.4328, 45.9708, 'Asia/Riyadh'), ('ينبع', 'Yanbu', 24.0895, 38.0618, 'Asia/Riyadh'),
  ('الجبيل', 'Jubail', 27.0174, 49.6225, 'Asia/Riyadh'), ('الخرج', 'Al-Kharj', 24.1556, 47.3120, 'Asia/Riyadh'), ('المجمعة', 'Majmaah', 25.9039, 45.3456, 'Asia/Riyadh'),
  ('الكويت', 'Kuwait City', 29.3759, 47.9774, 'Asia/Kuwait'), ('المنامة', 'Manama', 26.2285, 50.5860, 'Asia/Bahrain'), ('الدوحة', 'Doha', 25.2854, 51.5310, 'Asia/Qatar'),
  ('أبوظبي', 'Abu Dhabi', 24.4539, 54.3773, 'Asia/Dubai'), ('دبي', 'Dubai', 25.2048, 55.2708, 'Asia/Dubai'), ('مسقط', 'Muscat', 23.5880, 58.3829, 'Asia/Muscat'),
  ('عمّان', 'Amman', 31.9454, 35.9284, 'Asia/Amman'), ('القاهرة', 'Cairo', 30.0444, 31.2357, 'Africa/Cairo'), ('إسطنبول', 'Istanbul', 41.0082, 28.9784, 'Europe/Istanbul'),
  ('طرابزون', 'Trabzon', 41.0027, 39.7168, 'Europe/Istanbul'), ('أوزنجول', 'Uzungol', 40.6181, 40.2867, 'Europe/Istanbul'), ('لندن', 'London', 51.5072, -0.1276, 'Europe/London'),
  ('باريس', 'Paris', 48.8566, 2.3522, 'Europe/Paris'), ('كوالالمبور', 'Kuala Lumpur', 3.1390, 101.6869, 'Asia/Kuala_Lumpur'), ('جاكرتا', 'Jakarta', -6.2088, 106.8456, 'Asia/Jakarta'),
  ('نيويورك', 'New York', 40.7128, -74.0060, 'America/New_York'),
];

int? nearestCity(double lat, double lng) {
  int? best;
  double bd = 1e9;
  for (var i = 0; i < cities.length; i++) {
    final d = A.distanceKm(lat, lng, cities[i].$3, cities[i].$4);
    if (d < bd) {
      bd = d;
      best = i;
    }
  }
  return bd < 35 ? best : null;
}

class Loc {
  double lat, lng;
  int? city;
  String tz;
  String source; // default | gps | city
  int? at;
  Loc(this.lat, this.lng, this.city, this.tz, this.source, [this.at]);
  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng, 'city': city, 'tz': tz, 'source': source, if (at != null) 'at': at};
  static Loc def() => Loc(24.7136, 46.6753, 0, 'Asia/Riyadh', 'default');
  static Loc from(Map m) => Loc((m['lat'] as num).toDouble(), (m['lng'] as num).toDouble(), (m['city'] as num?)?.toInt(), (m['tz'] ?? 'Asia/Riyadh').toString(),
      (m['source'] ?? 'default').toString(), (m['at'] as num?)?.toInt());
}

/// الإعدادات — نفس مفاتيح localStorage['falaq'] في الويب
class Settings {
  String lang = 'ar', theme = 'auto', method = 'umm_alqura', digits = 'latn';
  int asr = 1, compassOffset = 0, zkSize = 22;
  bool h24 = false;
  Map<String, int> adjust = {for (final k in A.prayerKeys) k: 0};
  Loc loc = Loc.def();
  Map<String, dynamic> notify = {
    'on': false,
    'prayers': {'fajr': true, 'sunrise': false, 'dhuhr': true, 'asr': true, 'maghrib': true, 'isha': true},
    'rem': {'pre': 0, 'azkarM': false, 'azkarE': false, 'kahf': false, 'white': false},
  };

  Map<String, dynamic> toJson() => {
        'lang': lang, 'theme': theme, 'method': method, 'asr': asr, 'h24': h24, 'digits': digits, 'adjust': adjust,
        'compassOffset': compassOffset, 'loc': loc.toJson(), 'notify': notify, 'zkSize': zkSize, 'trueNorth': 1,
      };

  void load(Map m) {
    lang = (m['lang'] ?? lang).toString();
    theme = (m['theme'] ?? theme).toString();
    method = A.methods.containsKey(m['method']) ? m['method'] as String : method;
    asr = (m['asr'] as num?)?.toInt() ?? asr;
    h24 = m['h24'] == true;
    digits = (m['digits'] ?? digits).toString();
    compassOffset = (m['compassOffset'] as num?)?.toInt() ?? 0;
    zkSize = (m['zkSize'] as num?)?.toInt() ?? 22;
    if (m['adjust'] is Map) (m['adjust'] as Map).forEach((k, v) => adjust[k.toString()] = (v as num).toInt());
    if (m['loc'] is Map) loc = Loc.from(m['loc'] as Map);
    if (m['notify'] is Map) {
      final n = m['notify'] as Map;
      notify['on'] = n['on'] == true;
      if (n['prayers'] is Map) (notify['prayers'] as Map).addAll(Map<String, dynamic>.from(n['prayers'] as Map));
      if (n['rem'] is Map) (notify['rem'] as Map).addAll(Map<String, dynamic>.from(n['rem'] as Map));
    }
  }
}

/// كل حالة التطبيق في مكان واحد، وأي تغيير يعيد رسم الشاشات
class App extends ChangeNotifier {
  App._();
  static final App i = App._();
  final S = Settings();
  late Map<String, dynamic> _all;
  late Map<String, dynamic> D;
  late SharedPreferences _p;
  String deviceTZ = 'UTC';
  List<List<double>> _deca = [], _decw = [];

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    try {
      S.load(jsonDecode(_p.getString('falaq') ?? '{}') as Map);
    } catch (_) {}
    _all = jsonDecode(await rootBundle.loadString('assets/data/i18n.json')) as Map<String, dynamic>;
    D = _all[S.lang == 'en' ? 'en' : 'ar'] as Map<String, dynamic>;
    final w = jsonDecode(await rootBundle.loadString('assets/data/wmm.json')) as Map;
    List<List<double>> grid(String s) => s.split(';').map((r) => r.split(',').map(double.parse).toList()).toList();
    _deca = grid(w['deca'] as String);
    _decw = grid(w['decw'] as String);
    tzdata.initializeTimeZones();
    try {
      deviceTZ = await FlutterTimezone.getLocalTimezone();
    } catch (_) {}
    if (!_hasTz(deviceTZ)) deviceTZ = 'UTC';
  }

  bool _hasTz(String n) {
    try {
      tz.getLocation(n);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// يُنادى بعد كل حفظ (تعيد فيه جدولة التنبيهات)
  static VoidCallback? onSave;
  void save() {
    _p.setString('falaq', jsonEncode(S.toJson()));
    notifyListeners();
    onSave?.call();
  }

  void setLang(String l) {
    S.lang = l;
    D = _all[l == 'en' ? 'en' : 'ar'] as Map<String, dynamic>;
    save();
  }

  String? getStr(String k) => _p.getString(k);
  void setStr(String k, String v) => _p.setString(k, v);

  /* ---------- النصوص ---------- */
  bool get en => S.lang == 'en';
  String L(String k, [List<Object?> a = const []]) {
    var v = (D['s'] as Map)[k];
    if (v is! String) return k;
    for (var i = 0; i < a.length; i++) {
      v = (v as String).replaceAll('{$i}', '${a[i]}');
    }
    return v as String;
  }

  dynamic raw(String k) => (D['s'] as Map)[k];
  String prayer(String k) => (D['prayers'] as Map)[k] as String;
  List<String> list(String k) => List<String>.from(D[k] as List);
  String m(String k, String sub) => (D[k] as Map)[sub] as String;

  // جمع الأعداد (نفس plAr/plEn في الويب)
  String _pl(int n, String one, String two, String few, String many) => n == 1 ? one : n == 2 ? two : (n % 100 >= 3 && n % 100 <= 10) ? few : many;
  String dayW(int n) => en ? '$n day${n == 1 ? '' : 's'}' : '$n ${_pl(n, 'يوم', 'يومين', 'أيام', 'يوماً')}';
  String hourW(int n) => en ? '$n hour${n == 1 ? '' : 's'}' : '$n ${_pl(n, 'ساعة', 'ساعتين', 'ساعات', 'ساعة')}';
  String minW(int n) => en ? '$n minute${n == 1 ? '' : 's'}' : '$n ${_pl(n, 'دقيقة', 'دقيقتين', 'دقائق', 'دقيقة')}';
  String turnTxt(bool right, String d) => en ? 'Turn ${right ? 'right' : 'left'} $d' : 'استدر ${right ? 'يميناً' : 'يساراً'} $d';
  String locatedTxt(String? n) => en ? 'Location set${n != null ? ': $n' : ''}' : 'تم تحديد موقعك${n != null ? ': $n' : ''}';

  /* ---------- الوقت والتاريخ ---------- */
  String get tzName => (S.loc.source == 'city' && _hasTz(S.loc.tz)) ? S.loc.tz : deviceTZ;
  tz.TZDateTime parts(DateTime d, [String? zone]) => tz.TZDateTime.from(d, tz.getLocation(zone ?? tzName));
  ({int y, int m, int d}) todayYMD() {
    final p = parts(DateTime.now());
    return (y: p.year, m: p.month, d: p.day);
  }

  static ({int y, int m, int d}) ymdAdd(({int y, int m, int d}) o, int n) {
    final t = DateTime.utc(o.y, o.m, o.d + n);
    return (y: t.year, m: t.month, d: t.day);
  }

  /// منتصف الليل المحلي لليوم
  DateTime localMidnight(({int y, int m, int d}) ymd) => tz.TZDateTime(tz.getLocation(tzName), ymd.y, ymd.m, ymd.d).toUtc();

  static const _wdKeys = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  String wdKey(({int y, int m, int d}) ymd) => _wdKeys[DateTime.utc(ymd.y, ymd.m, ymd.d).weekday - 1];
  String wdOf(({int y, int m, int d}) ymd) => m('wd', wdKey(ymd));

  HijriCalendar? hijriOf(({int y, int m, int d}) ymd) {
    try {
      return HijriCalendar.fromDate(DateTime(ymd.y, ymd.m, ymd.d, 12));
    } catch (_) {
      return null;
    }
  }

  String hMonth(int mo) => list('hMonths')[mo - 1];
  String hijriStr(HijriCalendar? h) => h == null ? '' : '${num(h.hDay)} ${hMonth(h.hMonth)} ${num(h.hYear)}${D['ah']}';

  static const _arDig = '٠١٢٣٤٥٦٧٨٩';
  String num(Object x) => S.digits == 'arab' ? '$x'.replaceAllMapped(RegExp(r'[0-9]'), (mm) => _arDig[int.parse(mm[0]!)]) : '$x';
  static String pad(int n) => n.toString().padLeft(2, '0');

  String fmtTime(DateTime? d, {bool short = false, String? zone}) {
    if (d == null) return '—';
    final p = parts(d, zone);
    if (S.h24) return num('${pad(p.hour)}:${pad(p.minute)}');
    final h = p.hour % 12 == 0 ? 12 : p.hour % 12;
    return num('$h:${pad(p.minute)}') + (short ? '' : ' ${p.hour < 12 ? D['am'] : D['pm']}');
  }

  String ampm(DateTime? d) => S.h24 || d == null ? '' : (parts(d).hour < 12 ? D['am'] : D['pm']) as String;
  String dm(int d, int mo, [int y = 0]) => '${num(d)} ${list('gMonths')[mo - 1]}${y != 0 ? ' ${num(y)}' : ''}';
  String fmtDate(DateTime d, {bool wd = true, bool year = false, String? zone}) {
    final p = parts(d, zone);
    final w = _wdKeys[DateTime.utc(p.year, p.month, p.day).weekday - 1];
    return (wd ? '${m('wd', w)}${en ? ', ' : ' '}' : '') + dm(p.day, p.month, year ? p.year : 0);
  }

  String ymdStr(({int y, int m, int d}) ymd, [bool y = false]) => '${wdOf(ymd)}${en ? ', ' : ' '}${dm(ymd.d, ymd.m, y ? ymd.y : 0)}';

  String countdown(int ms) {
    final s = math.max(0, ms ~/ 1000);
    final h = s ~/ 3600, mi = s % 3600 ~/ 60, x = s % 60;
    return num('${h > 0 ? '$h:${pad(mi)}' : '$mi'}:${pad(x)}');
  }

  String durTxt(int ms) {
    final mins = (ms / 60000).round(), d = mins ~/ 1440, h = mins % 1440 ~/ 60, mi = mins % 60;
    final out = <String>[];
    if (d > 0) out.add(dayW(d));
    if (h > 0) out.add(hourW(h));
    if (d == 0 && mi > 0) out.add(minW(mi));
    final s = out.join(D['and'] as String);
    return s.isEmpty ? D['lessMin'] as String : num(s);
  }

  String deg(double x) => '${num(x.round())}°';
  String dirOf(double b) => list('dirs')[(b / 45).round() % 8];
  static double norm180(double a) => ((a % 360) + 540) % 360 - 180;
  String cityName(int? i) => (i == null || i < 0 || i >= cities.length) ? '' : (en ? cities[i].$2 : cities[i].$1);
  String coordTxt() => num(S.loc.lat.toStringAsFixed(3)) + (D['comma'] as String) + num(S.loc.lng.toStringAsFixed(3));
  String locLabel() {
    final c = cityName(S.loc.city);
    return c.isNotEmpty ? c : coordTxt();
  }

  String pName(String k, [({int y, int m, int d})? ymd]) => k == 'dhuhr' && ymd != null && wdKey(ymd) == 'Fri' ? prayer('jumuah') : prayer(k);

  /* ---------- المواقيت ---------- */
  A.Times timesFor(({int y, int m, int d}) ymd) {
    final h = hijriOf(ymd);
    return A.prayerTimes(ymd.y, ymd.m, ymd.d, S.loc.lat, S.loc.lng, method: S.method, asr: S.asr, adjust: S.adjust, ramadan: h != null && h.hMonth == 9);
  }

  ({String key, DateTime time, ({int y, int m, int d}) ymd})? nextEvent(DateTime now) {
    final t0 = todayYMD();
    for (final off in [0, 1]) {
      final ymd = ymdAdd(t0, off), t = timesFor(ymd);
      for (final k in A.prayerKeys) {
        final v = t[k];
        if (v != null && v.isAfter(now)) return (key: k, time: v, ymd: ymd);
      }
    }
    return null;
  }

  static const elapsedMin = {'fajr': 35, 'dhuhr': 35, 'asr': 35, 'maghrib': 25, 'isha': 35};

  /// بعد الأذان: «مضى على العصر» لمدة ٣٥ دقيقة (المغرب ٢٥)
  ({String key, DateTime time, ({int y, int m, int d}) ymd, int ms})? curElapsed(DateTime now) {
    for (final off in [0, -1]) {
      final ymd = ymdAdd(todayYMD(), off), t = timesFor(ymd);
      for (final k in ['isha', 'maghrib', 'asr', 'dhuhr', 'fajr']) {
        final v = t[k];
        if (v == null) continue;
        final ms = now.difference(v).inMilliseconds;
        if (ms >= 0 && ms < elapsedMin[k]! * 60000) return (key: k, time: v, ymd: ymd, ms: ms);
      }
    }
    return null;
  }

  /* ---------- الانحراف المغناطيسي WMM2025 (نفس جدول الويب) ---------- */
  double declAt(double lat, double lon) {
    double pick(List<List<double>> g, double la0, double lo0, double st) {
      if (g.isEmpty) return 0;
      final i = (lat - la0) / st, j = (lon - lo0) / st, i0 = i.floor(), j0 = j.floor();
      double v(int a, int b) => g[a.clamp(0, g.length - 1)][b.clamp(0, g[0].length - 1)];
      final fi = i - i0, fj = j - j0;
      return v(i0, j0) * (1 - fi) * (1 - fj) + v(i0, j0 + 1) * (1 - fi) * fj + v(i0 + 1, j0) * fi * (1 - fj) + v(i0 + 1, j0 + 1) * fi * fj;
    }

    if (lat >= 10 && lat <= 42 && lon >= 28 && lon <= 64) return pick(_deca, 10, 28, 1);
    return pick(_decw, -80, -180, 5);
  }

  double get decl => declAt(S.loc.lat, S.loc.lng);
}

App get app => App.i;
