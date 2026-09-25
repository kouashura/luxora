# LUXORA — Architecture

> Application mobile de mobilité premium (Flutter + Firebase + Supabase).

## 1. Vue d'ensemble

LUXORA est une application Flutter multi-flavors (dev / staging / prod)
organisée en Clean Architecture par feature.

Chaque feature contient 3 couches :

- data/          : datasources, models, repositories (impl)
- domain/        : entities, repositories (contrat), usecases
- presentation/  : pages, widgets, providers, routes

## 5. Firebase

- Firebase Auth (anonyme + OTP)
- Firestore (users, bookings, drivers, conversations, notifications)
- FCM, Analytics, Crashlytics

## 6. Supabase (Storage KYC)

Bucket kyc prive, RLS policies.

## 7. Routing (GoRouter)

ShellRoute + StatefulShellRoute.indexedStack, 4 onglets.

*Derniere mise a jour : septembre 2026*
