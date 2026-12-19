import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/services/autocomplete_service.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../providers/destination_provider.dart';
import 'saved_places.dart';

/// Liste d'arrêts intermédiaires : ajouter, retirer, réordonner (glisser).
/// Les [lockedCount] premiers arrêts (déjà atteints) ne peuvent plus bouger.
class StopsEditor extends StatelessWidget {
  const StopsEditor({
    super.key,
    required this.stops,
    required this.onChanged,
    this.lockedCount = 0,
  });

  final List<SelectedDestination> stops;
  final ValueChanged<List<SelectedDestination>> onChanged;
  final int lockedCount;

  Future<void> _add(BuildContext context) async {
    final place = await pickPlace(context, title: 'Ajouter un arrêt');
    if (place == null) return;
    onChanged([...stops, place]);
  }

  void _remove(int i) => onChanged([...stops]..removeAt(i));

  void _reorder(int from, int to) {
    if (to > from) to -= 1;
    if (from < lockedCount || to < lockedCount) return;
    final next = [...stops];
    final s = next.removeAt(from);
    next.insert(to, s);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stops.isNotEmpty)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: stops.length,
            onReorder: _reorder,
            itemBuilder: (context, i) {
              final s = stops[i];
              final locked = i < lockedCount;
              return Padding(
                key: ObjectKey(s),
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: LuxoraColors.charcoal,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: LuxoraColors.champagne.withOpacity(locked ? 0.15 : 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: LuxoraColors.champagne.withOpacity(locked ? 0.1 : 0.18),
                        ),
                        child: locked
                            ? const Icon(Icons.check_rounded, size: 14, color: LuxoraColors.champagne)
                            : Text(
                                '${i + 1}',
                                style: LuxoraTextStyles.caption.copyWith(
                                  color: LuxoraColors.champagne,
                                  fontSize: 12,
                                ),
                              ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              locked ? 'ARRÊT ${i + 1} · ATTEINT' : 'ARRÊT ${i + 1}',
                              style: LuxoraTextStyles.caption.copyWith(fontSize: 9),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LuxoraTextStyles.bodyMedium.copyWith(
                                fontSize: 13,
                                color: locked ? LuxoraColors.textTertiary : LuxoraColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!locked) ...[
                        IconButton(
                          tooltip: 'Retirer cet arrêt',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close_rounded, size: 18, color: LuxoraColors.textTertiary),
                          onPressed: () => _remove(i),
                        ),
                        if (stops.length - lockedCount > 1)
                          ReorderableDragStartListener(
                            index: i,
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(Icons.drag_indicator_rounded, size: 20, color: LuxoraColors.champagne),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        if (stops.length - lockedCount > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Maintenez la poignée et glissez pour changer l\'ordre des arrêts.',
              style: LuxoraTextStyles.caption.copyWith(fontSize: 10, color: LuxoraColors.textTertiary),
            ),
          ),
        if (stops.length < kMaxStops)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _add(context),
              icon: const Icon(Icons.add_location_alt_outlined, size: 18, color: LuxoraColors.champagne),
              label: Text(
                stops.isEmpty ? 'Ajouter un arrêt' : 'Ajouter un autre arrêt (${stops.length}/$kMaxStops)',
                style: LuxoraTextStyles.bodyMedium.copyWith(color: LuxoraColors.champagne, fontSize: 13),
              ),
            ),
          ),
      ],
    );
  }
}

/// Recherche d'une adresse en Côte d'Ivoire (feuille du bas).
Future<SelectedDestination?> pickPlace(BuildContext context, {String title = 'Rechercher une adresse'}) {
  return showModalBottomSheet<SelectedDestination>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: LuxoraColors.graphite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _PlaceSearchSheet(title: title),
  );
}

class _PlaceSearchSheet extends StatefulWidget {
  const _PlaceSearchSheet({required this.title});
  final String title;

  @override
  State<_PlaceSearchSheet> createState() => _PlaceSearchSheetState();
}

class _PlaceSearchSheetState extends State<_PlaceSearchSheet> {
  final _service = AutocompleteService();
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<AutocompleteResult> _results = const [];
  bool _loading = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      if (q.trim().length < 3) {
        if (mounted) setState(() => _results = const []);
        return;
      }
      setState(() => _loading = true);
      final r = await _service.search(q, onlyCoteDIvoire: true, limit: 8);
      if (!mounted || _ctrl.text.trim() != q.trim()) return;
      setState(() {
        _results = r;
        _loading = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottom),
      child: SizedBox(
        height: (MediaQuery.of(context).size.height - bottom - 80)
            .clamp(220.0, MediaQuery.of(context).size.height * 0.9)
            .toDouble(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: LuxoraTextStyles.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              autofocus: true,
              onChanged: _onChanged,
              style: const TextStyle(color: LuxoraColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Adresse, lieu, quartier…',
                prefixIcon: const Icon(Icons.search_rounded, color: LuxoraColors.champagne),
                filled: true,
                fillColor: LuxoraColors.charcoal,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SavedPlacesBar(onPick: (d) => Navigator.of(context).pop(d)),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  final d = await pickOnMap(context, title: widget.title);
                  if (d != null && context.mounted) Navigator.of(context).pop(d);
                },
                icon: const Icon(Icons.pin_drop_outlined, size: 18, color: LuxoraColors.champagne),
                label: Text(
                  'Choisir précisément sur la carte',
                  style: LuxoraTextStyles.bodyMedium.copyWith(color: LuxoraColors.champagne, fontSize: 13),
                ),
              ),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: LuxoraColors.champagne),
                  ),
                ),
              ),
            Expanded(
              child: ListView.separated(
                itemCount: _results.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (context, i) {
                  final r = _results[i];
                  return ListTile(
                    tileColor: LuxoraColors.charcoal,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: Icon(r.isPoi ? Icons.storefront_outlined : Icons.place_outlined, color: LuxoraColors.champagne),
                    title: Text(
                      r.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: LuxoraTextStyles.bodyMedium.copyWith(color: LuxoraColors.textPrimary, fontSize: 13),
                    ),
                    subtitle: r.city == null
                        ? null
                        : Text(r.city!, style: LuxoraTextStyles.caption.copyWith(fontSize: 10)),
                    onTap: () => Navigator.of(context).pop(
                      SelectedDestination(label: r.label, latLng: r.latLng),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
