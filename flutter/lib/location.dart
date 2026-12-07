// فَلَق | FALAQ — الموقع: GPS أو مدينة أو إحداثيات (نفس منطق الويب)
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'core.dart';
import 'theme.dart';

class Locator {
  /// ok | denied | off | unknown
  static final state = ValueNotifier<String>('unknown');
  static bool _prompted = false;

  /// عند الفتح والرجوع للتطبيق: يحدّث الموقع بصمت لو مسموح
  static Future<void> check(BuildContext context) async {
    final s = app.S;
    if (s.loc.source == 'city') return;
    try {
      final on = await Geolocator.isLocationServiceEnabled();
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.always || perm == LocationPermission.whileInUse) {
        if (!on) {
          state.value = 'off';
          return;
        }
        if (s.loc.source == 'default' || s.loc.at == null || DateTime.now().millisecondsSinceEpoch - s.loc.at! > 10 * 60000) {
          if (context.mounted) await useGPS(context, silent: true);
        } else {
          state.value = 'ok';
        }
      } else if (perm == LocationPermission.deniedForever) {
        state.value = 'denied';
      } else if (s.loc.source == 'gps') {
        state.value = _prompted ? 'off' : 'denied';
      }
    } catch (_) {}
  }

  static Future<void> useGPS(BuildContext context, {bool silent = false}) async {
    void say(String m) {
      if (!silent && context.mounted) toast(context, m);
    }

    say(app.L('locating'));
    _prompted = true;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        state.value = 'off';
        if (!silent && context.mounted) openGeoHelp(context, service: true);
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied && !silent) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        state.value = 'denied';
        if (!silent && context.mounted) openGeoHelp(context);
        return;
      }
      final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
      app.S.loc = Loc(pos.latitude, pos.longitude, nearestCity(pos.latitude, pos.longitude), app.deviceTZ, 'gps', DateTime.now().millisecondsSinceEpoch);
      state.value = 'ok';
      app.save();
      final n = app.cityName(app.S.loc.city);
      say(app.locatedTxt(n.isEmpty ? null : n));
    } catch (_) {
      say(app.L('geoFailed'));
    }
  }

  static void openGeoHelp(BuildContext context, {bool service = false}) {
    final steps = app.en
        ? (service
            ? ['Pull down the quick settings and turn on Location', 'Come back to FALAQ and tap “Try again”']
            : ['Open Settings → Apps → FALAQ', 'Tap Permissions → Location and choose “Allow while using the app”', 'Come back to FALAQ and tap “Try again”'])
        : (service
            ? ['اسحب قائمة الإعدادات السريعة من أعلى الشاشة وفعّل «الموقع»', 'ارجع إلى فلق واضغط «حاول مجدداً»']
            : ['افتح الإعدادات ثم «التطبيقات» ثم «فلق»', 'اختر «الأذونات» ثم «الموقع» واختر «السماح أثناء استخدام التطبيق»', 'ارجع إلى فلق واضغط «حاول مجدداً»']);
    openSheet(context, (c) {
      final p = pal(c);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        sheetTitle(c, app.L('geoHelpTitle'), app.L('geoHelp')),
        const SizedBox(height: 6),
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Container(width: 28, height: 28, alignment: Alignment.center, decoration: const BoxDecoration(color: arrow, shape: BoxShape.circle), child: Text(app.num(i + 1), style: ts(13, w: FontWeight.w700, c: Colors.white))),
              const SizedBox(width: 12),
              Expanded(child: Text(steps[i], style: ts(15, c: p.fg, h: 1.5))),
            ]),
          ),
        if (!service)
          LinkBtn(app.en ? 'Open app settings' : 'افتح إعدادات التطبيق', inSheet: true, onTap: () => Geolocator.openAppSettings()),
        LinkBtn(app.L('tryAgain'), primary: true, onTap: () {
          Navigator.pop(c);
          useGPS(context);
        }),
        LinkBtn(app.L('close'), inSheet: true, onTap: () => Navigator.pop(c)),
      ]);
    });
  }

  /// اختيار الموقع: GPS أو إحداثيات أو مدينة
  static void openLocation(BuildContext context) {
    final lat = TextEditingController(text: app.S.loc.lat.toStringAsFixed(4)), lng = TextEditingController(text: app.S.loc.lng.toStringAsFixed(4));
    openSheet(context, (c) {
      final p = pal(c);
      InputDecoration dec(String h) => InputDecoration(
            hintText: h,
            filled: true,
            fillColor: p.night3,
            contentPadding: const EdgeInsets.all(12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.line2)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.line2)),
          );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        sheetTitle(c, app.L('locTitle'), app.L('locSub')),
        LinkBtn(app.L('useGps'), primary: true, onTap: () {
          Navigator.pop(c);
          useGPS(context);
        }),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: lat, textAlign: TextAlign.center, textDirection: TextDirection.ltr, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), style: ts(16, c: p.fg), decoration: dec(app.L('lat')))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: lng, textAlign: TextAlign.center, textDirection: TextDirection.ltr, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), style: ts(16, c: p.fg), decoration: dec(app.L('lng')))),
        ]),
        LinkBtn(app.L('useCoords'), inSheet: true, onTap: () {
          final a = double.tryParse(lat.text.trim()), b = double.tryParse(lng.text.trim());
          if (a == null || b == null || a.abs() > 90 || b.abs() > 180) {
            toast(c, app.L('badCoords'));
            return;
          }
          app.S.loc = Loc(a, b, nearestCity(a, b), app.deviceTZ, 'city');
          app.save();
          Navigator.pop(c);
        }),
        Padding(padding: const EdgeInsets.only(top: 20, bottom: 4), child: Text(app.L('cities'), style: ts(18, w: FontWeight.w700, c: p.fg))),
        for (var i = 0; i < cities.length; i++)
          InkWell(
            onTap: () {
              final ct = cities[i];
              app.S.loc = Loc(ct.$3, ct.$4, i, ct.$5, 'city');
              state.value = 'ok';
              app.save();
              Navigator.pop(c);
              toast(context, app.L('cityTz', [app.en ? ct.$2 : ct.$1]));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.sep))),
              child: Row(children: [
                Expanded(child: Text(app.en ? cities[i].$2 : cities[i].$1, style: ts(15, c: p.fg))),
                Text(app.num(cities[i].$3.toStringAsFixed(2)) + (app.D['comma'] as String) + app.num(cities[i].$4.toStringAsFixed(2)), textDirection: TextDirection.ltr, style: ts(13, c: p.dim)),
              ]),
            ),
          ),
      ]);
    });
  }
}

/// شريط التنبيه: الموقع افتراضي أو غير مفعّل
class LocBanner extends StatelessWidget {
  const LocBanner({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: Locator.state,
      builder: (c, st, _) {
        final s = app.S;
        String? mode;
        if (s.loc.source == 'default') {
          mode = 'default';
        } else if (s.loc.source == 'gps' && (st == 'denied' || st == 'off')) {
          mode = 'off';
        }
        if (mode == null) return const SizedBox.shrink();
        final rtl = !app.en;
        return Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFF6D6A3)),
            gradient: LinearGradient(colors: const [Color(0xEBFDE6BD), Color(0xEBFCEFD6)], begin: rtl ? Alignment.centerRight : Alignment.centerLeft, end: rtl ? Alignment.centerLeft : Alignment.centerRight),
          ),
          child: Row(children: [
            Expanded(child: Text(mode == 'default' ? app.L('bannerDefault') : app.L('bannerOff', [app.locLabel()]), style: ts(13.5, c: const Color(0xFF2A2116), h: 1.5))),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => Locator.useGPS(context),
              child: Text(app.L(mode == 'default' ? 'bannerDefaultBtn' : 'bannerOffBtn'), style: ts(13.5, w: FontWeight.w700, c: const Color(0xFFB8550A))),
            ),
          ]),
        );
      },
    );
  }
}
