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
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';

class DriverVehiclePage extends ConsumerStatefulWidget {
  const DriverVehiclePage({super.key});

  @override
  ConsumerState<DriverVehiclePage> createState() =>
      _DriverVehiclePageState();
}

class _DriverVehiclePageState
    extends ConsumerState<DriverVehiclePage> {
  final _modelController = TextEditingController();
  final _brandController = TextEditingController();
  final _plateController = TextEditingController();
  final _yearController = TextEditingController();
  final _colorController = TextEditingController();
  final _phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _initialized = false;

  @override
  void dispose() {
    _modelController.dispose();
    _brandController.dispose();
    _plateController.dispose();
    _yearController.dispose();
    _colorController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String _phoneDigits(String v) {
    var d = v.replaceAll(RegExp(r'\D'), '');
    if (d.length == 13 && d.startsWith('225')) d = d.substring(3);
    return d;
  }

  String _normPhone(String v) => '+225${_phoneDigits(v)}';

  String _normPlate(String v) =>
      v.toUpperCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  Future<bool> _savePhone() async {
    final uid = ref.read(firebaseUidProvider);
    if (uid == null) return false;
    try {
      await ref
          .read(firebaseFirestoreDriverProvider)
          .collection('drivers')
          .doc(uid)
          .set({
        'phoneNumber': _normPhone(_phoneController.text),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    var ok = await ref.read(profileActionProvider.notifier).update(
          vehicleModel: _modelController.text.trim(),
          vehiclePlate: _normPlate(_plateController.text),
          vehicleBrand: _brandController.text.trim(),
          vehicleColor: _colorController.text.trim(),
        );
    if (ok) ok = await _savePhone();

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
        _brandController.text = profile.vehicleBrand ?? '';
        _colorController.text = profile.vehicleColor ?? '';
        _phoneController.text = profile.phoneNumber;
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
                'Téléphone et véhicule : tous les champs marqués sont obligatoires pour recevoir des courses.',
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
                controller: _phoneController,
                label: 'Téléphone',
                hint: '07 00 00 00 00',
                prefixIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                validator: (v) => _phoneDigits(v ?? '').length == 10
                    ? null
                    : 'Numéro à 10 chiffres requis',
              ),
              const SizedBox(height: LuxoraSpacing.lg),
              LuxoraTextField(
                controller: _brandController,
                label: 'Marque',
                hint: 'Mercedes',
                prefixIcon: Icons.directions_car_outlined,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Marque requise' : null,
              ),
              const SizedBox(height: LuxoraSpacing.lg),
              LuxoraTextField(
                controller: _modelController,
                label: 'Modèle',
                hint: 'Classe S',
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
                validator: (v) {
                  final t = _normPlate(v ?? '');
                  if (t.isEmpty) return 'Immatriculation requise';
                  return RegExp(r'^[A-Z0-9][A-Z0-9 \-]{3,14}[A-Z0-9]$')
                          .hasMatch(t)
                      ? null
                      : 'Format invalide (ex : 1234 AB 01)';
                },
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
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Couleur requise' : null,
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
