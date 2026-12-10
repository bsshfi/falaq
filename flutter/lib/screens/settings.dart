// شاشة الإعدادات — نفس ترتيب الويب: العرض، الموقع، الحساب، تعديل المواقيت، البوصلة، فلق، التطبيق
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../astro.dart' as A;
import '../core.dart';
import '../notify.dart';
import '../icons.dart';
import '../location.dart';
import '../remote.dart';
import '../theme.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  /// تقييم فلق في Google Play (تطبيق المتجر، وإذا ما وُجد صفحة المتجر في المتصفح)
  static Future<void> rate() async {
    const id = 'com.wamdarc.falaq';
    try {
      if (await launchUrl(Uri.parse('market://details?id=$id'), mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    await launchUrl(Uri.parse('https://play.google.com/store/apps/details?id=$id'), mode: LaunchMode.externalApplication);
  }

  static Future<void> share(BuildContext context) => SharePlus.instance.share(ShareParams(text: app.L('shareText')));

  static void about(BuildContext context) {
    openSheet(context, (c) {
      final p = pal(c);
      final feats = (app.raw('aboutF') as List).map((e) => List<String>.from(e as List)).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x403C3C50), blurRadius: 24, offset: Offset(0, 10))]),
            child: ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.asset('assets/brand/icon.png', width: 84, height: 84)),
          ),
        ),
        const SizedBox(height: 12),
        Text('فلق | FALAQ', textAlign: TextAlign.center, style: ts(21, w: FontWeight.w700, c: p.fg)),
        Text('v${app.num(appVersion)}', textAlign: TextAlign.center, style: ts(13, c: p.faint)),
        const SizedBox(height: 6),
        Text(app.L('aboutTag'), textAlign: TextAlign.center, style: ts(15, w: FontWeight.w700, c: p.accent)),
        const SizedBox(height: 6),
        for (final k in ['aboutP1', 'aboutP2']) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(app.L(k), style: ts(14.5, c: p.fg, h: 1.85))),
        Container(
          margin: const EdgeInsets.only(top: 6, bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(color: p.night3, borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            for (var i = 0; i < feats.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(border: i == feats.length - 1 ? null : Border(bottom: BorderSide(color: p.sep))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(feats[i][0], style: const TextStyle(fontSize: 20, height: 1.3)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(feats[i][1], style: ts(14.5, w: FontWeight.w700, c: p.fg)),
                      Text(feats[i][2], style: ts(13, c: p.dim, h: 1.6)),
                    ]),
                  ),
                ]),
              ),
          ]),
        ),
        Padding(padding: const EdgeInsets.only(top: 16), child: Text(app.L('aboutBy'), textAlign: TextAlign.center, style: ts(13, c: p.dim))),
        const WamdFooter(top: 8),
        LinkBtn(app.L('shareApp'), primary: true, onTap: () => share(context)),
        LinkBtn(app.L('close'), inSheet: true, onTap: () => Navigator.pop(c)),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    final s = app.S;
    void set(void Function() f) {
      f();
      app.save();
    }

    final dv = app.decl;
    final chev = Icon(app.en ? Icons.chevron_right_rounded : Icons.chevron_left_rounded, size: 20, color: p.dim);
    Widget stepper(int v, void Function(int d) on, {String unit = ''}) => Row(mainAxisSize: MainAxisSize.min, children: [
          _round(p, '+', () => on(1)),
          SizedBox(
              width: 50,
              child: Text('${v > 0 ? '+' : ''}${app.num(v)}$unit', textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: ts(14, c: p.dim, num: true))),
          _round(p, '−', () => on(-1)),
        ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Group(app.L('gDisplay'), [
        _Row(label: app.L('language'), trail: Seg(items: const [('ar', 'العربية'), ('en', 'English')], value: s.lang, onChanged: (v) => app.setLang(v))),
        _Row(
            label: app.L('theme'),
            trail: Seg(items: [('auto', app.L('tAuto')), ('light', app.L('tLight')), ('dark', app.L('tDark'))], value: s.theme, onChanged: (v) => set(() => s.theme = v))),
        _Row(label: app.L('timeFmt'), trail: Seg(items: [('0', app.L('h12')), ('1', app.L('h24'))], value: s.h24 ? '1' : '0', onChanged: (v) => set(() => s.h24 = v == '1'))),
        _Row(label: app.L('digits'), trail: Seg(items: const [('latn', '123'), ('arab', '١٢٣')], value: s.digits, onChanged: (v) => set(() => s.digits = v))),
      ]),
      const NotifySettings(),
      _Group(app.L('gLocation'), [
        _Row(label: app.L('updateGps'), trail: Text(s.loc.source == 'default' ? app.L('defaultLoc') : app.locLabel(), style: ts(14, c: p.dim)), onTap: () => Locator.useGPS(context)),
        _Row(label: app.L('chooseCity'), trail: chev, onTap: () => Locator.openLocation(context)),
      ]),
      _Group(app.L('gCalc'), [
        _Row(
          label: app.L('method'),
          trail: Expanded(
            flex: 7,
            child: GestureDetector(
              onTap: () => _pickMethod(context),
              child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                Flexible(child: Text(app.m('methods', s.method), textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(14.5, c: p.dim))),
                const SizedBox(width: 4),
                Icon(Icons.unfold_more_rounded, size: 18, color: p.dim),
              ]),
            ),
          ),
        ),
        _Row(label: app.L('asrTime'), trail: Seg(items: [('1', app.L('asrStd')), ('2', app.L('asrHanafi'))], value: '${s.asr}', onChanged: (v) => set(() => s.asr = int.parse(v)))),
      ]),
      _Group(app.L('gAdjust'), [
        for (final k in A.prayerKeys)
          _Row(label: app.prayer(k), trail: stepper(s.adjust[k] ?? 0, (d) => set(() => s.adjust[k] = ((s.adjust[k] ?? 0) + d).clamp(-30, 30).toInt()))),
      ]),
      _Group(app.L('gCompass'), [
        _Row(
          label: app.L('northLbl'),
          sub: app.L('northHint'),
          trail: Text('${dv >= 0 ? '+' : '−'}${app.num(dv.abs().toStringAsFixed(1))}°', textDirection: TextDirection.ltr, style: ts(14, c: p.dim)),
        ),
        _Row(label: app.L('compassCorr'), trail: stepper(s.compassOffset, (d) => set(() => s.compassOffset = App.norm180((s.compassOffset + d).toDouble()).round()), unit: '°')),
      ]),
      _Group(app.L('gAbout'), [
        _Row(icon: setAbout, label: app.L('aboutApp'), trail: chev, onTap: () => about(context)),
        _Row(icon: setShare, label: app.L('shareApp'), trail: chev, onTap: () => share(context)),
        _Row(icon: setRate, label: app.L('rateApp'), trail: chev, onTap: rate),
        _Row(
            icon: setContact,
            label: app.L('contactUs'),
            trail: chev,
            onTap: () => launchUrl(Uri(scheme: 'mailto', path: appMail, query: 'subject=${Uri.encodeComponent('${app.L('mailSubject')} v$appVersion')}'))),
        _Row(icon: setPrivacy, label: app.L('privacy'), trail: chev, onTap: () => launchUrl(Uri.parse('${appUrl}privacy.html${app.en ? '#en' : ''}'), mode: LaunchMode.inAppBrowserView)),
      ]),
      _Group(app.L('gApp'), [
        _Row(
          icon: setUpdate,
          label: app.L('checkUpdate'),
          trail: Row(mainAxisSize: MainAxisSize.min, children: [Text(app.num(appVersion), textDirection: TextDirection.ltr, style: ts(14, c: p.dim)), chev]),
          onTap: () => Remote.check(context, manual: true),
        ),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 8),
        child: Column(children: [
          Text(app.L('aboutVer', [app.num(appVersion)]), style: ts(16, w: FontWeight.w700, c: p.fg)),
          const WamdFooter(top: 14),
        ]),
      ),
    ]);
  }

  static Widget _round(P p, String t, VoidCallback on) => GestureDetector(
        onTap: on,
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: p.panel2, border: Border.all(color: p.line)),
          child: Text(t, style: ts(18, c: p.fg, h: 1)),
        ),
      );

  static void _pickMethod(BuildContext context) {
    openSheet(context, (c) {
      final p = pal(c);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        sheetTitle(c, app.L('method')),
        for (final k in A.methods.keys)
          InkWell(
            onTap: () {
              app.S.method = k;
              app.save();
              Navigator.pop(c);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.sep))),
              child: Row(children: [
                Expanded(child: Text(app.m('methods', k), style: ts(15, w: k == app.S.method ? FontWeight.w700 : FontWeight.w400, c: k == app.S.method ? arrow : p.fg))),
                if (k == app.S.method) const Icon(Icons.check_rounded, color: arrow, size: 20),
              ]),
            ),
          ),
      ]);
    });
  }
}

class _Group extends StatelessWidget {
  final String title;
  final List<Widget> rows;
  const _Group(this.title, this.rows);
  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 7), child: Text(title, style: ts(13, w: FontWeight.w600, c: p.dim))),
        Glass(
          radius: 22,
          padding: EdgeInsets.zero,
          shadow: [BoxShadow(color: p.gsh, blurRadius: 22, offset: const Offset(0, 8))],
          child: Column(children: [
            for (var i = 0; i < rows.length; i++)
              Container(decoration: BoxDecoration(border: i == rows.length - 1 ? null : Border(bottom: BorderSide(color: p.sep))), child: rows[i]),
          ]),
        ),
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String? sub;
  final Widget? trail;
  final VoidCallback? onTap;
  final (int, int, String)? icon;
  const _Row({required this.label, this.sub, this.trail, this.onTap, this.icon});
  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: [
            if (icon != null)
              Container(
                width: 30,
                height: 30,
                margin: const EdgeInsetsDirectional.only(end: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(icon!.$1), Color(icon!.$2)])),
                child: svgIcon(icon!.$3, size: 17, color: Colors.white),
              ),
            Expanded(
              flex: 5,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: ts(15, c: p.fg)),
                if (sub != null) Padding(padding: const EdgeInsets.only(top: 1), child: Text(sub!, style: ts(12.5, c: p.dim, h: 1.5))),
              ]),
            ),
            const SizedBox(width: 12),
            if (trail != null) trail!,
          ]),
        ),
      ),
    );
  }
}

/// الفوتر: شعار ومض آرك 132px + WAMDARC.COM
class WamdFooter extends StatelessWidget {
  final double top;
  const WamdFooter({super.key, this.top = 14});
  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: GestureDetector(
        onTap: () => launchUrl(Uri.parse('https://wamdarc.com'), mode: LaunchMode.externalApplication),
        child: Column(children: [
          Image.asset(p.dark ? 'assets/brand/wamdarc-dark.png' : 'assets/brand/wamdarc-light.png', width: 132),
          const SizedBox(height: 3),
          Opacity(opacity: .8, child: Text('WAMDARC.COM', textDirection: TextDirection.ltr, style: ts(9.5, c: p.faint).copyWith(letterSpacing: 2.5))),
        ]),
      ),
    );
  }
}

/// مفتاح تشغيل/إيقاف بشكل الويب (.switch)
class WSwitch extends StatelessWidget {
  final bool on;
  final ValueChanged<bool>? onChanged;
  const WSwitch(this.on, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    return GestureDetector(
      onTap: onChanged == null ? null : () => onChanged!(!on),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 50,
        height: 30,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: on ? arrow : p.line2, borderRadius: BorderRadius.circular(30)),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 200),
          alignment: on ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          child: Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x4D000000), blurRadius: 3, offset: Offset(0, 1))]),
          ),
        ),
      ),
    );
  }
}

/// الإشعارات — نفس أقسام الويب (الإشعارات، الأذان، قبل الأذان، تذكيرات)، لكنها تُجدول على الجوال نفسه
class NotifySettings extends StatefulWidget {
  const NotifySettings({super.key});
  @override
  State<NotifySettings> createState() => _NotifySettingsState();
}

class _NotifySettingsState extends State<NotifySettings> with WidgetsBindingObserver {
  bool? _allowed;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final a = await Notify.allowed();
    if (mounted) setState(() => _allowed = a);
  }

  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    final n = app.S.notify;
    final pr = n['prayers'] as Map, r = n['rem'] as Map;
    final on = n['on'] == true && _allowed == true;
    final blocked = n['on'] == true && _allowed == false;
    void set(void Function() f) {
      f();
      app.save();
      Notify.reschedule();
    }

    Future<void> toggle(bool v) async {
      if (!v) {
        set(() => n['on'] = false);
        await Notify.cancelAll();
        return;
      }
      setState(() => _busy = true);
      final ok = await Notify.ask();
      _allowed = ok;
      _busy = false;
      if (ok) {
        set(() => n['on'] = true);
        await Notify.test();
      } else {
        set(() => n['on'] = true); // يظهر تنبيه «مرفوضة» مع الطريقة
      }
      if (mounted) setState(() {});
    }

    final note = _busy
        ? app.L('ntfWorking')
        : blocked
            ? app.L('ntfBlocked')
            : on
                ? (app.en
                    ? 'Notifications use your phone\'s default sound. They are scheduled on your phone itself, and your location is never sent anywhere.'
                    : 'الإشعارات بنغمة جوالك الافتراضية، وتُجدول على جوالك نفسه بدون إرسال موقعك لأي مكان.')
                : app.L('ntfOffNote');

    Widget sw(String label, bool v, ValueChanged<bool> f, {String? sub}) => _Row(label: label, sub: sub, trail: WSwitch(v, f), onTap: () => f(!v));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Group(app.L('gNotify'), [sw(app.L('ntfOn'), on, _busy ? (_) {} : toggle)]),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: GestureDetector(
          onTap: blocked ? () => Notify.ask().then((_) => _check()) : null,
          child: Text(note, style: ts(12.5, c: blocked ? p.accent : p.dim, h: 1.6)),
        ),
      ),
      if (on) ...[
        _Group(app.L('gAdhan'), [
          for (final k in const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) sw(app.prayer(k), pr[k] == true, (v) => set(() => pr[k] = v)),
          sw(app.prayer('sunrise'), pr['sunrise'] == true, (v) => set(() => pr['sunrise'] = v), sub: app.L('sunriseSub')),
        ]),
        _Group(app.L('gPre'), [
          _Row(
            label: app.L('preLbl'),
            trail: Seg(
              items: [('0', app.L('off')), ('5', app.num(5)), ('10', app.num(10)), ('15', app.num(15))],
              value: '${r['pre'] ?? 0}',
              onChanged: (v) => set(() => r['pre'] = int.parse(v)),
            ),
          ),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: Text(app.L('preNote'), style: ts(12.5, c: p.dim, h: 1.6))),
        _Group(app.L('gRem'), [
          sw(app.L('remAzkarM'), r['azkarM'] == true, (v) => set(() => r['azkarM'] = v), sub: app.L('remAzkarMSub')),
          sw(app.L('remAzkarE'), r['azkarE'] == true, (v) => set(() => r['azkarE'] = v), sub: app.L('remAzkarESub')),
          sw(app.L('remKahf'), r['kahf'] == true, (v) => set(() => r['kahf'] = v), sub: app.L('remKahfSub')),
          sw(app.L('remWhite'), r['white'] == true, (v) => set(() => r['white'] = v), sub: app.L('remWhiteSub')),
        ]),
      ],
    ]);
  }
}
