import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/providers/observability_providers.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/firebase/providers/firestore_providers.dart';
import '../../../../core/firebase/models/booking_model.dart';
import '../../domain/entities/booking_entities.dart';
import 'destination_provider.dart';
import 'booking_price_provider.dart';

// ─── État du flux Booking (local, non persisté) ──────────
@immutable
class BookingState {
  const BookingState({
    this.pickup = 'Position actuelle',
    this.destination,
    this.selectedVehicleId,
    this.selectedPreferences = const {},
    this.scheduledAt,
    this.bookingId,
  });

  final String pickup;
  final String? destination;
  final String? selectedVehicleId;
  final Set<String> selectedPreferences;
  final DateTime? scheduledAt;
  final String? bookingId;

  BookingState copyWith({
    String? pickup,
    String? destination,
    String? selectedVehicleId,
    Set<String>? selectedPreferences,
    DateTime? scheduledAt,
    String? bookingId,
  }) {
    return BookingState(
      pickup: pickup ?? this.pickup,
      destination: destination ?? this.destination,
      selectedVehicleId: selectedVehicleId ?? this.selectedVehicleId,
      selectedPreferences: selectedPreferences ?? this.selectedPreferences,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      bookingId: bookingId ?? this.bookingId,
    );
  }
}

class BookingNotifier extends StateNotifier<BookingState> {
  BookingNotifier(this._ref) : super(const BookingState());

  /// Reprend le suivi d'une course existante (ex. depuis l'accueil).
  void resume(String bookingId) => state = state.copyWith(bookingId: bookingId);

  final Ref _ref;

  void setPickup(String value) => state = state.copyWith(pickup: value);
  void setDestination(String value) =>
      state = state.copyWith(destination: value);
  void selectVehicle(String id) =>
      state = state.copyWith(selectedVehicleId: id);

  void togglePreference(String id) {
    final next = Set<String>.from(state.selectedPreferences);
    if (next.contains(id)) {
      next.remove(id);
    } else {
      next.add(id);
    }
    state = state.copyWith(selectedPreferences: next);
  }

  void reset() {
    state = const BookingState();
    _ref.read(selectedStopsProvider.notifier).state = const [];
    _ref.read(chosenPickupProvider.notifier).state = null;
    _ref.read(passengerProvider.notifier).state = null;
  }

  /// Crée la réservation dans Firestore.
  Future<String?> submitBooking({
    required double estimatedPrice,
    required Duration estimatedDuration,
    required String vehicleId,
    Map<String, Object?>? extraFields,
  }) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) {
      debugPrint('❌ submitBooking : uid null');
      return null;
    }
    if (state.destination == null) {
      debugPrint('❌ submitBooking : destination null');
      return null;
    }

    try {
      final repository = _ref.read(bookingRepositoryFirestoreProvider);
      final dest = _ref.read(selectedDestinationProvider);
      final pick = _ref.read(selectedPickupProvider);
      final stops = _ref.read(selectedStopsProvider);
      final passenger = _ref.read(passengerProvider);
      final quoteId = _ref.read(serverQuoteProvider).valueOrNull?.id;
      final bookingId = await repository.createBooking(
        clientId: uid,
        pickup: state.pickup,
        destination: state.destination!,
        vehicleId: vehicleId,
        preferences: state.selectedPreferences.toList(),
        estimatedPrice: estimatedPrice,
        scheduledAt: state.scheduledAt,
        pickupLocation: GeoPoint(pick.latitude, pick.longitude),
        destinationLocation: dest == null
            ? null
            : GeoPoint(dest.latLng.latitude, dest.latLng.longitude),
        extraFields: {
          ...?extraFields,
          if (quoteId != null) 'quoteId': quoteId,
          if (passenger != null) ...{
            'forOther': true,
            'passengerName': passenger.name,
            'passengerPhone': passenger.phone,
          },
          if (stops.isNotEmpty)
            'stops': [
              for (final s in stops)
                {
                  'label': s.label,
                  'lat': s.latLng.latitude,
                  'lng': s.latLng.longitude,
                  'status': 'pending',
                },
            ],
        },
      );

      // Stocke le bookingId dans le state pour le tracking
      state = state.copyWith(bookingId: bookingId);
      if (passenger != null) {
        try {
          await FirebaseFirestore.instance
              .collection('bookings')
              .doc('$bookingId')
              .collection('messages')
              .add({
            'senderId': uid,
            'role': 'client',
            'text': 'Course commandée pour un proche : ${passenger.name}, '
                '${passenger.phone}. Merci de l\'appeler à votre arrivée au point de départ.',
            'createdAt': FieldValue.serverTimestamp(),
          });
        } catch (e) {
          debugPrint('message passager: $e');
        }
      }
      debugPrint('✅ Booking créé : $bookingId');
      await _ref.read(analyticsServiceProvider).logBookingCreated(
            vehicleId: vehicleId,
            price: estimatedPrice,
          );
      return bookingId;
    } catch (e) {
      debugPrint('❌ Erreur createBooking : $e');
      return null;
    }
  }
}

final bookingProvider =
    StateNotifierProvider<BookingNotifier, BookingState>((ref) {
  return BookingNotifier(ref);
});

// ─── Stream des réservations de l'utilisateur (Firestore) ─
final userBookingsProvider =
    StreamProvider.autoDispose<List<BookingModel>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref
      .watch(bookingRepositoryFirestoreProvider)
      .streamClientBookings(uid);
});

// ─── Flotte mock (à migrer plus tard vers Firestore) ─────
final vehicleClassesProvider = Provider<List<VehicleClass>>((ref) {
  return const [
    VehicleClass(
      id: 'berline',
      name: 'Berline',
      tagline: 'L\'essentiel, sublimé.',
      description:
          'Mercedes Classe E ou équivalent. Idéale pour vos trajets urbains.',
      basePrice: 25,
      pricePerKm: 2.2,
      eta: 4,
      capacity: 3,
      icon: Icons.directions_car_filled_outlined,
      accent: Color(0xFF6B7C93),
    ),
    VehicleClass(
      id: 'suv',
      name: 'SUV',
      tagline: 'L\'espace, sans compromis.',
      description: 'Range Rover Velar ou équivalent. Confort et présence.',
      basePrice: 38,
      pricePerKm: 3.1,
      eta: 6,
      capacity: 4,
      icon: Icons.airport_shuttle_outlined,
      accent: Color(0xFF4A5A6B),
    ),
    VehicleClass(
      id: 'van',
      name: 'Van',
      tagline: 'Le voyage, en groupe.',
      description: 'Mercedes Classe V ou équivalent. Jusqu\'à 7 passagers.',
      basePrice: 52,
      pricePerKm: 3.8,
      eta: 8,
      capacity: 7,
      icon: Icons.directions_bus_filled_outlined,
      accent: Color(0xFF5B4A6B),
    ),
    VehicleClass(
      id: 'limousine',
      name: 'Limousine',
      tagline: 'L\'exception, à chaque instant.',
      description: 'Mercedes Classe S ou équivalent. L\'expérience ultime.',
      basePrice: 88,
      pricePerKm: 5.5,
      eta: 10,
      capacity: 3,
      icon: Icons.auto_awesome_outlined,
      accent: Color(0xFFC9A24B),
    ),
  ];
});

// ─── Préférences chauffeur (mock) ────────────────────────
final chauffeurPreferencesProvider = Provider<List<ChauffeurPreference>>((ref) {
  return const [
    ChauffeurPreference(
      id: 'silence',
      label: 'Silence',
      icon: Icons.volume_off_outlined,
    ),
    ChauffeurPreference(
      id: 'music',
      label: 'Musique',
      icon: Icons.music_note_outlined,
    ),
    ChauffeurPreference(
      id: 'conversation',
      label: 'Conversation',
      icon: Icons.chat_bubble_outline,
    ),
    ChauffeurPreference(
      id: 'ac',
      label: 'Climatisation',
      icon: Icons.ac_unit_outlined,
    ),
    ChauffeurPreference(
      id: 'water',
      label: 'Eau fraîche',
      icon: Icons.local_drink_outlined,
    ),
    ChauffeurPreference(
      id: 'wifi',
      label: 'Wi-Fi',
      icon: Icons.wifi_outlined,
    ),
    ChauffeurPreference(
      id: 'newspaper',
      label: 'Presse',
      icon: Icons.menu_book_outlined,
    ),
    ChauffeurPreference(
      id: 'english',
      label: 'Anglais',
      icon: Icons.language_outlined,
    ),
  ];
});
