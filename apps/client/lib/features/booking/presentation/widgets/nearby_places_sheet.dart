import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/services/autocomplete_service.dart';
import '../../../../core/services/pricing_service.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';

const _api = String.fromEnvironment('OTP_API_URL');
const _mapboxToken = String.fromEnvironment('MAPBOX_TOKEN');

class _Cat {
  const _Cat(this.id, this.label, this.query, this.icon);
  final String id; // catégorie Mapbox
  final String label;
  final String query; // recherche de secours
  final IconData icon;
}

const _cats = [
  _Cat('restaurant', 'Restaurant', 'restaurant', Icons.restaurant_outlined),
  _Cat('gas_station', 'Station', 'station service', Icons.local_gas_station_outlined),
  _Cat('pharmacy', 'Pharmacie', 'pharmacie', Icons.local_pharmacy_outlined),
  _Cat('atm', 'Distributeur', 'distributeur banque', Icons.atm_outlined),
  _Cat('supermarket', 'Supermarché', 'supermarché', Icons.shopping_cart_outlined),
  _Cat('hospital', 'Hôpital', 'hôpital clinique', Icons.local_hospital_outlined),
  _Cat('cafe', 'Café', 'café', Icons.local_cafe_outlined),
  _Cat('parking_lot', 'Parking', 'parking', Icons.local_parking_outlined),
];

class _Place {
  const _Place(this.name, this.address, this.latLng, this.meters);
  final String name;
  final String? address;
  final LatLng latLng;
  final double meters;
}

/// Lieux utiles autour de la voiture (restaurant, station, pharmacie…),
/// avec la possibilité de les ajouter comme arrêt.
Future<void> showNearbyPlaces(
  BuildContext context, {
  required String bookingId,
  required LatLng origin,
  required List<Map<String, dynamic>> stops,
  required bool canAddStop,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: LuxoraColors.graphite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _NearbySheet(
      bookingId: bookingId,
      origin: origin,
      stops: stops,
      canAddStop: canAddStop,
    ),
  );
}

class _NearbySheet extends StatefulWidget {
  const _NearbySheet({
    required this.bookingId,
    required this.origin,
    required this.stops,
    required this.canAddStop,
  });
  final String bookingId;
  final LatLng origin;
  final List<Map<String, dynamic>> stops;
  final bool canAddStop;

  @override
  State<_NearbySheet> createState() => _NearbySheetState();
}

class _NearbySheetState extends State<_NearbySheet> {
  int _cat = 0;
  bool _loading = false;
  List<_Place> _items = const [];
  int _seq = 0;
  final _cache = <int, List<_Place>>{};

  @override
  void initState() {
    super.initState();
    _load(0);
  }

  Future<void> _load(int i) async {
    setState(() {
      _cat = i;
      _loading = !_cache.containsKey(i);
      _items = _cache[i] ?? const [];
    });
    if (_cache.containsKey(i)) return;
    final seq = ++_seq;
    final c = _cats[i];
    var list = await _mapboxCategory(c);
    if (list.isEmpty) list = await _fallback(c);
    list.sort((a, b) => a.meters.compareTo(b.meters));
    list = list.where((p) => p.meters <= 15000).take(12).toList();
    if (!mounted || seq != _seq) return;
    _cache[i] = list;
    setState(() {
      _items = list;
      _loading = false;
    });
  }

  double _dist(LatLng p) =>
      const Distance().as(LengthUnit.Meter, widget.origin, p);

  Future<List<_Place>> _mapboxCategory(_Cat c) async {
    if (_mapboxToken.isEmpty) return [];
    try {
      final uri = Uri.https('api.mapbox.com', '/search/searchbox/v1/category/${c.id}', {
        'access_token': _mapboxToken,
        'proximity': '${widget.origin.longitude},${widget.origin.latitude}',
        'limit': '15',
        'language': 'fr',
        'country': 'ci',
      });
      final r = await http.get(uri).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return [];
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      final out = <_Place>[];
      for (final f in (data['features'] as List?) ?? const []) {
        final m = f as Map<String, dynamic>;
        final coords = (m['geometry'] as Map<String, dynamic>?)?['coordinates'] as List?;
        if (coords == null || coords.length < 2) continue;
        final p = (m['properties'] as Map<String, dynamic>?) ?? {};
        final ll = LatLng((coords[1] as num).toDouble(), (coords[0] as num).toDouble());
        final addr = (p['address'] as String?) ?? (p['place_formatted'] as String?);
        out.add(_Place((p['name'] as String?) ?? c.label, addr, ll, _dist(ll)));
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<List<_Place>> _fallback(_Cat c) async {
    final r = await AutocompleteService().search(c.query, bias: widget.origin, limit: 10);
    return [
      for (final a in r)
        _Place(a.label.split(',').first, a.city, a.latLng, _dist(a.latLng)),
    ];
  }

  String _fmt(double m) =>
      m < 1000 ? '${(m / 10).round() * 10} m' : '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  int get _pendingCount =>
      widget.stops.where((s) => s['status'] != 'done').length;

  Future<void> _actions(_Place p) async {
    final canAdd = widget.canAddStop && widget.stops.length < 3;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: LuxoraColors.graphite,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(p.name, style: LuxoraTextStyles.titleMedium),
              subtitle: Text(
                [if (p.address != null) p.address!, _fmt(p.meters)].join(' · '),
                style: LuxoraTextStyles.caption,
              ),
            ),
            ListTile(
              enabled: canAdd,
              leading: const Icon(Icons.add_location_alt_outlined, color: LuxoraColors.champagne),
              title: const Text('Ajouter comme arrêt'),
              subtitle: Text(canAdd
                  ? 'Le chauffeur passera par ce lieu. Le nouveau prix vous sera montré avant.'
                  : 'Déjà 3 arrêts sur cette course.'),
              onTap: () => Navigator.pop(ctx, 'stop'),
            ),
            ListTile(
              leading: const Icon(Icons.map_outlined, color: LuxoraColors.champagne),
              title: const Text('Voir dans Google Maps'),
              onTap: () => Navigator.pop(ctx, 'maps'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'maps') {
      final u = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=${p.latLng.latitude},${p.latLng.longitude}');
      await launchUrl(u, mode: LaunchMode.externalApplication);
    } else if (choice == 'stop') {
      await _addStop(p);
    }
  }

  Future<Map<String, dynamic>> _call(_Place p, bool dryRun) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Session expirée. Reconnectez-vous.');
    final r = await http
        .post(
          Uri.parse('$_api/rides/stops'),
          headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
          body: jsonEncode({
            'bookingId': widget.bookingId,
            'dryRun': dryRun,
            'stops': [
              for (final s in widget.stops)
                {'label': s['label'], 'lat': s['lat'], 'lng': s['lng']},
              {'label': p.name, 'lat': p.latLng.latitude, 'lng': p.latLng.longitude},
            ],
          }),
        )
        .timeout(const Duration(seconds: 20));
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode == 200) return body;
    final e = body['error'];
    throw StateError(
      e == 'too_many_stops'
          ? 'Déjà 3 arrêts sur cette course.'
          : e == 'not_editable'
              ? 'La course ne peut plus être modifiée.'
              : e == 'changed'
                  ? 'La course vient de changer. Réessayez.'
                  : 'Ajout impossible. Réessayez.',
    );
  }

  Future<void> _addStop(_Place p) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final q = await _call(p, true);
      if (!mounted) return;
      final oldP = (q['oldPrice'] as num?)?.round() ?? 0;
      final newP = (q['price'] as num?)?.round() ?? 0;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: LuxoraColors.graphite,
          title: Text('Ajouter « ${p.name} » ?'),
          content: Text(
            'Arrêt n° ${_pendingCount + 1} avant la destination.\n'
            'Prix : ${PricingService.format(oldP)} → ${PricingService.format(newP)}\n'
            '3 minutes d\'attente gratuites sur place.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Non')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ajouter')),
          ],
        ),
      );
      if (ok != true) return;
      await _call(p, false);
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(
        content: Text('Arrêt ajouté. Nouveau prix : ${PricingService.format(newP)}.'),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(e is StateError ? e.message : 'Pas de connexion. Réessayez.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    return SizedBox(
      height: h * 0.75,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: LuxoraColors.textTertiary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text('À proximité', style: LuxoraTextStyles.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Les lieux utiles les plus proches de la voiture.',
              style: LuxoraTextStyles.caption.copyWith(color: LuxoraColors.textTertiary),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _cats.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ChoiceChip(
                  avatar: Icon(_cats[i].icon, size: 16,
                      color: i == _cat ? LuxoraColors.obsidian : LuxoraColors.champagne),
                  label: Text(_cats[i].label),
                  selected: i == _cat,
                  selectedColor: LuxoraColors.champagne,
                  labelStyle: TextStyle(
                    color: i == _cat ? LuxoraColors.obsidian : LuxoraColors.textPrimary,
                    fontSize: 12,
                  ),
                  backgroundColor: LuxoraColors.charcoal,
                  showCheckmark: false,
                  onSelected: (_) => _load(i),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2, color: LuxoraColors.champagne),
                      ),
                    )
                  : _items.isEmpty
                      ? Center(
                          child: Text(
                            'Aucun lieu trouvé à proximité.',
                            style: LuxoraTextStyles.bodySmall.copyWith(color: LuxoraColors.textTertiary),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (_, i) {
                            final p = _items[i];
                            return ListTile(
                              tileColor: LuxoraColors.charcoal,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              leading: Icon(_cats[_cat].icon, color: LuxoraColors.champagne),
                              title: Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: LuxoraTextStyles.bodyMedium.copyWith(
                                    color: LuxoraColors.textPrimary, fontSize: 13),
                              ),
                              subtitle: p.address == null
                                  ? null
                                  : Text(p.address!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: LuxoraTextStyles.caption.copyWith(fontSize: 10)),
                              trailing: Text(
                                _fmt(p.meters),
                                style: LuxoraTextStyles.caption.copyWith(
                                    color: LuxoraColors.champagne, fontSize: 11),
                              ),
                              onTap: () => _actions(p),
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
