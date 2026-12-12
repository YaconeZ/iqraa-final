/// Muezzines disponibles. Los audios NO se generan ni se imitan: tienen que ser grabaciones
/// auténticas con permiso de uso. Esta lista solo identifica a cada muezzin; de dónde sale su
/// audio se configura aparte (ver abajo).
class Muezzin {
  final String id;
  final String nameEn;
  final String nameAr;
  final String initials; // identificación visual: no hay fuente autorizada de imágenes
  const Muezzin(this.id, this.nameEn, this.nameAr, this.initials);
}

const String kDefaultMuezzin = 'alafasy';

const List<Muezzin> kMuezzins = [
  Muezzin('alafasy', 'Mishary Rashid Alafasy', 'مشاري راشد العفاسي', 'MA'),
  Muezzin('abdulbasit', 'Abdul Basit Abdus Samad', 'عبد الباسط عبد الصمد', 'AB'),
  Muezzin('hussary', 'Mahmoud Khalil Al-Hussary', 'محمود خليل الحصري', 'MH'),
  Muezzin('minshawi', 'Muhammad Siddiq Al-Minshawi', 'محمد صديق المنشاوي', 'MM'),
];

Muezzin muezzinById(String id) => kMuezzins.firstWhere((m) => m.id == id, orElse: () => kMuezzins.first);

/// FUENTES DE AUDIO — pendiente de decidir por el propietario de la app.
///
/// Aquí no hay ninguna URL a propósito: no he podido comprobar la autenticidad ni los derechos
/// de ninguna grabación, y la app no debe inventar ni suponer una. Hay dos formas de activar
/// un muezzin (se pueden combinar; el archivo incluido en la app tiene prioridad):
///
///  1. Incluir el archivo en la app: `assets/adhan/<id>.mp3` (por ejemplo `assets/adhan/alafasy.mp3`).
///     «Descargar» lo copia al almacenamiento local y suena sin Internet.
///  2. Poner aquí una URL https directa a un .mp3 de una fuente autorizada:
///        const Map<String, String> kMuezzinUrls = {'alafasy': 'https://…/alafasy.mp3'};
///     «Descargar» lo guarda en el teléfono; sin descargar, suena por streaming (necesita conexión).
const Map<String, String> kMuezzinUrls = <String, String>{};
