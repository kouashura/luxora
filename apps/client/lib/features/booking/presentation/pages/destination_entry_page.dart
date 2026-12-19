import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../core/services/autocomplete_service.dart';
import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/inputs/luxora_text_field.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_radii.dart';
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

class DestinationEntryPage extends ConsumerStatefulWidget {
  const DestinationEntryPage({super.key});

  @override
  ConsumerState<DestinationEntryPage> createState() =>
      _DestinationEntryPageState();
}

class _DestinationEntryPageState extends ConsumerState<DestinationEntryPage> {
  late final TextEditingController _pickupCtrl;
  late final TextEditingController _destinationCtrl;

  List<AutocompleteResult> _suggestions = [];
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(bookingProvider);
    _pickupCtrl = TextEditingController(text: state.pickup);
    _destinationCtrl = TextEditingController(text: state.destination ?? '');
  }

  @override
  void dispose() {
    _pickupCtrl.dispose();
    _destinationCtrl.dispose();
    super.dispose();
  }

  Future<void> _searchDestination(String query) async {
    if (query.length < 3) {
      setState(() => _suggestions = []);
      return;
    }

    setState(() => _isSearching = true);

    final results = await ref
        .read(_autocompleteServiceProvider)
        .search(query, onlyCoteDIvoire: true);

    if (!mounted) return;

    setState(() {
      _suggestions = results;
      _isSearching = false;
    });
  }

  void _selectDestination(AutocompleteResult result) {
    _destinationCtrl.text = result.label;
    setState(() => _suggestions = []);
    FocusScope.of(context).unfocus();

    // ✅ Enregistrer les coordonnées dans le provider
    ref.read(selectedDestinationProvider.notifier).state =
        SelectedDestination(
      label: result.label,
      latLng: result.latLng,
    );
  }

  Future<void> _continue() async {
    await refreshPickupFromGps(ref);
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
    notifier.setPickup(_pickupCtrl.text.trim());
    notifier.setDestination(_destinationCtrl.text.trim());
    context.push(RouteNames.vehicleSelection);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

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
          const SizedBox(height: 8),
          const BookingProgress(currentStep: 1),
          const SizedBox(height: 40),

          Text(
            l10n.homeBookingTitle,
            style: LuxoraTextStyles.displayMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Indiquez votre départ, vos arrêts éventuels (3 au maximum) et votre destination.',
            style: LuxoraTextStyles.bodyMedium,
          ),

          const SizedBox(height: 40),

          LuxoraTextField(
            controller: _pickupCtrl,
            label: 'Départ',
            hint: 'Position actuelle',
            prefixIcon: Icons.my_location_outlined,
            textInputAction: TextInputAction.next,
          ),

          const SizedBox(height: 8),

          StopsEditor(
            stops: ref.watch(selectedStopsProvider),
            onChanged: (v) => ref.read(selectedStopsProvider.notifier).state = v,
          ),

          const SizedBox(height: 8),

          LuxoraTextField(
            controller: _destinationCtrl,
            label: l10n.bookingDestination,
            hint: 'Adresse, lieu, monument…',
            prefixIcon: Icons.location_on_outlined,
            textInputAction: TextInputAction.done,
            onChanged: _searchDestination,
            onSubmitted: (_) => _continue(),
          ),

          const SizedBox(height: 16),

          Expanded(
            child: _isSearching
                ? const Center(
                    child: SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: LuxoraColors.champagne,
                      ),
                    ),
                  )
                : _suggestions.isEmpty
                    ? _buildEmptyState()
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: _suggestions.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          return _SuggestionTile(
                            result: _suggestions[index],
                            onTap: () =>
                                _selectDestination(_suggestions[index]),
                          );
                        },
                      ),
          ),

          const SizedBox(height: LuxoraSpacing.md),

          LuxoraPrimaryButton(
            label: l10n.bookingContinue,
            icon: Icons.arrow_forward_rounded,
            onPressed:
                _destinationCtrl.text.trim().isEmpty ? null : _continue,
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    if (_destinationCtrl.text.trim().length < 3) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_rounded,
                size: 32,
                color: LuxoraColors.textTertiary,
              ),
              const SizedBox(height: 12),
              Text(
                'Commencez à taper une adresse…',
                style: LuxoraTextStyles.bodySmall.copyWith(
                  fontSize: 12,
                  color: LuxoraColors.textTertiary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    return Center(
      child: Text(
        'Aucun résultat en Côte d\'Ivoire',
        style: LuxoraTextStyles.bodySmall.copyWith(
          fontSize: 12,
          color: LuxoraColors.textTertiary,
        ),
      ),
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({
    required this.result,
    required this.onTap,
  });

  final AutocompleteResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: LuxoraRadii.brMd,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: LuxoraColors.charcoal,
            borderRadius: LuxoraRadii.brMd,
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: LuxoraColors.champagne.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.place_outlined,
                  size: 16,
                  color: LuxoraColors.champagne,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.label,
                      style: LuxoraTextStyles.bodyMedium.copyWith(
                        color: LuxoraColors.textPrimary,
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (result.city != null || result.country != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (result.city != null) result.city!,
                          if (result.country != null) result.country!,
                        ].join(' · '),
                        style: LuxoraTextStyles.caption.copyWith(
                          fontSize: 10,
                          color: LuxoraColors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
