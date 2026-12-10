import 'package:flutter/material.dart';
import '../domain/mushaf.dart';
import 'mushaf_colors.dart';
import 'quran_strings.dart';

/// Índice de suras del Mushaf abierto: toca una para ir a su página.
Future<int?> showSuraIndex(BuildContext context, MushafData data, MushafColors colors) =>
    showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) {
        final s = QuranStrings.of(context);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (ctx, scroll) => Column(children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(s.index, style: TextStyle(fontSize: 18, color: colors.ornament)),
            ),
            Expanded(
              child: ListView.builder(
                controller: scroll,
                itemCount: data.surahs.length,
                itemBuilder: (ctx, i) {
                  final su = data.surahs[i];
                  return ListTile(
                    leading: Text(toArabicDigits(su.id), style: TextStyle(color: colors.ornament, fontSize: 16)),
                    title: Text(su.name,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                            fontFamily: data.riwaya.fontFamily, fontSize: 24, color: colors.onChrome)),
                    subtitle: Text('${su.ayahCount} ${s.ayahs} · ${s.page} ${su.page}',
                        style: TextStyle(color: colors.onChrome.withOpacity(0.6), fontSize: 12)),
                    onTap: () => Navigator.of(ctx).pop(su.page),
                  );
                },
              ),
            ),
          ]),
        );
      },
    );

/// Ir a una sura y aleya concretas (la numeración es la de la recitación elegida).
Future<AyahRef?> showGoToAyah(
    BuildContext context, MushafData data, MushafColors colors, List<String>? names) {
  return showModalBottomSheet<AyahRef>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: _GoToSheet(data: data, colors: colors, names: names),
    ),
  );
}

class _GoToSheet extends StatefulWidget {
  final MushafData data;
  final MushafColors colors;
  final List<String>? names;
  const _GoToSheet({required this.data, required this.colors, required this.names});

  @override
  State<_GoToSheet> createState() => _GoToSheetState();
}

class _GoToSheetState extends State<_GoToSheet> {
  int _sura = 1;
  final _ayah = TextEditingController(text: '1');
  String? _error;

  @override
  void dispose() {
    _ayah.dispose();
    super.dispose();
  }

  void _submit() {
    final s = QuranStrings.of(context);
    final max = widget.data.surah(_sura).ayahCount;
    final n = int.tryParse(_ayah.text.trim());
    if (n == null || n < 1 || n > max) {
      setState(() => _error = s.invalidAyah(max));
      return;
    }
    Navigator.of(context).pop(AyahRef(_sura, n));
  }

  @override
  Widget build(BuildContext context) {
    final s = QuranStrings.of(context);
    final c = widget.colors;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.goTo,
              textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: c.ornament)),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            value: _sura,
            isExpanded: true,
            decoration: InputDecoration(labelText: s.sura, border: const OutlineInputBorder()),
            dropdownColor: c.bg,
            items: [
              for (var i = 1; i <= 114; i++)
                DropdownMenuItem(
                  value: i,
                  child: Text('$i · ${widget.names != null && widget.names!.length >= i ? widget.names![i - 1] : ''}',
                      style: TextStyle(color: c.onChrome)),
                ),
            ],
            onChanged: (v) => setState(() {
              _sura = v ?? 1;
              _error = null;
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ayah,
            keyboardType: TextInputType.number,
            style: TextStyle(color: c.onChrome),
            decoration: InputDecoration(
              labelText: '${s.ayah} (1–${widget.data.surah(_sura).ayahCount})',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _submit, child: Text(s.go)),
        ]),
      ),
    );
  }
}
