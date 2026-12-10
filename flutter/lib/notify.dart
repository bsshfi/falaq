// تنبيهات فلق — تُجدول على الجوال نفسه (بدون سيرفر وبدون إرسال الموقع)، بنفس نصوص وأوقات إشعارات الويب:
// الأذان لكل صلاة مفعّلة (والظهر يوم الجمعة «أذان الجمعة»)، وقبل الأذان، وأذكار الصباح (بعد الفجر بنصف ساعة)
// والمساء (بعد العصر بنصف ساعة)، وسورة الكهف (الجمعة ١٠ صباحاً)، والأيام البيض (مساء ١٢ هجري بعد المغرب بنصف ساعة)
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'core.dart';
import 'theme.dart';

class Notify {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// آخر إشعار ضغط عليه المستخدم: azkar:morning | azkar:evening | moon | prayer
  static final tapped = ValueNotifier<String?>(null);

  static const _adhan = AndroidNotificationDetails('adhan', 'الأذان',
      channelDescription: 'تنبيه عند دخول وقت كل صلاة', importance: Importance.high, priority: Priority.high, color: Color(0xFFF5841F), category: AndroidNotificationCategory.reminder);
  static const _rem = AndroidNotificationDetails('rem', 'التذكيرات',
      channelDescription: 'قبل الأذان، والأذكار، وسورة الكهف، والأيام البيض', importance: Importance.high, priority: Priority.high, color: Color(0xFFF5841F));

  static const _msg = {
    'ar': {
      'fajr': ['أذان الفجر', 'حان الآن وقت صلاة الفجر'],
      'sunrise': ['الشروق', 'طلعت الشمس وانتهى وقت صلاة الفجر'],
      'dhuhr': ['أذان الظهر', 'حان الآن وقت صلاة الظهر'],
      'jumuah': ['أذان الجمعة', 'حان الآن وقت صلاة الجمعة'],
      'asr': ['أذان العصر', 'حان الآن وقت صلاة العصر'],
      'maghrib': ['أذان المغرب', 'حان الآن وقت صلاة المغرب'],
      'isha': ['أذان العشاء', 'حان الآن وقت صلاة العشاء'],
      'test': ['فلق', 'تم تفعيل الإشعارات، وسيصلك تنبيه عند دخول وقت كل صلاة.'],
      'azkarM': ['أذكار الصباح ☀️', 'ابدأ يومك بأذكار الصباح.'],
      'azkarE': ['أذكار المساء 🌙', 'حان وقت أذكار المساء.'],
      'kahf': ['سورة الكهف', 'يوم الجمعة: لا تنسَ قراءة سورة الكهف.'],
      'white': ['الأيام البيض', 'بكرة أول الأيام البيض (13 و14 و15)، ومن عادته الصيام فليستعد.'],
    },
    'en': {
      'fajr': ['Fajr', 'It is time for Fajr prayer'],
      'sunrise': ['Sunrise', 'The sun has risen and Fajr time has ended'],
      'dhuhr': ['Dhuhr', 'It is time for Dhuhr prayer'],
      'jumuah': ['Jumuah', 'It is time for Jumuah prayer'],
      'asr': ['Asr', 'It is time for Asr prayer'],
      'maghrib': ['Maghrib', 'It is time for Maghrib prayer'],
      'isha': ['Isha', 'It is time for Isha prayer'],
      'test': ['Falaq', 'Notifications are on. You will be notified at the start of each prayer time.'],
      'azkarM': ['Morning adhkar ☀️', 'Start your day with the morning adhkar.'],
      'azkarE': ['Evening adhkar 🌙', 'It is time for the evening adhkar.'],
      'kahf': ['Surat Al-Kahf', 'It is Friday: remember to read Surat Al-Kahf.'],
      'white': ['The White Days', 'The White Days (13th–15th) begin tomorrow, for those who fast them.'],
    },
  };

  static List<String> _m(String k) => _msg[app.en ? 'en' : 'ar']![k]!;

  static Future<void> init() async {
    if (_ready) return;
    try {
      await _p.initialize(
        const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        onDidReceiveNotificationResponse: (r) => tapped.value = r.payload,
      );
      final l = await _p.getNotificationAppLaunchDetails();
      if (l?.didNotificationLaunchApp == true) tapped.value = l!.notificationResponse?.payload;
      _ready = true;
    } catch (_) {}
  }

  static AndroidFlutterLocalNotificationsPlugin? get _a => _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// إذن الإشعارات (أندرويد ١٣+)، وإذن التنبيه بالوقت الدقيق (أندرويد ١٤+) — يرجع true لو الإشعارات مسموحة
  static Future<bool> ask() async {
    await init();
    try {
      final ok = await _a?.requestNotificationsPermission() ?? true;
      if (ok && await _a?.canScheduleExactNotifications() == false) await _a?.requestExactAlarmsPermission();
      return ok;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> allowed() async {
    await init();
    try {
      return await _a?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// أول فتح: نافذة «أهلاً بك في فلق» مثل الويب، ولو ضغط «ابدأ» نطلب الإذن وتتفعل كل الصلوات (إلا الشروق)
  static Future<void> askOnce(BuildContext context) async {
    try {
      final sp = await SharedPreferences.getInstance();
      if (sp.getBool('ntfAsked') == true || app.S.notify['on'] == true) return;
      if (await allowed()) {
        // الإذن موجود من قبل (مثلاً تحديث): نفعّل بدون ما نسأل
        await sp.setBool('ntfAsked', true);
        app.S.notify['on'] = true;
        app.save();
        return;
      }
      if (!context.mounted) return;
      await sp.setBool('ntfAsked', true);
      final go = await openSheet<bool>(context, (c) {
        final p = pal(c);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 6),
          Center(child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.asset('assets/brand/icon.png', width: 72, height: 72))),
          const SizedBox(height: 12),
          Text(app.L('wlTitle'), textAlign: TextAlign.center, style: ts(21, w: FontWeight.w700, c: p.fg)),
          const SizedBox(height: 8),
          Text(app.L('wlText'), textAlign: TextAlign.center, style: ts(14.5, c: p.dim, h: 1.8)),
          const SizedBox(height: 16),
          LinkBtn(app.L('wlGo'), primary: true, onTap: () => Navigator.pop(c, true)),
          LinkBtn(app.L('later'), inSheet: true, onTap: () => Navigator.pop(c, false)),
        ]);
      });
      if (go == true && await ask()) {
        app.S.notify['on'] = true;
        app.save();
        await test();
      }
    } catch (_) {}
  }

  static Future<void> test() async {
    await init();
    try {
      final t = _m('test');
      await _p.show(9, t[0], t[1], const NotificationDetails(android: _adhan), payload: 'prayer');
    } catch (_) {}
  }

  static Timer? _deb;

  /// يعيد الجدولة بعد أي تغيير (الإعدادات، الموقع، فتح التطبيق) — مع تأخير بسيط عشان ما تتكرر
  static void reschedule() {
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 900), schedule);
  }

  /// يجدول الأيام العشرة القادمة (أندرويد يحتفظ فيها حتى بعد إعادة التشغيل، وتتجدد كل ما فتحت فلق)
  static Future<void> schedule() async {
    await init();
    if (!_ready) return;
    try {
      await _p.cancelAll();
      final n = app.S.notify;
      if (n['on'] != true || !await allowed()) return;
      final pr = Map<String, dynamic>.from(n['prayers'] as Map), r = Map<String, dynamic>.from(n['rem'] as Map);
      final pre = (r['pre'] as num?)?.toInt() ?? 0;
      final now = DateTime.now();
      final ev = <(DateTime, String, String, AndroidNotificationDetails, String)>[]; // (الوقت، العنوان، النص، القناة، payload)
      final t0 = app.todayYMD();
      var kahf = false, white = false;
      for (var off = 0; off < 10; off++) {
        final day = App.ymdAdd(t0, off), T = app.timesFor(day);
        final fri = DateTime.utc(day.y, day.m, day.d).weekday == DateTime.friday;
        for (final k in const ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']) {
          final at = T[k];
          if (at == null || pr[k] != true) continue;
          final key = k == 'dhuhr' && fri ? 'jumuah' : k;
          final m = _m(key);
          ev.add((at, m[0], m[1], _adhan, 'prayer'));
          if (pre > 0 && k != 'sunrise') {
            final pn = m[0].replaceFirst(RegExp('^أذان '), '');
            ev.add((
              at.subtract(Duration(minutes: pre)),
              app.en ? '$pre minutes to ${m[0]}' : 'باقي $pre ${pre <= 10 ? 'دقائق' : 'دقيقة'} على أذان $pn',
              app.en ? 'Get ready for prayer' : 'استعد للصلاة',
              _rem,
              'prayer'
            ));
          }
        }
        if (r['azkarM'] == true && T['fajr'] != null) ev.add((T['fajr']!.add(const Duration(minutes: 30)), _m('azkarM')[0], _m('azkarM')[1], _rem, 'azkar:morning'));
        if (r['azkarE'] == true && T['asr'] != null) ev.add((T['asr']!.add(const Duration(minutes: 30)), _m('azkarE')[0], _m('azkarE')[1], _rem, 'azkar:evening'));
        if (r['kahf'] == true && fri && !kahf) {
          final at = app.localMidnight(day).add(const Duration(hours: 10));
          if (at.isAfter(now)) {
            kahf = true;
            ev.add((at, _m('kahf')[0], _m('kahf')[1], _rem, 'prayer'));
          }
        }
        if (r['white'] == true && !white && T['maghrib'] != null && app.hijriOf(day)?.hDay == 12) {
          final at = T['maghrib']!.add(const Duration(minutes: 30));
          if (at.isAfter(now)) {
            white = true;
            ev.add((at, _m('white')[0], _m('white')[1], _rem, 'moon'));
          }
        }
      }
      ev.removeWhere((e) => !e.$1.isAfter(now.add(const Duration(seconds: 5))));
      ev.sort((a, b) => a.$1.compareTo(b.$1));
      final exact = await _a?.canScheduleExactNotifications() ?? false;
      var id = 100;
      for (final e in ev.take(160)) {
        await _p.zonedSchedule(
          id++,
          e.$2,
          e.$3,
          tz.TZDateTime.from(e.$1, tz.UTC),
          NotificationDetails(android: e.$4),
          androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
          payload: e.$5,
        );
      }
    } catch (_) {}
  }

  static Future<void> cancelAll() async {
    await init();
    try {
      await _p.cancelAll();
    } catch (_) {}
  }
}
