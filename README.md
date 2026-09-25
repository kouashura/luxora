# LUXORA — Monorepo

Marketplace de mobilite premium.

## Structure

apps/
  client/     app cliente Flutter
  driver/     app chauffeur Flutter

packages/
  luxora_core/             services partages
  luxora_design_system/    UI kit partage

docs/         documentation globale

## Commandes

Client :
  cd apps/client
  flutter run -d DEVICE -t lib/main_dev.dart

Driver :
  cd apps/driver
  flutter run -d DEVICE -t lib/main_dev.dart

## Docs

docs/architecture.md
docs/design_system.md
docs/firebase_setup.md

LUXORA 2026
