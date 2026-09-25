import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/inputs/luxora_text_field.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/driver_profile_provider.dart';

class DriverVehiclePage extends ConsumerStatefulWidget {
  const DriverVehiclePage({super.key});

  @override
  ConsumerState<DriverVehiclePage> createState() =>
      _DriverVehiclePageState();
}

class _DriverVehiclePageState
    extends ConsumerState<DriverVehiclePage> {
  final _modelController = TextEditingController();
  final _plateController = TextEditingController();
  final _yearController = TextEditingController();
  final _colorController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _initialized = false;

  @override
  void dispose() {
    _modelController.dispose();
    _plateController.dispose();
    _yearController.dispose();
    _colorController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final ok = await ref.read(profileActionProvider.notifier).update(
          vehicleModel: _modelController.text.trim(),
          vehiclePlate: _plateController.text.trim(),
        );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Véhicule mis à jour.' : 'Erreur'),
      ),
    );

    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(driverProfileProvider);
    final actionState = ref.watch(profileActionProvider);

    profileAsync.whenData((profile) {
      if (!_initialized && profile != null) {
        _modelController.text = profile.vehicleModel ?? '';
        _plateController.text = profile.vehiclePlate ?? '';
        _initialized = true;
      }
    });

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'PROFIL',
        title: 'Mon véhicule',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Text(
                'Mon véhicule.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
              ),
              const SizedBox(height: 12),
              Text(
                'Les informations de votre véhicule LUXORA.',
                style: LuxoraTextStyles.bodyMedium,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              // Carte véhicule
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: LuxoraColors.graphite,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: LuxoraColors.champagne.withOpacity(0.15),
                      ),
                      child: const Icon(
                        Icons.directions_car_rounded,
                        size: 36,
                        color: LuxoraColors.champagne,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Photo du véhicule',
                      style: LuxoraTextStyles.bodySmall.copyWith(
                        color: LuxoraColors.textTertiary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              LuxoraTextField(
                controller: _modelController,
                label: 'Modèle',
                hint: 'Mercedes Classe S',
                prefixIcon: Icons.directions_car_outlined,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Modèle requis' : null,
              ),
              const SizedBox(height: LuxoraSpacing.lg),
              LuxoraTextField(
                controller: _plateController,
                label: 'Immatriculation',
                hint: 'AB-123-CD',
                prefixIcon: Icons.badge_outlined,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Immatriculation requise' : null,
              ),
              const SizedBox(height: LuxoraSpacing.lg),
              LuxoraTextField(
                controller: _yearController,
                label: 'Année',
                hint: '2024',
                prefixIcon: Icons.calendar_today_outlined,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: LuxoraSpacing.lg),
              LuxoraTextField(
                controller: _colorController,
                label: 'Couleur',
                hint: 'Noir obsidienne',
                prefixIcon: Icons.palette_outlined,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              LuxoraPrimaryButton(
                label: 'Enregistrer',
                icon: Icons.check_rounded,
                isLoading: actionState.isLoading,
                onPressed: _submit,
              ),

              const SizedBox(height: LuxoraSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}
