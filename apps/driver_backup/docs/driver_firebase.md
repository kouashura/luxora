# LUXORA Driver — Firebase

## Projet Firebase

- ID : luxora-2d672
- Console : https://console.firebase.google.com/project/luxora-2d672
- Apps enregistrees :
  - Android : com.luxora.driver
  - iOS : com.luxora.driver
  - Web (partage) : luxora_driver

## Collections Firestore

### drivers/{uid}

Profil du chauffeur.

{
  "uid": "abc123",
  "firstName": "Kouassi",
  "lastName": "Shura",
  "phoneNumber": "+2250718148779",
  "email": "kouassi@luxora.app",
  "photoUrl": null,
  "rating": 4.98,
  "tripCount": 247,
  "yearsOfService": 2,
  "vehicleModel": "Mercedes Classe S",
  "vehiclePlate": "AB-123-CD",
  "isOnline": true,
  "status": "available",
  "kycStatus": "approved",
  "memberTier": "gold",
  "languages": ["Francais", "Anglais"],
  "walletBalance": 4800,
  "walletMinBalance": 1000,
  "lastWalletUpdate": "2026-09-24T10:30:00Z",
  "location": {
    "latitude": 5.3599517,
    "longitude": -4.0082563
  },
  "createdAt": "2026-09-20T10:00:00Z"
}

### drivers/{uid}/documents/{docType}

Documents KYC.

{
  "type": "license",
  "fileName": "permis.jpg",
  "storagePath": "9e789cdb-.../license.jpg",
  "signedUrl": "https://...",
  "uploadedAt": "2026-09-24T10:00:00Z"
}

### drivers/{uid}/walletTransactions/{txId}

Transactions du portefeuille.

{
  "type": "credit" | "debit",
  "amount": 5000,
  "source": "orangeMoney" | "mtnMoney" | "moovMoney" | "wave" | "agent" | "commission",
  "description": "Recharge Orange Money",
  "balanceAfter": 5000,
  "bookingId": null,
  "createdAt": "2026-09-24T10:00:00Z"
}

### bookings/{bookingId}

Courses.

{
  "clientId": "MvOLFL3...",
  "clientName": "Kouassi Shura",
  "driverId": "abc123",
  "pickupAddress": "Tour Eiffel",
  "destinationAddress": "Arc de Triomphe",
  "estimatedPrice": 1000,
  "commissionRate": 0.20,
  "distanceKm": 8.2,
  "durationMin": 22,
  "status": "completed",
  "createdAt": "2026-09-24T09:00:00Z",
  "acceptedAt": "2026-09-24T09:01:00Z",
  "completedAt": "2026-09-24T09:30:00Z"
}

Statuts possibles :
- pending          : en attente
- accepted         : acceptee par chauffeur
- driver_arriving  : chauffeur en route
- arrived          : chauffeur arrive
- in_progress      : course en cours
- completed        : terminee
- cancelled        : annulee

### support_chats/{driverId}/messages/{messageId}

Messages du chat support.

{
  "author": "driver" | "support",
  "message": "Bonjour",
  "createdAt": "2026-09-24T10:00:00Z"
}

### support_tickets/{ticketId}

Tickets d'incident.

{
  "driverId": "abc123",
  "subject": "Probleme de paiement",
  "message": "Le client n'a pas paye...",
  "category": "paiement",
  "status": "open",
  "priority": "high",
  "attachments": [],
  "createdAt": "2026-09-24T10:00:00Z"
}

## Regles Firestore

rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    match /users/{uid} {
      allow read, write: if request.auth != null && request.auth.uid == uid;

      match /favorite_drivers/{driverId} {
        allow read, write: if request.auth != null && request.auth.uid == uid;
      }

      match /documents/{docId} {
        allow read, write: if request.auth != null && request.auth.uid == uid;
      }

      match /notifications/{notifId} {
        allow read, write: if request.auth != null && request.auth.uid == uid;
      }
    }

    match /drivers/{driverId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == driverId;

      match /documents/{docId} {
        allow read, write: if request.auth != null && request.auth.uid == driverId;
      }

      match /walletTransactions/{txId} {
        allow read, write: if request.auth != null && request.auth.uid == driverId;
      }

      match /payouts/{payoutId} {
        allow read, write: if request.auth != null && request.auth.uid == driverId;
      }
    }

    match /bookings/{bookingId} {
      allow read, write: if request.auth != null;
    }

    match /conversations/{convId} {
      allow read, write: if request.auth != null;

      match /messages/{messageId} {
        allow read, write: if request.auth != null;
      }
    }

    match /support_chats/{driverId} {
      allow read, write: if request.auth != null && request.auth.uid == driverId;

      match /messages/{messageId} {
        allow read, write: if request.auth != null && request.auth.uid == driverId;
      }
    }

    match /support_tickets/{ticketId} {
      allow read: if request.auth != null;
      allow create: if request.auth != null
        && request.resource.data.driverId == request.auth.uid;
      allow update, delete: if false;
    }

    match /notifications/{notifId} {
      allow read: if request.auth != null;
      allow write: if false;
    }
  }
}

## Index composites

- bookings : driverId ASC, status ASC, completedAt DESC
- bookings : driverId ASC, createdAt DESC
- bookings : clientId ASC, createdAt DESC
- support_tickets : driverId ASC, createdAt DESC
- notifications : userId ASC, receivedAt DESC

## Supabase (KYC Storage)

Projet :
- URL : https://iryohmzcgibgbeacmznq.supabase.co
- Bucket : kyc-driver
- Auth : anonyme

Structure :
    kyc-driver/{supabaseUid}/license.jpg
    kyc-driver/{supabaseUid}/registration.jpg
    kyc-driver/{supabaseUid}/insurance.jpg
    kyc-driver/{supabaseUid}/profilePhoto.jpg
    kyc-driver/{supabaseUid}/vehiclePhoto.jpg

Regles RLS :

CREATE POLICY "Drivers can upload own kyc"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'kyc-driver'
  AND (auth.uid())::text = (storage.foldername(name))[1]
);

CREATE POLICY "Drivers can view own kyc"
ON storage.objects FOR SELECT
TO authenticated
USING (
  bucket_id = 'kyc-driver'
  AND (auth.uid())::text = (storage.foldername(name))[1]
);

CREATE POLICY "Drivers can delete own kyc"
ON storage.objects FOR DELETE
TO authenticated
USING (
  bucket_id = 'kyc-driver'
  AND (auth.uid())::text = (storage.foldername(name))[1]
);

## Analytics

Evenements trackes :
- login                 : OTP verifie
- kyc_submitted         : KYC soumis
- booking_accepted      : Course acceptee
- ride_started          : Course demarree
- ride_completed        : Course terminee
- wallet_recharged      : Recharge effectuee
- support_message_sent  : Message support
- incident_reported     : Incident signale

DebugView :
    adb shell setprop debug.firebase.analytics.app com.luxora.driver
    https://console.firebase.google.com/project/luxora-2d672/analytics/debugview

## Crashlytics

- Desactive en debug
- Active en release
- Capture FlutterError.onError + PlatformDispatcher.onError
- https://console.firebase.google.com/project/luxora-2d672/crashlytics

LUXORA 2026
