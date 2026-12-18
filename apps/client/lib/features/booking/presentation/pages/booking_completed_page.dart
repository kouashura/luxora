import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/route_names.dart';
import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../../driver/presentation/providers/driver_provider.dart';
import '../../data/services/booking_actions_provider.dart';
import '../providers/booking_provider.dart';
import '../providers/tracking_provider.dart';

const _payApi = String.fromEnvironment('OTP_API_URL');

class BookingCompletedPage extends ConsumerStatefulWidget {
  const BookingCompletedPage({super.key});

  @override
  ConsumerState<BookingCompletedPage> createState() =>
      _BookingCompletedPageState();
}

class _BookingCompletedPageState extends ConsumerState<BookingCompletedPage> {
  bool _isPaying = false;
  bool _isPaid = false;
  int _rating = 0;
  bool _isRating = false;
  bool _ratingDone = false;

  Future<void> _handlePay(String bookingId) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.payments_outlined),
              title: const Text('Espèces'),
              subtitle: const Text('Je paie le chauffeur directement'),
              onTap: () => Navigator.pop(ctx, 'cash'),
            ),
            ListTile(
              leading: const Icon(Icons.phone_android),
              title: const Text('Wave'),
              subtitle: const Text('Paiement mobile sécurisé'),
              onTap: () => Navigator.pop(ctx, 'wave'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'cash') return _payCash(bookingId);
    return _payWave(bookingId);
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _payCash(String bookingId) async {
    setState(() => _isPaying = true);
    try {
      await ref.read(bookingActionsServiceProvider).markAsPaid(bookingId);
      if (!mounted) return;
      setState(() {
        _isPaid = true;
        _isPaying = false;
      });
      _toast('Paiement en espèces enregistré ✅');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isPaying = false);
      _toast('Erreur paiement : $e');
    }
  }

  Future<Map<String, dynamic>> _payCall(
      String path, Map<String, dynamic> body) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    final r = await http
        .post(
          Uri.parse('$_payApi$path'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    final data = r.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode != 200) throw Exception(data['error'] ?? r.statusCode);
    return data;
  }

  Future<void> _payWave(String bookingId) async {
    final ctrl = TextEditingController(
      text: (FirebaseAuth.instance.currentUser?.phoneNumber ?? '')
          .replaceAll(RegExp(r'\D'), '')
          .replaceFirst(RegExp(r'^225'), ''),
    );
    final phone = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Numéro Wave'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          maxLength: 10,
          decoration: const InputDecoration(hintText: '07 XX XX XX XX'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Payer'),
          ),
        ],
      ),
    );
    if (phone == null || !mounted) return;
    setState(() => _isPaying = true);
    try {
      final r = await _payCall(
        '/rides/pay',
        {'bookingId': bookingId, 'phone': phone},
      );
      final id = r['id'] as String;
      final url = r['url'] as String?;
      if (url != null) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
      _toast('Validez le paiement dans Wave…');
      for (var i = 0; i < 45 && mounted; i++) {
        await Future<void>.delayed(const Duration(seconds: 4));
        final s = (await _payCall('/rides/pay/$id/check', {}))['status'];
        if (s == 'paid' || s == 'duplicate') {
          if (!mounted) return;
          setState(() {
            _isPaid = true;
            _isPaying = false;
          });
          _toast('Paiement Wave confirmé ✅');
          return;
        }
        if (s == 'failed' || s == 'underpaid') break;
      }
      if (!mounted) return;
      setState(() => _isPaying = false);
      _toast('Paiement Wave non confirmé. Réessayez ou payez en espèces.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isPaying = false);
      _toast(e.toString().contains('already_paid')
          ? 'Course déjà payée.'
          : 'Erreur Wave : $e');
    }
  }

  Future<void> _handleRate(String bookingId, int stars) async {
    setState(() {
      _rating = stars;
      _isRating = true;
    });
    try {
      await ref.read(bookingActionsServiceProvider).rateDriver(
            bookingId: bookingId,
            stars: stars,
          );
      if (!mounted) return;
      setState(() {
        _isRating = false;
        _ratingDone = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Merci pour votre note ⭐')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isRating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur note : $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookingState = ref.watch(bookingProvider);
    final bookingId = bookingState.bookingId;

    final trackingAsync = bookingId != null
        ? ref.watch(bookingTrackingProvider(bookingId))
        : const AsyncValue<BookingTrackingState?>.data(null);
    final tracking = trackingAsync.valueOrNull;

    final estimated = tracking?.estimatedPrice ?? 0.0;
    final waitingCost = tracking?.waitingCost ?? 0.0;
    final waitingMin = tracking?.waitingMinutes ?? 0;
    final finalPrice = tracking?.finalPrice ?? (estimated + waitingCost);

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      appBar: const LuxoraAppBar(
        forceBackButton: false,
        overline: 'TERMINÉE',
        title: 'Course terminée',
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),

              // ─── Icône succès ────────────────────────
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: LuxoraColors.champagne.withOpacity(0.1),
                    border: Border.all(
                      color: LuxoraColors.champagne.withOpacity(0.4),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 48,
                    color: LuxoraColors.champagne,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              Text(
                'Course\nterminée.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 32),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 12),

              Text(
                'Merci d\'avoir voyagé avec LUXORA.',
                style: LuxoraTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              // ─── Montant ─────────────────────────────
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: LuxoraColors.graphite,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: LuxoraColors.champagne.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'MONTANT TOTAL',
                      style: LuxoraTextStyles.overline.copyWith(
                        fontSize: 9,
                        color: LuxoraColors.textTertiary,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${finalPrice.toStringAsFixed(0)} F',
                      style: LuxoraTextStyles.displayMedium.copyWith(
                        fontSize: 44,
                        color: LuxoraColors.champagne,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (_isPaid)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 14,
                            color: LuxoraColors.success,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Payé',
                            style: LuxoraTextStyles.bodySmall.copyWith(
                              fontSize: 11,
                              color: LuxoraColors.success,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        'En attente de paiement',
                        style: LuxoraTextStyles.bodySmall.copyWith(
                          fontSize: 11,
                          color: LuxoraColors.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: LuxoraSpacing.lg),

              // ─── Bouton Payer ────────────────────────
              if (bookingId != null && !_isPaid)
                LuxoraPrimaryButton(
                  label: _isPaying ? 'Paiement en cours…' : 'Payer maintenant',
                  icon: Icons.payment_rounded,
                  onPressed: _isPaying ? null : () => _handlePay(bookingId),
                ),

              if (bookingId != null) _FavoriteDriverButton(bookingId: bookingId),

              if (_isPaid) ...[
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Paiement confirmé ✅',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      color: LuxoraColors.success,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: LuxoraSpacing.lg),

              // ─── Détails ─────────────────────────────
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: LuxoraColors.graphite,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    // ─ Prix course ─
                    _DetailRow(
                      label: 'Prix course',
                      value: '${estimated.toStringAsFixed(0)} F',
                    ),

                    // ─ Attente (si applicable) ─
                    if (waitingCost > 0) ...[
                      const Divider(
                        color: LuxoraColors.divider,
                        height: 24,
                      ),
                      _DetailRow(
                        label: 'Attente ($waitingMin min)',
                        value: '+ ${waitingCost.toStringAsFixed(0)} F',
                        valueColor: LuxoraColors.champagne,
                      ),
                    ],

                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),

                    // ─ Total ─
                    _DetailRow(
                      label: 'Total',
                      value: '${finalPrice.toStringAsFixed(0)} F',
                      valueColor: LuxoraColors.champagne,
                    ),

                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),

                    // ─ Trajet ─
                    _DetailRow(
                      label: 'Trajet',
                      value: tracking?.distanceKm != null
                          ? '${tracking!.distanceKm!.toStringAsFixed(1)} km'
                          : '—',
                    ),

                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),

                    // ─ Durée ─
                    _DetailRow(
                      label: 'Durée',
                      value: tracking?.durationMin != null
                          ? '${tracking!.durationMin} min'
                          : '—',
                    ),

                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),

                    // ─ Date ─
                    _DetailRow(
                      label: 'Date',
                      value: DateFormat('dd MMM yyyy · HH:mm', 'fr').format(
                        tracking?.updatedAt ?? DateTime.now(),
                      ),
                    ),

                    // ─ Chauffeur ─
                    if (tracking?.driverName != null) ...[
                      const Divider(
                        color: LuxoraColors.divider,
                        height: 24,
                      ),
                      _DetailRow(
                        label: 'Chauffeur',
                        value: tracking!.driverName!,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: LuxoraSpacing.lg),

              // ─── Note chauffeur (si payé) ────────────
              if (_isPaid && bookingId != null && !_ratingDone)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LuxoraColors.graphite,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Notez votre chauffeur',
                        style:
                            LuxoraTextStyles.titleMedium.copyWith(fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Optionnel — vous pouvez passer',
                        style: LuxoraTextStyles.bodySmall.copyWith(
                          fontSize: 11,
                          color: LuxoraColors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (i) {
                          final star = i + 1;
                          return IconButton(
                            onPressed: _isRating
                                ? null
                                : () => _handleRate(bookingId, star),
                            icon: Icon(
                              star <= _rating
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: 32,
                              color: star <= _rating
                                  ? LuxoraColors.champagne
                                  : LuxoraColors.textTertiary,
                            ),
                          );
                        }),
                      ),
                      if (_rating > 0)
                        TextButton(
                          onPressed: () {
                            setState(() => _ratingDone = true);
                          },
                          child: const Text('Passer'),
                        ),
                    ],
                  ),
                ),

              if (_ratingDone) ...[
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Merci pour votre note ⭐',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      color: LuxoraColors.champagne,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: LuxoraSpacing.xl),

              // ─── Bouton retour ───────────────────────
              LuxoraPrimaryButton(
                label: 'Retour à l\'accueil',
                icon: Icons.home_rounded,
                onPressed: () {
                  ref.read(bookingProvider.notifier).reset();
                  context.go(RouteNames.home);
                },
              ),

              const SizedBox(height: LuxoraSpacing.xxxl),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: LuxoraTextStyles.bodySmall.copyWith(
            fontSize: 13,
            color: LuxoraColors.textSecondary,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: LuxoraTextStyles.labelLarge.copyWith(
            fontSize: 13,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

/// « Ajouter aux favoris » : le chauffeur sera proposé en priorité s'il est à moins de 10 min.
class _FavoriteDriverButton extends ConsumerStatefulWidget {
  const _FavoriteDriverButton({required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<_FavoriteDriverButton> createState() =>
      _FavoriteDriverButtonState();
}

class _FavoriteDriverButtonState extends ConsumerState<_FavoriteDriverButton> {
  String? _driverId;
  String _driverName = 'ce chauffeur';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('bookings')
          .doc(widget.bookingId)
          .get();
      final d = snap.data();
      if (d == null || !mounted) return;
      final name = (d['driverName'] as String?)?.trim() ?? '';
      setState(() {
        _driverId = d['driverId'] as String?;
        if (name.isNotEmpty) _driverName = name.split(' ').first;
      });
    } catch (_) {}
  }

  Future<void> _toggle(String id, bool isFav) async {
    final ok = await ref
        .read(favoriteActionProvider.notifier)
        .toggle(id, isFavorite: !isFav);
    ref.invalidate(isFavoriteProvider(id));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          !ok
              ? 'Action impossible. Réessayez.'
              : isFav
                  ? '$_driverName a été retiré de vos favoris.'
                  : '$_driverName est dans vos favoris : il vous sera proposé en priorité.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = _driverId;
    if (id == null || id.isEmpty) return const SizedBox.shrink();
    final isFav = ref.watch(isFavoriteProvider(id)).valueOrNull ?? false;
    final busy = ref.watch(favoriteActionProvider).processingIds.contains(id);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        onPressed: busy ? null : () => _toggle(id, isFav),
        icon: Icon(
          isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: LuxoraColors.champagne,
        ),
        label: Text(
          isFav ? 'Chauffeur favori' : 'Ajouter $_driverName aux favoris',
          style: const TextStyle(color: LuxoraColors.champagne),
        ),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
          side: BorderSide(color: LuxoraColors.champagne.withOpacity(0.4)),
        ),
      ),
    );
  }
}
