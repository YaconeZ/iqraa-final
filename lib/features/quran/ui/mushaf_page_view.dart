import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../domain/mushaf.dart';
import 'justified_line.dart';
import 'mushaf_colors.dart';

class _Metrics {
  final double maxWidth100, heightRatio;
  const _Metrics(this.maxWidth100, this.heightRatio);
}

final Map<String, _Metrics> _metricsCache = {};

/// Ancho de la línea más larga de la página y altura relativa del texto, medidos a tamaño 100
/// con la fuente real de la recitación. Con eso se elige un tamaño que llene el ancho.
_Metrics _metrics(MushafData data, MushafPage page) {
  final key = '${data.riwaya.id}|${page.number}';
  return _metricsCache[key] ??= () {
    final style = TextStyle(fontFamily: data.riwaya.fontFamily, fontSize: 100);
    var maxW = 1.0, ratio = 1.4;
    for (final l in page.lines) {
      final t = l is TextLine ? l.text : (l is BasmalaLine ? l.text : null);
      if (t == null) continue;
      final tp = TextPainter(text: TextSpan(text: t, style: style), textDirection: TextDirection.rtl)
        ..layout();
      maxW = math.max(maxW, tp.width);
      ratio = math.max(ratio, tp.height / 100);
      tp.dispose();
    }
    return _Metrics(maxW, ratio);
  }();
}

/// Una página del Mushaf (15 líneas; 8 en las dos primeras) con las líneas y los saltos del
/// documento original. Se dibuja a pantalla completa, sin barras.
class MushafPageView extends StatelessWidget {
  final MushafData data;
  final int pageNumber;
  final MushafColors colors;
  final ValueListenable<AyahRef?> active;
  final AyahRef? selected;
  final void Function(AyahRef)? onAyahTap;
  final VoidCallback onBlankTap;

  const MushafPageView({
    super.key,
    required this.data,
    required this.pageNumber,
    required this.colors,
    required this.active,
    required this.selected,
    required this.onAyahTap,
    required this.onBlankTap,
  });

  @override
  Widget build(BuildContext context) {
    final page = data.pages[pageNumber - 1];
    final family = data.riwaya.fontFamily;
    final inset = MediaQuery.paddingOf(context);
    return LayoutBuilder(builder: (context, c) {
      const hPad = 14.0;
      final top = inset.top + 8, bottom = inset.bottom + 30;
      final width = math.max(120.0, c.maxWidth - 2 * hPad);
      final lineH = math.max(20.0, (c.maxHeight - top - bottom) / 15);
      final m = _metrics(data, page);
      final fontSize = math.min(100 * width * 0.985 / m.maxWidth100, lineH / m.heightRatio);
      Widget lineWidget(MushafLine l) {
        switch (l) {
          case HeaderLine h:
            return _SuraBanner(
              title: data.surah(h.sura).title,
              family: family,
              fontSize: fontSize * 1.05,
              height: lineH,
              colors: colors,
            );
          case BasmalaLine b:
            return SizedBox(
              height: lineH,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onBlankTap,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(b.text,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(fontFamily: family, fontSize: fontSize, color: colors.text)),
                  ),
                ),
              ),
            );
          case TextLine t:
            return SizedBox(
              height: lineH,
              child: JustifiedLine(
                line: t,
                family: family,
                fontSize: fontSize,
                width: width,
                height: lineH,
                color: colors.text,
                activeColor: colors.active,
                selectedColor: colors.selected,
                active: active,
                selected: selected,
                onAyahTap: onAyahTap,
                onBlankTap: onBlankTap,
              ),
            );
        }
      }

      return Stack(children: [
        Positioned.fill(
          child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: onBlankTap),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, top, hPad, bottom),
          child: Column(
            mainAxisAlignment: page.lines.length < 15 ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [for (final l in page.lines) lineWidget(l)],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: inset.bottom + 6,
          child: Center(
            child: Text(toArabicDigits(pageNumber),
                style: TextStyle(color: colors.text.withOpacity(0.55), fontSize: 14)),
          ),
        ),
      ]);
    });
  }
}

class _SuraBanner extends StatelessWidget {
  final String title, family;
  final double fontSize, height;
  final MushafColors colors;
  const _SuraBanner({
    required this.title,
    required this.family,
    required this.fontSize,
    required this.height,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Container(
          margin: EdgeInsets.symmetric(vertical: height * 0.1),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.ornament.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: colors.ornament.withOpacity(0.7), width: 1.2),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: family, fontSize: fontSize, color: colors.ornament)),
          ),
        ),
      );
}
