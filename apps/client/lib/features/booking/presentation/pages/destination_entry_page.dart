import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/services/autocomplete_service.dart';
import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../providers/booking_provider.dart';
import '../providers/destination_provider.dart';
import '../widgets/booking_progress.dart';
import '../widgets/stops_editor.dart';

final _autocompleteServiceProvider = Provider<AutocompleteService>((ref) {
  return AutocompleteService();
});

/// Au-delà de cette distance entre le client et le départ choisi,
/// on demande pour qui est la course.
const double _kFarPickupMeters = 500;

class DestinationEntryPage extends ConsumerStatefulWidget {
  const DestinationEntryPage({super.key});

  @override
  ConsumerState<DestinationEntryPage> createState() =>
      _DestinationEntryPageState();
}

class _DestinationEntryPageState extends ConsumerState<DestinationEntryPage> {
  late final TextEditingController _destinationCtrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(bookingProvider);
    _destinationCtrl = TextEditingController(text: state.destination ?? '');
  }

  @override
  void dispose() {
    _destinationCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPickup() async {
    final place = await pickPlace(context, title: 'Point de départ');
    if (place == null || !mounted) return;
    ref.read(chosenPickupProvider.notifier).state = place;
  }

  void _useMyPosition() {
    ref.read(chosenPickupProvider.notifier).state = null;
    ref.read(passengerProvider.notifier).state = null;
  }

  /// Recherche de la destination dans une page plein écran :
  /// les suggestions restent toujours visibles au-dessus du clavier.
  Future<void> _pickDestination() async {
    final place = await pickPlace(context, title: 'Où allez-vous ?');
    if (place == null || !mounted) return;
    setState(() => _destinationCtrl.text = place.label);
    ref.read(selectedDestinationProvider.notifier).state = place;
  }

  Future<void> _continue() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final gps = await currentGpsPosition();
      final chosen = ref.read(chosenPickupProvider);
      if (chosen == null) {
        if (gps != null) ref.read(selectedPickupProvider.notifier).state = gps;
        ref.read(passengerProvider.notifier).state = null;
      } else {
        ref.read(selectedPickupProvider.notifier).state = chosen.latLng;
        final dist = gps == null
            ? null
            : const Distance().as(LengthUnit.Meter, gps, chosen.latLng);
        if (dist == null || dist > _kFarPickupMeters) {
          if (!mounted) return;
          final who = await _askWhoFor(dist);
          if (who == null) return;
          ref.read(passengerProvider.notifier).state = who.$2;
        } else {
          ref.read(passengerProvider.notifier).state = null;
        }
      }

      final typed = _destinationCtrl.text.trim();
      final current = ref.read(selectedDestinationProvider);
      // Coordonnées absentes ou périmées : on les retrouve depuis le texte
      if (current == null || current.label != typed) {
        final found = await ref
            .read(_autocompleteServiceProvider)
            .search(typed, onlyCoteDIvoire: true, limit: 1);
        if (found.isNotEmpty) {
          ref.read(selectedDestinationProvider.notifier).state =
              SelectedDestination(label: typed, latLng: found.first.latLng);
        } else {
          ref.read(selectedDestinationProvider.notifier).state = null;
        }
      }
      if (!mounted) return;
      final notifier = ref.read(bookingProvider.notifier);
      notifier.setPickup(chosen?.label ?? 'Position actuelle');
      notifier.setDestination(typed);
      context.push(RouteNames.vehicleSelection);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Départ éloigné : pour moi, ou pour un proche (prénom + numéro).
  /// Renvoie null si le client ferme la fenêtre.
  Future<(String, Passenger?)?> _askWhoFor(double? distM) {
    final prev = ref.read(passengerProvider);
    final nameCtrl = TextEditingController(text: prev?.name ?? '');
    final phoneCtrl = TextEditingController(
        text: prev == null ? '' : prev.phone.replaceFirst('+225', ''));
    var forOther = true;
    String? error;
    final far = distM == null
        ? 'Nous ne connaissons pas votre position actuelle.'
        : 'Le point de départ est à ${distM >= 1000 ? '${(distM / 1000).toStringAsFixed(1)} km' : '${distM.round()} m'} de vous.';

    return showModalBottomSheet<(String, Passenger?)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: LuxoraColors.graphite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          InputDecoration deco(String hint, IconData icon, {String? prefix}) =>
              InputDecoration(
                hintText: hint,
                prefixText: prefix,
                prefixIcon: Icon(icon, color: LuxoraColors.champagne),
                filled: true,
                fillColor: LuxoraColors.charcoal,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              );
          return Padding(
            padding: EdgeInsets.fromLTRB(
                20, 20, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Pour qui est cette course ?',
                      style: LuxoraTextStyles.titleMedium),
                  const SizedBox(height: 8),
                  Text(far, style: LuxoraTextStyles.bodySmall),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Pour un proche'),
                        selected: forOther,
                        onSelected: (_) => setLocal(() => forOther = true),
                      ),
                      ChoiceChip(
                        label: const Text('Pour moi'),
                        selected: !forOther,
                        onSelected: (_) => setLocal(() => forOther = false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (forOther) ...[
                    TextField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      style: const TextStyle(color: LuxoraColors.textPrimary),
                      decoration:
                          deco('Prénom du passager', Icons.person_outline),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      style: const TextStyle(color: LuxoraColors.textPrimary),
                      decoration: deco('07 00 00 00 00', Icons.phone_outlined,
                          prefix: '+225 '),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Le chauffeur verra ce prénom et ce numéro pour appeler le passager à son arrivée.',
                      style: LuxoraTextStyles.caption.copyWith(
                          fontSize: 11, color: LuxoraColors.textTertiary),
                    ),
                  ] else
                    Text(
                      'Le chauffeur vous attendra au point de départ choisi.',
                      style: LuxoraTextStyles.bodySmall,
                    ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(error!,
                        style: LuxoraTextStyles.bodySmall
                            .copyWith(color: LuxoraColors.error)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: LuxoraColors.champagne,
                      foregroundColor: LuxoraColors.obsidian,
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: () {
                      if (!forOther) {
                        Navigator.of(ctx).pop(('self', null));
                        return;
                      }
                      final name = nameCtrl.text.trim();
                      final phone = normalizeCiPhone(phoneCtrl.text);
                      if (name.length < 2) {
                        setLocal(() => error = 'Indiquez le prénom du passager.');
                        return;
                      }
                      if (phone == null) {
                        setLocal(() => error =
                            'Numéro invalide : 10 chiffres, par exemple 07 00 00 00 00.');
                        return;
                      }
                      Navigator.of(ctx)
                          .pop(('other', Passenger(name: name, phone: phone)));
                    },
                    child: const Text('Continuer'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dest = _destinationCtrl.text.trim();
    final chosen = ref.watch(chosenPickupProvider);
    final passenger = ref.watch(passengerProvider);

    Widget caption(String t) => Text(
          t,
          style: LuxoraTextStyles.caption.copyWith(
            fontSize: 11,
            letterSpacing: 1.6,
            color: LuxoraColors.textSecondary,
          ),
        );

    return LuxoraScaffold(
      scrollable: false,
      appBar: LuxoraAppBar(
        forceBackButton: true,
        overline: l10n.homeBookingOverline,
        title: l10n.bookingDestination,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: [
                const SizedBox(height: 8),
                const BookingProgress(currentStep: 1),
                const SizedBox(height: 24),
                Text(
                  l10n.homeBookingTitle,
                  style: LuxoraTextStyles.displayMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Indiquez votre départ, vos arrêts éventuels (3 au maximum) et votre destination.',
                  style: LuxoraTextStyles.bodyMedium,
                ),
                const SizedBox(height: 24),
                caption('DÉPART'),
                const SizedBox(height: 8),
                _PlaceTile(
                  icon: chosen == null
                      ? Icons.my_location_outlined
                      : Icons.trip_origin_rounded,
                  text: chosen?.label ?? 'Position actuelle',
                  placeholder: false,
                  trailing: chosen == null
                      ? Icons.edit_outlined
                      : Icons.gps_fixed_rounded,
                  trailingTooltip: chosen == null
                      ? 'Choisir un autre départ'
                      : 'Revenir à ma position',
                  onTrailing: chosen == null ? _pickPickup : _useMyPosition,
                  onTap: _pickPickup,
                ),
                if (passenger != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Pour ${passenger.name} · ${passenger.phone}',
                    style: LuxoraTextStyles.caption.copyWith(
                        fontSize: 11, color: LuxoraColors.champagne),
                  ),
                ],
                const SizedBox(height: 8),
                StopsEditor(
                  stops: ref.watch(selectedStopsProvider),
                  onChanged: (v) =>
                      ref.read(selectedStopsProvider.notifier).state = v,
                ),
                const SizedBox(height: 8),
                caption('DESTINATION'),
                const SizedBox(height: 8),
                _PlaceTile(
                  icon: Icons.location_on_outlined,
                  text: dest.isEmpty ? 'Lieu, quartier, commerce, adresse…' : dest,
                  placeholder: dest.isEmpty,
                  trailing: dest.isEmpty ? Icons.search_rounded : Icons.edit_outlined,
                  trailingTooltip: 'Rechercher',
                  onTrailing: _pickDestination,
                  onTap: _pickDestination,
                  gold: true,
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
          const SizedBox(height: LuxoraSpacing.md),
          LuxoraPrimaryButton(
            label: l10n.bookingContinue,
            icon: Icons.arrow_forward_rounded,
            isLoading: _busy,
            onPressed: dest.isEmpty ? null : _continue,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile({
    required this.icon,
    required this.text,
    required this.placeholder,
    required this.trailing,
    required this.trailingTooltip,
    required this.onTrailing,
    required this.onTap,
    this.gold = false,
  });

  final IconData icon;
  final String text;
  final bool placeholder;
  final IconData trailing;
  final String trailingTooltip;
  final VoidCallback onTrailing;
  final VoidCallback onTap;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
          constraints: const BoxConstraints(minHeight: 60),
          decoration: BoxDecoration(
            color: LuxoraColors.charcoal,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: LuxoraColors.champagne.withOpacity(gold ? 0.8 : 0.25),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: LuxoraColors.champagne, size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: LuxoraTextStyles.bodyLarge.copyWith(
                    fontSize: 15,
                    color: placeholder
                        ? LuxoraColors.textTertiary
                        : LuxoraColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: trailingTooltip,
                onPressed: onTrailing,
                icon: Icon(trailing, color: LuxoraColors.champagne, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
