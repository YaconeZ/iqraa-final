import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/recitation.dart';
import '../domain/riwaya.dart';
import 'quran_catalog.dart';
import 'quran_prefs.dart';

/// Recitadores de una riwaya (solo los de ESA riwaya), con los que tienen resaltado primero.
final recitationsProvider = FutureProvider.family<List<Recitation>, Riwaya>(
  (ref, riwaya) => ref.watch(quranCatalogProvider).recitations(riwaya),
);

/// Recitador en uso para una riwaya: el elegido si sigue disponible, si no el primero.
final currentRecitationProvider = Provider.family<AsyncValue<Recitation?>, Riwaya>((ref, riwaya) {
  final list = ref.watch(recitationsProvider(riwaya));
  final saved = ref.watch(selectedMoshafProvider(riwaya));
  return list.whenData<Recitation?>((items) {
    if (items.isEmpty) return null;
    return items.firstWhere((r) => r.moshafId == saved, orElse: () => items.first);
  });
});

/// Nombres de sura traducidos (para mostrar junto al nombre árabe); vacío si no hay red.
final suraTranslationsProvider = FutureProvider.family<Map<int, String>, String>(
  (ref, language) => ref.watch(quranCatalogProvider).suraNames(language),
);
