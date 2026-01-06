import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_app/models/anonymous_user.dart';
import 'package:fitness_app/services/anonymous_user_service.dart';

void main() {
  group('Anonymous User Integration Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      AnonymousUserService.instance.clearMemoryCache();
    });

    test('complete user lifecycle - create, update, persist, reload', () async {
      final service = AnonymousUserService.instance;

      // Step 1: Initialize service (should create new user)
      final initialUser = await service.initialize();
      expect(initialUser.name, equals('Fitness User'));
      expect(initialUser.preferences.theme, equals('system'));
      expect(initialUser.fitnessProfile.fitnessLevel, equals('beginner'));

      // Step 2: Update user preferences
      final newPreferences = UserPreferences(
        theme: 'dark',
        units: 'imperial',
        notifications: false,
      );
      final userWithNewPrefs = await service.updatePreferences(newPreferences);
      expect(userWithNewPrefs.preferences.theme, equals('dark'));
      expect(userWithNewPrefs.preferences.units, equals('imperial'));
      expect(userWithNewPrefs.preferences.notifications, isFalse);

      // Step 3: Update fitness profile
      final newProfile = FitnessProfile(
        height: 175.0,
        weight: 70.0,
        fitnessLevel: 'intermediate',
        goals: ['lose_weight', 'build_muscle'],
        gender: 'male',
        dateOfBirth: DateTime(1990, 5, 15),
      );
      final userWithNewProfile = await service.updateFitnessProfile(newProfile);
      expect(userWithNewProfile.fitnessProfile.height, equals(175.0));
      expect(userWithNewProfile.fitnessProfile.weight, equals(70.0));
      expect(userWithNewProfile.fitnessProfile.fitnessLevel,
          equals('intermediate'));
      expect(userWithNewProfile.fitnessProfile.goals, contains('lose_weight'));
      expect(userWithNewProfile.fitnessProfile.goals, contains('build_muscle'));

      // Step 4: Update name
      final userWithNewName = await service.updateName('John Doe');
      expect(userWithNewName.name, equals('John Doe'));

      // Step 5: Verify all changes are persisted by clearing memory and reloading
      service.clearMemoryCache();
      final reloadedUser = await service.getCurrentUser();

      expect(reloadedUser.id, equals(initialUser.id));
      expect(reloadedUser.name, equals('John Doe'));
      expect(reloadedUser.preferences.theme, equals('dark'));
      expect(reloadedUser.preferences.units, equals('imperial'));
      expect(reloadedUser.preferences.notifications, isFalse);
      expect(reloadedUser.fitnessProfile.height, equals(175.0));
      expect(reloadedUser.fitnessProfile.weight, equals(70.0));
      expect(reloadedUser.fitnessProfile.fitnessLevel, equals('intermediate'));
      expect(reloadedUser.fitnessProfile.goals, contains('lose_weight'));
      expect(reloadedUser.fitnessProfile.goals, contains('build_muscle'));

      // Step 6: Verify BMI calculation works
      expect(reloadedUser.bmi, closeTo(22.86, 0.01)); // 70 / (1.75^2)
      expect(reloadedUser.bmiCategory, equals('Normal'));
    });

    test('user ID consistency across sessions', () async {
      final service = AnonymousUserService.instance;

      // Create initial user
      final user1 = await service.initialize();
      final userId1 = user1.id;

      // Clear memory and reload
      service.clearMemoryCache();
      final user2 = await service.getCurrentUser();
      final userId2 = user2.id;

      // IDs should be the same
      expect(userId1, equals(userId2));

      // Get user ID through service method
      final serviceUserId = await service.getUserId();
      expect(serviceUserId, equals(userId1));
    });

    test('reset user functionality', () async {
      final service = AnonymousUserService.instance;

      // Create and modify user
      final originalUser = await service.initialize();
      await service.updateName('Original User');

      final modifiedUser = await service.getCurrentUser();
      expect(modifiedUser.name, equals('Original User'));

      // Reset user
      final resetUser = await service.resetUser();
      expect(resetUser.id, isNot(equals(originalUser.id)));
      expect(resetUser.name, equals('Fitness User'));
      expect(resetUser.preferences.theme, equals('system'));
      expect(resetUser.fitnessProfile.fitnessLevel, equals('beginner'));

      // Verify reset user persists
      service.clearMemoryCache();
      final persistedResetUser = await service.getCurrentUser();
      expect(persistedResetUser.id, equals(resetUser.id));
      expect(persistedResetUser.name, equals('Fitness User'));
    });

    test('graceful handling of storage errors', () async {
      final service = AnonymousUserService.instance;

      // This should work even if there are storage issues
      final user = await service.getOrCreateUserSafely();
      expect(user, isNotNull);
      expect(user.id, isNotEmpty);
      expect(user.name, isNotEmpty);
      expect(user.preferences, isNotNull);
      expect(user.fitnessProfile, isNotNull);
    });
  });
}
