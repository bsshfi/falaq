// شاشة الصلاة — البطاقة الكبيرة، شريط اليوم، المواقيت، جدول الشهر (نفس renderPrayer في الويب)
import 'dart:async';

import 'package:flutter/material.dart';

import '../astro.dart' as A;
import '../core.dart';
import '../icons.dart';
import '../location.dart';
import '../theme.dart';

const picon = {'fajr': ic_fajr, 'sunrise': ic_sunrise, 'dhuhr': ic_dhuhr, 'asr': ic_asr, 'maghrib': ic_maghrib, 'isha': ic_isha};

class PrayerView extends StatefulWidget {
  const PrayerView({super.key});
  static final dayOffset = ValueNotifier<int>(0);

  static void openMonth(BuildContext context) {
    final base = App.ymdAdd(app.todayYMD(), dayOffset.value);
    final days = DateTime.utc(base.y, base.m + 1, 0).day;
    final today = app.todayYMD();
    openSheet(context, (c) {
      final p = pal(c);
      final head = [...List<String>.from(app.raw('monthHead') as List), for (final k in A.prayerKeys) app.prayer(k)];
      TableRow row(int d) {
        final ymd = (y: base.y, m: base.m, d: d), t = app.timesFor(ymd), h = app.hijriOf(ymd);
        final isT = ymd.y == today.y && ymd.m == today.m && d == today.d;
        Widget cell(String s, {bool first = false}) => Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 1),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: isT ? Colors.transparent : p.sep))),
              child: Text(s,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  textDirection: first ? null : TextDirection.ltr,
                  style: ts(12.5, w: isT ? FontWeight.w700 : FontWeight.w400, c: isT ? Colors.white : (first ? p.dim : p.fg), num: true)),
            );
        return TableRow(
          decoration: isT ? BoxDecoration(color: arrow, borderRadius: BorderRadius.circular(10)) : null,
          children: [
            cell('${app.m('wdShort', app.wdKey(ymd))} ${app.num(d)}', first: true),
            cell(h == null ? '' : app.num(h.hDay)),
            for (final k in A.prayerKeys) cell(app.fmtTime(t[k], short: true)),
          ],
        );
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        sheetTitle(c, '${app.list('gMonths')[base.m - 1]} ${app.num(base.y)}', '${app.locLabel()} — ${app.m('methods', app.S.method)}'),
        Table(
          columnWidths: const {0: FlexColumnWidth(1.45)},
          children: [
            TableRow(children: [for (final x in head) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(x, textAlign: TextAlign.center, maxLines: 1, style: ts(12, w: FontWeight.w600, c: p.dim)))]),
            for (var d = 1; d <= days; d++) row(d),
          ],
        ),
      ]);
    });
  }

  @override
  State<PrayerView> createState() => _PrayerViewState();
}

class _PrayerViewState extends State<PrayerView> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: PrayerView.dayOffset,
      builder: (c, off, _) {
        final p = pal(c);
        final now = DateTime.now().toUtc();
        final ymd = App.ymdAdd(app.todayYMD(), off);
        final t = app.timesFor(ymd), tn = app.timesFor(App.ymdAdd(ymd, 1));
        final isToday = off == 0;
        final nxt = app.nextEvent(now), cur = isToday ? app.curElapsed(now) : null;

        // منتصف الليل والثلث الأخير وطول النهار
        final mg = t['maghrib'], sr = t['sunrise'], fj = tn['fajr'];
        Widget mini(String ic, String lbl, String v, [String? small]) => Expanded(
              child: Glass(
                radius: 20,
                padding: const EdgeInsets.fromLTRB(6, 10, 6, 9),
                shadow: [BoxShadow(color: p.gsh, blurRadius: 20, offset: const Offset(0, 8))],
                child: Column(children: [
                  svgIcon(ic, size: 20, color: p.dim),
                  const SizedBox(height: 2),
                  Text(lbl, textAlign: TextAlign.center, style: ts(11.5, c: p.dim, h: 1.3)),
                  Text.rich(
                      TextSpan(children: [
                        TextSpan(text: v, style: ts(16, w: FontWeight.w700, c: p.fg, num: true)),
                        if (small != null && small.isNotEmpty) TextSpan(text: ' $small', style: ts(11, w: FontWeight.w600, c: p.fg)),
                      ]),
                      textDirection: TextDirection.ltr),
                ]),
              ),
            );
        List<Widget> minis = [];
        if (mg != null && sr != null && fj != null) {
          final night = fj.difference(mg).inMilliseconds, day = mg.difference(sr).inMinutes;
          final mid = mg.add(Duration(milliseconds: night ~/ 2)), third = mg.add(Duration(milliseconds: night * 2 ~/ 3));
          minis = [
            mini(ic_mid, app.L('midnight'), app.fmtTime(mid, short: true), app.ampm(mid)),
            const SizedBox(width: 8),
            mini(ic_third, app.L('lastThirdS'), app.fmtTime(third, short: true), app.ampm(third)),
            const SizedBox(width: 8),
            mini(ic_daylen, app.L('dayLen'), app.num('${day ~/ 60}:${App.pad(day % 60)}'), app.L('hrs')),
          ];
        }

        Widget pt(String k) {
          final v = t[k];
          var cls = '';
          if (isToday) {
            if (nxt != null && nxt.key == k && nxt.ymd.d == ymd.d) {
              cls = 'next';
            } else if (cur != null && cur.key == k && cur.ymd.d == ymd.d) {
              cls = 'cur';
            } else if (v != null && v.isBefore(now)) {
              cls = 'past';
            }
          }
          final isN = cls == 'next', isC = cls == 'cur';
          final fg = isN ? Colors.white : (isC ? p.good : p.dim);
          return Expanded(
            child: Opacity(
              opacity: cls == 'past' ? .55 : 1,
              child: Glass(
                radius: 20,
                padding: const EdgeInsets.fromLTRB(4, 11, 4, 10),
                gradient: isN ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [arrowHi, arrow]) : null,
                border: isN ? Border.all(color: Colors.transparent) : (isC ? Border.all(color: p.good, width: 2) : null),
                shadow: isN ? const [BoxShadow(color: Color(0x59F5841F), blurRadius: 22, offset: Offset(0, 10))] : [BoxShadow(color: p.gsh, blurRadius: 20, offset: const Offset(0, 8))],
                child: Column(children: [
                  svgIcon(picon[k]!, size: 26, color: fg),
                  const SizedBox(height: 3),
                  Text(app.pName(k, ymd), style: ts(13, w: FontWeight.w600, c: fg)),
                  Text.rich(
                      TextSpan(children: [
                        TextSpan(text: app.fmtTime(v, short: true), style: ts(20, w: FontWeight.w700, c: isN ? Colors.white : p.fg, num: true)),
                        if (app.ampm(v).isNotEmpty) TextSpan(text: ' ${app.ampm(v)}', style: ts(11, w: FontWeight.w600, c: isN ? Colors.white : p.dim)),
                      ]),
                      maxLines: 1,
                      textDirection: TextDirection.ltr),
                ]),
              ),
            ),
          );
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 14),
          _Chips(ymd: ymd, isToday: isToday),
          const SizedBox(height: 14),
          GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < 250) return;
              PrayerView.dayOffset.value += (v > 0) == !app.en ? 1 : -1;
            },
            child: _Hero(ymd: ymd, times: t, off: off),
          ),
          const SizedBox(height: 10),
          Row(children: minis),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Row(children: [
              Expanded(child: Text(isToday ? app.L('todayTimes') : app.L('dayTimes', [app.wdOf(ymd)]), style: ts(16, w: FontWeight.w700, c: p.fg))),
              GestureDetector(
                onTap: () => PrayerView.openMonth(context),
                child: Row(children: [
                  Text(app.L('monthly'), style: ts(13, w: FontWeight.w600, c: p.accent)),
                  Icon(app.en ? Icons.chevron_right : Icons.chevron_left, size: 18, color: p.accent),
                ]),
              ),
            ]),
          ),
          Row(children: [pt('fajr'), const SizedBox(width: 8), pt('sunrise'), const SizedBox(width: 8), pt('dhuhr')]),
          const SizedBox(height: 8),
          Row(children: [pt('asr'), const SizedBox(width: 8), pt('maghrib'), const SizedBox(width: 8), pt('isha')]),
        ]);
      },
    );
  }
}

/// شريحة الموقع + شريحة التاريخ
class _Chips extends StatelessWidget {
  final ({int y, int m, int d}) ymd;
  final bool isToday;
  const _Chips({required this.ymd, required this.isToday});
  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    final hj = app.hijriOf(ymd);
    final chipColor = p.dark ? p.panel : const Color(0x52FFFFFF);
    final chipLine = p.dark ? p.line : const Color(0x99FFFFFF);
    final ink = p.dark ? p.fg : const Color(0xFF1D2433);
    Widget navBtn(bool next) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => PrayerView.dayOffset.value += next ? 1 : -1,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon((next != app.en) ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, size: 22, color: ink),
          ),
        );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .36),
          child: GestureDetector(
            onTap: () => Locator.openLocation(context),
            child: Glass(
              radius: 999,
              color: chipColor,
              border: Border.all(color: chipLine),
              shadow: const [],
              padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 12, 6),
              child: Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [arrowHi, arrow]),
                      boxShadow: [BoxShadow(color: Color(0x59F5841F), blurRadius: 10, offset: Offset(0, 4))]),
                  child: svgIcon(ic_pin, size: 14, color: Colors.white),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(app.S.loc.source == 'default' ? app.cityName(0) : app.locLabel(), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w700, c: ink, h: 1.25)),
                    Text(app.L('yourLoc'), maxLines: 1, style: ts(11, w: FontWeight.w500, c: ink.withValues(alpha: .7), h: 1.25)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Glass(
            radius: 999,
            color: chipColor,
            border: Border.all(color: chipLine),
            shadow: const [],
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(children: [
              navBtn(false),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('${app.wdOf(ymd)}${app.en ? ', ' : ' '}${app.dm(ymd.d, ymd.m, ymd.y)}', style: ts(13, w: FontWeight.w700, c: ink, h: 1.3)),
                  ),
                  if (hj != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('${app.num(hj.hDay)} ${app.hMonth(hj.hMonth)} (${app.num(hj.hMonth)}) ${app.num(hj.hYear)}${app.en ? '' : ' '}${app.D['ah']}',
                          style: ts(12, w: FontWeight.w500, c: ink.withValues(alpha: .85), h: 1.3)),
                    ),
                ]),
              ),
              if (!isToday)
                GestureDetector(
                  onTap: () => PrayerView.dayOffset.value = 0,
                  child: Container(
                    height: 26,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: arrow, borderRadius: BorderRadius.circular(999)),
                    child: Text(app.L('today'), style: ts(12, w: FontWeight.w700, c: Colors.white)),
                  ),
                ),
              navBtn(true),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// البطاقة الكبيرة: الصلاة القادمة والعد التنازلي (أو اليوم المختار)
class _Hero extends StatefulWidget {
  final ({int y, int m, int d}) ymd;
  final A.Times times;
  final int off;
  const _Hero({required this.ymd, required this.times, required this.off});
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    final now = DateTime.now().toUtc();
    String icon, lbl, name, cd = '', cdLbl = '', cdTop = '';
    TextSpan at;
    Widget? nextLine;
    var el = false;
    if (widget.off != 0) {
      icon = ic_cal;
      lbl = app.hijriStr(app.hijriOf(widget.ymd));
      name = app.wdOf(widget.ymd);
      at = TextSpan(text: app.dm(widget.ymd.d, widget.ymd.m, widget.ymd.y));
      final dur = app.durTxt(widget.off.abs() * A.dayMs);
      cdLbl = widget.off > 0 ? app.L('inTime', [dur]) : app.L('agoTime', [dur]);
    } else {
      final n = app.nextEvent(now), e = app.curElapsed(now);
      if (n == null) return const SizedBox.shrink();
      final tm = app.fmtTime(n.time) + (n.ymd.d != app.todayYMD().d ? app.L('tomorrow') : '');
      TextSpan adhan(String t) {
        final s = app.L('adhanAt', [t]).replaceAll('</b>', '');
        final i = s.indexOf('<b>');
        return TextSpan(children: [TextSpan(text: s.substring(0, i)), TextSpan(text: s.substring(i + 3), style: ts(13.5, w: FontWeight.w700, c: p.accent))]);
      }

      if (e != null) {
        el = true;
        final nm = app.pName(e.key, e.ymd), s = e.ms ~/ 1000;
        icon = picon[e.key]!;
        lbl = app.L('curPrayer');
        name = nm;
        at = adhan(app.fmtTime(e.time));
        cdTop = app.L('elapsedOn', [nm]);
        cd = '+${app.num('${s ~/ 60}:${App.pad(s % 60)}')}';
        nextLine = Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.only(top: 9),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.sep))),
          child: Row(children: [
            Expanded(child: Text('${app.L('nextIn', [app.pName(n.key, n.ymd)])} · $tm', style: ts(13, c: p.dim))),
            Text(app.countdown(n.time.difference(now).inMilliseconds), textDirection: TextDirection.ltr, style: ts(13, w: FontWeight.w700, c: p.fg, num: true)),
          ]),
        );
      } else {
        icon = picon[n.key]!;
        lbl = app.L(n.key == 'sunrise' ? 'upNext' : 'nextPrayer');
        name = app.pName(n.key, n.ymd);
        at = n.key == 'sunrise' ? TextSpan(text: tm, style: ts(13.5, w: FontWeight.w700, c: p.accent)) : adhan(tm);
        cd = app.countdown(n.time.difference(now).inMilliseconds);
        cdLbl = app.L('remaining');
      }
    }
    final iconColor = el ? p.good : arrow;
    final big = app.en ? 32.0 : 40.0;
    return Glass(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      border: el ? Border.all(color: const Color(0x732F9A68)) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            decoration: BoxDecoration(boxShadow: [BoxShadow(color: iconColor.withValues(alpha: .22), blurRadius: 10, offset: const Offset(0, 4))]),
            child: svgIcon(icon, size: app.en ? 48 : 58, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lbl, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, w: FontWeight.w500, c: p.dim)),
              FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: ts(app.en ? 23 : 27, w: FontWeight.w700, c: p.fg, h: 1.2))),
              Text.rich(at, maxLines: 1, style: ts(13.5, c: p.dim)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (cdTop.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(cdTop, style: ts(12.5, w: FontWeight.w700, c: p.good))),
            if (cd.isNotEmpty)
              Text(cd,
                  textDirection: TextDirection.ltr,
                  style: ts(el ? big - 2 : big, w: el ? FontWeight.w600 : FontWeight.w700, c: el ? p.good : p.fg, h: 1, num: true).copyWith(letterSpacing: -.5)),
            if (cdLbl.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: cd.isEmpty ? 0 : 5),
                child: Text(cdLbl, style: cd.isEmpty ? ts(15, w: FontWeight.w700, c: p.accent) : ts(12, c: p.dim)),
              ),
          ]),
        ]),
        if (nextLine != null) nextLine,
        const SizedBox(height: 12),
        AspectRatio(aspectRatio: 340 / 58, child: CustomPaint(painter: _DialPainter(widget.ymd, widget.times, widget.off == 0, p))),
      ]),
    );
  }
}

/* ---------- لون السماء حسب ارتفاع الشمس ---------- */
const _sky = [
  (-90.0, [20, 29, 58]), (-18.0, [24, 34, 74]), (-12.0, [42, 47, 104]), (-6.0, [91, 74, 138]), (-2.0, [194, 120, 142]), //
  (1.0, [240, 163, 106]), (6.0, [240, 194, 106]), (15.0, [191, 211, 224]), (40.0, [156, 195, 230]), (90.0, [140, 185, 228])
];
Color skyColor(double alt) {
  for (var i = 1; i < _sky.length; i++) {
    if (alt <= _sky[i].$1) {
      final (a0, c0) = _sky[i - 1];
      final (a1, c1) = _sky[i];
      final f = (alt - a0) / (a1 - a0);
      int ch(int j) => (c0[j] + (c1[j] - c0[j]) * f).round();
      return Color.fromARGB(255, ch(0), ch(1), ch(2));
    }
  }
  return const Color.fromARGB(255, 140, 185, 228);
}

/// شريط اليوم: من منتصف الليل إلى منتصف الليل بلون السماء، والوقت الحالي عليه
class _DialPainter extends CustomPainter {
  final ({int y, int m, int d}) ymd;
  final A.Times t;
  final bool isToday;
  final P p;
  _DialPainter(this.ymd, this.t, this.isToday, this.p);
  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 340;
    c.scale(k);
    final m0 = app.localMidnight(ymd).millisecondsSinceEpoch;
    const x0 = 8.0, w = 324.0, y = 14.0, h = 12.0;
    final rtl = !app.en;
    double X(int tt) {
      final f = ((tt - m0) / A.dayMs).clamp(0.0, 1.0);
      return rtl ? x0 + w - f * w : x0 + f * w;
    }

    final lat = app.S.loc.lat, lng = app.S.loc.lng;
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(x0, y, w, h), const Radius.circular(h / 2)));
    const n = 96;
    for (var i = 0; i < n; i++) {
      final t0 = m0 + i * A.dayMs ~/ n, t1 = t0 + A.dayMs ~/ n;
      final alt = A.sunPos(DateTime.fromMillisecondsSinceEpoch((t0 + t1) ~/ 2, isUtc: true), lat, lng).altitude;
      final xa = X(t0), xb = X(t1);
      c.drawRect(Rect.fromLTWH((xa < xb ? xa : xb) - .4, y, (xb - xa).abs() + .8, h), Paint()..color = skyColor(alt));
    }
    c.restore();
    final now = DateTime.now().toUtc();
    final nxt = isToday ? app.nextEvent(now) : null;
    for (final key in A.prayerKeys) {
      final v = t[key];
      if (v == null) continue;
      final x = X(v.millisecondsSinceEpoch), isN = nxt != null && nxt.key == key && nxt.ymd.d == ymd.d;
      c.drawLine(Offset(x, y - 1), Offset(x, y + h + 1), Paint()
        ..color = const Color(0xF2FFFFFF)
        ..strokeWidth = isN ? 2.4 : 1.4);
      if (isN) {
        c.drawPath(Path()..moveTo(x - 5, y - 9)..lineTo(x + 5, y - 9)..lineTo(x, y - 3)..close(), Paint()..color = arrow);
      }
    }
    for (final hr in [0, 6, 12, 18, 24]) {
      final x = X(m0 + hr * 3600000), h12 = hr % 12 == 0 ? 12 : hr % 12;
      final lbl = app.S.h24 ? app.num(App.pad(hr % 24)) : '${app.num(h12)} ${hr % 24 < 12 ? app.D['am'] : app.D['pm']}';
      final tp = TextPainter(text: TextSpan(text: lbl, style: ts(10, c: p.ink(.45))), textDirection: TextDirection.rtl)..layout();
      double lx;
      if (hr == 0) {
        lx = rtl ? x - tp.width : x;
      } else if (hr == 24) {
        lx = rtl ? x : x - tp.width;
      } else {
        lx = x - tp.width / 2;
      }
      tp.paint(c, Offset(lx, y + h + 17 - tp.height + 3));
    }
    if (isToday) {
      final x = X(now.millisecondsSinceEpoch), cy = y + h / 2;
      final alt = A.sunPos(now, lat, lng).altitude;
      if (alt > -0.83) {
        c.drawCircle(Offset(x, cy), 13, Paint()..color = const Color(0x4DFFBE5A));
        c.drawCircle(Offset(x, cy), 8, Paint()..color = const Color(0xFFFFC65C));
        c.drawCircle(Offset(x, cy), 8, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.white);
      } else {
        c.drawCircle(Offset(x, cy), 8, Paint()..color = const Color(0xFFECE6D6));
        c.drawCircle(Offset(x, cy), 8, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.white);
        c.drawCircle(Offset(x + (rtl ? -3.5 : 3.5), cy - 2.5), 5.5, Paint()..color = skyColor(alt));
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => true;
}
