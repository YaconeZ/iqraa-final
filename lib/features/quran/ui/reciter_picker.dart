import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../data/quran_prefs.dart';
import '../data/quran_providers.dart';
import '../domain/riwaya.dart';
import 'quran_strings.dart';

/// Hoja para elegir recitador. Solo aparecen los de la riwaya en uso (Warsh o Hafs).
Future<void> showReciterPicker(BuildContext context, Riwaya riwaya, {bool showHighlightHint = false}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bg2,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _ReciterSheet(riwaya: riwaya, showHighlightHint: showHighlightHint),
    );

class _ReciterSheet extends ConsumerStatefulWidget {
  final Riwaya riwaya;
  final bool showHighlightHint;
  const _ReciterSheet({required this.riwaya, required this.showHighlightHint});

  @override
  ConsumerState<_ReciterSheet> createState() => _ReciterSheetState();
}

class _ReciterSheetState extends ConsumerState<_ReciterSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = QuranStrings.of(context);
    final list = ref.watch(recitationsProvider(widget.riwaya));
    final current = ref.watch(currentRecitationProvider(widget.riwaya)).valueOrNull;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(children: [
        const SizedBox(height: 12),
        Text(s.chooseReciter, style: const TextStyle(fontSize: 18, color: AppColors.goldLight)),
        const SizedBox(height: 2),
        Text(s.ar ? widget.riwaya.nameAr : widget.riwaya.nameLatin,
            style: const TextStyle(color: AppColors.text2, fontSize: 13)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: TextField(
            onChanged: (v) => setState(() => _q = v.trim()),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: s.searchReciter,
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        if (widget.showHighlightHint)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
            child: Text(s.highlightHint, style: const TextStyle(color: AppColors.text2, fontSize: 12)),
          ),
        Expanded(
          child: list.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(s.recitersError, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => ref.invalidate(recitationsProvider(widget.riwaya)),
                    child: Text(s.retry),
                  ),
                ]),
              ),
            ),
            data: (items) {
              final shown = _q.isEmpty
                  ? items
                  : [for (final r in items) if (r.reciterName.contains(_q) || r.moshafName.contains(_q)) r];
              if (shown.isEmpty) {
                return Center(child: Text(s.noReciters, style: const TextStyle(color: AppColors.text2)));
              }
              return ListView.builder(
                controller: scroll,
                itemCount: shown.length,
                itemBuilder: (context, i) {
                  final r = shown[i];
                  final isCurrent = current?.moshafId == r.moshafId;
                  return ListTile(
                    title: Text(r.reciterName, textDirection: TextDirection.rtl, textAlign: TextAlign.start),
                    subtitle: Text(
                      '${r.moshafName}${r.suras.length < 114 ? ' · ${r.suras.length}/114' : ''}',
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.start,
                      style: const TextStyle(color: AppColors.text2, fontSize: 12),
                    ),
                    leading: r.hasTimings
                        ? Tooltip(
                            message: s.withHighlight,
                            child: const Icon(Icons.auto_awesome, color: AppColors.gold, size: 20))
                        : const SizedBox(width: 20),
                    trailing: isCurrent ? const Icon(Icons.check_circle, color: AppColors.gold) : null,
                    onTap: () async {
                      await ref.read(selectedMoshafProvider(widget.riwaya).notifier).select(r.moshafId);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
