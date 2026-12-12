import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/wallet.dart';
import '../providers/wallet_provider.dart';
import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/network/wallet_api.dart';
import '../../../../core/services/providers/driver_location_providers.dart';

class RechargePage extends ConsumerStatefulWidget {
  const RechargePage({super.key});

  @override
  ConsumerState<RechargePage> createState() => _RechargePageState();
}

class _RechargePageState extends ConsumerState<RechargePage> {
  double _amount = 1000;
  WalletTxSource _source = WalletTxSource.orangeMoney;

  final _api = WalletApi();
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  bool _busy = false;
  bool _checking = false;
  int _ticks = 0;
  String? _payId;
  String? _message;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  final _presets = [500.0, 1000.0, 2000.0, 5000.0, 10000.0];

  String _human(String code) {
    switch (code) {
      case 'invalid_phone':
        return 'Numéro invalide (10 chiffres).';
      case 'otp_required':
        return 'Code Orange Money requis (4 chiffres).';
      case 'invalid_amount':
        return 'Montant invalide.';
      case 'too_many_pending':
        return 'Plusieurs paiements sont déjà en attente. Patientez.';
      case 'provider_error':
        return "Le paiement n'a pas pu être lancé. Vérifiez le numéro et le code.";
      case 'network':
        return 'Connexion instable. Réessayez.';
      case 'unauthenticated':
        return 'Session expirée : reconnectez-vous.';
      default:
        return 'Erreur de paiement. Réessayez.';
    }
  }

  Future<void> _recharge() async {
    if (_busy) return;
    if (_amount < 1000) {
      setState(() => _message = 'Montant minimum : 1 000 F.');
      return;
    }
    if (_source == WalletTxSource.agent) return _requestAgent();
    return _payMobile();
  }


  Future<void> _payMobile() async {
    final orange = _source == WalletTxSource.orangeMoney;
    final wave = _source == WalletTxSource.wave;
    final opCode = orange
        ? 'ORANGE_MONEY_CI'
        : wave
            ? 'WAVE_MONEY_CI'
            : _source == WalletTxSource.moovMoney
                ? 'MOOV_MONEY_CI'
                : 'MTN_MONEY_CI';
    final phone = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (phone.length != 10) {
      setState(() => _message = 'Entrez un numéro à 10 chiffres.');
      return;
    }
    if (orange && _otp.text.trim().length != 4) {
      setState(() => _message =
          'Entrez le code à 4 chiffres Orange Money (composez #144*82#).');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final r = await _api.startRechargeWithUrl(
        amount: _amount.round(),
        operator: opCode,
        phone: phone,
        otp: orange ? _otp.text.trim() : null,
      );
      if (!mounted) return;
      if (wave && r.url == null) {
        setState(() {
          _busy = false;
          _message = "Wave n'a pas renvoyé de lien de paiement. Réessayez.";
        });
        return;
      }
      _payId = r.id;
      _ticks = 0;
      setState(() => _message = wave
          ? "Terminez le paiement dans l'application Wave…"
          : 'Validez le paiement sur votre téléphone…');
      _poll = Timer.periodic(const Duration(seconds: 4), (_) => _check());
      if (wave && r.url != null) {
        final opened = await launchUrl(
          Uri.parse(r.url!),
          mode: LaunchMode.externalApplication,
        );
        if (!opened && mounted) {
          setState(() => _message =
              "Impossible d'ouvrir Wave. Ouvrez l'application Wave et réessayez.");
        }
      }
    } on WalletApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = _human(e.code);
      });
    } catch (e) {
      debugPrint('RECHARGE ERREUR: $e');
      _poll?.cancel();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Erreur : $e';
      });
    }
  }


  Future<void> _check() async {
    final id = _payId;
    if (id == null || _checking) return;
    _checking = true;
    try {
      _ticks++;
      final st = await _api.check(id);
      if (!mounted) return;
      if (st == 'credited') {
        _poll?.cancel();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Recharge de ${_amount.toStringAsFixed(0)} F effectuée.'),
        ));
        Navigator.of(context).pop();
      } else if (st == 'failed') {
        _poll?.cancel();
        setState(() {
          _busy = false;
          _payId = null;
          _message = 'Paiement refusé ou annulé. Réessayez.';
        });
      } else if (st == 'review') {
        _poll?.cancel();
        setState(() {
          _busy = false;
          _message = 'Paiement reçu, à vérifier par le support.';
        });
      } else if (_ticks >= 45) {
        _poll?.cancel();
        setState(() {
          _busy = false;
          _message = 'Paiement non confirmé. Si vous avez été débité, '
              'le solde sera crédité automatiquement.';
        });
      }
    } on WalletApiException {
      // Erreur passagère : nouvel essai au prochain tour.
    } finally {
      _checking = false;
    }
  }

  Future<void> _requestAgent() async {
    final uid = ref.read(firebaseUidProvider);
    if (uid == null) {
      setState(() => _message = 'Session expirée : reconnectez-vous.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final db = ref.read(firebaseFirestoreDriverProvider);
      final d = (await db.collection('drivers').doc(uid).get()).data() ?? {};
      var name = '${d['firstName'] ?? ''} ${d['lastName'] ?? ''}'.trim();
      if (name.isEmpty) name = (d['fullName'] ?? '').toString().trim();
      await db.collection('agentRequests').add({
        'driverId': uid,
        'driverName': name,
        'driverPhone': (d['phoneNumber'] ?? '').toString(),
        'amount': _amount.round(),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Demande envoyée. Un agent LUXORA va traiter votre recharge.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = "Impossible d'envoyer la demande. Réessayez.";
      });
    }
  }

  List<Widget> _paymentFields() {
    final mobile = _source != WalletTxSource.agent;
    return [
      if (mobile) ...[
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          enabled: !_busy,
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          decoration: const InputDecoration(
            labelText: 'Numéro de paiement (10 chiffres)',
          ),
        ),
        if (_source == WalletTxSource.orangeMoney) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _otp,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            decoration: const InputDecoration(
              labelText: 'Code Orange Money (#144*82#)',
            ),
          ),
        ],
      ],
      if (_message != null) ...[
        const SizedBox(height: 12),
        Text(_message!, style: LuxoraTextStyles.bodySmall),
      ],
    ];
  }


  @override
  Widget build(BuildContext context) {
    final state = ref.watch(walletActionProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'PORTEFEUILLE',
        title: 'Recharger',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Text(
              'Recharger\nmon solde.',
              style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 12),
            Text(
              'Choisissez un montant et une méthode.',
              style: LuxoraTextStyles.bodyMedium,
            ),

            const SizedBox(height: LuxoraSpacing.xl),

            Text(
              'MONTANT',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _presets)
                  _AmountChip(
                    amount: p,
                    isSelected: _amount == p,
                    onTap: () => setState(() => _amount = p),
                  ),
              ],
            ),

            const SizedBox(height: LuxoraSpacing.lg),

            Text(
              'MÉTHODE',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            for (final src in [
              WalletTxSource.orangeMoney,
              WalletTxSource.mtnMoney,
              WalletTxSource.moovMoney,
              WalletTxSource.wave,
              WalletTxSource.agent,
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _SourceTile(
                  source: src,
                  isSelected: _source == src,
                  onTap: () => setState(() => _source = src),
                ),
              ),

            ..._paymentFields(),

            const SizedBox(height: LuxoraSpacing.xl),

            LuxoraPrimaryButton(
              label: _source == WalletTxSource.agent
                  ? 'Demander ${_amount.toStringAsFixed(0)} F à un agent'
                  : 'Recharger ${_amount.toStringAsFixed(0)} F',
              icon: Icons.add_rounded,
              isLoading: _busy || state.isLoading,
              onPressed: _recharge,
            ),

            const SizedBox(height: LuxoraSpacing.xxxl),
          ],
        ),
      ),
    );
  }
}

class _AmountChip extends StatelessWidget {
  const _AmountChip({
    required this.amount,
    required this.isSelected,
    required this.onTap,
  });

  final double amount;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? LuxoraColors.champagne.withOpacity(0.15)
              : LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(10),
          border: isSelected
              ? Border.all(color: LuxoraColors.champagne, width: 1.5)
              : null,
        ),
        child: Text(
          '${amount.toStringAsFixed(0)} F',
          style: LuxoraTextStyles.labelMedium.copyWith(
            color: isSelected
                ? LuxoraColors.champagne
                : LuxoraColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.source,
    required this.isSelected,
    required this.onTap,
  });

  final WalletTxSource source;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(12),
          border: isSelected
              ? Border.all(color: LuxoraColors.champagne, width: 1.5)
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                source.label,
                style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 15),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle_rounded,
                color: LuxoraColors.champagne,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
