import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luxora/features/profile/domain/entities/user_profile.dart';
import 'package:luxora/features/profile/presentation/providers/profile_provider.dart';

void main() {
  group('profileProvider (fallback)', () {
    test('retourne le profil par défaut sans UID', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final profile = container.read(profileProvider);

      expect(profile.firstName, anyOf(isNull, isEmpty));
      expect(profile.lastName, anyOf(isNull, isEmpty));
      expect(profile.memberTier, MemberTier.silver);
    });

    test('displayName combine prénom + nom', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final profile = container.read(profileProvider);
      const vide = UserProfile(uid: '', phoneNumber: '');
      expect(profile.displayName, vide.displayName);
    });

    test('initials retourne 2 lettres', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final profile = container.read(profileProvider);
      expect(profile.initials.length, 2);
    });
  });

  group('UserProfile (entité)', () {
    test('displayName avec prénom + nom', () {
      const profile = UserProfile(
        uid: 'uid',
        phoneNumber: '+225',
        firstName: 'Kouassi',
        lastName: 'Shura',
      );
      expect(profile.displayName, 'Kouassi Shura');
    });

    test('initials avec prénom + nom', () {
      const profile = UserProfile(
        uid: 'uid',
        phoneNumber: '+225',
        firstName: 'Kouassi',
        lastName: 'Shura',
      );
      expect(profile.initials, 'KS');
    });

    test('displayName avec nom seul', () {
      const profile = UserProfile(
        uid: 'uid',
        phoneNumber: '+225',
        lastName: 'Shura',
      );
      expect(profile.displayName, 'Shura');
    });

    test('displayName avec prénom seul', () {
      const profile = UserProfile(
        uid: 'uid',
        phoneNumber: '+225',
        firstName: 'Kouassi',
      );
      expect(profile.displayName, 'Kouassi');
    });

    test('displayName = Invité si tout est null', () {
      const profile = UserProfile(
        uid: 'uid',
        phoneNumber: '+225',
      );
      expect(profile.displayName, 'Invité');
    });
  });
}
