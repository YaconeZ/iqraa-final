import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../domain/mushaf.dart';

class _Word {
  final int ayah;
  final String text;
  final TextPainter tp;
  double left = 0;
  _Word(this.ayah, this.text, this.tp);
  double get width => tp.width;
}

class _Group {
  final int ayah;
  double left, right;
  _Group(this.ayah, this.left, this.right);
}

/// Una línea del Mushaf ya medida y colocada: las palabras se reparten de derecha a
/// izquierda y, si la línea es larga, se justifican a todo el ancho como en el Mushaf impreso.
class _LineLayout {
  final List<_Word> words;
  final List<_Group> groups;
  final double design, scale, gap;
  const _LineLayout(this.words, this.groups, this.design, this.scale, this.gap);

  factory _LineLayout.build({
    required TextLine line,
    required String family,
    required double fontSize,
    required Color color,
    required double width,
  }) {
    final style = TextStyle(fontFamily: family, fontSize: fontSize, color: color);
    TextPainter measure(String t) =>
        TextPainter(text: TextSpan(text: t, style: style), textDirection: TextDirection.rtl)..layout();
    final words = <_Word>[
      for (final seg in line.segments)
        for (final w in seg.text.split(' '))
          if (w.isNotEmpty) _Word(seg.ayah, w, measure(w)),
    ];
    if (words.isEmpty) return _LineLayout(words, const [], width, 1, 0);
    final spaceTp = measure(' ');
    final space = math.max(spaceTp.width, fontSize * 0.22);
    spaceTp.dispose();
    final n = words.length;
    var sum = 0.0;
    for (final w in words) {
      sum += w.width;
    }
    final natural = sum + (n - 1) * space;
    var design = width, gap = space, start = 0.0;
    if (n > 1 && natural >= width * 0.78) {
      // Línea larga: se justifica (se estiran los espacios; si no cabe, se encoge un poco).
      design = math.max(width, sum + (n - 1) * space * 0.5);
      gap = (design - sum) / (n - 1);
    } else {
      // Línea corta (final de sura…): centrada, con el espacio natural.
      design = math.max(width, natural);
      start = (design - natural) / 2;
    }
    var x = design - start; // borde derecho
    for (final w in words) {
      w.left = x - w.width;
      x = w.left - gap;
    }
    final groups = <_Group>[];
    for (final w in words) {
      final r = w.left + w.width;
      if (groups.isNotEmpty && groups.last.ayah == w.ayah) {
        groups.last.left = math.min(groups.last.left, w.left);
        groups.last.right = math.max(groups.last.right, r);
      } else {
        groups.add(_Group(w.ayah, w.left, r));
      }
    }
    final pad = gap / 2;
    for (final g in groups) {
      g.left = math.max(0.0, g.left - pad);
      g.right = math.min(design, g.right + pad);
    }
    return _LineLayout(words, groups, design, width / design, gap);
  }

  /// Aleya de la palabra más cercana a la posición horizontal [dx] (en píxeles de pantalla).
  int? ayahAt(double dx) {
    if (words.isEmpty) return null;
    final x = dx / scale;
    _Word? best;
    var bestDist = double.infinity;
    for (final w in words) {
      final d = x < w.left ? w.left - x : (x > w.left + w.width ? x - (w.left + w.width) : 0.0);
      if (d < bestDist) {
        bestDist = d;
        best = w;
      }
    }
    return best?.ayah;
  }

  void dispose() {
    for (final w in words) {
      w.tp.dispose();
    }
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.layout,
    required this.sura,
    required this.active,
    required this.selected,
    required this.activeColor,
    required this.selectedColor,
  }) : super(repaint: active);

  final _LineLayout layout;
  final int sura;
  final ValueListenable<AyahRef?> active;
  final AyahRef? selected;
  final Color activeColor, selectedColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(layout.scale);
    final h = size.height / layout.scale;
    final act = active.value;
    for (final w in layout.words) {
      final ref = AyahRef(sura, w.ayah);
      final c = act == ref ? activeColor : (selected == ref ? selectedColor : null);
      if (c == null) {
        w.tp.paint(canvas, Offset(w.left, (h - w.tp.height) / 2));
      } else {
        final span = w.tp.text as TextSpan;
        final tp = TextPainter(
          text: TextSpan(text: w.text, style: span.style?.copyWith(color: c)),
          textDirection: TextDirection.rtl,
        )..layout();
        tp.paint(canvas, Offset(w.left, (h - tp.height) / 2));
        tp.dispose();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.layout != layout ||
      old.selected != selected ||
      old.sura != sura ||
      old.activeColor != activeColor ||
      old.selectedColor != selectedColor;
}

/// Línea de texto del Mushaf: justificada, con la aleya que suena resaltada y táctil por aleya.
class JustifiedLine extends StatefulWidget {
  final TextLine line;
  final String family;
  final double fontSize, width, height;
  final Color color, activeColor, selectedColor;
  final ValueListenable<AyahRef?> active;
  final AyahRef? selected;
  final void Function(AyahRef)? onAyahTap;
  final VoidCallback onBlankTap;

  const JustifiedLine({
    super.key,
    required this.line,
    required this.family,
    required this.fontSize,
    required this.width,
    required this.height,
    required this.color,
    required this.activeColor,
    required this.selectedColor,
    required this.active,
    required this.selected,
    required this.onAyahTap,
    required this.onBlankTap,
  });

  @override
  State<JustifiedLine> createState() => _JustifiedLineState();
}

class _JustifiedLineState extends State<JustifiedLine> {
  late _LineLayout _layout = _make();

  _LineLayout _make() => _LineLayout.build(
        line: widget.line,
        family: widget.family,
        fontSize: widget.fontSize,
        color: widget.color,
        width: widget.width,
      );

  @override
  void didUpdateWidget(JustifiedLine old) {
    super.didUpdateWidget(old);
    if (old.line != widget.line ||
        old.family != widget.family ||
        old.fontSize != widget.fontSize ||
        old.width != widget.width ||
        old.color != widget.color) {
      final previous = _layout;
      _layout = _make();
      previous.dispose();
    }
  }

  @override
  void dispose() {
    _layout.dispose();
    super.dispose();
  }

  void _onTap(TapUpDetails d) {
    final cb = widget.onAyahTap;
    final ayah = _layout.ayahAt(d.localPosition.dx);
    if (cb != null && ayah != null) {
      cb(AyahRef(widget.line.sura, ayah));
    } else {
      widget.onBlankTap();
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: _onTap,
        child: CustomPaint(
          size: Size(widget.width, widget.height),
          painter: _LinePainter(
            layout: _layout,
            sura: widget.line.sura,
            active: widget.active,
            selected: widget.selected,
            activeColor: widget.activeColor,
            selectedColor: widget.selectedColor,
          ),
        ),
      );
}
