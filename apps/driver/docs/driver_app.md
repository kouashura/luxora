# LUXORA Driver — Application Chauffeur

> Application Flutter pour les chauffeurs LUXORA.

## Vue d'ensemble

LUXORA Driver permet aux chauffeurs de :
- S'inscrire et soumettre leurs documents KYC
- Gérer leur portefeuille virtuel
- Recevoir et accepter des courses
- Naviguer vers le client
- Suivre leurs revenus et statistiques
- Contacter le support

## Architecture

Clean Architecture par feature :

- app/                    Router + splash + shell
- core/                   Services (Firebase, Supabase, Analytics)
- design_system/          UI kit LUXORA
- features/               Features partagées
- features_driver/        Features spécifiques chauffeur
- l10n/                   FR/EN

## Démarrage

Prérequis :
- Flutter 3.x
- Dart 3.x
- Android Studio ou Xcode

Installation :
    cd apps/driver
    flutter pub get
    flutter run -d DEVICE -t lib/main_dev.dart

## Flavors

- dev     : lib/main_dev.dart
- staging : lib/main_staging.dart
- prod    : lib/main_prod.dart

## Configuration

Firebase :
- Projet : luxora-2d672
- Android : com.luxora.driver
- iOS : com.luxora.driver
- Fichier : lib/firebase_options.dart

Supabase (KYC Storage) :
- URL : https://iryohmzcgibgbeacmznq.supabase.co
- Bucket : kyc-driver
- Auth : anonyme

Signing Release :
- Keystore : ~/keystores/luxora/luxora-driver-release.jks
- Alias : luxora-driver
- Config : android/key.properties

ATTENTION : ne jamais perdre le keystore.

## Etat actuel

- Auth OTP (mock 123456)      100%
- KYC (upload documents)      100%
- Home (toggle + carte)       100%
- Ride Requests               100%
- Active Ride                 100%
- Bookings + Detail           100%
- Portefeuille                100%
- Profile + 7 sous-menus      100%
- Support                     100%
- Stats                       100%
- Icones + splash             100%
- Signing release             100%
- Global                      ~99%

## Roadmap

Court terme :
- Firebase Phone Auth reel
- Tests unitaires + widget
- CI/CD GitHub Actions
- Upload Play Store

Moyen terme :
- FCM serveur (Cloud Functions)
- Chat support temps reel
- Payout CinetPay

Long terme :
- Multi-langue complet
- Mode hors-ligne
- Programme de parrainage
- Version iOS

## Commandes utiles

Build debug       : flutter build apk --debug -t lib/main_dev.dart
Build release AAB : flutter build appbundle --release -t lib/main_prod.dart
Analyze           : flutter analyze
Tests             : flutter test
Icones            : dart run flutter_launcher_icons
Splash            : dart run flutter_native_splash:create

LUXORA 2026
