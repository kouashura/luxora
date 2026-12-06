import 'package:equatable/equatable.dart';

import 'driver_booking.dart';

/// Détail complet d’une course.
class BookingDetail extends Equatable {
  const BookingDetail({
    required this.booking,
    this.clientRating,
    this.clientComment,
    this.invoiceUrl,
    this.paymentMethod,
    this.incidentReported = false,
  });

  final DriverBooking booking;
  final double? clientRating;
  final String? clientComment;
  final String? invoiceUrl;
  final String? paymentMethod;
  final bool incidentReported;

  @override
  List<Object?> get props => [booking, clientRating, incidentReported];
}
