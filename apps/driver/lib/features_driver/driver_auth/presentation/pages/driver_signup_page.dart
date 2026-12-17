import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/inputs/luxora_text_field.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/driver_auth_provider.dart';

class DriverSignupPage extends ConsumerStatefulWidget {
  const DriverSignupPage({super.key});

  @override
  ConsumerState<DriverSignupPage> createState() => _DriverSignupPageState();
}

class _DriverSignupPageState extends ConsumerState<DriverSignupPage> {
  final _nameController = TextEditingController();
  final _vehicleController = TextEditingController();
  final _plateController = TextEditingController();
  final _phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _nameController.dispose();
    _vehicleController.dispose();
    _plateController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String _phoneDigits(String v) {
    var d = v.replaceAll(RegExp(r'\D'), '');
    if (d.length == 13 && d.startsWith('225')) d = d.substring(3);
    return d;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final ok = await ref.read(driverSignupProvider.notifier).submitSignup(
          fullName: _nameController.text.trim(),
          vehicleModel: _vehicleController.text.trim(),
          vehiclePlate: _plateController.text.trim(),
          phoneNumber: '+225${_phoneDigits(_phoneController.text)}',
        );

    if (!mounted) return;

    if (ok) {
      context.go(RouteNames.driverPending);
    } else {
      final error = ref.read(driverSignupProvider).error;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(driverSignupProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'INSCRIPTION',
        title: 'Vos informations',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Text(
                'Parlez-nous\nde vous.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
              ),
              const SizedBox(height: 12),
              Text(
                'Ces informations permettront aux clients de vous reconnaître.',
                style: LuxoraTextStyles.bodyMedium,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              LuxoraTextField(
                controller: _nameController,
                label: 'Nom complet',
                hint: 'Kouassi Shura',
                prefixIcon: Icons.person_outline_rounded,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Nom requis' : null,
              ),

              const SizedBox(height: LuxoraSpacing.lg),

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
                controller: _vehicleController,
                label: 'Véhicule',
                hint: 'Mercedes Classe S',
                prefixIcon: Icons.directions_car_outlined,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Véhicule requis' : null,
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

              const SizedBox(height: LuxoraSpacing.xl),

              LuxoraPrimaryButton(
                label: 'Envoyer ma candidature',
                icon: Icons.check_rounded,
                isLoading: state.isLoading,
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
