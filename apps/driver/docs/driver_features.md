# LUXORA Driver — Fonctionnalités

## 1. Authentification

Flow :
    Welcome -> Phone -> OTP -> KYC -> Pending -> Shell (Home)

Ecrans :
- Welcome   : driver_welcome_page.dart
- Phone     : driver_phone_page.dart
- OTP       : driver_otp_page.dart
- KYC       : driver_kyc_page.dart
- Pending   : driver_pending_page.dart

Mock actuel :
- Code OTP : 123456
- Auth Firebase : anonyme
- Auth Supabase : anonyme

A remplacer par Firebase Phone Auth reel en production.

## 2. Home

Toggle Online/Offline :
- Online  : drivers/uid.status = available + GPS tracke
- Offline : drivers/uid.status = offDuty
- Blocage : impossible de passer online si walletBalance < minBalance

Carte :
- OpenStreetMap via flutter_map
- Position GPS temps reel
- Marqueur dore sur position actuelle

Stats rapides :
- Revenus du jour
- Nombre de courses
- Note moyenne

## 3. Ride Requests

Ecran :
- Liste des courses pending sans driverId
- Filtre : distance, prix, destination

Actions :
- Accepter : bookings/id.driverId = uid + status = accepted
- Refuser   : declinedBy arrayUnion uid

Temps reel :
- Stream Firestore sur bookings
- Mise a jour auto quand nouveau booking

## 4. Active Ride

5 etapes :
1. accepted         -> "Je suis en route"
2. driver_arriving  -> "Je suis arrive"
3. arrived          -> "Demarrer la course"
4. in_progress      -> "Terminer la course"
5. completed        -> 20% debite du portefeuille

Debit automatique a la fin :
- Commission LUXORA = 20% du prix
- Debit du walletBalance
- Creation d'une walletTransaction type debit

## 5. Bookings (Historique)

Filtres :
- Aujourd'hui / Cette semaine / Ce mois / Tout

Stats :
- Nombre de courses
- Revenus nets
- Km totaux

Detail (clic sur une course) :
- Prix net + commission
- Trajet (depart, arrivee, distance, duree)
- Client (nom, note donnee)
- Methode de paiement
- Actions : noter le client, partager facture, signaler incident

## 6. Portefeuille (Wallet)

Solde :
- Solde actuel   : drivers/uid.walletBalance
- Minimum requis : drivers/uid.walletMinBalance (defaut 1000 F)
- Blocage : impossible de passer online si solde < min

Recharge :
- Orange Money
- MTN Money
- Moov Money
- Wave
- Agent LUXORA

Montants preset : 500 / 1000 / 2000 / 5000 / 10000 F

Historique :
- Credits (recharges)
- Debits (commissions)
- Balance apres chaque transaction

## 7. Profile

Header :
- Avatar (initiales)
- Nom + statut online
- Note / Courses / Annees

Sous-menus :
- Modifier le profil  : nom + email
- Mon vehicule        : modele, plaque, annee, couleur
- Mes documents       : statut KYC + liste
- Notifications       : 5 toggles
- Langue              : FR / EN
- Planning            : horaires hebdo
- Statistiques        : stats + graphique
- Aide & support      : chat + FAQ
- Se deconnecter      : deconnexion

## 8. Support

Chat :
- Firestore temps reel
- Reponse auto simulee apres 2 s
- Messages persistes

FAQ (6 questions) :
- Recharge portefeuille
- Commission
- Blocage
- KYC
- Refus course
- Client no-show

Incident :
- 5 categories (course, paiement, client, technique, autre)
- 4 priorites (faible, normale, haute, urgente)
- Sujet + description

Contact :
- Appeler  : ouvre l'app telephone
- Email    : ouvre l'app mail avec sujet + corps
- WhatsApp : ouvre WhatsApp avec message

## 9. Stats

Vue d'ensemble (6 cartes) :
- Courses totales
- Km totaux
- Revenus nets
- Heures en ligne
- Taux d'acceptation
- Note moyenne

Graphique :
- 7 derniers jours
- Barres verticales
- Revenus nets par jour

Top clients :
- Top 5 clients par montant total
- Nom + nb courses + total depense

LUXORA 2026
