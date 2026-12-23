import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

/// Navigation externe du chauffeur : Waze par défaut, Google Maps en secours.

Future<bool> wazeInstalled() async {
  try {
    return await canLaunchUrl(Uri.parse('waze://'));
  } catch (_) {
    return false;
  }
}

Future<bool> _launch(String url) async {
  try {
    return await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Ouvre la fiche Waze du Play Store (ou de l'App Store sur iPhone).
Future<void> installWaze() async {
  if (await _launch('market://details?id=com.waze')) return;
  await _launch('https://play.google.com/store/apps/details?id=com.waze');
}

Future<void> openGoogleMaps(BuildContext context, LatLng to) async {
  final ok = await _launch('https://www.google.com/maps/dir/?api=1'
      '&destination=${to.latitude},${to.longitude}&travelmode=driving');
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Impossible d'ouvrir Google Maps.")),
    );
  }
}

/// Lance Waze en navigation vers [to]. Si Waze manque : installer ou Google Maps.
Future<void> openWaze(BuildContext context, LatLng to) async {
  final ll = '${to.latitude},${to.longitude}';
  if (await _launch('waze://?ll=$ll&navigate=yes')) return;
  if (!context.mounted) return;
  final choice = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text("Waze n'est pas installé"),
      content: const Text(
          'Luxora utilise Waze pour le guidage : trafic en direct et signalements. '
          'Installez-le, ou utilisez Google Maps pour cette course.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, 'maps'),
            child: const Text('Google Maps')),
        FilledButton(
            onPressed: () => Navigator.pop(c, 'install'),
            child: const Text('Installer Waze')),
      ],
    ),
  );
  if (!context.mounted) return;
  if (choice == 'install') await installWaze();
  if (choice == 'maps') await openGoogleMaps(context, to);
}
