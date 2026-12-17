import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/driver_document.dart';
import '../providers/driver_kyc_provider.dart';
import '../widgets/driver_document_slot.dart';

class DriverKycPage extends ConsumerWidget {
  const DriverKycPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kyc = ref.watch(driverKycProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'INSCRIPTION',
        title: 'Documents',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),

            Text(
              'Vos documents\nprofessionnels.',
              style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 12),
            Text(
              'Tous les documents sont chiffrés et confidentiels.',
              style: LuxoraTextStyles.bodyMedium,
            ),

            const SizedBox(height: LuxoraSpacing.xl),

            Text(
              'REQUIS',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            DriverDocumentSlot(
              type: DriverDocumentType.license,
              icon: Icons.drive_eta_outlined,
              hasDocument: kyc.hasDocument(DriverDocumentType.license),
              uploadProgress: kyc.progressFor(DriverDocumentType.license),
              onAdd: () => ref
                  .read(driverKycProvider.notifier)
                  .pickAndUpload(DriverDocumentType.license),
              onRemove: () => ref
                  .read(driverKycProvider.notifier)
                  .removeDocument(DriverDocumentType.license),
            ),
            const SizedBox(height: 10),
            DriverDocumentSlot(
              type: DriverDocumentType.registration,
              icon: Icons.description_outlined,
              hasDocument: kyc.hasDocument(DriverDocumentType.registration),
              uploadProgress:
                  kyc.progressFor(DriverDocumentType.registration),
              onAdd: () => ref
                  .read(driverKycProvider.notifier)
                  .pickAndUpload(DriverDocumentType.registration),
              onRemove: () => ref
                  .read(driverKycProvider.notifier)
                  .removeDocument(DriverDocumentType.registration),
            ),
            const SizedBox(height: 10),
            DriverDocumentSlot(
              type: DriverDocumentType.insurance,
              icon: Icons.shield_outlined,
              hasDocument: kyc.hasDocument(DriverDocumentType.insurance),
              uploadProgress:
                  kyc.progressFor(DriverDocumentType.insurance),
              onAdd: () => ref
                  .read(driverKycProvider.notifier)
                  .pickAndUpload(DriverDocumentType.insurance),
              onRemove: () => ref
                  .read(driverKycProvider.notifier)
                  .removeDocument(DriverDocumentType.insurance),
            ),

            const SizedBox(height: LuxoraSpacing.lg),

            Text(
              'PHOTOS',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            DriverDocumentSlot(
              type: DriverDocumentType.profilePhoto,
              icon: Icons.face_outlined,
              hasDocument: kyc.hasDocument(DriverDocumentType.profilePhoto),
              uploadProgress:
                  kyc.progressFor(DriverDocumentType.profilePhoto),
              onAdd: () => ref
                  .read(driverKycProvider.notifier)
                  .pickAndUpload(DriverDocumentType.profilePhoto),
              onRemove: () => ref
                  .read(driverKycProvider.notifier)
                  .removeDocument(DriverDocumentType.profilePhoto),
            ),
            const SizedBox(height: 10),
            DriverDocumentSlot(
              type: DriverDocumentType.vehiclePhoto,
              icon: Icons.directions_car_outlined,
              hasDocument: kyc.hasDocument(DriverDocumentType.vehiclePhoto),
              uploadProgress:
                  kyc.progressFor(DriverDocumentType.vehiclePhoto),
              onAdd: () => ref
                  .read(driverKycProvider.notifier)
                  .pickAndUpload(DriverDocumentType.vehiclePhoto),
              onRemove: () => ref
                  .read(driverKycProvider.notifier)
                  .removeDocument(DriverDocumentType.vehiclePhoto),
            ),

            const SizedBox(height: LuxoraSpacing.lg),

            if (kyc.error != null) ...[
              Text(
                kyc.error!,
                style: LuxoraTextStyles.bodySmall.copyWith(
                  color: LuxoraColors.error,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
            ],

            if (!kyc.isComplete) ...[
              Text(
                'Il reste ${DriverDocumentType.values.where((t) => t.isRequired && !kyc.hasDocument(t)).length} '
                'document(s) à ajouter.',
                style: LuxoraTextStyles.bodySmall.copyWith(
                  color: LuxoraColors.champagne,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
            ],

            LuxoraPrimaryButton(
              label: 'Soumettre mon dossier',
              icon: Icons.check_rounded,
              isLoading: kyc.isSubmitting,
              onPressed: kyc.isComplete
                  ? () async {
                      final ok =
                          await ref.read(driverKycProvider.notifier).submit();
                      if (!context.mounted) return;
                      if (ok) {
                        context.go(RouteNames.driverPending);
                      }
                    }
                  : null,
            ),

            const SizedBox(height: 8),

            Center(
              child: Text(
                'Traitement sous 24h ouvrées.',
                style: LuxoraTextStyles.caption.copyWith(fontSize: 10),
              ),
            ),

            const SizedBox(height: LuxoraSpacing.lg),
          ],
        ),
      ),
    );
  }
}
