import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../../../design_system/components/media/luxora_map.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../providers/destination_provider.dart';

const _mapboxToken = String.fromEnvironment('MAPBOX_TOKEN');

/// Lieu enregistré par le client (Maison, Bureau, Chez maman…).
class SavedPlace {
  const SavedPlace({
    required this.id,
    required this.name,
    required this.latLng,
    this.address,
    this.note,
  });

  final String id;
  final String name;
  final LatLng latLng;
  final String? address;
  final String? note;

  /// Texte transmis au chauffeur : nom, quartier, indications.
  SelectedDestination toDestination() {
    final parts = <String>[
      name,
      if (address != null && address!.isNotEmpty) '(${address!})',
    ];
    var label = parts.join(' ');
    if (note != null && note!.isNotEmpty) label = '$label · ${note!}';
    return SelectedDestination(label: label, latLng: latLng);
  }

  IconData get icon {
    final n = name.toLowerCase();
    if (n.contains('maison') || n.contains('domicile') || n.contains('chez moi')) {
      return Icons.home_outlined;
    }
    if (n.contains('bureau') || n.contains('travail') || n.contains('boulot')) {
      return Icons.work_outline;
    }
    if (n.contains('chez') || n.contains('maman') || n.contains('papa') || n.contains('mère')) {
      return Icons.favorite_border;
    }
    if (n.contains('école') || n.contains('ecole')) return Icons.school_outlined;
    if (n.contains('gym') || n.contains('sport')) return Icons.fitness_center;
    return Icons.bookmark_border;
  }
}

CollectionReference<Map<String, dynamic>>? _col() {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return null;
  return FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('saved_places');
}

Stream<List<SavedPlace>> savedPlacesStream() {
  final c = _col();
  if (c == null) return Stream.value(const []);
  return c.orderBy('createdAt').snapshots().map((s) => [
        for (final d in s.docs)
          if (d.data()['lat'] is num && d.data()['lng'] is num)
            SavedPlace(
              id: d.id,
              name: (d.data()['name'] as String?) ?? 'Lieu',
              latLng: LatLng(
                (d.data()['lat'] as num).toDouble(),
                (d.data()['lng'] as num).toDouble(),
              ),
              address: d.data()['address'] as String?,
              note: d.data()['note'] as String?,
            ),
      ]);
}

/// Quartier / rue d'un point (Mapbox, sinon OpenStreetMap).
Future<String?> reverseGeocode(LatLng p) async {
  String clean(String s) => s
      .replaceAll(RegExp(r",?\s*C[ôo]te d['’]Ivoire\s*$", caseSensitive: false), '')
      .trim();
  if (_mapboxToken.isNotEmpty) {
    try {
      final r = await http
          .get(Uri.https('api.mapbox.com', '/search/searchbox/v1/reverse', {
            'longitude': '${p.longitude}',
            'latitude': '${p.latitude}',
            'language': 'fr',
            'limit': '1',
            'access_token': _mapboxToken,
          }))
          .timeout(const Duration(seconds: 6));
      if (r.statusCode == 200) {
        final f = ((jsonDecode(r.body) as Map<String, dynamic>)['features'] as List?) ?? [];
        if (f.isNotEmpty) {
          final pr = ((f.first as Map)['properties'] as Map?) ?? {};
          final full = clean((pr['full_address'] as String?) ?? '');
          if (full.isNotEmpty) return full;
          final place = clean((pr['place_formatted'] as String?) ?? '');
          final name = (pr['name'] as String?) ?? '';
          final s = [name, place].where((e) => e.isNotEmpty).join(', ');
          if (s.isNotEmpty) return s;
        }
      }
    } catch (_) {}
  }
  try {
    final r = await http.get(
      Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': '${p.latitude}',
        'lon': '${p.longitude}',
        'format': 'json',
        'zoom': '17',
        'accept-language': 'fr',
      }),
      headers: {'User-Agent': 'LUXORA/0.1 (contact@luxora.app)'},
    ).timeout(const Duration(seconds: 6));
    if (r.statusCode == 200) {
      final a = ((jsonDecode(r.body) as Map<String, dynamic>)['address'] as Map?) ?? {};
      final parts = [
        a['road'],
        a['suburb'] ?? a['neighbourhood'] ?? a['city_district'],
        a['city'] ?? a['town'] ?? a['village'],
      ].whereType<String>().toList();
      if (parts.isNotEmpty) return parts.join(', ');
    }
  } catch (_) {}
  return null;
}

/// Barre de lieux enregistrés à placer en haut d'une recherche.
class SavedPlacesBar extends StatelessWidget {
  const SavedPlacesBar({super.key, required this.onPick});

  final ValueChanged<SelectedDestination> onPick;

  Future<void> _manage(BuildContext context, SavedPlace p) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: LuxoraColors.graphite,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(p.icon, color: LuxoraColors.champagne),
              title: Text(p.name, style: LuxoraTextStyles.titleMedium),
              subtitle: Text(p.address ?? '', style: LuxoraTextStyles.caption),
            ),
            ListTile(
              leading: const Icon(Icons.edit_location_alt_outlined, color: LuxoraColors.champagne),
              title: const Text('Modifier (nom, position, indications)'),
              onTap: () => Navigator.pop(ctx, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: LuxoraColors.error),
              title: const Text('Supprimer ce lieu'),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'edit') await editSavedPlace(context, existing: p);
    if (choice == 'delete') {
      try {
        await _col()?.doc(p.id).delete();
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SavedPlace>>(
      stream: savedPlacesStream(),
      builder: (context, snap) {
        final places = snap.data ?? const <SavedPlace>[];
        return SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final p in places) ...[
                GestureDetector(
                  onLongPress: () => _manage(context, p),
                  child: ActionChip(
                    avatar: Icon(p.icon, size: 16, color: LuxoraColors.champagne),
                    label: Text(p.name),
                    labelStyle: const TextStyle(color: LuxoraColors.textPrimary, fontSize: 12),
                    backgroundColor: LuxoraColors.charcoal,
                    side: BorderSide(color: LuxoraColors.champagne.withOpacity(0.4)),
                    onPressed: () => onPick(p.toDestination()),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              ActionChip(
                avatar: const Icon(Icons.add_rounded, size: 16, color: LuxoraColors.champagne),
                label: Text(places.isEmpty ? 'Enregistrer un lieu (Maison, Bureau…)' : 'Ajouter'),
                labelStyle: const TextStyle(color: LuxoraColors.champagne, fontSize: 12),
                backgroundColor: LuxoraColors.graphite,
                side: BorderSide(color: LuxoraColors.champagne.withOpacity(0.4)),
                onPressed: () => editSavedPlace(context),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Crée ou modifie un lieu enregistré (nom + point précis + indications).
Future<void> editSavedPlace(BuildContext context, {SavedPlace? existing}) async {
  final res = await Navigator.of(context).push<_PickResult>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _MapPickerPage(
        title: existing == null ? 'Enregistrer un lieu' : 'Modifier « ${existing.name} »',
        start: existing?.latLng,
        askName: true,
        initialName: existing?.name,
        initialNote: existing?.note,
      ),
    ),
  );
  if (res == null) return;
  final c = _col();
  if (c == null) return;
  final data = <String, dynamic>{
    'name': res.name ?? 'Lieu',
    'lat': res.latLng.latitude,
    'lng': res.latLng.longitude,
    'address': (res.address ?? '').length > 160 ? res.address!.substring(0, 160) : (res.address ?? ''),
    'note': res.note ?? '',
  };
  try {
    if (existing == null) {
      await c.add({...data, 'createdAt': FieldValue.serverTimestamp()});
    } else {
      await c.doc(existing.id).update({...data, 'updatedAt': FieldValue.serverTimestamp()});
    }
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('« ${data['name']} » enregistré.')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Enregistrement impossible. Réessayez.')),
      );
    }
  }
}

/// Choisit un point précis sur la carte, pour une seule course.
Future<SelectedDestination?> pickOnMap(BuildContext context, {String title = 'Choisir sur la carte'}) async {
  final res = await Navigator.of(context).push<_PickResult>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _MapPickerPage(title: title),
    ),
  );
  if (res == null) return null;
  final label = res.address == null || res.address!.isEmpty
      ? 'Point sur la carte'
      : res.address!;
  return SelectedDestination(label: label, latLng: res.latLng);
}

class _PickResult {
  const _PickResult(this.latLng, this.address, this.name, this.note);
  final LatLng latLng;
  final String? address;
  final String? name;
  final String? note;
}

class _MapPickerPage extends StatefulWidget {
  const _MapPickerPage({
    required this.title,
    this.start,
    this.askName = false,
    this.initialName,
    this.initialNote,
  });

  final String title;
  final LatLng? start;
  final bool askName;
  final String? initialName;
  final String? initialNote;

  @override
  State<_MapPickerPage> createState() => _MapPickerPageState();
}

class _MapPickerPageState extends State<_MapPickerPage> {
  final _map = MapController();
  late final _name = TextEditingController(text: widget.initialName ?? '');
  late final _note = TextEditingController(text: widget.initialNote ?? '');
  StreamSubscription<MapEvent>? _sub;
  Timer? _debounce;
  LatLng _center = const LatLng(5.3242, -4.0211);
  String? _address;
  bool _locating = false;
  bool _resolving = false;
  String? _error;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _center = widget.start ?? _center;
    _sub = _map.mapEventStream.listen((e) {
      if (e is MapEventMoveEnd || e is MapEventFlingAnimationEnd || e is MapEventDoubleTapZoomEnd) {
        _onMoved();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.start == null) {
        _goToMe();
      } else {
        _onMoved();
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _debounce?.cancel();
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onMoved() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final c = _map.camera.center;
      final seq = ++_seq;
      setState(() {
        _center = c;
        _resolving = true;
      });
      final a = await reverseGeocode(c);
      if (!mounted || seq != _seq) return;
      setState(() {
        _address = a;
        _resolving = false;
      });
    });
  }

  Future<void> _goToMe() async {
    setState(() => _locating = true);
    final p = await currentGpsPosition();
    if (!mounted) return;
    setState(() => _locating = false);
    if (p == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Position indisponible. Déplacez la carte à la main.')),
      );
      _onMoved();
      return;
    }
    _map.move(p, 18);
    _onMoved();
  }

  void _confirm() {
    if (widget.askName && _name.text.trim().length < 2) {
      setState(() => _error = 'Donnez un nom à ce lieu (ex. Maison).');
      return;
    }
    final c = _map.camera.center;
    Navigator.of(context).pop(_PickResult(
      c,
      _address,
      widget.askName ? _name.text.trim() : null,
      widget.askName ? _note.text.trim() : null,
    ));
  }

  InputDecoration _deco(String hint, IconData icon) => InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: LuxoraColors.champagne, size: 20),
        isDense: true,
        filled: true,
        fillColor: LuxoraColors.charcoal,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LuxoraColors.obsidian,
      appBar: AppBar(
        backgroundColor: LuxoraColors.obsidian,
        foregroundColor: LuxoraColors.textPrimary,
        title: Text(widget.title, style: LuxoraTextStyles.titleMedium),
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                LuxoraMap(
                  mapController: _map,
                  center: _center,
                  initialZoom: 17,
                ),
                // Épingle fixe au centre : on déplace la carte dessous.
                const IgnorePointer(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 44),
                    child: Icon(Icons.location_on_rounded, size: 48, color: LuxoraColors.champagne,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 8)]),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: Material(
                    color: LuxoraColors.obsidian,
                    shape: const CircleBorder(side: BorderSide(color: LuxoraColors.champagne)),
                    child: IconButton(
                      tooltip: 'Ma position',
                      onPressed: _locating ? null : _goToMe,
                      icon: _locating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: LuxoraColors.champagne),
                            )
                          : const Icon(Icons.my_location_rounded, color: LuxoraColors.champagne),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: LuxoraColors.obsidian.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Déplacez la carte pour placer l\'épingle exactement sur le lieu (portail, entrée…).',
                      style: LuxoraTextStyles.caption.copyWith(color: LuxoraColors.textPrimary, fontSize: 11),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).viewInsets.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.place_outlined, size: 18, color: LuxoraColors.champagne),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _resolving ? 'Recherche de l\'adresse…' : (_address ?? 'Adresse inconnue, la position reste exacte'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: LuxoraTextStyles.bodySmall.copyWith(color: LuxoraColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                  if (widget.askName) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final n in const ['Maison', 'Bureau', 'Chez maman'])
                          ActionChip(
                            label: Text(n, style: const TextStyle(fontSize: 11)),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _name.text = n),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _name,
                      maxLength: 40,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(color: LuxoraColors.textPrimary),
                      decoration: _deco('Nom du lieu (ex. Maison)', Icons.bookmark_border).copyWith(counterText: ''),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _note,
                      maxLength: 120,
                      textCapitalization: TextCapitalization.sentences,
                      style: const TextStyle(color: LuxoraColors.textPrimary),
                      decoration: _deco('Indications pour le chauffeur (facultatif)', Icons.info_outline)
                          .copyWith(counterText: ''),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 6),
                    Text(_error!, style: LuxoraTextStyles.bodySmall.copyWith(color: LuxoraColors.error)),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: LuxoraColors.champagne,
                      foregroundColor: LuxoraColors.obsidian,
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: _confirm,
                    child: Text(widget.askName ? 'Enregistrer ce lieu' : 'Choisir ce point'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
