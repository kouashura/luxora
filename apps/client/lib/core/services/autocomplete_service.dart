import 'dart:convert';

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
    this.source = AddressSource.photon,
  });

  final String label;
  final LatLng latLng;
  final String? city;
  final String? country;
  final String? countryCode;

  /// Vrai si le résultat est en Côte d'Ivoire.
  final bool isLocal;

  /// Source du résultat.
  final AddressSource source;
}

/// Source de l'autocomplétion.
enum AddressSource {
  /// Photon (komoot.io) — rapide, suggéré pour la frappe.
  photon,

  /// Nominatim (OSM) — plus de données, filtrage par pays.
  nominatim,
}

/// Service d'adresses LUXORA — spécialisé Côte d'Ivoire.
///
/// Stratégie :
/// 1. **Photon** pour les suggestions rapides (frappe au clavier)
/// 2. **Nominatim** (filtré `countrycodes=ci`) pour les résultats précis
/// 3. Fusion + tri : résultats Côte d'Ivoire d'abord
class AutocompleteService {
  AutocompleteService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  static const _photonUrl = 'https://photon.komoot.io';
  static const _nominatimUrl = 'https://nominatim.openstreetmap.org';
  static const _userAgent = 'LUXORA/0.1 (contact@luxora.app)';

  /// Code pays Côte d'Ivoire (ISO 3166-1 alpha-2).
  static const countryCodeCI = 'ci';

  /// Centre d'Abidjan (Plateau) — biais par défaut.
  static const abidjanCenter = LatLng(5.3242, -4.0211);

  /// Recherche complète : Photon + Nominatim fusionnés.
  ///
  /// Utilisé pour les recherches sérieuses (adresse finale).
  Future<List<AutocompleteResult>> search(
    String query, {
    LatLng? bias,
    int limit = 10,
    bool onlyCoteDIvoire = true,
  }) async {
    if (query.trim().length < 3) return [];

    final effectiveBias = bias ?? abidjanCenter;
    final enrichedQuery = _enrichQuery(query);

    // Lancer les 2 en parallèle
    final results = await Future.wait<List<AutocompleteResult>>([
      _searchPhoton(enrichedQuery, bias: effectiveBias, limit: limit),
      _searchNominatim(enrichedQuery, limit: limit),
    ]);

    final photonResults = results[0];
    final nominatimResults = results[1];

    // Fusionner + dédupliquer par label
    final merged = <String, AutocompleteResult>{};

    // Nominatim d'abord (plus de données locales)
    for (final r in nominatimResults) {
      merged[r.label] = r;
    }
    // Photon complète si pas déjà présent
    for (final r in photonResults) {
      merged.putIfAbsent(r.label, () => r);
    }

    var list = merged.values.toList();

    // Filtre Côte d'Ivoire si demandé
    if (onlyCoteDIvoire) {
      list = list.where((r) => r.isLocal).toList();
    }

    // Tri : locaux d'abord, puis par source (nominatim avant photon)
    list.sort((a, b) {
      if (a.isLocal && !b.isLocal) return -1;
      if (!a.isLocal && b.isLocal) return 1;
      if (a.source == AddressSource.nominatim &&
          b.source == AddressSource.photon) {
        return -1;
      }
      if (a.source == AddressSource.photon &&
          b.source == AddressSource.nominatim) {
        return 1;
      }
      return 0;
    });

    return list.take(limit).toList();
  }

  /// Recherche rapide (uniquement Photon) — pour la frappe au clavier.
  ///
  /// Plus rapide, mais moins de résultats pour la Côte d'Ivoire.
  Future<List<AutocompleteResult>> quickSearch(
    String query, {
    LatLng? bias,
    int limit = 6,
  }) async {
    if (query.trim().length < 3) return [];

    final effectiveBias = bias ?? abidjanCenter;
    final enrichedQuery = _enrichQuery(query);

    final results = await _searchPhoton(
      enrichedQuery,
      bias: effectiveBias,
      limit: limit,
    );

    return results.where((r) => r.isLocal).take(limit).toList();
  }

  /// Recherche par catégorie (pharmacies, restaurants, hôtels…).
  ///
  /// Utilise Nominatim seul avec `countrycodes=ci`.
  Future<List<AutocompleteResult>> searchCategory(
    String category, {
    int limit = 20,
  }) async {
    if (category.trim().length < 2) return [];

    final query = '$category Abidjan';
    return _searchNominatim(query, limit: limit);
  }

  // ─── Helpers ──────────────────────────────────────────
  String _enrichQuery(String query) {
    var enriched = query.trim();
    final lower = enriched.toLowerCase();

    // Ajoute "Abidjan" si aucun contexte ivoirien
    if (!lower.contains('abidjan') &&
        !lower.contains('côte d\'ivoire') &&
        !lower.contains('cote d\'ivoire') &&
        !lower.contains('ivoire') &&
        !lower.contains('ivory')) {
      enriched = '$enriched Abidjan';
    }

    return enriched;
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
        },
      );

      final response = await _client.get(
        uri,
        headers: {'User-Agent': _userAgent},
      );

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
        final city = properties['city'] as String? ?? '';
        final country = properties['country'] as String? ?? '';
        final countryCode = properties['countrycode'] as String? ?? '';
        final state = properties['state'] as String? ?? '';

        final labelParts = <String>[
          if (name.isNotEmpty) name,
          if (street.isNotEmpty) '$houseNumber $street'.trim(),
          if (city.isNotEmpty) city,
          if (state.isNotEmpty && city.isEmpty) state,
          if (country.isNotEmpty) country,
        ].where((s) => s.isNotEmpty).toList();

        final isLocal =
            countryCode.toLowerCase() == countryCodeCI;

        results.add(
          AutocompleteResult(
            label: labelParts.join(', '),
            latLng: LatLng(
              (coords[1] as num).toDouble(),
              (coords[0] as num).toDouble(),
            ),
            city: city.isEmpty ? null : city,
            country: country.isEmpty ? null : country,
            countryCode: countryCode.isEmpty ? null : countryCode,
            isLocal: isLocal,
            source: AddressSource.photon,
          ),
        );
      }

      return results;
    } catch (_) {
      return [];
    }
  }

  // ─── Nominatim ───────────────────────────────────────
  Future<List<AutocompleteResult>> _searchNominatim(
    String query, {
    required int limit,
  }) async {
    try {
      final uri = Uri.parse('$_nominatimUrl/search').replace(
        queryParameters: {
          'q': query,
          'format': 'json',
          'limit': '$limit',
          'addressdetails': '1',
          'countrycodes': countryCodeCI, // ✅ FILTRE CI
        },
      );

      final response = await _client.get(
        uri,
        headers: {'User-Agent': _userAgent},
      );

      if (response.statusCode != 200) return [];

      final List<dynamic> data = jsonDecode(response.body) as List;

      return data.map((item) {
        final map = item as Map<String, dynamic>;
        final address = (map['address'] as Map<String, dynamic>?) ?? {};

        final name = (map['name'] as String?) ??
            (map['display_name'] as String?) ??
            '';
        final city = address['city'] as String? ??
            address['town'] as String? ??
            address['village'] as String? ??
            address['suburb'] as String? ??
            '';
        final country = address['country'] as String? ?? '';
        final countryCode = address['country_code'] as String? ?? '';

        return AutocompleteResult(
          label: name,
          latLng: LatLng(
            double.parse(map['lat'] as String),
            double.parse(map['lon'] as String),
          ),
          city: city.isEmpty ? null : city,
          country: country.isEmpty ? null : country,
          countryCode: countryCode.isEmpty ? null : countryCode,
          isLocal: countryCode.toLowerCase() == countryCodeCI,
          source: AddressSource.nominatim,
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }
}
