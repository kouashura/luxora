/// Moteur de prix hybride Luxora, tout en FCFA.
class PricingConfig {
  const PricingConfig({
    this.baseFare = 1000,
    this.perKm = 200,
    this.perMinute = 25,
    this.minimumFare = 1500,
    this.roundTo = 100,
    this.maxSurge = 1.8,
    this.freeWaitMinutes = 3,
    this.waitPerMinute = 500,
    this.freePauseMinutes = 5,
    this.pausePerMinute = 500,
    this.commissionRate = 0.15,
    this.offerMinRatio = 0.90,
    this.offerMaxRatio = 1.30,
    this.cancelFreeSeconds = 120,
    this.cancelFeeEnRoute = 500,
    this.cancelFeeArrived = 1000,
    this.driverMaxWaitMinutes = 10,
  });

  final double baseFare;
  final double perKm;
  final double perMinute;
  final double minimumFare;
  final int roundTo;
  final double maxSurge;
  final int freeWaitMinutes;
  final double waitPerMinute;
  final int freePauseMinutes;
  final double pausePerMinute;
  final double commissionRate;
  final double offerMinRatio;
  final double offerMaxRatio;
  final int cancelFreeSeconds;
  final int cancelFeeEnRoute;
  final int cancelFeeArrived;
  final int driverMaxWaitMinutes;
}

class PriceBreakdown {
  const PriceBreakdown({
    required this.base,
    required this.distance,
    required this.time,
    required this.classMultiplier,
    required this.surge,
    required this.total,
    required this.minimumApplied,
  });

  final double base;
  final double distance;
  final double time;
  final double classMultiplier;
  final double surge;
  final int total;
  final bool minimumApplied;

  bool get hasSurge => surge > 1.0;
}

class PricingService {
  const PricingService({this.config = const PricingConfig()});

  final PricingConfig config;

  /// Coefficients par gamme (hypotheses a ajuster).
  static const Map<String, double> classMultipliers = {
    'berline': 1.8,
    'suv': 2.3,
    'van': 2.6,
    'limousine': 3.5,
    'prestige': 3.0,
  };
  static const double defaultMultiplier = 1.8;

  double multiplierFor(String? vehicleId) {
    final id = (vehicleId ?? '').toLowerCase();
    for (final e in classMultipliers.entries) {
      if (id.contains(e.key)) return e.value;
    }
    return defaultMultiplier;
  }

  /// Majoration horaire : pointes en semaine, nuits de week-end.
  double timeSurge(DateTime now) {
    final h = now.hour + now.minute / 60;
    final weekday = now.weekday <= 5;
    if (weekday && ((h >= 6.5 && h < 9.5) || (h >= 16.5 && h < 20.5))) {
      return 1.2;
    }
    // Nuits de vendredi et samedi : 22h-24h, puis 0h-5h le lendemain.
    final weekendNight =
        ((now.weekday == 5 || now.weekday == 6) && h >= 22) ||
            ((now.weekday == 6 || now.weekday == 7) && h < 5);
    if (weekendNight) return 1.25;
    if (h >= 22 || h < 5) return 1.15;
    return 1.0;
  }

  /// Majoration de demande : courses en attente / chauffeurs en ligne.
  double demandSurge(int pendingRequests, int onlineDrivers) {
    final ratio = pendingRequests / (onlineDrivers < 1 ? 1 : onlineDrivers);
    if (ratio <= 1) return 1.0;
    final extra = (ratio - 1) * 0.25;
    return 1.0 + (extra > 0.5 ? 0.5 : extra);
  }

  PriceBreakdown quote({
    required double distanceKm,
    required double durationMin,
    String? vehicleId,
    DateTime? now,
    int pendingRequests = 0,
    int onlineDrivers = 1,
  }) {
    final c = config;
    final mult = multiplierFor(vehicleId);
    var surge = timeSurge(now ?? DateTime.now()) *
        demandSurge(pendingRequests, onlineDrivers);
    if (surge > c.maxSurge) surge = c.maxSurge;

    final distance = distanceKm * c.perKm;
    final time = durationMin * c.perMinute;
    final subtotal = (c.baseFare + distance + time) * mult * surge;
    final minimum = c.minimumFare * mult;
    final minApplied = subtotal < minimum;
    final raw = minApplied ? minimum : subtotal;
    final total = (raw / c.roundTo).round() * c.roundTo;

    return PriceBreakdown(
      base: c.baseFare,
      distance: distance,
      time: time,
      classMultiplier: mult,
      surge: surge,
      total: total,
      minimumApplied: minApplied,
    );
  }

  /// Bornes de l'offre du client (negociation).
  ({int min, int max}) offerRange(int quoted) {
    int r(double v) => (v / config.roundTo).round() * config.roundTo;
    return (
      min: r(quoted * config.offerMinRatio),
      max: r(quoted * config.offerMaxRatio),
    );
  }

  int clampOffer(int offer, int quoted) {
    final range = offerRange(quoted);
    if (offer < range.min) return range.min;
    if (offer > range.max) return range.max;
    return offer;
  }

  double waitingCost(int minutes) {
    final billed = minutes - config.freeWaitMinutes;
    return billed <= 0 ? 0 : billed * config.waitPerMinute;
  }

  /// Supplement de pause : chaque minute entamee apres la franchise.
  double pauseCost(int seconds) {
    final over = seconds - config.freePauseMinutes * 60;
    if (over <= 0) return 0;
    return (over / 60).ceil() * config.pausePerMinute;
  }

  /// Regles de prix figees dans la reservation : client, chauffeur et
  /// facture lisent les memes taux.
  Map<String, Object> rulesSnapshot() => {
        'commissionRate': config.commissionRate,
        'freePauseMinutes': config.freePauseMinutes,
        'pausePerMinute': config.pausePerMinute,
        'freeWaitMinutes': config.freeWaitMinutes,
        'waitPerMinute': config.waitPerMinute,
        'pricingVersion': 1,
      };

  /// Frais si le client annule maintenant.
  int cancellationFee({
    required String status,
    DateTime? acceptedAt,
    DateTime? now,
  }) {
    switch (status) {
      case 'arrived':
      case 'waiting':
        return config.cancelFeeArrived;
      case 'accepted':
      case 'driver_arriving':
        final at = acceptedAt;
        if (at == null) return 0;
        final secs = (now ?? DateTime.now()).difference(at).inSeconds;
        return secs <= config.cancelFreeSeconds ? 0 : config.cancelFeeEnRoute;
      default:
        return 0;
    }
  }

  double commission(double price) => price * config.commissionRate;
  double driverNet(double price) => price - commission(price);

  String startingLabel(String? vehicleId) =>
      format(config.minimumFare * multiplierFor(vehicleId));

  String perKmLabel(String? vehicleId) =>
      '${format(config.perKm * multiplierFor(vehicleId))}/km';

  static String format(num fcfa) {
    final s = fcfa.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
      b.write(s[i]);
    }
    return '$b F';
  }
}
