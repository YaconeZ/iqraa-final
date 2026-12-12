/// Identidad cromática de la flor. Dart puro (sin Flutter), por eso se puede probar.
///
/// Todas las flores son de la MISMA especie y geometría; esto solo decide los COLORES DE LOS
/// PÉTALOS. Tallo, hojas y tierra no se leen de aquí (son constantes botánicas del pintor).
///
/// La identidad se genera una vez, se guarda y no cambia nunca. Antes de asignarla se comprueba
/// en un [IdentityRegistry]. OJO: la unicidad solo es real si ese registro es compartido entre
/// cuentas (servidor); el registro local de esta versión solo conoce las identidades de este
/// dispositivo (ver [IdentityRegistry.isGlobal]).
library;

import 'dart:math' as math;

class PaletteColor {
  final String id;
  final String nameEs;
  final int argb;
  const PaletteColor(this.id, this.nameEs, this.argb);
}

/// Los 24 colores iniciales.
const List<PaletteColor> kFlowerPalette = [
  PaletteColor('rosa', 'Rosa', 0xFFE88BAA),
  PaletteColor('rojo', 'Rojo', 0xFFD94B55),
  PaletteColor('blanco', 'Blanco', 0xFFF4F0E8),
  PaletteColor('amarillo', 'Amarillo', 0xFFF4CE54),
  PaletteColor('naranja', 'Naranja', 0xFFED9852),
  PaletteColor('violeta', 'Violeta', 0xFF9870C9),
  PaletteColor('lila', 'Lila', 0xFFC5A0DE),
  PaletteColor('azul', 'Azul', 0xFF719CD9),
  PaletteColor('turquesa', 'Turquesa', 0xFF55C7C0),
  PaletteColor('coral', 'Coral', 0xFFF08079),
  PaletteColor('magenta', 'Magenta', 0xFFCF579E),
  PaletteColor('lavanda', 'Lavanda', 0xFFA99BEA),
  PaletteColor('melocoton', 'Melocotón', 0xFFF5B89B),
  PaletteColor('champan', 'Champán', 0xFFE8D2A0),
  PaletteColor('carmesi', 'Carmesí', 0xFFA9274E),
  PaletteColor('indigo', 'Índigo', 0xFF5058A8),
  PaletteColor('borgona', 'Borgoña', 0xFF702B48),
  PaletteColor('esmeralda', 'Esmeralda', 0xFF278B66),
  PaletteColor('zafiro', 'Zafiro', 0xFF285DAA),
  PaletteColor('rubi', 'Rubí', 0xFFB51E3C),
  PaletteColor('orquidea', 'Orquídea', 0xFFB65BCB),
  PaletteColor('aguamarina', 'Aguamarina', 0xFF83D8C8),
  PaletteColor('granate', 'Granate', 0xFF713047),
  PaletteColor('dorado', 'Dorado', 0xFFD4AD45),
];

PaletteColor paletteColor(String id) => kFlowerPalette.firstWhere((c) => c.id == id);

// ---------------------------------------------------------------- color

int _r(int c) => (c >> 16) & 0xFF;
int _g(int c) => (c >> 8) & 0xFF;
int _b(int c) => c & 0xFF;
int _c8(int v) => v < 0 ? 0 : (v > 255 ? 255 : v);
int _rgb(int r, int g, int b) => 0xFF000000 | (_c8(r) << 16) | (_c8(g) << 8) | _c8(b);

int lerpArgb(int a, int b, double t) => _rgb(
      (_r(a) + (_r(b) - _r(a)) * t).round(),
      (_g(a) + (_g(b) - _g(a)) * t).round(),
      (_b(a) + (_b(b) - _b(a)) * t).round(),
    );

/// (matiz 0-360, saturación 0-1, luminosidad 0-1)
(double, double, double) hslOf(int c) {
  final r = _r(c) / 255, g = _g(c) / 255, b = _b(c) / 255;
  final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
  final l = (mx + mn) / 2;
  final d = mx - mn;
  var h = 0.0, s = 0.0;
  if (d > 1e-9) {
    s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
    if (mx == r) {
      h = (g - b) / d + (g < b ? 6 : 0);
    } else if (mx == g) {
      h = (b - r) / d + 2;
    } else {
      h = (r - g) / d + 4;
    }
    h *= 60;
  }
  return (h, s, l);
}

int hslToArgb(double h, double s, double l) {
  double f(double n) {
    final k = (n + h / 30) % 12;
    final a = s * math.min(l, 1 - l);
    return l - a * math.max(-1.0, math.min(k - 3, math.min(9 - k, 1.0)));
  }

  return _rgb((f(0) * 255).round(), (f(8) * 255).round(), (f(4) * 255).round());
}

/// CIELAB (D65). Se usa para medir diferencias de color.
(double, double, double) labOf(int c) {
  double lin(int v) {
    final x = v / 255;
    return x <= 0.04045 ? x / 12.92 : math.pow((x + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = lin(_r(c)), g = lin(_g(c)), b = lin(_b(c));
  final x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047;
  final y = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  final z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883;
  double f(double t) => t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
  final fx = f(x), fy = f(y), fz = f(z);
  return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz));
}

double deltaE(int a, int b) {
  final p = labOf(a), q = labOf(b);
  final dl = p.$1 - q.$1, da = p.$2 - q.$2, db = p.$3 - q.$3;
  return math.sqrt(dl * dl + da * da + db * db);
}

double _hueDiff(int a, int b) {
  final d = (hslOf(a).$1 - hslOf(b).$1).abs() % 360;
  return math.min(d, 360 - d);
}

// ---------------------------------------------------------------- armonía

/// Neutros que acompañan a casi cualquier tono sin chocar.
const Set<String> _neutrals = {'blanco', 'champan'};

/// Parejas de tonos alejados que sí aparecen en flores reales (pensamientos, violetas…).
final Set<String> _naturalFar = {
  for (final p in const [
    ['violeta', 'amarillo'],
    ['violeta', 'dorado'],
    ['lila', 'amarillo'],
    ['lila', 'champan'],
    ['lavanda', 'champan'],
    ['lavanda', 'amarillo'],
    ['azul', 'champan'],
    ['indigo', 'dorado'],
  ])
    _pairKey(p[0], p[1]),
};

String _pairKey(String a, String b) => a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

const double kMinDeltaE = 9.0; // por debajo, el degradado apenas se aprecia
const double kMaxHueDiff = 55.0; // tonos vecinos (análogos)
const double kMaxTripleHueSpan = 110.0;

/// ¿Dos colores de la paleta quedan naturales juntos en un degradado?
bool pairIsHarmonious(String a, String b) {
  if (a == b) return false;
  final ca = paletteColor(a).argb, cb = paletteColor(b).argb;
  if (deltaE(ca, cb) < kMinDeltaE) return false;
  if (a == 'blanco' || b == 'blanco') return true;
  final aN = _neutrals.contains(a), bN = _neutrals.contains(b);
  if (aN || bN) {
    // El champán (neutro cálido) acompaña a tonos cálidos o violáceos.
    final h = hslOf(paletteColor(aN ? b : a).argb).$1;
    return h <= 75 || h >= 240;
  }
  if (_naturalFar.contains(_pairKey(a, b))) return true;
  return _hueDiff(ca, cb) <= kMaxHueDiff;
}

/// Un conjunto de 1 a 3 colores es armonioso si todas sus parejas lo son y, en los tríos,
/// los tonos cromáticos caben en un arco estrecho (nada de arcoíris).
bool isHarmonious(List<String> ids) {
  if (ids.length == 1) return true;
  for (var i = 0; i < ids.length; i++) {
    for (var j = i + 1; j < ids.length; j++) {
      if (!pairIsHarmonious(ids[i], ids[j])) return false;
    }
  }
  if (ids.length == 3) {
    final hs = [for (final id in ids) if (!_neutrals.contains(id)) hslOf(paletteColor(id).argb).$1]..sort();
    if (hs.length > 1) {
      var maxGap = 0.0;
      for (var i = 0; i < hs.length; i++) {
        final gap = (hs[(i + 1) % hs.length] - hs[i]) % 360;
        maxGap = math.max(maxGap, gap);
      }
      if (360 - maxGap > kMaxTripleHueSpan) return false;
    }
  }
  return true;
}

final List<List<String>> kHarmoniousPairs = () {
  final out = <List<String>>[];
  for (var i = 0; i < kFlowerPalette.length; i++) {
    for (var j = i + 1; j < kFlowerPalette.length; j++) {
      final p = [kFlowerPalette[i].id, kFlowerPalette[j].id];
      if (isHarmonious(p)) out.add(p);
    }
  }
  return out;
}();

final List<List<String>> kHarmoniousTriples = () {
  final out = <List<String>>[];
  final n = kFlowerPalette.length;
  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      for (var k = j + 1; k < n; k++) {
        final t = [kFlowerPalette[i].id, kFlowerPalette[j].id, kFlowerPalette[k].id];
        if (isHarmonious(t)) out.add(t);
      }
    }
  }
  return out;
}();

// ---------------------------------------------------------------- identidad

/// Cómo se reparten los colores por los pétalos (solo afecta a los pétalos).
enum PetalGradient {
  solid, // un único color (con el sombreado natural común a todas)
  radial, // del centro hacia el exterior
  baseTip, // de la base del pétalo a la punta
  lengthwise, // transición a lo largo de toda la corola, de arriba abajo
  edge, // cuerpo de un color y borde de otro
  progressive, // cambio gradual de pétalo en pétalo alrededor de la flor
  alternating, // pétalos alternos
}

/// Color de fondo translúcido del pétalo: las variaciones de intensidad se mezclan con él.
const int kPetalCream = 0xFFF7F0E6;

class FlowerIdentity {
  final List<String> colorIds; // 1 a 3 ids de la paleta, en orden de uso
  final PetalGradient kind;

  /// Variaciones controladas (enteros pequeños, para que la clave sea exacta y comparable).
  final int saturationStep; // ±4 % de saturación por paso
  final int lightnessStep; // ±2 % de luminosidad por paso
  final int intensityStep; // cuánto cubre el color al pétalo translúcido
  final int strengthStep; // cuánto se aleja cada color secundario del principal
  final int spreadStep; // posición del color intermedio (0.5 ± 0.1 por paso)

  const FlowerIdentity({
    required this.colorIds,
    required this.kind,
    this.saturationStep = 0,
    this.lightnessStep = 0,
    this.intensityStep = 0,
    this.strengthStep = 0,
    this.spreadStep = 0,
  });

  /// Clave canónica: dos identidades son la misma si y solo si tienen la misma clave.
  String get key =>
      '${kind.name}:${colorIds.join('+')}:s$saturationStep:l$lightnessStep:i$intensityStep:g$strengthStep:d$spreadStep';

  /// Identificador persistente derivado de la clave.
  String get id => 'fi_${_fnv32(key, 0x811C9DC5)}${_fnv32(key, 0x9747B28C)}';

  static String _fnv32(String s, int seed) {
    var h = seed;
    for (final u in s.codeUnits) {
      h ^= u;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  /// Colores finales (ARGB) tras aplicar las variaciones. Entre 1 y 3.
  List<int> get colors {
    final base = [for (final id in colorIds) paletteColor(id).argb];
    final strength = 0.75 + 0.125 * (strengthStep + 1); // 0.75 … 1.0
    final out = <int>[];
    for (var i = 0; i < base.length; i++) {
      var c = i == 0 ? base[0] : lerpArgb(base[0], base[i], strength);
      final (h, s, l) = hslOf(c);
      c = hslToArgb(h, (s + 0.04 * saturationStep).clamp(0.0, 1.0).toDouble(),
          (l + 0.02 * lightnessStep).clamp(0.05, 0.97).toDouble());
      c = lerpArgb(kPetalCream, c, 0.92 + 0.04 * intensityStep);
      out.add(c);
    }
    return out;
  }

  /// Posición (0-1) del color intermedio en los degradados.
  double get midStop => 0.5 + 0.1 * spreadStep;

  Map<String, dynamic> toJson() => {
        'c': colorIds,
        'k': kind.name,
        's': saturationStep,
        'l': lightnessStep,
        'i': intensityStep,
        'g': strengthStep,
        'd': spreadStep,
      };

  factory FlowerIdentity.fromJson(Map<String, dynamic> j) => FlowerIdentity(
        colorIds: [for (final c in (j['c'] as List)) c as String],
        kind: PetalGradient.values.firstWhere((k) => k.name == j['k'], orElse: () => PetalGradient.solid),
        saturationStep: (j['s'] as num?)?.toInt() ?? 0,
        lightnessStep: (j['l'] as num?)?.toInt() ?? 0,
        intensityStep: (j['i'] as num?)?.toInt() ?? 0,
        strengthStep: (j['g'] as num?)?.toInt() ?? 0,
        spreadStep: (j['d'] as num?)?.toInt() ?? 0,
      );
}

// ---------------------------------------------------------------- generador

const List<PetalGradient> _kinds = [
  PetalGradient.baseTip,
  PetalGradient.baseTip,
  PetalGradient.radial,
  PetalGradient.radial,
  PetalGradient.edge,
  PetalGradient.lengthwise,
  PetalGradient.progressive,
  PetalGradient.alternating,
];

List<String> _orient(List<String> ids, math.Random rnd) {
  final sorted = [...ids]..sort((a, b) => labOf(paletteColor(a).argb).$1.compareTo(labOf(paletteColor(b).argb).$1));
  return rnd.nextBool() ? sorted.reversed.toList() : sorted; // oscuro→claro o claro→oscuro
}

/// Genera una identidad candidata (siempre armoniosa). [range] amplía las variaciones
/// (±range pasos) cuando el catálogo básico se agota.
FlowerIdentity randomIdentity(math.Random rnd, {int range = 1}) {
  int step() => rnd.nextInt(2 * range + 1) - range;
  final r = rnd.nextDouble();
  final List<String> ids;
  if (r < 0.22) {
    ids = [kFlowerPalette[rnd.nextInt(kFlowerPalette.length)].id];
  } else if (r < 0.65) {
    ids = _orient(kHarmoniousPairs[rnd.nextInt(kHarmoniousPairs.length)], rnd);
  } else {
    ids = _orient(kHarmoniousTriples[rnd.nextInt(kHarmoniousTriples.length)], rnd);
  }
  return FlowerIdentity(
    colorIds: ids,
    kind: ids.length == 1 ? PetalGradient.solid : _kinds[rnd.nextInt(_kinds.length)],
    saturationStep: step(),
    lightnessStep: step(),
    intensityStep: step().clamp(-1, 1).toInt(),
    strengthStep: ids.length == 1 ? 0 : step().clamp(-1, 1).toInt(),
    spreadStep: ids.length == 3 ? step().clamp(-1, 1).toInt() : 0,
  );
}

// ---------------------------------------------------------------- unicidad

/// Registro de identidades ya asignadas.
abstract class IdentityRegistry {
  /// ¿La comparte con otras cuentas? Solo si es `true` se puede afirmar que la flor es única.
  bool get isGlobal;

  Future<bool> isTaken(String key);

  /// Reserva la clave para [ownerId]. Debe ser ATÓMICA en un servidor real (clave única en
  /// la base de datos). Devuelve false si ya la tenía otra cuenta.
  Future<bool> reserve(String key, String ownerId);
}

/// Registro en memoria (pruebas).
class InMemoryIdentityRegistry implements IdentityRegistry {
  final Map<String, String> owners;
  InMemoryIdentityRegistry([Map<String, String>? initial]) : owners = {...?initial};

  @override
  bool get isGlobal => false;

  @override
  Future<bool> isTaken(String key) async => owners.containsKey(key);

  @override
  Future<bool> reserve(String key, String ownerId) async {
    final current = owners[key];
    if (current != null && current != ownerId) return false;
    owners[key] = ownerId;
    return true;
  }
}

/// Genera una identidad armoniosa y NO asignada en [registry], y la reserva.
Future<FlowerIdentity> createUniqueIdentity(
  math.Random rnd,
  IdentityRegistry registry,
  String ownerId, {
  int maxAttempts = 600,
}) async {
  for (var i = 0; i < maxAttempts; i++) {
    // Pasadas las 300 primeras, se amplían las variaciones (sigue siendo natural: pasos pequeños).
    final candidate = randomIdentity(rnd, range: i < 300 ? 1 : 2);
    if (await registry.isTaken(candidate.key)) continue;
    if (await registry.reserve(candidate.key, ownerId)) return candidate;
  }
  throw StateError('No se encontró una identidad libre');
}
