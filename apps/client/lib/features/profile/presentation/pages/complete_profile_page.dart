import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/inputs/luxora_text_field.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/profile_provider.dart';

/// Formulaire obligatoire après la première connexion.
class CompleteProfilePage extends ConsumerStatefulWidget {
  const CompleteProfilePage({super.key});

  @override
  ConsumerState<CompleteProfilePage> createState() =>
      _CompleteProfilePageState();
}

class _CompleteProfilePageState extends ConsumerState<CompleteProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;
  bool _filled = false;

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _prefill(Map<String, dynamic> m) {
    if (_filled) return;
    _filled = true;
    if (!isFakeProfile(m)) {
      _first.text = (m['firstName'] ?? '').toString();
      _last.text = (m['lastName'] ?? '').toString();
    }
    _phone.text = (m['contactPhone'] ?? '').toString();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    setState(() => _saving = true);
    try {
      final first = _first.text.trim();
      final last = _last.text.trim();
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'firstName': first,
        'lastName': last,
        'displayName': '$first $last',
        'contactPhone': normalizeCiPhone(_phone.text),
        'profileCompletedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (mounted) context.go(RouteNames.home);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enregistrement impossible. Réessayez.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = ref.watch(userDocProvider).valueOrNull;
    if (doc != null) _prefill(doc);

    return PopScope(
      canPop: false,
      child: LuxoraScaffold(
        scrollable: false,
        appBar: const LuxoraAppBar(
          forceBackButton: false,
          overline: 'BIENVENUE',
          title: 'Votre profil',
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
                  'Faisons\nconnaissance.',
                  style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
                ),
                const SizedBox(height: 12),
                Text(
                  'Ces informations sont nécessaires pour commander. '
                  'Votre chauffeur pourra vous appeler et vous nommer.',
                  style: LuxoraTextStyles.bodyMedium,
                ),
                const SizedBox(height: LuxoraSpacing.xl),
                LuxoraTextField(
                  controller: _first,
                  label: 'Prénom',
                  hint: 'Kouassi',
                  prefixIcon: Icons.person_outline_rounded,
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                      (v ?? '').trim().length < 2 ? 'Prénom requis' : null,
                ),
                const SizedBox(height: LuxoraSpacing.lg),
                LuxoraTextField(
                  controller: _last,
                  label: 'Nom',
                  hint: 'Shura',
                  prefixIcon: Icons.person_outline_rounded,
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                      (v ?? '').trim().length < 2 ? 'Nom requis' : null,
                ),
                const SizedBox(height: LuxoraSpacing.lg),
                LuxoraTextField(
                  controller: _phone,
                  label: 'Téléphone',
                  hint: '07 00 00 00 00',
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  validator: (v) => normalizeCiPhone(v ?? '') == null
                      ? 'Numéro à 10 chiffres requis'
                      : null,
                ),
                const SizedBox(height: LuxoraSpacing.xl),
                LuxoraPrimaryButton(
                  label: 'Continuer',
                  icon: Icons.arrow_forward_rounded,
                  isLoading: _saving,
                  onPressed: _save,
                ),
                const SizedBox(height: LuxoraSpacing.md),
                Center(
                  child: TextButton(
                    onPressed: () => FirebaseAuth.instance.signOut(),
                    child: const Text('Se déconnecter'),
                  ),
                ),
                const SizedBox(height: LuxoraSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
