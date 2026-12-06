import 'package:equatable/equatable.dart';

/// Stats journalières.
class DailyStat extends Equatable {
  const DailyStat({
    required this.date,
    required this.trips,
    required this.earnings,
  });

  final DateTime date;
  final int trips;
  final double earnings;

  @override
  List<Object?> get props => [date];
}

/// Stats complètes du chauffeur.
class DriverStats extends Equatable {
  const DriverStats({
    this.totalTrips = 0,
    this.totalEarnings = 0,
    this.totalCommission = 0,
    this.totalKm = 0,
    this.totalMinutes = 0,
    this.rating = 5.0,
    this.acceptanceRate = 0,
    this.acceptedCount = 0,
    this.declinedCount = 0,
    this.onlineHours = 0,
    this.dailyStats = const [],
    this.topClients = const [],
  });

  final int totalTrips;
  final double totalEarnings;
  final double totalCommission;
  final double totalKm;
  final int totalMinutes;
  final double rating;
  final double acceptanceRate;
  final int acceptedCount;
  final int declinedCount;
  final double onlineHours;
  final List<DailyStat> dailyStats;
  final List<TopClient> topClients;

  double get netEarnings => totalEarnings - totalCommission;

  @override
  List<Object?> get props => [totalTrips, totalEarnings];
}

/// Top client.
class TopClient extends Equatable {
  const TopClient({
    required this.name,
    required this.trips,
    required this.totalSpent,
  });

  final String name;
  final int trips;
  final double totalSpent;

  @override
  List<Object?> get props => [name];
}
