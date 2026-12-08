// شاشة القبلة — البوصلة، المسافة، الجودة، والقبلة بالشمس (نفس الويب)
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../astro.dart' as A;
import '../core.dart';
import '../theme.dart';

class QiblaView extends StatefulWidget {
  const QiblaView({super.key});
  @override
  State<QiblaView> createState() => _QiblaViewState();
}

class _QiblaViewState extends State<QiblaView> {
  StreamSubscription<CompassEvent>? _sub;
  StreamSubscription<MagnetometerEvent>? _mag;
  final _field = <(int, double)>[]; // شدة المجال المغناطيسي (ميكروتسلا) آخر ثانيتين
  double? heading; // من الشمال الحقيقي
  double? acc;
  final _samples = <(int, double)>[];
  bool wasAligned = false, noSensor = false;
  int? _qual;
  int _lastQual = 0;
  Timer? _noRead;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    final ev = FlutterCompass.events;
    if (ev == null) {
      noSensor = true;
      return;
    }
    _sub = ev.listen((e) {
      final h = e.heading;
      if (h == null || !mounted) return;
      final hd = ((h + app.decl) % 360 + 360) % 360; // من المغناطيسي إلى الحقيقي
      final now = DateTime.now().millisecondsSinceEpoch;
      _samples.add((now, hd));
      while (_samples.isNotEmpty && now - _samples.first.$1 > 1500) {
        _samples.removeAt(0);
      }
      acc = e.accuracy;
      setState(() => heading = hd);
    });
    // مقياس المغناطيسية: شدة المجال الطبيعية للأرض ٢٥–٦٥ ميكروتسلا. لو برّا هالمدى أو تتغير وأنت تلف الجوال
    // فالبوصلة متأثرة بمعادن أو غير معايَرة، حتى لو النظام يقول إنها دقيقة
    try {
      _mag = magnetometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
        final f = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
        final now = DateTime.now().millisecondsSinceEpoch;
        _field.add((now, f));
        while (_field.isNotEmpty && now - _field.first.$1 > 2000) {
          _field.removeAt(0);
        }
      }, onError: (_) {});
    } catch (_) {}
    _noRead = Timer(const Duration(milliseconds: 2500), () {
      if (heading == null && mounted) toast(context, app.L('noCompassReading'));
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _mag?.cancel();
    _noRead?.cancel();
    super.dispose();
  }

  // الجودة: 4 ممتازة، 3 جيدة، 2 متوسطة، 1 ضعيفة — أقل قيمة من: حالة المعايرة في النظام، شدة المجال المغناطيسي وثباته، وثبات الاتجاه
  int? _quality() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastQual < 500) return _qual;
    _lastQual = now;
    final qs = <int>[];
    // حالة المعايرة من النظام (flutter_compass: عالية ١٥، متوسطة ٣٠، منخفضة ٤٥)
    if (acc != null && acc! > 0) {
      final a = acc!;
      qs.add(a <= 15 ? 4 : a <= 30 ? 2 : 1);
    }
    // شدة المجال وثباته
    if (_field.length >= 5) {
      final fs = _field.map((x) => x.$2).toList();
      final mean = fs.reduce((a, b) => a + b) / fs.length;
      var v = 0.0;
      for (final f in fs) {
        v += (f - mean) * (f - mean);
      }
      final sd = math.sqrt(v / fs.length);
      qs.add(mean >= 30 && mean <= 60 ? 4 : mean >= 25 && mean <= 66 ? 3 : mean >= 18 && mean <= 80 ? 2 : 1);
      qs.add(sd < 1.5 ? 4 : sd < 3 ? 3 : sd < 6 ? 2 : 1);
    }
    // ثبات الاتجاه (الاهتزاز)
    if (_samples.length >= 4) {
      var sx = 0.0, sy = 0.0;
      for (final s in _samples) {
        sx += math.cos(s.$2 * math.pi / 180);
        sy += math.sin(s.$2 * math.pi / 180);
      }
      final r = math.min(1.0, math.sqrt(sx * sx + sy * sy) / _samples.length);
      final sd = math.sqrt(-2 * math.log(math.max(r, 1e-9))) * 180 / math.pi;
      qs.add(sd < 2 ? 4 : sd < 5 ? 3 : sd < 10 ? 2 : 1);
    }
    if (qs.isEmpty) return _qual;
    final q = qs.reduce(math.min);
    // ننزل فوراً، ونطلع درجة وحدة كل مرة (عشان ما تتذبذب)
    _qual = _qual == null || q < _qual! ? q : math.min(q, _qual! + 1);
    return _qual;
  }

  void _sunCalibrate() {
    openSheet(context, (c) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        sheetTitle(c, app.L('calTitle'), app.L('calText')),
        LinkBtn(app.L('calNow'), primary: true, onTap: () {
          if (heading == null) {
            toast(c, app.L('startFirst'));
            return;
          }
          final s = A.sunPos(DateTime.now().toUtc(), app.S.loc.lat, app.S.loc.lng);
          app.S.compassOffset = App.norm180(s.azimuth - heading!).round();
          app.save();
          Navigator.pop(c);
          toast(context, app.L('calDone', [app.deg(app.S.compassOffset.toDouble())]));
        }),
        LinkBtn(app.L('calReset', [app.deg(app.S.compassOffset.toDouble())]), inSheet: true, onTap: () {
          app.S.compassOffset = 0;
          app.save();
          Navigator.pop(c);
          toast(context, app.L('calCleared'));
        }),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    final s = app.S;
    final q = A.qibla(s.loc.lat, s.loc.lng);
    final hd = heading == null ? null : ((heading! + s.compassOffset) % 360 + 360) % 360;
    final now = DateTime.now().toUtc();
    final sun = A.sunPos(now, s.loc.lat, s.loc.lng), moon = A.moonPos(now, s.loc.lat, s.loc.lng);

    String big;
    var aligned = false;
    if (hd == null) {
      big = app.L('qiblaToward', [app.dirOf(q.bearing)]);
    } else {
      final diff = App.norm180(q.bearing - hd);
      aligned = diff.abs() <= 3;
      big = aligned ? app.L('aligned') : app.turnTxt(diff > 0, app.deg(diff.abs()));
      if (aligned && !wasAligned) HapticFeedback.mediumImpact();
      wasAligned = aligned;
    }
    final qual = hd == null ? null : _quality();
    final hint = qual == null ? '' : (qual <= 2 ? app.L('hintCalib') : '');

    // القبلة بالشمس
    final t = app.timesFor(app.todayYMD());
    final sq = A.sunQiblaTimes(t['sunrise'], t['maghrib'], s.loc.lat, s.loc.lng, q.bearing);
    final rows = <(String, String)>[
      (app.L('sunToward'), sq.toward != null ? app.fmtTime(sq.toward) : app.L('notToday')),
      (app.L('shadowToward'), sq.shadow != null ? app.fmtTime(sq.shadow) : app.L('notToday')),
    ];
    final tr = _transits ??= A.kaabaTransits(now);
    for (var i = 0; i < tr.length; i++) {
      rows.add((
        app.L(i == 0 ? 'transit1' : 'transit2'),
        app.fmtDate(tr[i], zone: 'Asia/Riyadh', wd: false, year: true) + (app.D['comma'] as String) + app.fmtTime(tr[i], zone: 'Asia/Riyadh') + app.L('meccaTime')
      ));
    }

    final w = math.min(MediaQuery.of(context).size.width * .8, 330.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 16),
      Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          decoration: BoxDecoration(
            color: aligned ? null : p.panel,
            gradient: aligned ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [arrowHi, arrow]) : null,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: aligned ? Colors.transparent : p.line),
            boxShadow: [BoxShadow(color: aligned ? const Color(0x66F5841F) : p.gsh, blurRadius: 16, offset: const Offset(0, 6))],
          ),
          child: Text(big, style: ts(14.5, w: FontWeight.w700, c: aligned ? Colors.white : p.fg)),
        ),
      ),
      const SizedBox(height: 16),
      Center(
        child: Container(
          width: w,
          height: w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(center: const Alignment(0, -.2), colors: p.dark ? const [Color(0x1AFFFFFF), Color(0x08FFFFFF)] : const [Color(0x6BFFFFFF), Color(0x24FFFFFF)]),
            border: Border.all(color: p.dark ? const Color(0x24FFFFFF) : const Color(0xB3FFFFFF)),
            boxShadow: [BoxShadow(color: p.dark ? const Color(0x66000000) : const Color(0x2E465064), blurRadius: 40, offset: const Offset(0, 18))],
          ),
          child: CustomPaint(
            painter: _CompassPainter(
              p: p,
              heading: hd ?? 0,
              qibla: q.bearing,
              aligned: aligned,
              digits: app.list('cardinals'),
              sunAz: sun.altitude > -0.5 ? sun.azimuth : null,
              moonAz: moon.altitude > 0 ? moon.azimuth : null,
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(app.num(_thousands(q.distance.round())), textDirection: TextDirection.ltr, style: ts(58, w: FontWeight.w800, c: p.fg, h: 1)),
        const SizedBox(width: 6),
        Text(app.L('kmUnit'), style: ts(20, w: FontWeight.w700, c: p.dim)),
      ]),
      const SizedBox(height: 4),
      Text.rich(
          TextSpan(children: [
            TextSpan(text: app.L('kaaba'), style: ts(14, w: FontWeight.w700, c: p.fg)),
            TextSpan(text: ' · ${app.deg(q.bearing)} ${app.dirOf(q.bearing)}'),
          ]),
          textAlign: TextAlign.center,
          style: ts(14, c: p.dim)),
      if (qual != null)
        Center(
          child: Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(999), border: Border.all(color: p.line)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, textDirection: TextDirection.ltr, children: [
                for (var i = 0; i < 4; i++)
                  Container(
                    width: 4,
                    height: 5.0 + i * 3,
                    margin: const EdgeInsets.only(right: 2),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: i < qual ? const [Color(0xFFE0705F), Color(0xFFE5A84F), Color(0xFF7DBF6A), Color(0xFF3FB27F)][qual - 1] : p.line2),
                  ),
              ]),
              const SizedBox(width: 10),
              Text.rich(TextSpan(children: [
                TextSpan(text: '${app.L('qualLbl')}: '),
                TextSpan(text: (app.raw('qual') as List)[qual] as String, style: ts(13.5, w: FontWeight.w700, c: p.fg)),
              ]), style: ts(13.5, c: p.dim)),
            ]),
          ),
        ),
      if (hint.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(30, 8, 30, 0), child: Text(hint, textAlign: TextAlign.center, style: ts(13, c: p.accent, h: 1.7))),
      if (noSensor) LinkBtn(app.L('noCompass')),
      if (heading != null && sun.altitude > 3 && sun.altitude < 70)
        LinkBtn(app.L('sunCal'), onTap: _sunCalibrate, icon: Icon(Icons.wb_sunny_outlined, size: 18, color: p.fg)),
      const SizedBox(height: 14),
      Glass(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        child: IntrinsicHeight(
          child: Row(children: [
            _num(p, app.L('qBearing'), app.deg(q.bearing)),
            VerticalDivider(color: p.sep, width: 1),
            _num(p, app.L('qHeading'), hd == null ? '—' : app.deg(hd)),
            VerticalDivider(color: p.sep, width: 1),
            _num(p, app.L('yourLoc'), s.loc.source == 'default' ? app.cityName(0) : app.locLabel(), text: true),
          ]),
        ),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text(app.L('compassNote'), style: ts(13, c: p.dim, h: 1.7))),
      const SizedBox(height: 12),
      Glass(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(app.L('sunQiblaTitle'), style: ts(17, w: FontWeight.w700, c: p.fg)),
          Padding(padding: const EdgeInsets.only(top: 4, bottom: 6), child: Text(app.L('sunQiblaSub'), style: ts(13, c: p.dim))),
          Rows(rows),
          Padding(padding: const EdgeInsets.only(top: 8, bottom: 8), child: Text(app.L('transitNote'), style: ts(13, c: p.dim, h: 1.7))),
        ]),
      ),
    ]);
  }

  static List<DateTime>? _transits;

  Widget _num(P p, String lbl, String v, {bool text = false}) => Expanded(
        child: Column(children: [
          Text(lbl, style: ts(11.5, c: p.dim)),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(v, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: text ? null : TextDirection.ltr, style: ts(text ? 15 : 17, w: FontWeight.w700, c: p.fg)),
          ),
        ]),
      );

  static String _thousands(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
}

class _CompassPainter extends CustomPainter {
  final P p;
  final double heading, qibla;
  final bool aligned;
  final List<String> digits;
  final double? sunAz, moonAz;
  _CompassPainter({required this.p, required this.heading, required this.qibla, required this.aligned, required this.digits, this.sunAz, this.moonAz});

  static Offset polar(double a, double r) => Offset(r * math.sin(a * math.pi / 180), -r * math.cos(a * math.pi / 180));

  @override
  void paint(Canvas c, Size s) {
    final k = s.width / 340;
    c.translate(s.width / 2, s.height / 2);
    c.scale(k);
    if (aligned) {
      c.drawCircle(Offset.zero, 163, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = arrow);
    }
    // مؤشر أعلى القرص (اتجاه الجوال)
    c.save();
    c.translate(0, -165);
    c.rotate(math.pi / 4);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-7, -7, 14, 14), const Radius.circular(3)), Paint()..color = arrow);
    c.restore();

    c.save();
    c.rotate(-heading * math.pi / 180);
    for (var a = 0; a < 360; a += 5) {
      final long = a % 30 == 0;
      c.drawLine(polar(a.toDouble(), 148.0 - (long ? 16 : 8)), polar(a.toDouble(), 148), Paint()
        ..color = p.ink(long ? .5 : .2)
        ..strokeWidth = long ? 2.4 : 1.2
        ..strokeCap = StrokeCap.round);
    }
    void upright(Offset at, void Function() draw) {
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(heading * math.pi / 180);
      draw();
      c.restore();
    }

    for (var i = 0; i < 4; i++) {
      final pt = polar(i * 90.0, 112);
      upright(pt, () {
        final tp = TextPainter(text: TextSpan(text: digits[i], style: ts(21, w: FontWeight.w700, c: i == 0 ? arrow : p.ink(.7))), textDirection: TextDirection.rtl)..layout();
        tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
      });
    }
    c.drawCircle(Offset.zero, 64, Paint()..color = const Color(0x1FFFFFFF));
    c.drawCircle(Offset.zero, 64, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x8CFFFFFF));
    // السهم البرتقالي باتجاه الكعبة
    c.save();
    c.rotate(qibla * math.pi / 180);
    c.drawPath(Path()..moveTo(0, -104)..lineTo(-28, 30)..lineTo(0, 14)..close(), Paint()..color = const Color(0xFFFF9A3C));
    c.drawPath(Path()..moveTo(0, -104)..lineTo(28, 30)..lineTo(0, 14)..close(), Paint()..color = const Color(0xFFD9620C));
    c.drawCircle(Offset.zero, 10, Paint()..color = Colors.white);
    c.drawCircle(Offset.zero, 10, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = arrow);
    c.restore();
    // الكعبة
    upright(polar(qibla, 132), () {
      final r = RRect.fromRectAndRadius(const Rect.fromLTWH(-12, -12, 24, 24), const Radius.circular(3.5));
      c.drawRRect(r, Paint()..color = const Color(0xFF1F2228));
      c.drawRect(const Rect.fromLTWH(-12, -6, 24, 4), Paint()..color = const Color(0xFFD9A441));
      c.drawRRect(r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white);
    });
    // الشمس والقمر في مكانهما الحقيقي
    if (sunAz != null) {
      final o = polar(sunAz!, 92);
      c.drawCircle(o, 12, Paint()..color = const Color(0x40F0C26A));
      c.drawCircle(o, 7, Paint()..color = const Color(0xFFF2C25E));
    }
    if (moonAz != null) {
      final o = polar(moonAz!, 92);
      c.drawCircle(o, 6.5, Paint()..color = p.moonLit);
      c.drawCircle(o, 6.5, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = p.ink(.3));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant _CompassPainter o) => true;
}
