// شاشة القمر والنجوم — نفس renderMoon / renderHilal / renderWhite / renderStar في الويب
import 'dart:async';
import 'dart:math' as m;

import 'package:flutter/material.dart';

import '../astro.dart' as A;
import '../core.dart';
import '../theme.dart';

const _day = 86400000;

class MoonView extends StatefulWidget {
  const MoonView({super.key});
  @override
  State<MoonView> createState() => _MoonViewState();
}

class _MoonViewState extends State<MoonView> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(minutes: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  String _phaseKey(double fraction, double e) {
    if (fraction < 0.015) return 'new';
    if (e < 83) return 'waxCres';
    if (e < 97) return 'first';
    if (e < 172) return 'waxGib';
    if (e < 188) return 'full';
    if (e < 263) return 'wanGib';
    if (e < 277) return 'last';
    return 'wanCres';
  }

  String _km(double d) {
    final s = d.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  Widget _block(P p, List<Widget> kids, {EdgeInsets pad = const EdgeInsets.fromLTRB(16, 16, 16, 8)}) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Glass(padding: pad, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids)),
      );
  Widget _h2(P p, String t) => Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(t, style: ts(17, w: FontWeight.w700, c: p.fg)));
  Widget _note(P p, String t, {EdgeInsets pad = const EdgeInsets.only(top: 8)}) => Padding(padding: pad, child: Text(t, style: ts(13, c: p.dim, h: 1.7)));

  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    final now = DateTime.now().toUtc();
    final lat = app.S.loc.lat, lng = app.S.loc.lng;
    final il = A.moonIllumination(now), mp = A.moonPos(now, lat, lng), ph = A.moonPhases(now);
    final up = mp.altitude > 0;
    final rot = up ? -(il.brightLimbAngle - mp.parallacticAngle) - m.pi / 2 : (il.waxing ? 0.0 : m.pi);
    final t = app.todayYMD(), h = app.hijriOf(t);
    final hm = app.list('hMonths');

    // الصفوف
    final mt = A.moonTimes(app.localMidnight(t), lat, lng);
    final age = ph.lastNew != null ? now.difference(ph.lastNew!).inMilliseconds : null;
    final rows = <(String, String)>[
      (app.L('illum'), app.num((il.fraction * 100).round()) + (app.en ? '%' : '٪')),
      (app.L('age'), age != null ? app.durTxt(age) : '—'),
      (app.L('moonrise'), mt.rise != null ? app.fmtTime(mt.rise) : app.L(mt.alwaysUp ? 'alwaysUp' : 'noRise')),
      (app.L('moonset'), mt.set != null ? app.fmtTime(mt.set) : app.L(mt.alwaysDown ? 'alwaysDown' : 'noSet')),
      (app.L('altNow'), up ? app.L('altDir', [app.deg(mp.altitude), app.dirOf(mp.azimuth)]) : app.L('below')),
      (app.L('dist'), app.num(_km(mp.distance)) + app.L('km')),
    ];

    // الأطوار القادمة
    final ps = <(int, DateTime, String)>[
      if (ph.nextNew != null) (0, ph.nextNew!, 'new'),
      if (ph.nextFirst != null) (1, ph.nextFirst!, 'first'),
      if (ph.nextFull != null) (2, ph.nextFull!, 'full'),
      if (ph.nextLast != null) (3, ph.nextLast!, 'last'),
    ]..sort((a, b) => a.$2.compareTo(b.$2));

    final mm = A.moonMansion(now);
    final mansions = app.list('mansions');

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // البطل: القمر كما يبدو الآن
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Glass(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(children: [
            SizedBox(width: 210, height: 210, child: CustomPaint(painter: BigMoonPainter(il.fraction, rot, p.dark))),
            Padding(padding: const EdgeInsets.only(top: 2), child: Text(app.L(up ? 'asSeen' : 'belowHorizon'), style: ts(12, c: p.dim))),
            Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(app.m('phases', _phaseKey(il.fraction, il.elongation)), style: ts(28, w: FontWeight.w700, c: p.fg, h: 1.2))),
            if (h != null) Text(app.L('nightOf', [app.num(h.hDay), hm[h.hMonth - 1]]), style: ts(14, c: p.dim)),
          ]),
        ),
      ),
      _block(p, [Rows(rows)], pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 2)),
      // الأطوار القادمة
      _block(p, [
        _h2(p, app.L('nextPhases')),
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Row(children: [
            for (var i = 0; i < ps.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
                  decoration: BoxDecoration(color: p.panel2, borderRadius: BorderRadius.circular(16)),
                  child: Column(children: [
                    SizedBox(width: 28, height: 28, child: CustomPaint(painter: _PhaseIcon(ps[i].$1, p))),
                    const SizedBox(height: 6),
                    Text(app.m('phases', ps[i].$3), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, w: FontWeight.w600, c: p.fg)),
                    Text(app.fmtDate(ps[i].$2, wd: false), maxLines: 1, style: ts(11.5, c: p.dim)),
                    Text(app.fmtTime(ps[i].$2), maxLines: 1, style: ts(11.5, c: p.dim)),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ]),
      // منازل القمر
      _block(p, [
        Row(children: [
          SizedBox(width: 128, height: 128, child: CustomPaint(painter: _MansionRing(mm, p))),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.L('mansionLbl'), style: ts(13, c: p.dim)),
              Text(mansions[mm.moon], style: ts(24, w: FontWeight.w700, c: p.fg, h: 1.3)),
              Text(app.L('mansionSub', [app.num(mm.moon + 1), mansions[mm.sun]]), style: ts(14, c: p.dim)),
            ]),
          ),
        ]),
        _note(p, app.L('mansionNote'), pad: const EdgeInsets.only(top: 8, bottom: 10)),
      ]),
      ..._hilal(p, ph, h),
      ..._white(p, h),
      ..._star(p),
    ]);
  }

  List<Widget> _hilal(P p, A.Phases ph, dynamic h) {
    final conj = ph.nextNew;
    if (conj == null) return const [];
    final lat = app.S.loc.lat, lng = app.S.loc.lng;
    final nextMonth = h != null ? app.list('hMonths')[(h.hMonth as int) % 12] : '';
    final pc = app.parts(conj);
    var ymd = (y: pc.year, m: pc.month, d: pc.day);
    if (app.timesFor(ymd).sunsetExact.isBefore(conj)) ymd = App.ymdAdd(ymd, 1);
    final rows = <(String, String)>[];
    for (final e in [ymd, App.ymdAdd(ymd, 1)]) {
      final ss = app.timesFor(e).sunsetExact, from = ss.subtract(const Duration(hours: 6));
      final mt = A.moonTimes(from, lat, lng);
      final lag = mt.set != null && mt.set!.isAfter(from) ? (mt.set!.difference(ss).inSeconds / 60).round() : null;
      final age = m.max(0, (ss.difference(conj).inSeconds / 3600).round());
      final txt = lag == null ? '—' : lag <= 0 ? app.L('setsBefore', [app.minW(-lag)]) : app.L('stays', [app.minW(lag), app.num(age)]);
      rows.add((app.L('evening', [app.ymdStr(e)]), txt));
    }
    return [
      _block(p, [
        _h2(p, app.L('hilal', [nextMonth])),
        _note(p, app.L('conj', [app.fmtDate(conj), app.fmtTime(conj)]), pad: const EdgeInsets.only(bottom: 6)),
        Rows(rows),
        _note(p, app.L('hilalNote'), pad: const EdgeInsets.only(top: 8, bottom: 10)),
      ]),
    ];
  }

  List<Widget> _white(P p, dynamic h) {
    if (h == null) return const [];
    final t0 = app.todayYMD();
    final hm = app.list('hMonths');
    var txt = '';
    final d = h.hDay as int;
    if (d >= 13 && d <= 15) {
      final n = 15 - d, dd = app.num(d), mo = hm[(h.hMonth as int) - 1];
      txt = app.en
          ? 'Today, $dd $mo, is one of the White Days${n == 2 ? '. They end in two days.' : n == 1 ? '. They end tomorrow.' : ', and the last of them.'}'
          : 'اليوم $dd $mo من الأيام البيض${n == 2 ? '، وتنتهي بعد يومين' : n == 1 ? '، وتنتهي غداً' : '، وهو آخرها'}';
    } else {
      for (var i = 1; i < 45; i++) {
        final y = App.ymdAdd(t0, i), hh = app.hijriOf(y);
        if (hh != null && hh.hDay == 13) {
          txt = app.L('whiteStart', [app.ymdStr(y), app.durTxt(i * _day)]);
          break;
        }
      }
    }
    return [
      _block(p, [_h2(p, app.L('whiteTitle')), _note(p, txt, pad: EdgeInsets.zero)], pad: const EdgeInsets.fromLTRB(16, 16, 16, 14)),
    ];
  }

  List<Widget> _star(P p) {
    final t = app.todayYMD(), s = A.najdiStar(t.y, t.m, t.d);
    if (s == null) return const [];
    final mansions = app.list('mansions'), seasons = app.list('seasons'), desc = app.list('seasonDesc');
    final pct = m.min(1.0, s.day / s.len);
    return [
      _block(p, [
        _note(p, app.L('starLbl'), pad: EdgeInsets.zero),
        Text(mansions[s.index], style: ts(26, w: FontWeight.w700, c: p.fg)),
        Container(
          height: 6,
          margin: const EdgeInsets.only(top: 8, bottom: 4),
          decoration: BoxDecoration(color: p.sep, borderRadius: BorderRadius.circular(6)),
          child: FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: pct,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                gradient: const LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [arrow2, Color(0xFFFEAE47)]),
              ),
            ),
          ),
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(app.L('dayOf', [app.num(s.day), app.num(s.len)]), style: ts(12, c: p.dim)),
          const SizedBox(width: 10),
          Expanded(
              child: Text(app.L('followedBy', [mansions[(s.index + 1) % 28], app.fmtDate(s.nextStart, wd: false, zone: 'UTC')]),
                  textAlign: TextAlign.end, style: ts(12, c: p.dim))),
        ]),
        const SizedBox(height: 10),
        Rows([
          (app.L('season'), app.L('seasonVal', [seasons[s.seasonIndex], app.num(s.seasonDay), app.num(s.seasonLen)])),
          (app.L('nextSeason'), seasons[s.nextSeasonIndex] + (app.D['comma'] as String) + app.fmtDate(s.nextSeasonStart, wd: false, zone: 'UTC')),
        ]),
        _note(p, desc[s.seasonIndex], pad: const EdgeInsets.only(bottom: 12)),
      ]),
    ];
  }
}

/// القمر الكبير — نفس drawMoon في الويب (هالة، بحار، ظل الطور، ودوران الحافة المضيئة)
class BigMoonPainter extends CustomPainter {
  final double fraction, rot;
  final bool dark;
  BigMoonPainter(this.fraction, this.rot, this.dark);
  static const _maria = [
    [-0.32, -0.38, 0.27, 0.22], [0.05, -0.32, 0.16, 0.15], [0.28, -0.08, 0.2, 0.17], [0.58, -0.25, 0.12, 0.11], [0.5, 0.18, 0.13, 0.16], //
    [-0.12, 0.36, 0.2, 0.13], [-0.5, 0.05, 0.25, 0.38], [0.1, 0.12, 0.12, 0.09], [-0.15, 0.62, 0.05, 0.05]
  ];

  @override
  void paint(Canvas c, Size s) {
    final k0 = s.width / 460;
    final r = (230 - 22) * k0;
    c.save();
    c.translate(s.width / 2, s.height / 2);
    // الهالة
    c.drawCircle(
        Offset.zero,
        r * 1.18,
        Paint()
          ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.18 * fraction), Colors.white.withValues(alpha: 0)], stops: const [0.9 / 1.18, 1])
              .createShader(Rect.fromCircle(center: Offset.zero, radius: r * 1.18)));
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)));
    // سطح القمر
    c.drawRect(
        Rect.fromCircle(center: Offset.zero, radius: r),
        Paint()
          ..shader = const RadialGradient(center: Alignment(-.25, -.25), radius: 1.25, colors: [Color(0xFFF5F0E4), Color(0xFFDCD5C6), Color(0xFFB9B2A4)], stops: [0.08, 0.62, 0.9])
              .createShader(Rect.fromCircle(center: Offset.zero, radius: r)));
    for (final q in _maria) {
      final cx = q[0] * r, cy = q[1] * r, rx = q[2] * r, ry = q[3] * r, rr = m.max(rx, ry);
      c.drawOval(
          Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2),
          Paint()
            ..shader = RadialGradient(colors: const [Color(0x578C8880), Color(0x338C8880), Color(0x00807C74)], stops: const [0, .65, 1])
                .createShader(Rect.fromCircle(center: Offset(cx, cy), radius: rr)));
    }
    // ظل الطور
    c.rotate(rot);
    final rx = (2 * fraction - 1).abs() * r;
    final rr = r + 2;
    final path = Path()
      ..moveTo(0, rr)
      ..arcTo(Rect.fromCircle(center: Offset.zero, radius: rr), m.pi / 2, m.pi, false)
      ..arcTo(Rect.fromCenter(center: Offset.zero, width: m.max(rx, 0.01) * 2, height: rr * 2), -m.pi / 2, fraction > 0.5 ? -m.pi : m.pi, false)
      ..close();
    c.drawPath(path, Paint()..color = dark ? const Color(0xE6090D18) : const Color(0xD6262E44));
    c.restore();
    c.restore();
  }

  @override
  bool shouldRepaint(covariant BigMoonPainter o) => o.fraction != fraction || o.rot != rot || o.dark != dark;
}

class _PhaseIcon extends CustomPainter {
  final int type;
  final P p;
  _PhaseIcon(this.type, this.p);
  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 24;
    c.translate(s.width / 2, s.height / 2);
    c.scale(k);
    c.drawCircle(Offset.zero, 10, Paint()..color = p.moonDark);
    c.drawCircle(Offset.zero, 10, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = p.line2);
    final lit = Paint()..color = p.moonLit;
    if (type == 2) c.drawCircle(Offset.zero, 10, lit);
    if (type == 1 || type == 3) {
      final rect = Rect.fromCircle(center: Offset.zero, radius: 10);
      c.drawPath(Path()..addArc(rect, -m.pi / 2, type == 1 ? m.pi : -m.pi)..close(), lit);
    }
  }

  @override
  bool shouldRepaint(covariant _PhaseIcon o) => o.type != type || o.p.dark != p.dark;
}

/// حلقة المنازل الثمانية والعشرين — الشمس والقمر في منزلتيهما
class _MansionRing extends CustomPainter {
  final ({int moon, int sun, double moonLon, double sunLon, double startLon}) mm;
  final P p;
  _MansionRing(this.mm, this.p);
  Offset _polar(double a, double r) => Offset(r * m.sin(a * m.pi / 180), -r * m.cos(a * m.pi / 180));
  @override
  void paint(Canvas c, Size s) {
    c.translate(s.width / 2, s.height / 2);
    c.scale(s.width / 140);
    const rr = 52.0, seg = 360 / 28;
    void arc(int i, Color col) {
      final a0 = (i * seg + 1 - 90) * m.pi / 180, sw = (seg - 2) * m.pi / 180;
      c.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: rr),
          a0,
          sw,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round
            ..color = col);
    }

    for (var i = 0; i < 28; i++) {
      arc(i, p.ink(.13));
    }
    arc(mm.sun, const Color(0x99F0C26A));
    arc(mm.moon, p.ink(.55));
    double lonA(double lon) => ((lon - mm.startLon) % 360 + 360) % 360;
    final sp = _polar(lonA(mm.sunLon), rr), mp = _polar(lonA(mm.moonLon), rr);
    c.drawLine(sp * 0.62, mp * 0.62, Paint()
      ..color = p.ink(.15)
      ..strokeWidth = 1);
    final surf = p.dark ? const Color(0xFF1A2133) : const Color(0xFFF7F2EC);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = surf;
    c.drawCircle(sp, 7, Paint()..color = const Color(0xFFF2C25E));
    c.drawCircle(sp, 7, stroke);
    c.drawCircle(mp, 6, Paint()..color = p.moonLit);
    c.drawCircle(mp, 6, stroke);
    c.drawCircle(Offset.zero, 3, Paint()..color = const Color(0xCC78AADC));
  }

  @override
  bool shouldRepaint(covariant _MansionRing o) => true;
}
