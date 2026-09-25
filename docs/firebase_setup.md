# LUXORA — Configuration Firebase + Supabase

> Guide complet de configuration backend.

## 1. Firebase

### 1.1 Creation du projet

1. https://console.firebase.google.com
2. Creer un projet : luxora-2d672
3. Desactiver Google Analytics par defaut (on l'active apres)

### 1.2 Lier l'app Flutter

dart pub global activate flutterfire_cli
flutterfire configure --project=luxora-2d672

Genere : lib/firebase_options.dart, google-services.json, GoogleService-Info.plist

### 1.3 Services a activer

- Authentication : Anonyme (+ Telephone si Blaze)
- Firestore : mode production, region europe-west1
- Cloud Messaging : active
- Analytics : active
- Crashlytics : active
- Storage : NON (Blaze requis) -> utiliser Supabase

## 2. Firestore

### 2.1 Collections

users/{uid}
  - profil (displayName, phoneNumber, kycStatus, memberTier)
  - documents/{docType}          # KYC
  - favorite_drivers/{driverId}
  - notifications/{notifId}

bookings/{bookingId}
drivers/{driverId}
conversations/{convId}
  - messages/{messageId}
notifications/{notifId}          # globales

### 2.2 Regles Firestore

Voir firestore.rules a la racine.

Deploiement :
firebase deploy --only firestore:rules

### 2.3 Index composites

- conversations : userId (ASC)
- notifications : userId (ASC) + createdAt (DESC)
- bookings : clientId (ASC) + createdAt (DESC)

## 3. Supabase (Storage KYC)

Firebase Storage necessite Blaze -> Supabase Storage a la place.

### 3.1 Creation

1. https://supabase.com -> New Project : LUXORA
2. Region : Europe West (London)
3. Noter Project URL + anon key

### 3.2 Bucket

- Storage -> New bucket : kyc
- Private (pas public)
- Restrict file size : 10 MB
- MIME : image/jpeg, image/png, image/heic

### 3.3 RLS policies

CREATE POLICY "Users can upload own kyc"
ON storage.objects FOR INSERT
WITH CHECK (
  bucket_id = 'kyc'
  AND auth.role() = 'authenticated'
  AND auth.uid()::text = (storage.foldername(name))[1]
);

CREATE POLICY "Users can view own kyc"
ON storage.objects FOR SELECT
USING (
  bucket_id = 'kyc'
  AND auth.uid()::text = (storage.foldername(name))[1]
);

CREATE POLICY "Users can delete own kyc"
ON storage.objects FOR DELETE
USING (
  bucket_id = 'kyc'
  AND auth.uid()::text = (storage.foldername(name))[1]
);

### 3.4 Auth anonyme

Dashboard -> Auth -> Providers -> Anonymous -> Enable.

### 3.5 Config Flutter (bootstrap.dart)

await Supabase.initialize(url: ..., anonKey: ...);
await Supabase.instance.client.auth.signInAnonymously();

## 4. Cloud Messaging (FCM)

### Android

Dans AndroidManifest.xml :
meta-data android:name=com.google.firebase.messaging.default_notification_channel_id
          android:value=luxora_default

### Handler background

FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

## 5. Analytics

DebugView : https://console.firebase.google.com/project/luxora-2d672/analytics/debugview

Activer en debug :
adb shell setprop debug.firebase.analytics.app com.luxora.luxora

Evenements :
- login (method: phone_otp)
- kyc_submitted
- booking_created (vehicle_id, price)
- payment_completed / payment_failed (amount, currency)
- concierge_message_sent

## 6. Crashlytics

Console : https://console.firebase.google.com/project/luxora-2d672/crashlytics

Desactive en debug :
await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(!kDebugMode);

## 7. Commandes utiles

firebase deploy --only firestore:rules
firebase projects:list
firebase use

## 8. Checklist production

- [ ] Firestore rules deployees
- [ ] Index composites crees
- [ ] Supabase bucket kyc + RLS
- [ ] Auth anonyme Supabase active
- [ ] Firebase Auth Phone active (si Blaze)
- [ ] FCM configure
- [ ] Analytics verifie dans DebugView
- [ ] Crashlytics active
- [ ] google-services.json a jour
- [ ] Cles Supabase via --dart-define
- [ ] .env dans .gitignore

*Derniere mise a jour : septembre 2026*
