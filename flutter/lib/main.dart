// فَلَق | FALAQ — التطبيق الأصلي (Flutter): نفس فكرة وتصميم نسخة الويب falaq.wamdarc.com
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core.dart';
import 'icons.dart';
import 'location.dart';
import 'remote.dart';
import 'screens/azkar.dart';
import 'screens/moon.dart';
import 'notify.dart';
import 'screens/moon_mini.dart';
import 'screens/prayer.dart';
import 'screens/qibla.dart';
import 'screens/settings.dart';
import 'theme.dart';
import 'wamd_stats.dart';

const demo = bool.fromEnvironment('DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.init();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // أزرار الجوال تحت (رجوع/الرئيسية/القائمة) مخفية، وشريط الساعة فوق ظاهر
  hideNavBar();
  // إذا سحب من تحت وطلعت الأزرار، نخفيها بعد ٣ ثواني
  SystemChrome.setSystemUIChangeCallback((_) async {
    if (DateTime.now().millisecondsSinceEpoch - _navHidAt < 1500) return;
    _navT?.cancel();
    _navT = Timer(const Duration(seconds: 3), hideNavBar);
  });
  if (!demo) WamdStats.start('falaq');
  // التنبيهات: تتجدول من جديد بعد أي تغيير في الإعدادات أو الموقع
  App.onSave = Notify.reschedule;
  if (!demo) await Notify.init();
  AzkarView.load();
  runApp(const FalaqApp());
}

class FalaqApp extends StatelessWidget {
  const FalaqApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (_, __) {
        ThemeData th(Brightness b) => ThemeData(
              brightness: b,
              fontFamily: plex,
              useMaterial3: true,
              colorScheme: ColorScheme.fromSeed(seedColor: arrow, brightness: b),
              scaffoldBackgroundColor: P(b == Brightness.dark).sand2,
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
            );
        final mode = app.S.theme == 'light' ? ThemeMode.light : app.S.theme == 'dark' ? ThemeMode.dark : ThemeMode.system;
        return MaterialApp(
          title: 'فلق | FALAQ',
          debugShowCheckedModeBanner: false,
          theme: th(Brightness.light),
          darkTheme: th(Brightness.dark),
          themeMode: mode,
          locale: Locale(app.en ? 'en' : 'ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
          builder: (c, child) {
            final mq = MediaQuery.of(c);
            // الخطوط بنفس مقاسات الويب (px = dp)، نتجاهل تكبير خط الجوال، ونصغّر شوي على الجوالات الضيقة جداً
            final sys = mq.textScaler.scale(1).clamp(.85, 1.0);
            final fit = mq.size.width < 360 ? .92 : 1.0;
            // التابلت: المحتوى في عمود بعرض مريح في النص (مثل نسخة الويب)
            const maxW = 600.0;
            final wide = mq.size.width > maxW + 40;
            Widget w = MediaQuery(data: mq.copyWith(textScaler: TextScaler.linear(sys * fit), size: wide ? Size(maxW, mq.size.height) : mq.size), child: child!);
            if (wide) {
              final p = P(Theme.of(c).brightness == Brightness.dark);
              w = DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.sky1, p.sky2, p.haze, p.sand, p.sand2], stops: const [0, .22, .44, .68, 1])),
                child: Center(child: SizedBox(width: maxW, child: ClipRect(child: w))),
              );
            }
            return w;
          },
          home: const Shell(),
        );
      },
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  static final tab = ValueNotifier<String>('prayer');
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  final _scroll = ScrollController();
  Timer? _tick;
  int _lastMinute = -1;
  static const _tabs = ['prayer', 'qibla', 'azkar', 'moon', 'settings'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Shell.tab.addListener(_onTab);
    // كل دقيقة يتحدّث الرأس والمواقيت، والعد التنازلي يحدّث نفسه كل ثانية داخل البطاقة
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final mi = DateTime.now().minute;
      if (mi != _lastMinute) {
        _lastMinute = mi;
        if (mounted) setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Locator.check(context);
      if (!mounted) return;
      _afterUpdateToast();
      if (!demo) {
        await Notify.askOnce(context);
        if (!mounted) return;
        Notify.reschedule();
        Notify.tapped.addListener(_onNotif);
        _onNotif();
      }
      if (!mounted) return;
      Remote.check(context);
      if (demo) _demoTour();
    });
  }

  /// فتح القسم المناسب لما يضغط على إشعار
  void _onNotif() {
    final t = Notify.tapped.value;
    if (t == null) return;
    Notify.tapped.value = null;
    if (t.startsWith('azkar:')) {
      AzkarView.cat.value = t.substring(6);
      Shell.tab.value = 'azkar';
    } else if (t == 'moon') {
      Shell.tab.value = 'moon';
    } else {
      Shell.tab.value = 'prayer';
    }
  }

  void _afterUpdateToast() {
    final prev = app.getStr('falaq-ver');
    if (prev != null && prev != appVersion) toast(context, app.L('updated', [app.num(appVersion)]));
    app.setStr('falaq-ver', appVersion);
  }

  /// جولة العرض: يتنقّل بين الشاشات ويكتب اسم كل لقطة في السجل
  Future<void> _demoTour() async {
    Future<void> shot(String n, [int wait = 1800]) async {
      await Future.delayed(Duration(milliseconds: wait));
      debugPrint('FALAQSHOT $n');
      await Future.delayed(const Duration(milliseconds: 3500));
    }

    for (final th in ['light', 'dark']) {
      app.S.theme = th;
      app.save();
      for (final t in _tabs) {
        Shell.tab.value = t;
        await shot('$t-$th');
        if (t == 'settings' || t == 'prayer' || t == 'moon') {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
          await shot('$t-$th-2');
        }
      }
    }
    Shell.tab.value = 'prayer';
    app.S.theme = 'light';
    app.save();
    await Future.delayed(const Duration(seconds: 1));
    if (mounted) PrayerView.openMonth(context);
    await shot('month');
    debugPrint('FALAQSHOT done');
  }

  void _onTab() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      hideNavBar();
      _lastMinute = -1;
      if (!demo) Notify.reschedule();
      Locator.check(context);
      setState(() {});
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    Shell.tab.removeListener(_onTab);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<bool> _confirmExit() async {
    final p = pal(context);
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: p.sheet,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(app.en ? 'Leave FALAQ?' : 'تطلع من فلق؟', textAlign: TextAlign.center, style: ts(19, w: FontWeight.w700, c: p.fg)),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(app.en ? 'Stay' : 'لا، أبقى', style: ts(15, c: p.dim))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(app.en ? 'Exit' : 'اطلع', style: ts(15, w: FontWeight.w700, c: arrow))),
        ],
      ),
    );
    return r == true;
  }

  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    final dark = p.dark;
    final t = Shell.tab.value;
    final mq = MediaQuery.of(context);
    final barBottom = mq.padding.bottom > 28 ? mq.padding.bottom - 14 : 14.0;
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    ));
    Widget view;
    switch (t) {
      case 'qibla':
        view = const QiblaView();
      case 'azkar':
        view = const AzkarView();
      case 'moon':
        view = const MoonView();
      case 'settings':
        view = const SettingsView();
      default:
        view = const PrayerView();
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        if (t != 'prayer') {
          Shell.tab.value = 'prayer';
          return;
        }
        if (await _confirmExit()) SystemNavigator.pop();
      },
      child: Directionality(
        textDirection: app.en ? TextDirection.ltr : TextDirection.rtl,
        child: Scaffold(
          extendBody: true,
          body: Stack(children: [
            const SkyBg(),
            Positioned.fill(
              child: SingleChildScrollView(
                controller: _scroll,
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, mq.padding.top + 10, 16, barBottom + 68 + 30),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _Header(tab: t),
                      const LocBanner(),
                      KeyedSubtree(key: ValueKey(t), child: view),
                    ]),
                  ),
                ),
              ),
            ),
            // أعلى الشاشة عند الساعة بلون السماء (لا يمر المحتوى تحت الساعة)
            Positioned(top: 0, left: 0, right: 0, height: mq.padding.top, child: Container(color: p.sky1)),
            Positioned(left: 0, right: 0, bottom: barBottom, child: Center(child: _TabBar(current: t))),
          ]),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String tab;
  const _Header({required this.tab});
  @override
  Widget build(BuildContext context) {
    final h = app.hijriOf(app.todayYMD());
    final title = app.L(const {'qibla': 'pQibla', 'azkar': 'pAzkar', 'moon': 'pMoon', 'settings': 'pSettings'}[tab] ?? 'tagline');
    const shadow = [Shadow(color: Color(0x2E283C5A), blurRadius: 8, offset: Offset(0, 1))];
    return Row(children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(app.L('brand'), style: ts(app.en ? 29 : 34, w: FontWeight.w700, c: Colors.white, h: 1.05).copyWith(shadows: shadow)),
          const SizedBox(width: 7),
          svgIcon(ic_sunr, size: 30, color: arrow),
        ]),
        const SizedBox(height: 2),
        Text(title, style: ts(12.5, w: FontWeight.w500, c: Colors.white.withValues(alpha: .94))),
      ]),
      const Spacer(),
      GestureDetector(
        onTap: () => Shell.tab.value = 'moon',
        child: Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(h == null ? '' : '${app.num(h.hDay)} ${app.hMonth(h.hMonth)}', style: ts(13.5, w: FontWeight.w700, c: Colors.white, h: 1.35)),
            Text(h == null ? '' : '${app.num(h.hYear)} ${app.D['ah']}'.trim(), style: ts(11.5, c: Colors.white.withValues(alpha: .88), h: 1.35)),
          ]),
          const SizedBox(width: 9),
          const MoonMini(size: 48),
        ]),
      ),
    ]);
  }
}

/// الشريط السفلي العائم — نفس مقاسات ومض آرك (ارتفاع 68، أزرار 54، حواف 26)
class _TabBar extends StatelessWidget {
  final String current;
  const _TabBar({required this.current});
  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    final w = MediaQuery.of(context).size.width - 28;
    const items = [('prayer', tab_prayer, 'tabPrayer'), ('qibla', tab_qibla, 'tabQibla'), ('azkar', tab_azkar, 'tabAzkar'), ('moon', tab_moon, 'tabMoon'), ('settings', tab_settings, 'tabSettings')];
    return Glass(
      radius: 26,
      padding: const EdgeInsets.all(6),
      color: p.tabBg,
      border: Border.all(color: p.dark ? const Color(0x17FFFFFF) : const Color(0x14141E32)),
      shadow: [BoxShadow(color: p.dark ? const Color(0x73000000) : p.gsh, blurRadius: 30, offset: const Offset(0, 10))],
      child: SizedBox(
        width: w > 452 ? 440 : w - 12,
        height: 54,
        child: Row(children: [
          for (final it in items)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  Shell.tab.value = it.$1;
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: it.$1 == current
                      ? BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [arrowHi, arrow]),
                          boxShadow: const [BoxShadow(color: Color(0x59F5841F), blurRadius: 14, offset: Offset(0, 6))],
                        )
                      : null,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    svgIcon(it.$2, size: 22, color: it.$1 == current ? Colors.white : (p.dark ? const Color(0xFF9AA3B5) : const Color(0xFF7A8291))),
                    const SizedBox(height: 3),
                    Text(app.L(it.$3),
                        maxLines: 1,
                        style: ts(11, w: it.$1 == current ? FontWeight.w700 : FontWeight.w500, c: it.$1 == current ? Colors.white : (p.dark ? const Color(0xFF9AA3B5) : const Color(0xFF7A8291)))),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/* أزرار النظام تحت (رجوع/الرئيسية/القائمة) مخفية، وشريط الساعة فوق ظاهر */
Timer? _navT;
int _navHidAt = 0;
void hideNavBar() {
  _navHidAt = DateTime.now().millisecondsSinceEpoch;
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.top]);
}
