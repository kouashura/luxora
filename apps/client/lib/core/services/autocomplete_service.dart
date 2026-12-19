import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Résultat d'autocomplétion d'adresse.
class AutocompleteResult {
  const AutocompleteResult({
    required this.label,
    required this.latLng,
    this.city,
    this.country,
    this.countryCode,
    this.isLocal = false,
    this.isPoi = false,
    this.source = AddressSource.photon,
  });

  final String label;
  final LatLng latLng;

  /// Ligne secondaire (quartier, ville ou catégorie du lieu).
  final String? city;
  final String? country;
  final String? countryCode;

  /// Vrai si le résultat est en Côte d'Ivoire.
  final bool isLocal;

  /// Vrai pour un lieu connu (commerce, hôtel, école, maquis…).
  final bool isPoi;

  /// Source du résultat.
  final AddressSource source;
}

/// Source de l'autocomplétion.
enum AddressSource {
  /// Mapbox Search Box — lieux connus (POI), recherche tolérante aux fautes.
  mapbox,

  /// Photon (komoot.io) — OpenStreetMap, rapide.
  photon,

  /// Nominatim (OSM) — filtrage par pays.
  nominatim,
}

/// Service d'adresses LUXORA — spécialisé Côte d'Ivoire.
///
/// Stratégie :
/// 1. **Mapbox Search Box** (si MAPBOX_TOKEN) : lieux connus et adresses,
///    centrés sur la position du client.
/// 2. **Nominatim** et **Photon** (OpenStreetMap) en complément.
/// 3. Fusion sans doublons : Mapbox d'abord, puis OSM.
class AutocompleteService {
  AutocompleteService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  static const _mapboxToken = String.fromEnvironment('MAPBOX_TOKEN');
  static const _photonUrl = 'https://photon.komoot.io';
  static const _nominatimUrl = 'https://nominatim.openstreetmap.org';
  static const _userAgent = 'LUXORA/0.1 (contact@luxora.app)';
  static const _timeout = Duration(seconds: 6);

  /// Code pays Côte d'Ivoire (ISO 3166-1 alpha-2).
  static const countryCodeCI = 'ci';

  /// Rectangle de la Côte d'Ivoire (lonMin, latMin, lonMax, latMax).
  static const _ciBbox = '-8.61,4.34,-2.49,10.74';

  /// Centre d'Abidjan (Plateau) — biais par défaut.
  static const abidjanCenter = LatLng(5.3242, -4.0211);

  static LatLng? _lastPos;
  static DateTime? _lastPosAt;

  /// Recherche complète : Mapbox + Nominatim + Photon fusionnés.
  Future<List<AutocompleteResult>> search(
    String query, {
    LatLng? bias,
    int limit = 10,
    bool onlyCoteDIvoire = true,
  }) async {
    final q = query.trim();
    if (q.length < 3) return [];

    final b = await _bias(bias);

    final results = await Future.wait<List<AutocompleteResult>>([
      _searchMapbox(q, bias: b, limit: limit),
      _searchNominatim(q, bias: b, limit: limit),
      _searchPhoton(q, bias: b, limit: limit),
    ]);

    final out = <AutocompleteResult>[];
    final dist = Distance();
    for (final list in results) {
      for (final r in list) {
        if (onlyCoteDIvoire && !r.isLocal) continue;
        final key = _norm(r.label);
        final dup = out.any((o) =>
            _norm(o.label) == key &&
            dist.as(LengthUnit.Meter, o.latLng, r.latLng) < 400);
        if (!dup) out.add(r);
      }
    }
    return out.take(limit).toList();
  }

  /// Recherche rapide pour la frappe au clavier (même moteur, moins de résultats).
  Future<List<AutocompleteResult>> quickSearch(
    String query, {
    LatLng? bias,
    int limit = 6,
  }) =>
      search(query, bias: bias, limit: limit);

  /// Recherche par catégorie (pharmacies, restaurants, hôtels…).
  Future<List<AutocompleteResult>> searchCategory(
    String category, {
    int limit = 20,
  }) async {
    if (category.trim().length < 2) return [];
    return search(category, limit: limit.clamp(1, 10));
  }

  // ─── Helpers ──────────────────────────────────────────
  static String _norm(String s) =>
      s.split(',').first.trim().toLowerCase();

  static bool _inCI(double lat, double lng) =>
      lat > 4.3 && lat < 10.8 && lng > -8.7 && lng < -2.4;

  static String _cleanCountry(String s) => s
      .replaceAll(RegExp(r",?\s*C[ôo]te d['’]Ivoire\s*$", caseSensitive: false), '')
      .trim();

  /// Position du client (dernière connue, 5 min de cache), sinon Abidjan.
  Future<LatLng> _bias(LatLng? bias) async {
    if (bias != null) return bias;
    final at = _lastPosAt;
    if (_lastPos != null &&
        at != null &&
        DateTime.now().difference(at) < const Duration(minutes: 5)) {
      return _lastPos!;
    }
    try {
      final p = await Geolocator.getLastKnownPosition()
          .timeout(const Duration(seconds: 1));
      if (p != null && _inCI(p.latitude, p.longitude)) {
        _lastPos = LatLng(p.latitude, p.longitude);
        _lastPosAt = DateTime.now();
        return _lastPos!;
      }
    } catch (_) {}
    return abidjanCenter;
  }

  // ─── Mapbox Search Box (/forward) ─────────────────────
  Future<List<AutocompleteResult>> _searchMapbox(
    String query, {
    required LatLng bias,
    required int limit,
  }) async {
    if (_mapboxToken.isEmpty) return [];
    try {
      final uri = Uri.https('api.mapbox.com', '/search/searchbox/v1/forward', {
        'q': query,
        'access_token': _mapboxToken,
        'language': 'fr',
        'country': countryCodeCI,
        'proximity': '${bias.longitude},${bias.latitude}',
        'limit': '${limit.clamp(1, 10)}',
        'auto_complete': 'true',
      });
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return [];

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final features = (data['features'] as List?) ?? [];
      final results = <AutocompleteResult>[];

      for (final f in features) {
        final map = f as Map<String, dynamic>;
        final coords =
            ((map['geometry'] as Map<String, dynamic>?)?['coordinates'] as List?);
        if (coords == null || coords.length < 2) continue;
        final p = (map['properties'] as Map<String, dynamic>?) ?? {};

        final name = (p['name'] as String? ?? '').trim();
        final type = p['feature_type'] as String? ?? '';
        final place = _cleanCountry(p['place_formatted'] as String? ?? '');
        final full = _cleanCountry(p['full_address'] as String? ?? '');
        final cats = (p['poi_category'] as List?)?.whereType<String>().toList();
        final isPoi = type == 'poi';

        final String label;
        if (isPoi) {
          label = place.isEmpty ? name : '$name, $place';
        } else {
          label = full.isNotEmpty ? full : (place.isEmpty ? name : '$name, $place');
        }
        if (label.isEmpty) continue;

        final lat = (coords[1] as num).toDouble();
        final lng = (coords[0] as num).toDouble();
        results.add(AutocompleteResult(
          label: label,
          latLng: LatLng(lat, lng),
          city: isPoi && cats != null && cats.isNotEmpty
              ? cats.first
              : (place.isEmpty ? null : place),
          country: 'Côte d\'Ivoire',
          countryCode: countryCodeCI,
          isLocal: _inCI(lat, lng),
          isPoi: isPoi,
          source: AddressSource.mapbox,
        ));
      }
      return results;
    } catch (_) {
      return [];
    }
  }

  // ─── Photon ──────────────────────────────────────────
  Future<List<AutocompleteResult>> _searchPhoton(
    String query, {
    required LatLng bias,
    required int limit,
  }) async {
    try {
      final uri = Uri.parse('$_photonUrl/api/').replace(
        queryParameters: {
          'q': query,
          'limit': '$limit',
          'lat': '${bias.latitude}',
          'lon': '${bias.longitude}',
          'bbox': _ciBbox,
          'lang': 'fr',
        },
      );
      final response = await _client
          .get(uri, headers: {'User-Agent': _userAgent}).timeout(_timeout);
      if (response.statusCode != 200) return [];

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final features = (data['features'] as List?) ?? [];
      final results = <AutocompleteResult>[];

      for (final f in features) {
        final map = f as Map<String, dynamic>;
        final geometry = (map['geometry'] as Map<String, dynamic>?) ?? {};
        final coords = (geometry['coordinates'] as List?) ?? [0, 0];
        final properties = (map['properties'] as Map<String, dynamic>?) ?? {};

        final name = properties['name'] as String? ?? '';
        final street = properties['street'] as String? ?? '';
        final houseNumber = properties['housenumber'] as String? ?? '';
        final district = properties['district'] as String? ?? '';
        final city = properties['city'] as String? ?? '';
        final countryCode = properties['countrycode'] as String? ?? '';
        final state = properties['state'] as String? ?? '';
        final osmKey = properties['osm_key'] as String? ?? '';

        final labelParts = <String>[
          if (name.isNotEmpty) name,
          if (street.isNotEmpty) '$houseNumber $street'.trim(),
          if (district.isNotEmpty && district != name) district,
          if (city.isNotEmpty) city,
          if (state.isNotEmpty && city.isEmpty) state,
        ].where((s) => s.isNotEmpty).toList();
        if (labelParts.isEmpty) continue;

        final lat = (coords[1] as num).toDouble();
        final lng = (coords[0] as num).toDouble();
        results.add(AutocompleteResult(
          label: labelParts.join(', '),
          latLng: LatLng(lat, lng),
          city: city.isEmpty ? null : city,
          country: 'Côte d\'Ivoire',
          countryCode: countryCode.isEmpty ? null : countryCode,
          isLocal: countryCode.toLowerCase() == countryCodeCI || _inCI(lat, lng),
          isPoi: osmKey == 'amenity' || osmKey == 'shop' || osmKey == 'tourism' || osmKey == 'leisure',
          source: AddressSource.photon,
        ));
      }
      return results;
    } catch (_) {
      return [];
    }
  }

  // ─── Nominatim ───────────────────────────────────────
  Future<List<AutocompleteResult>> _searchNominatim(
    String query, {
    required LatLng bias,
    required int limit,
  }) async {
    try {
      final uri = Uri.parse('$_nominatimUrl/search').replace(
        queryParameters: {
          'q': query,
          'format': 'json',
          'limit': '$limit',
          'addressdetails': '1',
          'countrycodes': countryCodeCI,
          'accept-language': 'fr',
          'viewbox': '${bias.longitude - 0.4},${bias.latitude + 0.4},'
              '${bias.longitude + 0.4},${bias.latitude - 0.4}',
          'bounded': '0',
        },
      );
      final response = await _client
          .get(uri, headers: {'User-Agent': _userAgent}).timeout(_timeout);
      if (response.statusCode != 200) return [];

      final List<dynamic> data = jsonDecode(response.body) as List;
      return data.map((item) {
        final map = item as Map<String, dynamic>;
        final address = (map['address'] as Map<String, dynamic>?) ?? {};

        final name = (map['name'] as String?)?.trim() ?? '';
        final suburb = address['suburb'] as String? ??
            address['neighbourhood'] as String? ??
            address['city_district'] as String? ??
            '';
        final city = address['city'] as String? ??
            address['town'] as String? ??
            address['village'] as String? ??
            '';
        final countryCode = address['country_code'] as String? ?? '';
        final parts = <String>[
          if (name.isNotEmpty) name,
          if (suburb.isNotEmpty && suburb != name) suburb,
          if (city.isNotEmpty && city != name) city,
        ];
        final label = parts.isNotEmpty
            ? parts.join(', ')
            : _cleanCountry(map['display_name'] as String? ?? '');
        final cls = map['class'] as String? ?? '';

        return AutocompleteResult(
          label: label,
          latLng: LatLng(
            double.parse(map['lat'] as String),
            double.parse(map['lon'] as String),
          ),
          city: city.isEmpty ? null : city,
          country: 'Côte d\'Ivoire',
          countryCode: countryCode.isEmpty ? null : countryCode,
          isLocal: countryCode.toLowerCase() == countryCodeCI,
          isPoi: cls == 'amenity' || cls == 'shop' || cls == 'tourism' || cls == 'leisure',
          source: AddressSource.nominatim,
        );
      }).where((r) => r.label.isNotEmpty).toList();
    } catch (_) {
      return [];
    }
  }
}
