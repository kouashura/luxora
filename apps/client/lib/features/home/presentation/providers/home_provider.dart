import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../../../profile/presentation/providers/profile_provider.dart';

class RecentDestination {
  const RecentDestination({
    required this.label,
    required this.address,
    required this.relativeTime,
    required this.priceLabel,
    required this.icon,
  });

  final String label;
  final String address;
  final String relativeTime;
  final String priceLabel;
  final IconData icon;
}

enum GreetingKey { morning, afternoon, evening }

final greetingKeyProvider = Provider<GreetingKey>((ref) {
  final hour = DateTime.now().hour;
  if (hour < 6) return GreetingKey.evening;
  if (hour < 12) return GreetingKey.morning;
  if (hour < 18) return GreetingKey.afternoon;
  return GreetingKey.evening;
});

String resolveGreeting(AppLocalizations l10n, GreetingKey key) {
  switch (key) {
    case GreetingKey.morning:
      return l10n.homeGreetingMorning;
    case GreetingKey.afternoon:
      return l10n.homeGreetingAfternoon;
    case GreetingKey.evening:
      return l10n.homeGreetingEvening;
  }
}

final userNameProvider = Provider<String>((ref) {
  final first = (ref.watch(profileProvider).firstName ?? '').trim();
  return first.isEmpty ? 'Client' : first;
});

final userInitialsProvider = Provider<String>((ref) {
  final name = ref.watch(userNameProvider);
  final parts = name
      .replaceAll('M.', '')
      .trim()
      .split(' ')
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'LK';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
});

/// Destinations récentes : vraies courses terminées du client connecté.
final recentDestinationsProvider =
    FutureProvider.autoDispose<List<RecentDestination>>((ref) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return const [];
  final snap = await FirebaseFirestore.instance
      .collection('bookings')
      .where('clientId', isEqualTo: uid)
      .limit(100)
      .get();

  final rows = <Map<String, dynamic>>[];
  for (final doc in snap.docs) {
    final d = doc.data();
    if (d['status'] != 'completed') continue;
    final full =
        ((d['destinationAddress'] ?? d['destination']) ?? '').toString().trim();
    if (full.isEmpty) continue;
    rows.add({'full': full, 'when': _bookingTime(d), 'price': _bookingPrice(d)});
  }
  rows.sort((a, b) {
    final x = a['when'] as DateTime?;
    final y = b['when'] as DateTime?;
    if (x == null && y == null) return 0;
    if (x == null) return 1;
    if (y == null) return -1;
    return y.compareTo(x);
  });

  final seen = <String>{};
  final out = <RecentDestination>[];
  for (final r in rows) {
    final full = r['full'] as String;
    if (!seen.add(full.toLowerCase())) continue;
    final short = full.split(',').first.trim();
    final price = r['price'] as num?;
    out.add(RecentDestination(
      label: short.length >= 3 ? short : full,
      address: full,
      relativeTime: _ago(r['when'] as DateTime?),
      priceLabel: price == null ? 'Course terminée' : _fcfa(price),
      icon: Icons.place_outlined,
    ));
    if (out.length >= 30) break;
  }
  return out;
});

DateTime? _bookingTime(Map<String, dynamic> d) {
  for (final k in ['createdAt', 'requestedAt', 'completedAt', 'updatedAt']) {
    final v = d[k];
    if (v is Timestamp) return v.toDate();
    if (v is String) {
      final t = DateTime.tryParse(v);
      if (t != null) return t;
    }
  }
  return null;
}

num? _bookingPrice(Map<String, dynamic> d) {
  for (final k in ['finalPrice', 'finalFare', 'fare', 'price', 'estimatedPrice']) {
    final v = d[k];
    if (v is num && v > 0) return v;
  }
  return null;
}

String _fcfa(num n) {
  final s = n.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return '$b FCFA';
}

String _ago(DateTime? t) {
  if (t == null) return 'Récemment';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 60) return 'Il y a ${d.inMinutes < 1 ? 1 : d.inMinutes} min';
  if (d.inHours < 24) return 'Il y a ${d.inHours} h';
  if (d.inDays < 7) return 'Il y a ${d.inDays} jour${d.inDays > 1 ? 's' : ''}';
  if (d.inDays < 30) {
    final w = d.inDays ~/ 7;
    return 'Il y a $w semaine${w > 1 ? 's' : ''}';
  }
  return 'Il y a ${d.inDays ~/ 30} mois';
}
