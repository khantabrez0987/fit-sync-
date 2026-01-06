import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_app/models/anonymous_user.dart';
import 'package:fitness_app/services/anonymous_user_service.dart';
import 'package:fitness_app/services/local_storage_service.dart';

void main() {
  group('Property-Based Tests for Anonymous User', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      AnonymousUserService.instance.clearMemoryCache();
      await LocalStorageService.instance.initialize();
    });

    test(
        '**Feature: remove-login-authentication, Property 2: Anonymous user creation and persistence**',
        () async {
      // Property: For any app session, the system should automatically create and persist
      // an anonymous user with a unique identifier that survives app restarts
      // **Validates: Requirements 1.3, 3.1, 3.3**

      const int iterations = 10;
      final random = Random();
      final service = AnonymousUserService.instance;

      for (int i = 0; i < iterations; i++) {
        // Clear state for each iteration
        SharedPreferences.setMockInitialValues({});
        service.clearMemoryCache();
        await LocalStorageService.instance.initialize();

        // Generate random user data
        final randomName = _generateRandomName(random);
        final randomPreferences = _generateRandomPreferences(random);
        final randomProfile = _generateRandomFitnessProfile(random);

        // Test Property: Anonymous user creation and persistence
        // Step 1: Create anonymous user with random data
        final createdUser = await service.createAnonymousUser(
          name: randomName,
          preferences: randomPreferences,
          fitnessProfile: randomProfile,
        );

        // Verify user was created with expected properties
        expect(createdUser.id, isNotEmpty,
            reason: 'User ID should not be empty');
        expect(createdUser.name, equals(randomName),
            reason: 'User name should match input');
        expect(createdUser.preferences.theme, equals(randomPreferences.theme));
        expect(createdUser.preferences.units, equals(randomPreferences.units));
        expect(createdUser.preferences.notifications,
            equals(randomPreferences.notifications));
        expect(createdUser.fitnessProfile.fitnessLevel,
            equals(randomProfile.fitnessLevel));
        expect(createdUser.fitnessProfile.goals, equals(randomProfile.goals));

        // Step 2: Simulate app restart by clearing memory cache
        service.clearMemoryCache();

        // Step 3: Retrieve user after "restart" - should persist
        final persistedUser = await service.getCurrentUser();

        // Verify persistence: All data should be identical after restart
        expect(persistedUser.id, equals(createdUser.id),
            reason: 'User ID should persist across app restarts');
        expect(persistedUser.name, equals(createdUser.name),
            reason: 'User name should persist across app restarts');
        expect(persistedUser.createdAt, equals(createdUser.createdAt),
            reason: 'Creation timestamp should persist');
        expect(persistedUser.preferences.theme,
            equals(createdUser.preferences.theme),
            reason: 'Theme preference should persist');
        expect(persistedUser.preferences.units,
            equals(createdUser.preferences.units),
            reason: 'Units preference should persist');
        expect(persistedUser.preferences.notifications,
            equals(createdUser.preferences.notifications),
            reason: 'Notifications preference should persist');
        expect(persistedUser.fitnessProfile.fitnessLevel,
            equals(createdUser.fitnessProfile.fitnessLevel),
            reason: 'Fitness level should persist');
        expect(persistedUser.fitnessProfile.goals,
            equals(createdUser.fitnessProfile.goals),
            reason: 'Fitness goals should persist');
        expect(persistedUser.fitnessProfile.height,
            equals(createdUser.fitnessProfile.height),
            reason: 'Height should persist');
        expect(persistedUser.fitnessProfile.weight,
            equals(createdUser.fitnessProfile.weight),
            reason: 'Weight should persist');

        // Step 4: Verify unique identifier property
        // Each user should have a unique ID
        final anotherUser = await service.resetUser();
        expect(anotherUser.id, isNot(equals(createdUser.id)),
            reason: 'Each anonymous user should have a unique identifier');
      }
    });
  });
}

// Generator functions for property-based testing

String _generateRandomName(Random random) {
  final names = [
    'Fitness User',
    'John Doe',
    'Jane Smith',
    'Alex Johnson',
    'Sam Wilson',
    'Taylor Brown',
    'Casey Davis',
    'Jordan Miller',
    'Riley Garcia',
    'Avery Martinez'
  ];
  return names[random.nextInt(names.length)];
}

UserPreferences _generateRandomPreferences(Random random) {
  final themes = ['system', 'light', 'dark'];
  final units = ['metric', 'imperial'];

  return UserPreferences(
    theme: themes[random.nextInt(themes.length)],
    units: units[random.nextInt(units.length)],
    notifications: random.nextBool(),
  );
}

FitnessProfile _generateRandomFitnessProfile(Random random) {
  final fitnessLevels = ['beginner', 'intermediate', 'advanced'];
  final goalOptions = [
    'lose_weight',
    'build_muscle',
    'maintain_fitness',
    'improve_endurance',
    'increase_flexibility'
  ];
  final genders = ['male', 'female', 'other', null];

  // Generate random goals (0-3 goals)
  final numGoals = random.nextInt(4);
  final goals = <String>[];
  for (int i = 0; i < numGoals; i++) {
    final goal = goalOptions[random.nextInt(goalOptions.length)];
    if (!goals.contains(goal)) {
      goals.add(goal);
    }
  }

  // Generate random height (150-200 cm) or null
  final height = random.nextBool() ? 150.0 + random.nextDouble() * 50 : null;

  // Generate random weight (50-120 kg) or null
  final weight = random.nextBool() ? 50.0 + random.nextDouble() * 70 : null;

  // Generate random date of birth or null
  final dateOfBirth = random.nextBool()
      ? DateTime(1970 + random.nextInt(35), 1 + random.nextInt(12),
          1 + random.nextInt(28))
      : null;

  return FitnessProfile(
    height: height,
    weight: weight,
    fitnessLevel: fitnessLevels[random.nextInt(fitnessLevels.length)],
    goals: goals,
    dateOfBirth: dateOfBirth,
    gender: genders[random.nextInt(genders.length)],
  );
}
