import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:luxora_driver/app/router/route_names.dart';
import 'package:luxora_driver/design_system/components/buttons/luxora_primary_button.dart';
import 'package:luxora_driver/design_system/components/inputs/luxora_text_field.dart';
import 'package:luxora_driver/design_system/components/navigation/luxora_app_bar.dart';
import 'package:luxora_driver/design_system/foundations/colors/luxora_colors.dart';
import 'package:luxora_driver/design_system/foundations/spacing/luxora_spacing.dart';
import 'package:luxora_driver/design_system/foundations/typography/luxora_text_styles.dart';
import 'package:luxora_driver/design_system/layouts/luxora_scaffold.dart';

import '../providers/driver_auth_provider.dart';
import '../providers/driver_gate.dart';

/// Inscription chauffeur : identité puis véhicule (tous les champs requis).
class DriverOnboardingPage extends ConsumerStatefulWidget {
  const DriverOnboardingPage({super.key});

  @override
  ConsumerState<DriverOnboardingPage> createState() =>
      _DriverOnboardingPageState();
}

class _DriverOnboardingPageState extends ConsumerState<DriverOnboardingPage> {
  static const _minAge = 21;
  static const _categories = <String, String>{
    'berline': 'Berline',
    'suv': 'SUV',
    'van': 'Van',
    'limousine': 'Limousine',
  };

  final _idKey = GlobalKey<FormState>();
  final _vehKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _licNo = TextEditingController();
  final _emName = TextEditingController();
  final _emPhone = TextEditingController();
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _year = TextEditingController();
  final _color = TextEditingController();
  final _plate = TextEditingController();
  DateTime? _birth;
  DateTime? _licExp;
  int? _seats;
  String? _category;
  int _step = 0;
  bool _saving = false;
  bool _filled = false;
  String? _err;

  @override
  void dispose() {
    for (final c in [
      _first, _last, _phone, _city, _licNo, _emName,
      _emPhone, _brand, _model, _year, _color, _plate,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _prefill(Map<String, dynamic> d) {
    if (_filled) return;
    _filled = true;
    String s(String k) => (d[k] ?? '').toString();
    _first.text = s('firstName');
    _last.text = s('lastName');
    _phone.text = s('phoneNumber');
    _city.text = s('city');
    _licNo.text = s('licenseNumber');
    _emName.text = s('emergencyContactName');
    _emPhone.text = s('emergencyContactPhone');
    _brand.text = s('vehicleBrand');
    _model.text = s('vehicleModel');
    _year.text = s('vehicleYear');
    _color.text = s('vehicleColor');
    _plate.text = s('vehiclePlate');
    _birth = DateTime.tryParse(s('birthDate'));
    _licExp = DateTime.tryParse(s('licenseExpiry'));
    _seats = d['vehicleSeats'] is int ? d['vehicleSeats'] as int : null;
    final cat = s('vehicleCategoryRequested');
    _category = _categories.containsKey(cat) ? cat : null;
  }

  String _plateNorm(String v) =>
      v.toUpperCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  String _two(int n) => n.toString().padLeft(2, '0');
  String _fmt(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';
  String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

  Future<void> _pickBirth() async {
    final now = DateTime.now();
    final last = DateTime(now.year - _minAge, now.month, now.day);
    final first = DateTime(now.year - 80);
    var init = _birth ?? last;
    if (init.isAfter(last) || init.isBefore(first)) init = last;
    final d = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: first,
      lastDate: last,
      helpText: 'Date de naissance',
    );
    if (d != null) setState(() => _birth = d);
  }

  Future<void> _pickLicExp() async {
    final now = DateTime.now();
    final first = now.add(const Duration(days: 1));
    var init = _licExp ?? now.add(const Duration(days: 365));
    if (init.isBefore(first)) init = first;
    final d = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: first,
      lastDate: DateTime(now.year + 20),
      helpText: 'Expiration du permis',
    );
    if (d != null) setState(() => _licExp = d);
  }

  DocumentReference<Map<String, dynamic>>? get _doc {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance.collection('drivers').doc(uid);
  }

  Future<void> _saveIdentity() async {
    setState(() => _err = null);
    final ok = _idKey.currentState?.validate() ?? false;
    if (_birth == null || _licExp == null) {
      setState(() => _err = 'Renseignez la date de naissance et '
          "l'expiration du permis.");
      return;
    }
    if (!ok) return;
    if (normalizeCiPhone(_phone.text) == normalizeCiPhone(_emPhone.text)) {
      setState(() => _err = "Le contact d'urgence doit être une autre personne.");
      return;
    }
    final ref = _doc;
    if (ref == null) return;
    setState(() => _saving = true);
    try {
      final f = _first.text.trim();
      final l = _last.text.trim();
      await ref.set({
        'firstName': f,
        'lastName': l,
        'fullName': '$f $l',
        'birthDate': _iso(_birth!),
        'phoneNumber': normalizeCiPhone(_phone.text),
        'city': _city.text.trim(),
        'licenseNumber': _licNo.text.trim().toUpperCase(),
        'licenseExpiry': _iso(_licExp!),
        'emergencyContactName': _emName.text.trim(),
        'emergencyContactPhone': normalizeCiPhone(_emPhone.text),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (mounted) setState(() => _step = 1);
    } catch (_) {
      if (mounted) setState(() => _err = 'Enregistrement impossible. Réessayez.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveVehicle() async {
    setState(() => _err = null);
    final ok = _vehKey.currentState?.validate() ?? false;
    if (_seats == null || _category == null) {
      setState(() => _err = 'Choisissez le nombre de places et la catégorie.');
      return;
    }
    if (!ok) return;
    final ref = _doc;
    if (ref == null) return;
    setState(() => _saving = true);
    try {
      await ref.set({
        'vehicleBrand': _brand.text.trim(),
        'vehicleModel': _model.text.trim(),
        'vehicleYear': int.parse(_year.text.trim()),
        'vehicleColor': _color.text.trim(),
        'vehiclePlate': _plateNorm(_plate.text),
        'vehicleSeats': _seats,
        'vehicleCategoryRequested': _category,
        'profileCompletedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (mounted) context.go(RouteNames.driverKyc);
    } catch (_) {
      if (mounted) setState(() => _err = 'Enregistrement impossible. Réessayez.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    TextEditingController c,
    String label,
    String hint,
    IconData icon,
    String? Function(String?) validator, {
    TextInputType type = TextInputType.text,
    TextInputAction action = TextInputAction.next,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: LuxoraSpacing.lg),
      child: LuxoraTextField(
        controller: c,
        label: label,
        hint: hint,
        prefixIcon: icon,
        keyboardType: type,
        textInputAction: action,
        validator: validator,
      ),
    );
  }

  Widget _dateTile(String label, DateTime? v, VoidCallback onTap, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: LuxoraSpacing.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: LuxoraColors.graphite,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: LuxoraColors.champagne),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  v == null ? label : '$label : ${_fmt(v)}',
                  style: LuxoraTextStyles.bodyMedium.copyWith(
                    color: v == null ? LuxoraColors.textTertiary : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _min(String? v, int n, String msg) =>
      (v ?? '').trim().length < n ? msg : null;

  Widget _identityForm() {
    return Form(
      key: _idKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(_last, 'Nom', 'Kouassi', Icons.person_outline_rounded,
              (v) => _min(v, 2, 'Nom requis')),
          _field(_first, 'Prénoms', 'Jean Marc', Icons.person_outline_rounded,
              (v) => _min(v, 2, 'Prénoms requis')),
          _dateTile('Date de naissance', _birth, _pickBirth,
              Icons.cake_outlined),
          _field(_phone, 'Téléphone', '07 00 00 00 00', Icons.phone_outlined,
              (v) => normalizeCiPhone(v ?? '') == null
                  ? 'Numéro à 10 chiffres requis'
                  : null,
              type: TextInputType.phone),
          _field(_city, 'Commune de résidence', 'Cocody',
              Icons.location_city_outlined,
              (v) => _min(v, 2, 'Commune requise')),
          _field(_licNo, 'Numéro de permis', 'CI-123456', Icons.badge_outlined,
              (v) => _min(v, 5, 'Numéro de permis requis')),
          _dateTile('Expiration du permis', _licExp, _pickLicExp,
              Icons.event_outlined),
          _field(_emName, "Contact d'urgence (nom)", 'Awa Koné',
              Icons.contact_phone_outlined,
              (v) => _min(v, 2, 'Nom du contact requis')),
          _field(_emPhone, "Contact d'urgence (téléphone)", '05 00 00 00 00',
              Icons.phone_outlined,
              (v) => normalizeCiPhone(v ?? '') == null
                  ? 'Numéro à 10 chiffres requis'
                  : null,
              type: TextInputType.phone,
              action: TextInputAction.done),
        ],
      ),
    );
  }

  Widget _vehicleForm() {
    return Form(
      key: _vehKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(_brand, 'Marque', 'Mercedes', Icons.directions_car_outlined,
              (v) => _min(v, 2, 'Marque requise')),
          _field(_model, 'Modèle', 'Classe S', Icons.directions_car_outlined,
              (v) => _min(v, 1, 'Modèle requis')),
          _field(_year, 'Année', '2022', Icons.calendar_today_outlined, (v) {
            final y = int.tryParse((v ?? '').trim());
            final now = DateTime.now().year;
            return (y == null || y < 1990 || y > now + 1)
                ? 'Année invalide'
                : null;
          }, type: TextInputType.number),
          _field(_color, 'Couleur', 'Noir', Icons.palette_outlined,
              (v) => _min(v, 3, 'Couleur requise')),
          _field(_plate, 'Immatriculation', '1234 AB 01', Icons.badge_outlined,
              (v) {
            final t = _plateNorm(v ?? '');
            if (t.isEmpty) return 'Immatriculation requise';
            return RegExp(r'^[A-Z0-9][A-Z0-9 \-]{3,14}[A-Z0-9]$').hasMatch(t)
                ? null
                : 'Format invalide (ex : 1234 AB 01)';
          }, action: TextInputAction.done),
          Text('Nombre de places', style: LuxoraTextStyles.bodyMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final n in const [4, 5, 6, 7, 8])
                ChoiceChip(
                  label: Text('$n'),
                  selected: _seats == n,
                  onSelected: (_) => setState(() => _seats = n),
                ),
            ],
          ),
          const SizedBox(height: LuxoraSpacing.lg),
          Text('Catégorie du véhicule', style: LuxoraTextStyles.bodyMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in _categories.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _category == e.key,
                  onSelected: (_) => setState(() => _category = e.key),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Luxora vérifiera votre catégorie avec la photo du véhicule '
            'et la carte grise.',
            style: LuxoraTextStyles.bodyMedium.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doc = ref.watch(driverDocStreamProvider).valueOrNull;
    if (doc != null) _prefill(doc);

    return PopScope(
      canPop: false,
      child: LuxoraScaffold(
        scrollable: false,
        appBar: LuxoraAppBar(
          forceBackButton: false,
          overline: 'ÉTAPE ${_step + 1} SUR 3',
          title: _step == 0 ? 'Votre identité' : 'Votre véhicule',
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: (_step + 1) / 3,
                color: LuxoraColors.champagne,
                backgroundColor: LuxoraColors.graphite,
              ),
              const SizedBox(height: 20),
              Text(
                'Tous les champs sont obligatoires.',
                style: LuxoraTextStyles.bodyMedium,
              ),
              const SizedBox(height: LuxoraSpacing.lg),
              if (_step == 0) _identityForm() else _vehicleForm(),
              if (_err != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _err!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: LuxoraColors.error, fontSize: 12),
                  ),
                ),
              LuxoraPrimaryButton(
                label: _step == 0 ? 'Continuer' : 'Continuer vers les documents',
                icon: Icons.arrow_forward_rounded,
                isLoading: _saving,
                onPressed: _step == 0 ? _saveIdentity : _saveVehicle,
              ),
              if (_step == 1)
                TextButton(
                  onPressed: () => setState(() => _step = 0),
                  child: const Text('Retour'),
                ),
              TextButton(
                onPressed: () =>
                    ref.read(driverSignupProvider.notifier).signOut(),
                child: const Text('Se déconnecter'),
              ),
              const SizedBox(height: LuxoraSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}
