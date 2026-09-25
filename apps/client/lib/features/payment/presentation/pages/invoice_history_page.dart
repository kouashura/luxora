import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../domain/entities/invoice.dart';
import '../providers/payment_provider.dart';

class InvoiceHistoryPage extends ConsumerWidget {
  const InvoiceHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final invoicesAsync = ref.watch(invoicesProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: LuxoraAppBar(
        forceBackButton: true,
        overline: l10n.invoiceHistoryOverline,
        title: l10n.invoiceHistoryTitle,
      ),
      body: invoicesAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: LuxoraColors.champagne),
        ),
        error: (e, _) => Center(
          child: Text(
            '${l10n.commonError} $e',
            style: LuxoraTextStyles.bodyMedium,
          ),
        ),
        data: (invoices) {
          if (invoices.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: 48,
                    color: LuxoraColors.textTertiary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.invoiceHistoryEmpty,
                    style: LuxoraTextStyles.bodyMedium,
                  ),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 16,
            ),
            itemCount: invoices.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _InvoiceTile(invoice: invoices[i]),
          );
        },
      ),
    );
  }
}

class _InvoiceTile extends StatelessWidget {
  const _InvoiceTile({required this.invoice});

  final Invoice invoice;

  Color get _statusColor {
    switch (invoice.status) {
      case InvoiceStatus.paid:
        return LuxoraColors.success;
      case InvoiceStatus.pending:
        return LuxoraColors.champagne;
      case InvoiceStatus.failed:
        return LuxoraColors.error;
      case InvoiceStatus.refunded:
        return LuxoraColors.textSecondary;
    }
  }

  String _statusLabel(AppLocalizations l10n) {
    switch (invoice.status) {
      case InvoiceStatus.paid:
        return l10n.invoiceStatusPaid;
      case InvoiceStatus.pending:
        return l10n.invoiceStatusPending;
      case InvoiceStatus.failed:
        return l10n.invoiceStatusFailed;
      case InvoiceStatus.refunded:
        return l10n.invoiceStatusRefunded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = DateFormat('dd MMM yyyy · HH:mm', 'fr')
        .format(invoice.issuedAt);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _statusColor.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              invoice.isPaid
                  ? Icons.check_rounded
                  : Icons.error_outline_rounded,
              color: _statusColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  invoice.reference,
                  style: LuxoraTextStyles.labelLarge.copyWith(
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  date,
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    color: LuxoraColors.textTertiary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                invoice.formattedAmount,
                style: LuxoraTextStyles.labelLarge.copyWith(
                  color: LuxoraColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _statusLabel(l10n),
                style: LuxoraTextStyles.caption.copyWith(
                  color: _statusColor,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
