import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../domain/entities/payment_method.dart';
import '../providers/payment_provider.dart';

class PaymentMethodsPage extends ConsumerWidget {
  const PaymentMethodsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final methodsAsync = ref.watch(paymentMethodsProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: LuxoraAppBar(
        forceBackButton: true,
        overline: l10n.paymentMethodsOverline,
        title: l10n.paymentMethodsTitle,
      ),
      body: methodsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: LuxoraColors.champagne),
        ),
        error: (e, _) => Center(
          child: Text(
            '${l10n.commonError} $e',
            style: LuxoraTextStyles.bodyMedium,
          ),
        ),
        data: (methods) {
          return ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 16,
            ),
            children: [
              if (methods.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.credit_card_off_outlined,
                        size: 48,
                        color: LuxoraColors.textTertiary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l10n.paymentMethodsEmpty,
                        style: LuxoraTextStyles.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                ...methods.map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _PaymentMethodTile(method: m),
                  ),
                ),
              const SizedBox(height: 24),
              LuxoraPrimaryButton(
                label: l10n.paymentMethodsAdd,
                icon: Icons.add_rounded,
                onPressed: () => _showAddCardSheet(context, ref),
              ),
              const SizedBox(height: LuxoraSpacing.lg),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddCardSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LuxoraColors.graphite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _AddCardSheet(),
    );
  }
}

class _PaymentMethodTile extends ConsumerWidget {
  const _PaymentMethodTile({required this.method});

  final PaymentMethod method;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: method.isDefault
            ? Border.all(
                color: LuxoraColors.champagne.withOpacity(0.5),
                width: 1,
              )
            : null,
      ),
      child: Row(
        children: [
          Icon(
            Icons.credit_card_rounded,
            color: method.isDefault
                ? LuxoraColors.champagne
                : LuxoraColors.textSecondary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      method.brand.label,
                      style: LuxoraTextStyles.labelLarge,
                    ),
                    if (method.isDefault) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: LuxoraColors.champagne.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.paymentMethodsDefault,
                          style: LuxoraTextStyles.caption.copyWith(
                            color: LuxoraColors.champagne,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${method.maskedNumber} · ${method.expiryLabel}',
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    color: LuxoraColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(
              Icons.more_vert_rounded,
              color: LuxoraColors.textSecondary,
            ),
            color: LuxoraColors.graphite,
            onSelected: (value) async {
              final repo = ref.read(paymentRepositoryProvider);
              if (value == 'default') {
                await repo.setDefaultPaymentMethod(method.id);
              } else if (value == 'delete') {
                await repo.removePaymentMethod(method.id);
              }
            },
            itemBuilder: (_) => [
              if (!method.isDefault)
                PopupMenuItem(
                  value: 'default',
                  child: Text(l10n.paymentMethodsSetDefault),
                ),
              PopupMenuItem(
                value: 'delete',
                child: Text(l10n.paymentMethodsDelete),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddCardSheet extends ConsumerStatefulWidget {
  const _AddCardSheet();

  @override
  ConsumerState<_AddCardSheet> createState() => _AddCardSheetState();
}

class _AddCardSheetState extends ConsumerState<_AddCardSheet> {
  final _number = TextEditingController();
  final _holder = TextEditingController();
  final _expiry = TextEditingController();
  final _cvc = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _number.dispose();
    _holder.dispose();
    _expiry.dispose();
    _cvc.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final parts = _expiry.text.split('/');
    if (parts.length != 2) return;

    final month = int.tryParse(parts[0]) ?? 0;
    final year = int.tryParse('20${parts[1]}') ?? 0;

    final ok = await ref.read(addCardProvider.notifier).add(
          number: _number.text,
          expiryMonth: month,
          expiryYear: year,
          cvc: _cvc.text,
          holderName: _holder.text,
        );

    if (!mounted) return;
    if (ok) {
      ref.read(addCardProvider.notifier).reset();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(addCardProvider);

    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.paymentMethodsAddTitle,
              style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 22),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _number,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: LuxoraColors.textPrimary),
              decoration: InputDecoration(
                labelText: l10n.paymentMethodsCardNumber,
                hintText: '4242 4242 4242 4242',
              ),
              validator: (v) =>
                  (v ?? '').replaceAll(' ', '').length < 12
                      ? l10n.paymentMethodsInvalidNumber
                      : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _holder,
              style: const TextStyle(color: LuxoraColors.textPrimary),
              decoration: InputDecoration(
                labelText: l10n.paymentMethodsCardHolder,
              ),
              validator: (v) =>
                  (v ?? '').isEmpty ? l10n.paymentMethodsRequired : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _expiry,
                    keyboardType: TextInputType.datetime,
                    style:
                        const TextStyle(color: LuxoraColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: l10n.paymentMethodsExpiry,
                      hintText: 'MM/AA',
                    ),
                    validator: (v) => (v ?? '').contains('/')
                        ? null
                        : l10n.paymentMethodsExpiryFormat,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _cvc,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    style:
                        const TextStyle(color: LuxoraColors.textPrimary),
                    decoration:
                        InputDecoration(labelText: l10n.paymentMethodsCvc),
                    validator: (v) => (v ?? '').length < 3
                        ? l10n.paymentMethodsInvalidCvc
                        : null,
                  ),
                ),
              ],
            ),
            if (state.error != null) ...[
              const SizedBox(height: 12),
              Text(
                state.error!,
                style: LuxoraTextStyles.bodySmall.copyWith(
                  color: LuxoraColors.error,
                ),
              ),
            ],
            const SizedBox(height: 20),
            LuxoraPrimaryButton(
              label: l10n.paymentMethodsSave,
              isLoading: state.isLoading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
