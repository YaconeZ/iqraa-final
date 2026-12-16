/// Muezzines disponibles y de dónde salen sus grabaciones.
///
/// Fuente: colección pública «Kiwifu/adhan-mp3» (https://github.com/Kiwifu/adhan-mp3), que se
/// declara de uso libre y gratuito para apps islámicas y software de horarios de oración. La app
/// NO incluye ni inventa audio: cuando el usuario elige un muezzin, descarga SUS grabaciones de
/// ese repositorio y las guarda en el teléfono para que suenen sin Internet.
/// Los derechos de las grabaciones originales son de sus autores; la declaración de «uso libre» es
/// la del propietario del repositorio y la app no puede comprobarla.
library;

class Muezzin {
  final String id;
  final String nameEn;
  final String nameAr;
  final String initials; // identificación visual: no hay fuente autorizada de imágenes

  /// Fragmentos del nombre de archivo que identifican sus grabaciones en el repositorio
  /// (nombre latino y nombre árabe, según el formato `Nombre_Latino_(الاسم_العربي).mp3`).
  final List<String> fileKeys;
  const Muezzin(this.id, this.nameEn, this.nameAr, this.initials, this.fileKeys);
}

const String kDefaultMuezzin = 'alafasy';

const List<Muezzin> kMuezzins = [
  Muezzin('alafasy', 'Mishary Rashid Alafasy', 'مشاري راشد العفاسي', 'MA',
      ['Mishary_Rashid_Alafasy', 'مشاري_راشد_العفاسي']),
  Muezzin('abdulbasit', 'Abdul Basit Abdus Samad', 'عبد الباسط عبد الصمد', 'AB',
      ['Abdulbasit_Abdusamad', 'عبد_الباسط_عبد_الصمد']),
  Muezzin('hussary', 'Mahmoud Khalil Al-Hussary', 'محمود خليل الحصري', 'MH',
      ['Mahmoud_Khalil_Al_Hussary', 'محمود_خليل_الحصري']),
  Muezzin('minshawi', 'Muhammad Siddiq Al-Minshawi', 'محمد صديق المنشاوي', 'MM',
      ['Mohamed_Siddiq_El-Minshawi', 'محمد_صديق_المنشاوي']),
];

Muezzin muezzinById(String id) => kMuezzins.firstWhere((m) => m.id == id, orElse: () => kMuezzins.first);

/// Lista de archivos del repositorio (la API de GitHub devuelve hasta 1000 por carpeta).
const String kAdhanRepoApi = 'https://api.github.com/repos/Kiwifu/adhan-mp3/contents/';

/// Alternativas opcionales (tienen prioridad sobre el repositorio):
///  - un archivo incluido en la app: `assets/adhan/<id>.mp3`
///  - una URL directa: {'alafasy': 'https://…/alafasy.mp3'}
const Map<String, String> kMuezzinUrls = <String, String>{};

class RepoFile {
  final String name;
  final String url;
  final int size;
  const RepoFile(this.name, this.url, this.size);
}

class AdhanFileChoice {
  final RepoFile? regular; // para Dhuhr, Asr, Maghrib e Isha
  final RepoFile? fajr; // versión de Fajr (con «الصلاة خير من النوم»), si existe
  const AdhanFileChoice(this.regular, this.fajr);
}

bool _matches(String name, Muezzin m) {
  final lower = name.toLowerCase();
  return m.fileKeys.any((k) => name.contains(k) || lower.contains(k.toLowerCase()));
}

/// Elige, de la lista del repositorio, el Adhan normal (el de número más bajo) y el de Fajr
/// de un muezzin, por su nombre. Función pura: se prueba sin red.
AdhanFileChoice selectAdhanFiles(List<Map<String, dynamic>> listing, Muezzin m) {
  final files = <RepoFile>[];
  for (final e in listing) {
    if (e['type'] != 'file') continue;
    final name = (e['name'] as String?) ?? '';
    final url = (e['download_url'] as String?) ?? '';
    if (!name.toLowerCase().endsWith('.mp3') || url.isEmpty || !_matches(name, m)) continue;
    files.add(RepoFile(name, url, (e['size'] as num?)?.toInt() ?? 0));
  }
  bool isFajr(String n) => n.contains('Fajr') || n.contains('فجر');
  int order(String n) {
    final r = RegExp(r'_(\d+)_').firstMatch(n);
    return r == null ? 0 : int.parse(r.group(1)!);
  }

  int cmp(RepoFile a, RepoFile b) {
    final o = order(a.name).compareTo(order(b.name));
    return o != 0 ? o : a.name.compareTo(b.name);
  }

  final regular = files.where((f) => !isFajr(f.name)).toList()..sort(cmp);
  final fajr = files.where((f) => isFajr(f.name)).toList()..sort(cmp);
  return AdhanFileChoice(regular.isEmpty ? null : regular.first, fajr.isEmpty ? null : fajr.first);
}
