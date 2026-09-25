import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/generated/app_localizations.dart';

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

final userNameProvider = Provider<String>((ref) => 'M. Kouassi');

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

/// Destinations récentes — lieux d'Abidjan.
final recentDestinationsProvider = Provider<List<RecentDestination>>((ref) {
  return const [
    RecentDestination(
      label: 'Plateau',
      address: 'Centre des affaires, Abidjan',
      relativeTime: 'Il y a 3 jours',
      priceLabel: '4 500 FCFA',
      icon: Icons.location_city_outlined,
    ),
    RecentDestination(
      label: 'Aéroport FHB',
      address: 'Félix Houphouët-Boigny, Port-Bouët',
      relativeTime: 'Il y a 1 semaine',
      priceLabel: '12 000 FCFA',
      icon: Icons.flight_takeoff_outlined,
    ),
    RecentDestination(
      label: 'Sofitel Ivoire',
      address: 'Boulevard Hassan II, Cocody',
      relativeTime: 'Il y a 2 semaines',
      priceLabel: '3 800 FCFA',
      icon: Icons.hotel_outlined,
    ),
  ];
});
