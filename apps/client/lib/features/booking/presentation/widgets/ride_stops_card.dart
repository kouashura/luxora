import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../../../core/services/pricing_service.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../providers/destination_provider.dart';
import 'stops_editor.dart';

const _stopsApi = String.fromEnvironment('OTP_API_URL');

/// Statuts où le client peut encore modifier ses arrêts.
const _editable = {
  'pending', 'accepted', 'driver_arriving', 'arrived', 'waiting', 'in_progress',
};

/// Carte « Arrêts » pendant la course : liste, étape en cours, modification.
class RideStopsCard extends StatelessWidget {
  const RideStopsCard({
    super.key,
    required this.bookingId,
    required this.status,
    required this.stops,
  });

  final String bookingId;
  final String status;
  final List<Map<String, dynamic>> stops;

  static int lockedOf(List<Map<String, dynamic>> stops) =>
      stops.where((s) => s['status'] == 'done' || s['arrivedAt'] != null).length;

  @override
  Widget build(BuildContext context) {
    final canEdit = _editable.contains(status);
    if (stops.isEmpty && !canEdit) return const SizedBox.shrink();
    final nextIdx = stops.indexWhere((s) => s['status'] != 'done');

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LuxoraColors.champagne.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                stops.isEmpty ? 'ARRÊTS' : 'ARRÊTS (${stops.length})',
                style: LuxoraTextStyles.overline.copyWith(fontSize: 10, color: LuxoraColors.textTertiary),
              ),
              const Spacer(),
              if (canEdit)
                TextButton.icon(
                  onPressed: () => _openEditor(context),
                  icon: Icon(
                    stops.isEmpty ? Icons.add_location_alt_outlined : Icons.edit_location_alt_outlined,
                    size: 16,
                    color: LuxoraColors.champagne,
                  ),
                  label: Text(
                    stops.isEmpty ? 'Ajouter un arrêt' : 'Modifier',
                    style: LuxoraTextStyles.bodySmall.copyWith(color: LuxoraColors.champagne, fontSize: 12),
                  ),
                ),
            ],
          ),
          for (var i = 0; i < stops.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6, right: 8),
              child: Row(
                children: [
                  Icon(
                    stops[i]['status'] == 'done'
                        ? Icons.check_circle_rounded
                        : (i == nextIdx ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded),
                    size: 16,
                    color: stops[i]['status'] == 'done' ? LuxoraColors.success : LuxoraColors.champagne,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${i + 1}. ${stops[i]['label'] ?? 'Arrêt'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LuxoraTextStyles.bodySmall.copyWith(
                        fontSize: 12,
                        color: stops[i]['status'] == 'done' ? LuxoraColors.textTertiary : LuxoraColors.textPrimary,
                      ),
                    ),
                  ),
                  if (i == nextIdx && stops[i]['arrivedAt'] != null && stops[i]['status'] != 'done')
                    Text(
                      'Chauffeur à l\'arrêt',
                      style: LuxoraTextStyles.caption.copyWith(fontSize: 10, color: LuxoraColors.champagne),
                    ),
                ],
              ),
            ),
          if (stops.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: Text(
                '3 minutes d\'attente gratuites à chaque arrêt, puis 500 F/min.',
                style: LuxoraTextStyles.caption.copyWith(fontSize: 10, color: LuxoraColors.textTertiary),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openEditor(BuildContext context) async {
    final initial = <SelectedDestination>[
      for (final s in stops)
        if (s['lat'] is num && s['lng'] is num)
          SelectedDestination(
            label: (s['label'] as String?) ?? 'Arrêt',
            latLng: LatLng((s['lat'] as num).toDouble(), (s['lng'] as num).toDouble()),
          ),
    ];
    final messenger = ScaffoldMessenger.of(context);
    final done = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LuxoraColors.graphite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _EditStopsSheet(
        bookingId: bookingId,
        initial: initial,
        lockedCount: lockedOf(stops),
      ),
    );
    if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
  }
}

class _EditStopsSheet extends StatefulWidget {
  const _EditStopsSheet({
    required this.bookingId,
    required this.initial,
    required this.lockedCount,
  });

  final String bookingId;
  final List<SelectedDestination> initial;
  final int lockedCount;

  @override
  State<_EditStopsSheet> createState() => _EditStopsSheetState();
}

class _EditStopsSheetState extends State<_EditStopsSheet> {
  late List<SelectedDestination> _stops = [...widget.initial];
  bool _busy = false;
  int? _newPrice;
  int? _oldPrice;
  String? _error;

  bool get _changed {
    if (_stops.length != widget.initial.length) return true;
    for (var i = 0; i < _stops.length; i++) {
      if (!identical(_stops[i], widget.initial[i])) return true;
    }
    return false;
  }

  Future<Map<String, dynamic>?> _call(bool dryRun) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('session');
    final r = await http
        .post(
          Uri.parse('$_stopsApi/rides/stops'),
          headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
          body: jsonEncode({
            'bookingId': widget.bookingId,
            'dryRun': dryRun,
            'stops': [
              for (final s in _stops)
                {'label': s.label, 'lat': s.latLng.latitude, 'lng': s.latLng.longitude},
            ],
          }),
        )
        .timeout(const Duration(seconds: 20));
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode == 200) return body;
    final e = body['error'];
    throw StateError(
      e == 'locked_stop'
          ? 'Un arrêt déjà atteint ne peut plus être modifié.'
          : e == 'not_editable'
              ? 'La course ne peut plus être modifiée.'
              : e == 'changed'
                  ? 'La course vient de changer. Réessayez.'
                  : 'Modification impossible. Réessayez.',
    );
  }

  Future<void> _quote() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final q = await _call(true);
      setState(() {
        _newPrice = (q?['price'] as num?)?.round();
        _oldPrice = (q?['oldPrice'] as num?)?.round();
      });
    } catch (e) {
      setState(() => _error = e is StateError ? e.message : 'Pas de connexion. Réessayez.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await _call(false);
      final p = (r?['price'] as num?)?.round();
      if (!mounted) return;
      Navigator.of(context).pop(
        p == null ? 'Arrêts mis à jour.' : 'Arrêts mis à jour. Nouveau prix : ${PricingService.format(p)}.',
      );
    } catch (e) {
      setState(() => _error = e is StateError ? e.message : 'Pas de connexion. Réessayez.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Vos arrêts', style: LuxoraTextStyles.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Ajoutez, retirez ou changez l\'ordre. Le prix suit le nouveau trajet.',
              style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 16),
            StopsEditor(
              stops: _stops,
              lockedCount: widget.lockedCount,
              onChanged: (v) => setState(() {
                _stops = v;
                _newPrice = null;
              }),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: LuxoraTextStyles.bodySmall.copyWith(color: LuxoraColors.error)),
            ],
            if (_newPrice != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: LuxoraColors.champagne.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _oldPrice == null
                      ? 'Nouveau prix : ${PricingService.format(_newPrice!)}'
                      : 'Nouveau prix : ${PricingService.format(_newPrice!)} (avant ${PricingService.format(_oldPrice!)})',
                  style: LuxoraTextStyles.bodyMedium.copyWith(color: LuxoraColors.champagne),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _busy || !_changed ? null : (_newPrice == null ? _quote : _save),
                style: ElevatedButton.styleFrom(
                  backgroundColor: LuxoraColors.champagne,
                  foregroundColor: LuxoraColors.obsidian,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_newPrice == null ? 'Voir le nouveau prix' : 'Confirmer les arrêts'),
              ),
            ),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
              child: const Text('Fermer'),
            ),
          ],
        ),
      ),
    );
  }
}
