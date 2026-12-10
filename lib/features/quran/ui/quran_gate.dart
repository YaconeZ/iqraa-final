import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/quran_prefs.dart';
import 'quran_modes_screen.dart';
import 'riwaya_selection_screen.dart';

/// Punto de entrada de la pestaña Corán: sin recitación guardada pide elegirla
/// (solo la primera vez); con ella entra directo a los tres modos.
class QuranGate extends ConsumerWidget {
  const QuranGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final riwaya = ref.watch(quranRiwayaProvider);
    return riwaya == null ? const RiwayaSelectionScreen() : QuranModesScreen(riwaya: riwaya);
  }
}
