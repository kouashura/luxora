import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class Toll {
  const Toll(this.id, this.name, this.price);
  final String id;
  final String name;
  final int price;
  String get label => name.startsWith('Péage') ? name : 'Péage $name';
}

class TollQuote {
  const TollQuote(this.tolls);
  final List<Toll> tolls;
  int get total => tolls.fold(0, (s, t) => s + t.price);
}

typedef TollKey = ({double aLat, double aLng, double bLat, double bLng, String vehicleId});

TollKey tollKeyOf(LatLng a, LatLng b, String vehicleId) => (
      aLat: a.latitude,
      aLng: a.longitude,
      bLat: b.latitude,
      bLng: b.longitude,
      vehicleId: vehicleId,
    );

final tollsProvider =
    FutureProvider.autoDispose.family<TollQuote, TollKey>((ref, k) async {
  const api = String.fromEnvironment('OTP_API_URL');
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  final r = await http
      .post(
        Uri.parse('${api.replaceAll(RegExp(r'/+$'), '')}/tolls/quote'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'pickup': {'lat': k.aLat, 'lng': k.aLng},
          'destination': {'lat': k.bLat, 'lng': k.bLng},
          'vehicleId': k.vehicleId,
        }),
      )
      .timeout(const Duration(seconds: 20));
  if (r.statusCode != 200) throw Exception('péages ${r.statusCode}');
  final list = (jsonDecode(r.body)['tolls'] as List).cast<Map<String, dynamic>>();
  return TollQuote([
    for (final t in list)
      Toll('${t['id']}', '${t['name']}', (t['price'] as num).toInt()),
  ]);
});
