// الأذكار والقمر — تجي في المرحلة الثانية (موجودة كاملة في نسخة الويب)
import 'package:flutter/material.dart';

import '../core.dart';
import '../icons.dart';
import '../theme.dart';
import 'moon_mini.dart';

class SoonView extends StatelessWidget {
  final String kind;
  const SoonView({super.key, required this.kind});
  @override
  Widget build(BuildContext context) {
    final p = pal(context);
    final az = kind == 'azkar';
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Glass(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
        child: Column(children: [
          if (az) svgIcon(tab_azkar, size: 56, color: arrow) else const MoonMini(size: 96),
          const SizedBox(height: 14),
          Text(app.L(az ? 'pAzkar' : 'pMoon'), style: ts(22, w: FontWeight.w700, c: p.fg)),
          const SizedBox(height: 6),
          Text(app.en ? 'Coming in the next update' : 'يوصل في التحديث الجاي بإذن الله', textAlign: TextAlign.center, style: ts(15, c: p.dim, h: 1.6)),
        ]),
      ),
    );
  }
}
