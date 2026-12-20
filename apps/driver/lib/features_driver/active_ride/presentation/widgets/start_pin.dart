import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../core/network/rides_api.dart';
import '../../../../core/services/providers/driver_location_providers.dart';

/// Démarrage de la course : le chauffeur saisit le code donné par le client.
Future<void> startRideWithPin(BuildContext context, WidgetRef ref, String bookingId) async {
  final ctrl = TextEditingController();
  String? error;
  var busy = false;

  final started = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        Future<void> submit() async {
          final pin = ctrl.text.trim();
          if (pin.length != 4) {
            setLocal(() => error = 'Le code a 4 chiffres.');
            return;
          }
          setLocal(() {
            busy = true;
            error = null;
          });
          try {
            await RidesApi().start(bookingId, pin);
            if (ctx.mounted) Navigator.of(ctx).pop(true);
          } on StateError catch (e) {
            setLocal(() {
              busy = false;
              error = e.message;
              ctrl.clear();
            });
          } catch (_) {
            setLocal(() {
              busy = false;
              error = 'Pas de connexion. Réessayez.';
            });
          }
        }

        return AlertDialog(
          title: const Text('Code de départ'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Demandez au client son code à 4 chiffres, affiché dans son application.'),
              const SizedBox(height: 16),
              TextField(
                controller: ctrl,
                autofocus: true,
                enabled: !busy,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 4,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(fontSize: 30, letterSpacing: 16, fontWeight: FontWeight.w700),
                decoration: const InputDecoration(counterText: '', hintText: '••••'),
                onSubmitted: (_) => submit(),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(error!, style: const TextStyle(color: LuxoraColors.error)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(ctx).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: busy ? null : submit,
              child: busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Démarrer'),
            ),
          ],
        );
      },
    ),
  );
  if (started == true) {
    ref.read(driverLocationServiceProvider).updateBookingId(bookingId);
  }
}
