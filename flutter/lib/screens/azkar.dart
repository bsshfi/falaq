// الأذكار — نفس renderAzkar في الويب: الصباح والمساء والنوم، عدّاد لكل ذكر، وحجم الخط، والتقدم يُحفظ لليوم
import 'dart:convert';
import 'dart:math' as m;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core.dart';
import '../theme.dart';

const naskh = 'Amiri';

class AzkarView extends StatefulWidget {
  const AzkarView({super.key});

  /// القسم المفتوح (يتغير من إشعار أذكار الصباح/المساء)
  static final cat = ValueNotifier<String?>(null);
  static Map<String, List<Map<String, dynamic>>>? data;
  static Future<void> load() async {
    if (data != null) return;
    final j = jsonDecode(await rootBundle.loadString('assets/data/azkar.json')) as Map<String, dynamic>;
    data = j.map((k, v) => MapEntry(k, List<Map<String, dynamic>>.from((v as List).map((e) => Map<String, dynamic>.from(e as Map)))));
  }

  @override
  State<AzkarView> createState() => _AzkarViewState();
}

class _AzkarViewState extends State<AzkarView> {
  Map<String, dynamic> zs = {};
  final _keys = <int, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    try {
      zs = Map<String, dynamic>.from(jsonDecode(app.getStr('falaq-zk') ?? '{}') as Map);
    } catch (_) {}
    AzkarView.load().then((_) {
      if (mounted) setState(() {});
    });
    AzkarView.cat.addListener(_re);
  }

  @override
  void dispose() {
    AzkarView.cat.removeListener(_re);
    super.dispose();
  }

  void _re() {
    if (mounted) setState(() {});
  }

  String get _dayKey {
    final t = app.todayYMD();
    return '${t.y}-${t.m}-${t.d}';
  }

  void _save() => app.setStr('falaq-zk', jsonEncode(zs));

  List<int> _remain(String cat) {
    final list = AzkarView.data![cat]!;
    if (zs['day'] != _dayKey) zs = {'day': _dayKey};
    final r = zs[cat];
    if (r is! List || r.length != list.length) zs[cat] = list.map((x) => x['c'] as int).toList();
    zs[cat] = List<int>.from(zs[cat] as List);
    return zs[cat] as List<int>;
  }

  String _default() {
    final now = DateTime.now(), T = app.timesFor(app.todayYMD());
    final f = T['fajr'], a = T['asr'], i = T['isha'];
    if (f != null && a != null && !now.isBefore(f) && now.isBefore(a)) return 'morning';
    if (a != null && i != null && !now.isBefore(a) && now.isBefore(i.add(const Duration(hours: 2)))) return 'evening';
    return 'sleep';
  }

  String _catName(String c) => app.L(c == 'morning' ? 'zkMorning' : c == 'evening' ? 'zkEvening' : 'zkSleep');

  void _tap(String cat, int i) {
    final rem = _remain(cat);
    if (rem[i] == 0) return;
    rem[i]--;
    _save();
    HapticFeedback.selectionClick();
    if (rem[i] == 0) {
      HapticFeedback.mediumImpact();
      var j = -1;
      for (var k = i + 1; k < rem.length; k++) {
        if (rem[k] > 0) {
          j = k;
          break;
        }
      }
      if (j < 0) j = rem.indexWhere((n) => n > 0);
      Future.delayed(const Duration(milliseconds: 220), () {
        final ctx = j >= 0 ? _keys[j]?.currentContext : _keys[0]?.currentContext;
        if (ctx != null && ctx.mounted) Scrollable.ensureVisible(ctx, alignment: j >= 0 ? .5 : 0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      });
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    if (AzkarView.data == null) return const SizedBox(height: 300);
    final cat = AzkarView.cat.value ??= _default();
    final list = AzkarView.data![cat]!, rem = _remain(cat);
    final done = rem.where((n) => n == 0).length, total = rem.length;
    final size = app.S.zkSize.toDouble();

    Widget sizeBtn(String t, double fs, VoidCallback on, {bool first = false}) => GestureDetector(
          onTap: on,
          child: Container(
            width: 42,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(border: first ? null : BorderDirectional(start: BorderSide(color: p.sep))),
            child: Text(t, style: TextStyle(fontFamily: naskh, fontSize: fs, color: p.dim)),
          ),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
          child: Seg(
            expand: true,
            fontSize: 15,
            items: [('morning', app.L('zkMorning')), ('evening', app.L('zkEvening')), ('sleep', app.L('zkSleep'))],
            value: cat,
            onChanged: (v) {
              AzkarView.cat.value = v;
              final c = _keys[0]?.currentContext;
              if (c != null) Scrollable.ensureVisible(c, alignment: 0);
            },
          ),
        ),
        const SizedBox(width: 8),
        Container(
          decoration: BoxDecoration(color: p.panel2, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            sizeBtn('ع', 15, () {
              app.S.zkSize = m.max(16, app.S.zkSize - 2);
              app.save();
            }, first: true),
            sizeBtn('ع', 21, () {
              app.S.zkSize = m.min(34, app.S.zkSize + 2);
              app.save();
            }),
          ]),
        ),
      ]),
      // التقدم
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            height: 6,
            margin: const EdgeInsets.only(top: 8, bottom: 4),
            decoration: BoxDecoration(color: p.sep, borderRadius: BorderRadius.circular(6)),
            child: FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: total == 0 ? 0 : done / total,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  gradient: const LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [arrow2, Color(0xFFFEAE47)]),
                ),
              ),
            ),
          ),
          Row(children: [
            Expanded(child: Text(app.L('zkProgress', [app.num(done), app.num(total)]), style: ts(12, c: p.dim))),
            GestureDetector(
              onTap: () {
                zs[cat] = list.map((x) => x['c'] as int).toList();
                _save();
                setState(() {});
                final c = _keys[0]?.currentContext;
                if (c != null) Scrollable.ensureVisible(c, alignment: 0);
              },
              child: Text(app.L('zkReset'), style: ts(12.5, w: FontWeight.w600, c: p.accent)),
            ),
          ]),
        ]),
      ),
      if (done == total)
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          decoration: BoxDecoration(color: p.panel, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(22)),
          child: Text(app.L('zkDone', [_catName(cat)]), textAlign: TextAlign.center, style: TextStyle(fontFamily: naskh, fontSize: 20, color: p.accent)),
        ),
      const SizedBox(height: 8),
      for (var i = 0; i < list.length; i++) ...[
        if (i > 0) const SizedBox(height: 12),
        _card(p, cat, i, list[i], rem[i], size),
      ],
      Padding(padding: const EdgeInsets.only(top: 16), child: Text(app.L('zkSource'), style: ts(13, c: p.dim, h: 1.7))),
    ]);
  }

  Widget _card(P p, String cat, int i, Map<String, dynamic> x, int r, double size) {
    final c = x['c'] as int, isDone = r == 0;
    final key = _keys.putIfAbsent(i, () => GlobalKey());
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: () => _tap(cat, i),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: isDone ? .45 : 1,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Glass(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            shadow: [BoxShadow(color: p.gsh, blurRadius: 22, offset: const Offset(0, 8))],
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (x['r'] != null)
                Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(x['r'] as String, style: ts(12.5, w: FontWeight.w600, c: p.accent))),
              Text(x['t'] as String,
                  textAlign: TextAlign.right,
                  maxLines: isDone ? 2 : null,
                  overflow: isDone ? TextOverflow.ellipsis : null,
                  style: TextStyle(fontFamily: naskh, fontSize: size, height: 2.05, color: p.fg)),
              if (x['f'] != null && !isDone)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: p.sep))),
                  child: Text(x['f'] as String, textAlign: TextAlign.right, style: ts(13, c: p.dim, h: 1.75)),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(children: [
                  Expanded(child: Text(app.num(app.L('zkTimes', [c])), style: ts(12.5, c: p.dim))),
                  SizedBox(
                    width: 54,
                    height: 54,
                    child: Stack(alignment: Alignment.center, children: [
                      Container(decoration: BoxDecoration(shape: BoxShape.circle, color: isDone ? arrow : p.panel2)),
                      CustomPaint(size: const Size(54, 54), painter: _Ring(r == 0 ? 1 : (c - r) / c, p.line2)),
                      Text(isDone ? '✓' : app.num(r),
                          textDirection: TextDirection.ltr, style: ts(19, w: FontWeight.w700, c: isDone ? Colors.white : p.fg, num: true)),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  final double frac;
  final Color base;
  _Ring(this.frac, this.base);
  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 54;
    final rect = Rect.fromCircle(center: Offset(s.width / 2, s.height / 2), radius: 24 * k);
    c.drawCircle(rect.center, 24 * k, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * k
      ..color = base);
    if (frac > 0) {
      c.drawArc(
          rect,
          -m.pi / 2,
          2 * m.pi * frac,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 * k
            ..strokeCap = StrokeCap.round
            ..color = arrow);
    }
  }

  @override
  bool shouldRepaint(covariant _Ring o) => o.frac != frac || o.base != base;
}
