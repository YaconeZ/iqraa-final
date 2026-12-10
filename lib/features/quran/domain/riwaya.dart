/// Las dos recitaciones que ofrece Iqra. Cada una tiene su propio Mushaf (JSON generado
/// con tool/build_quran_data.py), su propia fuente KFGQPC y su propio recuento de
/// aleyas: NO se pueden mezclar (Warsh numera distinto que Hafs).
enum Riwaya {
  warsh(
    id: 'warsh',
    nameAr: 'ورش عن نافع',
    nameLatin: 'Warsh ‘an Nafi‘',
    fontFamily: 'KFGQPCWarsh',
    fontAsset: 'assets/fonts/quran/KFGQPC_Warsh_V30.ttf',
    asset: 'assets/quran/mushaf_warsh.json',
    ayahCount: 6214,
    apiKeyword: 'ورش',
  ),
  hafs(
    id: 'hafs',
    nameAr: 'حفص عن عاصم',
    nameLatin: 'Hafs ‘an Asim',
    fontFamily: 'KFGQPCHafs',
    fontAsset: 'assets/fonts/quran/KFGQPC_Hafs_V30.ttf',
    asset: 'assets/quran/mushaf_hafs.json',
    ayahCount: 6236,
    apiKeyword: 'حفص',
  );

  const Riwaya({
    required this.id,
    required this.nameAr,
    required this.nameLatin,
    required this.fontFamily,
    required this.fontAsset,
    required this.asset,
    required this.ayahCount,
    required this.apiKeyword,
  });

  /// Valor que se guarda en las preferencias.
  final String id;
  final String nameAr;
  final String nameLatin;

  /// Familia de la fuente KFGQPC de esta recitación (se registra al cargar el Mushaf).
  final String fontFamily;
  final String fontAsset;
  final String asset;

  /// Total de aleyas; se comprueba al cargar el Mushaf.
  final int ayahCount;

  /// Palabra con la que MP3Quran nombra esta recitación («حفص عن عاصم», «ورش عن نافع…»).
  final String apiKeyword;

  /// ¿El nombre de una recitación de la API es de ESTA riwaya y de ninguna otra?
  /// Es la comprobación que impide mezclar un audio de Hafs con texto de Warsh.
  bool matchesApiName(String name) =>
      name.contains(apiKeyword) &&
      values.where((r) => r != this).every((r) => !name.contains(r.apiKeyword));

  static Riwaya? fromId(String? id) {
    for (final r in values) {
      if (r.id == id) return r;
    }
    return null;
  }
}
