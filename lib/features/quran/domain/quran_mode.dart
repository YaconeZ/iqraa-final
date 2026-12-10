/// Los tres modos de uso del Corán. [path] es el último tramo de la ruta (/quran/<path>).
enum QuranMode {
  visual('visual'),
  audiovisual('audiovisual'),
  audio('audio');

  const QuranMode(this.path);
  final String path;

  static QuranMode fromPath(String? p) =>
      values.firstWhere((m) => m.path == p, orElse: () => QuranMode.visual);
}
