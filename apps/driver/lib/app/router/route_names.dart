/// Noms de routes LUXORA Driver.
abstract final class RouteNames {
  // ─── Auth / Onboarding ──────────────────────────────
  static const String welcome = '/welcome';
  static const String phoneEntry = '/auth/phone';
  static const String otpVerification = '/auth/otp';
  static const String driverKyc = '/auth/driver-kyc';
  static const String driverDisabled = '/auth/disabled';
  static const String driverOnboarding = '/auth/driver-onboarding';
  static const String driverPending = '/auth/pending';
  static const String kycVerification = '/auth/kyc'; // alias

  // ─── Shell (bottom nav) ─────────────────────────────
  static const String driverHome = '/home';
  static const String home = '/home'; // alias compat
  static const String bookings = '/bookings';
  static const String earnings = '/earnings';
  static const String driverProfile = '/profile';
  static const String payoutMethods = '/earnings/payout-methods';
  static const String wallet = '/wallet';
  static const String walletRecharge = '/wallet/recharge';
  static const String supportChat = '/profile/support/chat';
  static const String reportIncident = '/profile/support/report-incident';
  static const String profile = '/profile'; // alias compat

  // ─── Sous-routes ────────────────────────────────────
  static const String rideRequest = '/ride/request';
  static const String activeRide = '/ride/active';
  static const String rideCompleted = '/ride/completed';
  static const String schedule = '/schedule';
  static const String support = '/support';
  static const String stats = '/stats';
  static const String editProfile = '/profile/edit';
  static const String settings = '/profile/settings';

  // ─── Autres ────────────────────────────────────────
  static const String notifications = '/notifications';
  static const String sos = '/safety/sos';
  static const String tripSharing = '/safety/trip-sharing';
  static const String invoiceHistory = '/profile/invoices';
  static const String paymentMethods = '/profile/payment-methods';
}
