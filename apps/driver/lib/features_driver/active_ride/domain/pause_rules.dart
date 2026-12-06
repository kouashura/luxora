const int kFreePauseMinutes = 5;
const double kPauseRatePerMinute = 500;

double pauseCostFor(int seconds) {
  final over = seconds - kFreePauseMinutes * 60;
  return over <= 0 ? 0 : (over / 60).ceil() * kPauseRatePerMinute;
}

/// Supplement de pause avec les taux figes dans la reservation.
double pauseCostWith(
  int seconds, {
  int freeMinutes = kFreePauseMinutes,
  double rate = kPauseRatePerMinute,
}) {
  final over = seconds - freeMinutes * 60;
  return over <= 0 ? 0 : (over / 60).ceil() * rate;
}
