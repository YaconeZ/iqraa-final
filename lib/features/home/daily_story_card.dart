import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/widgets/app_card.dart';
import 'prophet_stories.dart';

const _gold = Color(0xFFE6C36A);
const _goldLight = Color(0xFFF7E3A6);
const _goldDeep = Color(0xFFB8892F);

/// Elige una historia al azar, fija durante todo el día (semilla = fecha).
ProphetStory storyForDay(DateTime day) {
  final seed = day.year * 10000 + day.month * 100 + day.day;
  return prophetStories[Random(seed).nextInt(prophetStories.length)];
}

/// Tarjeta liquid glass con la historia del día, en dorado y fuente Amiri.
class DailyStoryCard extends StatelessWidget {
  final DateTime day;
  final String languageCode;
  const DailyStoryCard({super.key, required this.day, required this.languageCode});

  @override
  Widget build(BuildContext context) {
    final s = storyForDay(day);
    final ar = languageCode == 'ar';
    final base = GoogleFonts.amiri(color: _goldLight, height: 1.7);

    Widget goldText(String text, TextStyle style) => ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [_goldLight, _gold, _goldDeep],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(r),
          child: Text(text, textAlign: TextAlign.center, style: style),
        );

    return AppCard(
      radius: 32,
      // Usa el cristal Flutter para evitar cierres nativos al crear un segundo
      // LiquidGlassView sobre el FlutterView en algunos dispositivos ARM64.
      nativeGlass: false,
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
      child: Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ar ? '✦ قصة اليوم ✦' : '✦ Historia del día ✦',
              textAlign: TextAlign.center,
              style: base.copyWith(fontSize: 13, color: _gold.withOpacity(0.8), letterSpacing: ar ? 0 : 1.5),
            ),
            const SizedBox(height: 6),
            goldText(ar ? s.titleAr : s.titleEs,
                base.copyWith(fontSize: 24, fontWeight: FontWeight.w700, height: 1.4)),
            const SizedBox(height: 10),
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 40),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  _gold.withOpacity(0), _gold.withOpacity(0.7), _gold.withOpacity(0),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              ar ? s.textAr : s.textEs,
              textAlign: TextAlign.center,
              style: base.copyWith(fontSize: ar ? 19 : 17),
            ),
            const SizedBox(height: 14),
            goldText(ar ? 'العبرة' : 'La enseñanza',
                base.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
            Text(
              ar ? s.lessonAr : s.lessonEs,
              textAlign: TextAlign.center,
              style: base.copyWith(fontSize: ar ? 17 : 15, color: _gold, fontStyle: ar ? null : FontStyle.italic),
            ),
          ],
        ),
      ),
    );
  }
}
