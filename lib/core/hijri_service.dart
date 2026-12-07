import 'package:hijri/hijri_calendar.dart';

enum HijriMethod { ummAlQura, civil }

// Una sola instancia: la conversión es pura y no necesita crear objetos por cada celda.
final _hc = HijriCalendar();

class HDate {
  final int y, m, d;
  const HDate(this.y, this.m, this.d);
}

const _monthsEs = [
  'Muharram', 'Safar', "Rabi' al-awwal", "Rabi' al-zani", 'Yumada al-ula', 'Yumada al-ajira',
  'Rayab', "Sha'ban", 'Ramadán', 'Shawwal', "Dhu al-qa'da", 'Dhu al-hiyya'
];
const _monthsAr = [
  'محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة',
  'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة'
];

String hijriMonthName(int month, String languageCode) =>
    (languageCode == 'ar' ? _monthsAr : _monthsEs)[month - 1];

/// Conversión Hijri <-> gregoriano con método seleccionable y ajuste manual de días.
class HijriService {
  final HijriMethod method;
  final int adjust;
  const HijriService(this.method, this.adjust);

  @override
  bool operator ==(Object o) => o is HijriService && o.method == method && o.adjust == adjust;
  @override
  int get hashCode => Object.hash(method, adjust);

  HDate fromGregorian(DateTime g) =>
      _rawFrom(DateTime(g.year, g.month, g.day + adjust, 12));

  DateTime toGregorian(int y, int m, int d) {
    final g = _rawTo(y, m, d);
    return DateTime(g.year, g.month, g.day - adjust);
  }

  int daysInMonth(int y, int m) {
    final a = _rawTo(y, m, 1);
    final b = _rawTo(m == 12 ? y + 1 : y, m == 12 ? 1 : m + 1, 1);
    return DateTime.utc(b.year, b.month, b.day)
        .difference(DateTime.utc(a.year, a.month, a.day))
        .inDays;
  }

  HDate _rawFrom(DateTime g) {
    if (method == HijriMethod.ummAlQura) {
      final h = HijriCalendar.fromDate(g);
      return HDate(h.hYear, h.hMonth, h.hDay);
    }
    return _civilFromGregorian(g);
  }

  DateTime _rawTo(int y, int m, int d) {
    if (method == HijriMethod.ummAlQura) {
      final g = _hc.hijriToGregorian(y, m, d);
      return DateTime(g.year, g.month, g.day, 12);
    }
    return _civilToGregorian(y, m, d);
  }
}

// ---- Calendario islámico civil (tabular, época viernes) ----
const _epoch = 1948439.5;

double _civilToJd(int y, int m, int d) =>
    d + (29.5 * (m - 1)).ceil() + (y - 1) * 354 + ((3 + 11 * y) / 30).floor() + _epoch - 1;

HDate _civilFromGregorian(DateTime g) {
  final jd = DateTime.utc(g.year, g.month, g.day).millisecondsSinceEpoch / 86400000 + 2440587.5;
  final y = ((30 * (jd - _epoch) + 10646) / 10631).floor();
  var m = ((jd - (29 + _civilToJd(y, 1, 1))) / 29.5).ceil() + 1;
  if (m > 12) m = 12;
  final d = (jd - _civilToJd(y, m, 1)).round() + 1;
  return HDate(y, m, d);
}

DateTime _civilToGregorian(int y, int m, int d) {
  final jd = _civilToJd(y, m, d);
  final dt = DateTime.utc(1970).add(Duration(days: (jd - 2440587.5).round()));
  return DateTime(dt.year, dt.month, dt.day, 12);
}

/// Festividades (mes, día, clave). Todas son fechas calculadas.
const hijriEvents = <(int, int, String)>[
  (1, 1, 'newYear'),
  (1, 10, 'ashura'),
  (3, 12, 'mawlid'),
  (9, 1, 'ramadan'),
  (9, 27, 'laylat'),
  (10, 1, 'eidFitr'),
  (12, 9, 'arafah'),
  (12, 10, 'eidAdha'),
];

List<String> eventsOn(HDate h) =>
    [for (final e in hijriEvents) if (e.$1 == h.m && e.$2 == h.d) e.$3];
