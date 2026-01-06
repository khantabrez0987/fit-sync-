import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_app/models/anonymous_user.dart';
import 'package:fitness_app/services/anonymous_user_service.dart';
import 'package:fitness_app/services/local_storage_service.dart';

void main() {
  group('Property-Based Tests for Data Consistency Across Sessions', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      AnonymousUserService.instance.clearMemoryCache();
      await LocalStorageService.instance.initialize();
    });

    test(
        '**Feature: remove-login-authentication, Property 4: Data consistency across sessions**',
        () async {
      // Property: For any user data operations, information should remain consistent
      // and accessible across multiple app sessions using the anonymous user profile
      // **Validates: Requirements 3.4**

      const int iterations = 10;
      final random = Random();
      final userService = AnonymousUserService.instance;
      final storageService = LocalStorageService.instance;

      for (int i = 0; i < iterations; i++) {
        // Clear state for each iteration
        SharedPreferences.setMockInitialValues({});
        userService.clearMemoryCache();
        await storageService.initialize();

        // Test Property: Data consistency across sessions
        // Step 1: Create anonymous user with random data in first session
        final randomName = _generateRandomName(random);
        final randomPreferences = _generateRandomPreferences(random);
        final randomProfile = _generateRandomFitnessProfile(random);

        final originalUser = await userService.createAnonymousUser(
          name: randomName,
          preferences: randomPreferences,
          fitnessProfile: randomProfile,
        );

        // Generate random user-specific data (workout, nutrition, etc.)
        final workoutData = _generateRandomWorkoutData(random);
        final nutritionData = _generateRandomNutritionData(random);
        final profileData = _generateRandomProfileData(random);

        // Save user-specific data in first session
        final workoutSaved =
            await userService.saveUserData('workouts', workoutData);
        final nutritionSaved =
            await userService.saveUserData('nutrition', nutritionData);
        final profileSaved =
            await userService.saveUserData('profile_settings', profileData);

        expect(workoutSaved, isTrue,
            reason:
                'Workout data should be saved successfully in iteration $i');
        expect(nutritionSaved, isTrue,
            reason:
                'Nutrition data should be saved successfully in iteration $i');
        expect(profileSaved, isTrue,
            reason:
                'Profile data should be saved successfully in iteration $i');

        // Step 2: Simulate app restart by clearing memory cache
        userService.clearMemoryCache();

        // Step 3: Start new session - retrieve user and verify consistency
        final sessionUser = await userService.getCurrentUser();

        // Verify user data consistency across sessions
        expect(sessionUser.id, equals(originalUser.id),
            reason:
                'User ID should remain consistent across sessions in iteration $i');
        expect(sessionUser.name, equals(originalUser.name),
            reason:
                'User name should remain consistent across sessions in iteration $i');
        expect(sessionUser.createdAt, equals(originalUser.createdAt),
            reason:
                'Creation timestamp should remain consistent across sessions in iteration $i');
        expect(sessionUser.preferences.theme,
            equals(originalUser.preferences.theme),
            reason:
                'Theme preference should remain consistent across sessions in iteration $i');
        expect(sessionUser.preferences.units,
            equals(originalUser.preferences.units),
            reason:
                'Units preference should remain consistent across sessions in iteration $i');
        expect(sessionUser.preferences.notifications,
            equals(originalUser.preferences.notifications),
            reason:
                'Notifications preference should remain consistent across sessions in iteration $i');
        expect(sessionUser.fitnessProfile.fitnessLevel,
            equals(originalUser.fitnessProfile.fitnessLevel),
            reason:
                'Fitness level should remain consistent across sessions in iteration $i');
        expect(sessionUser.fitnessProfile.goals,
            equals(originalUser.fitnessProfile.goals),
            reason:
                'Fitness goals should remain consistent across sessions in iteration $i');
        expect(sessionUser.fitnessProfile.height,
            equals(originalUser.fitnessProfile.height),
            reason:
                'Height should remain consistent across sessions in iteration $i');
        expect(sessionUser.fitnessProfile.weight,
            equals(originalUser.fitnessProfile.weight),
            reason:
                'Weight should remain consistent across sessions in iteration $i');

        // Step 4: Verify user-specific data consistency across sessions
        final retrievedWorkoutData = await userService.loadUserData('workouts');
        final retrievedNutritionData =
            await userService.loadUserData('nutrition');
        final retrievedProfileData =
            await userService.loadUserData('profile_settings');

        expect(retrievedWorkoutData, isNotNull,
            reason:
                'Workout data should be retrievable across sessions in iteration $i');
        expect(retrievedNutritionData, isNotNull,
            reason:
                'Nutrition data should be retrievable across sessions in iteration $i');
        expect(retrievedProfileData, isNotNull,
            reason:
                'Profile data should be retrievable across sessions in iteration $i');

        // Verify workout data consistency
        expect(retrievedWorkoutData!['totalSessions'],
            equals(workoutData['totalSessions']),
            reason:
                'Workout session count should be consistent across sessions in iteration $i');
        expect(retrievedWorkoutData['totalDuration'],
            equals(workoutData['totalDuration']),
            reason:
                'Workout duration should be consistent across sessions in iteration $i');
        expect(retrievedWorkoutData['favoriteExercises'],
            equals(workoutData['favoriteExercises']),
            reason:
                'Favorite exercises should be consistent across sessions in iteration $i');
        expect(retrievedWorkoutData['lastWorkoutDate'],
            equals(workoutData['lastWorkoutDate']),
            reason:
                'Last workout date should be consistent across sessions in iteration $i');

        // Verify nutrition data consistency
        expect(retrievedNutritionData!['dailyCalories'],
            equals(nutritionData['dailyCalories']),
            reason:
                'Daily calories should be consistent across sessions in iteration $i');
        expect(retrievedNutritionData['waterIntake'],
            equals(nutritionData['waterIntake']),
            reason:
                'Water intake should be consistent across sessions in iteration $i');
        expect(retrievedNutritionData['favoriteFoods'],
            equals(nutritionData['favoriteFoods']),
            reason:
                'Favorite foods should be consistent across sessions in iteration $i');
        expect(retrievedNutritionData['nutritionGoals'],
            equals(nutritionData['nutritionGoals']),
            reason:
                'Nutrition goals should be consistent across sessions in iteration $i');

        // Verify profile data consistency
        expect(retrievedProfileData!['displayPreferences'],
            equals(profileData['displayPreferences']),
            reason:
                'Display preferences should be consistent across sessions in iteration $i');
        expect(retrievedProfileData['privacySettings'],
            equals(profileData['privacySettings']),
            reason:
                'Privacy settings should be consistent across sessions in iteration $i');
        expect(retrievedProfileData['achievements'],
            equals(profileData['achievements']),
            reason:
                'Achievements should be consistent across sessions in iteration $i');

        // Step 5: Test multiple session cycles with data modifications
        final numSessionCycles = 2 + random.nextInt(3); // 2-4 cycles
        var currentUser = sessionUser;

        for (int cycle = 0; cycle < numSessionCycles; cycle++) {
          // Modify user data in current session
          final updatedName = '${randomName}_cycle_$cycle';
          final updatedWeight = (randomProfile.weight ?? 70.0) + cycle * 5.0;

          currentUser = await userService.updateUser(currentUser.copyWith(
            name: updatedName,
            fitnessProfile:
                currentUser.fitnessProfile.copyWith(weight: updatedWeight),
          ));

          // Modify user-specific data
          final updatedWorkoutData = Map<String, dynamic>.from(workoutData);
          updatedWorkoutData['totalSessions'] =
              (updatedWorkoutData['totalSessions'] as int) + cycle + 1;
          updatedWorkoutData['cycleModification'] = cycle;

          await userService.saveUserData('workouts', updatedWorkoutData);

          // Simulate session restart
          userService.clearMemoryCache();

          // Verify data consistency after restart
          final cycleUser = await userService.getCurrentUser();
          final cycleWorkoutData = await userService.loadUserData('workouts');

          expect(cycleUser.name, equals(updatedName),
              reason:
                  'Updated name should persist across session cycle $cycle in iteration $i');
          expect(cycleUser.fitnessProfile.weight, equals(updatedWeight),
              reason:
                  'Updated weight should persist across session cycle $cycle in iteration $i');
          expect(cycleWorkoutData!['totalSessions'],
              equals((workoutData['totalSessions'] as int) + cycle + 1),
              reason:
                  'Updated workout sessions should persist across session cycle $cycle in iteration $i');
          expect(cycleWorkoutData['cycleModification'], equals(cycle),
              reason:
                  'Cycle modification should persist across session cycle $cycle in iteration $i');

          currentUser = cycleUser;
        }

        // Step 6: Test session validation and consistency checks
        final sessionValid = await userService.validateSession();
        expect(sessionValid, isTrue,
            reason:
                'Session should be valid after multiple cycles in iteration $i');

        final sessionInfo = await userService.getSessionInfo();
        expect(sessionInfo, isNotNull,
            reason: 'Session info should be available in iteration $i');
        expect(sessionInfo!['userId'], equals(currentUser.id),
            reason: 'Session should track correct user ID in iteration $i');

        // Step 7: Test data consistency with storage service directly
        final isConsistent =
            await storageService.isDataConsistent(currentUser.id);
        expect(isConsistent, isTrue,
            reason:
                'Storage service should report data consistency in iteration $i');

        // Step 8: Test random data operations across sessions
        final randomOperations = 1 + random.nextInt(3); // 1-3 operations

        for (int op = 0; op < randomOperations; op++) {
          final operationType = random.nextInt(3);

          switch (operationType) {
            case 0:
              // Test preference updates across sessions
              final newTheme = ['light', 'dark', 'system'][random.nextInt(3)];
              final updatedPrefs =
                  currentUser.preferences.copyWith(theme: newTheme);
              currentUser = await userService.updatePreferences(updatedPrefs);

              userService.clearMemoryCache();
              final prefUser = await userService.getCurrentUser();
              expect(prefUser.preferences.theme, equals(newTheme),
                  reason:
                      'Preference update should persist across sessions in operation $op of iteration $i');
              currentUser = prefUser;
              break;

            case 1:
              // Test fitness profile updates across sessions
              final newLevel =
                  ['beginner', 'intermediate', 'advanced'][random.nextInt(3)];
              final updatedProfile =
                  currentUser.fitnessProfile.copyWith(fitnessLevel: newLevel);
              currentUser =
                  await userService.updateFitnessProfile(updatedProfile);

              userService.clearMemoryCache();
              final profileUser = await userService.getCurrentUser();
              expect(profileUser.fitnessProfile.fitnessLevel, equals(newLevel),
                  reason:
                      'Fitness profile update should persist across sessions in operation $op of iteration $i');
              currentUser = profileUser;
              break;

            case 2:
              // Test custom data operations across sessions
              final customKey = 'custom_data_$op';
              final customData = {
                'value': random.nextInt(1000),
                'timestamp': DateTime.now().toIso8601String(),
                'operation': op,
              };

              await userService.saveUserData(customKey, customData);
              userService.clearMemoryCache();

              final retrievedCustomData =
                  await userService.loadUserData(customKey);
              expect(retrievedCustomData, isNotNull,
                  reason:
                      'Custom data should persist across sessions in operation $op of iteration $i');
              expect(retrievedCustomData!['value'], equals(customData['value']),
                  reason:
                      'Custom data value should be consistent across sessions in operation $op of iteration $i');
              expect(retrievedCustomData['operation'],
                  equals(customData['operation']),
                  reason:
                      'Custom data operation should be consistent across sessions in operation $op of iteration $i');
              break;
          }
        }

        // Step 9: Test error recovery and data consistency
        // Simulate storage corruption by clearing memory but keeping storage
        userService.clearMemoryCache();

        // Service should recover and maintain data consistency
        final recoveredUser = await userService.getOrCreateUserSafely();
        expect(recoveredUser, isNotNull,
            reason: 'Service should recover gracefully in iteration $i');
        expect(recoveredUser.id, equals(currentUser.id),
            reason: 'Recovered user should maintain same ID in iteration $i');

        // Step 10: Test final consistency validation
        final finalUser = await userService.getCurrentUser();
        final finalSessionValid = await userService.validateSession();

        expect(finalSessionValid, isTrue,
            reason: 'Final session should be valid in iteration $i');
        expect(finalUser.id, equals(originalUser.id),
            reason:
                'Final user should maintain original ID throughout all sessions in iteration $i');

        // Verify that at least some of the original data is still consistent
        // (some may have been modified during the test, but core identity should remain)
        expect(finalUser.createdAt, equals(originalUser.createdAt),
            reason:
                'Creation timestamp should never change across sessions in iteration $i');
      }
    });

    test('Data consistency with concurrent session operations', () async {
      // Property: Data should remain consistent even with rapid session changes
      const int iterations = 5;
      final random = Random();
      final userService = AnonymousUserService.instance;

      for (int i = 0; i < iterations; i++) {
        // Clear state for each iteration
        SharedPreferences.setMockInitialValues({});
        userService.clearMemoryCache();
        await LocalStorageService.instance.initialize();

        // Create user and data
        final user = await userService.createAnonymousUser();
        final testData = {
          'iteration': i,
          'timestamp': DateTime.now().toIso8601String()
        };
        await userService.saveUserData('test_data', testData);

        // Perform rapid session operations
        for (int j = 0; j < 5; j++) {
          userService.clearMemoryCache();
          final sessionUser = await userService.getCurrentUser();
          final sessionData = await userService.loadUserData('test_data');

          expect(sessionUser.id, equals(user.id),
              reason:
                  'User ID should be consistent in rapid session $j of iteration $i');
          expect(sessionData, isNotNull,
              reason:
                  'Data should be accessible in rapid session $j of iteration $i');
          expect(sessionData!['iteration'], equals(i),
              reason:
                  'Data should be consistent in rapid session $j of iteration $i');
        }
      }
    });

    test('Data consistency with storage failures and recovery', () async {
      // Property: Data consistency should be maintained even with storage failures
      const int iterations = 5;
      final random = Random();
      final userService = AnonymousUserService.instance;

      for (int i = 0; i < iterations; i++) {
        // Clear state for each iteration
        SharedPreferences.setMockInitialValues({});
        userService.clearMemoryCache();
        await LocalStorageService.instance.initialize();

        // Create user and save important data
        final user = await userService.createAnonymousUser(
          name: 'Test User $i',
          preferences: _generateRandomPreferences(random),
          fitnessProfile: _generateRandomFitnessProfile(random),
        );

        final importantData = {
          'userLevel': i,
          'criticalInfo': 'important_${random.nextInt(1000)}',
          'timestamp': DateTime.now().toIso8601String(),
        };
        await userService.saveUserData('important', importantData);

        // Test recovery after simulated failure
        userService.clearMemoryCache();
        final recoveredUser = await userService.getOrCreateUserSafely();
        final recoveredData = await userService.loadUserData('important');

        // Data should be recovered consistently
        expect(recoveredUser.id, equals(user.id),
            reason: 'User should be recovered with same ID in iteration $i');
        expect(recoveredUser.name, equals(user.name),
            reason:
                'User name should be recovered consistently in iteration $i');
        expect(recoveredData, isNotNull,
            reason: 'Important data should be recovered in iteration $i');
        expect(recoveredData!['userLevel'], equals(i),
            reason:
                'Important data should be consistent after recovery in iteration $i');
        expect(recoveredData['criticalInfo'],
            equals(importantData['criticalInfo']),
            reason:
                'Critical info should be consistent after recovery in iteration $i');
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
    'Avery Martinez',
    'Anonymous User',
    'Test User',
    'Gym Enthusiast',
    'Health Tracker',
    'Fitness Fan'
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
    'increase_flexibility',
    'general_fitness'
  ];
  final genders = ['male', 'female', 'other', null];

  // Generate random goals (0-4 goals)
  final numGoals = random.nextInt(5);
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

Map<String, dynamic> _generateRandomWorkoutData(Random random) {
  final exercises = [
    'Push-ups',
    'Squats',
    'Lunges',
    'Planks',
    'Burpees',
    'Jumping Jacks'
  ];
  final favoriteExercises = <String>[];

  // Generate 1-3 favorite exercises
  final numFavorites = 1 + random.nextInt(3);
  for (int i = 0; i < numFavorites; i++) {
    final exercise = exercises[random.nextInt(exercises.length)];
    if (!favoriteExercises.contains(exercise)) {
      favoriteExercises.add(exercise);
    }
  }

  return {
    'totalSessions': random.nextInt(100),
    'totalDuration': random.nextInt(10000), // minutes
    'favoriteExercises': favoriteExercises,
    'lastWorkoutDate': DateTime.now()
        .subtract(Duration(days: random.nextInt(30)))
        .toIso8601String(),
    'averageIntensity': random.nextDouble() * 10, // 0-10 scale
    'personalRecords': {
      'maxPushUps': random.nextInt(100),
      'longestPlank': random.nextInt(300), // seconds
      'maxWeight': random.nextDouble() * 200, // kg
    },
  };
}

Map<String, dynamic> _generateRandomNutritionData(Random random) {
  final foods = [
    'Chicken',
    'Rice',
    'Broccoli',
    'Salmon',
    'Eggs',
    'Oats',
    'Banana',
    'Spinach'
  ];
  final favoriteFoods = <String>[];

  // Generate 2-4 favorite foods
  final numFavorites = 2 + random.nextInt(3);
  for (int i = 0; i < numFavorites; i++) {
    final food = foods[random.nextInt(foods.length)];
    if (!favoriteFoods.contains(food)) {
      favoriteFoods.add(food);
    }
  }

  return {
    'dailyCalories': 1500 + random.nextInt(1000), // 1500-2500 calories
    'waterIntake': random.nextDouble() * 4, // 0-4 liters
    'favoriteFoods': favoriteFoods,
    'nutritionGoals': {
      'calories': 2000 + random.nextInt(500),
      'protein': 100 + random.nextInt(50), // grams
      'carbs': 200 + random.nextInt(100), // grams
      'fat': 50 + random.nextInt(30), // grams
      'water': 2.0 + random.nextDouble() * 2, // liters
    },
    'weeklyProgress': {
      'averageCalories': 1800 + random.nextInt(400),
      'averageWater': 2.5 + random.nextDouble(),
      'mealsLogged': random.nextInt(21), // max 3 meals * 7 days
    },
  };
}

Map<String, dynamic> _generateRandomProfileData(Random random) {
  final themes = ['light', 'dark', 'system'];
  final languages = ['en', 'es', 'fr', 'de', 'it'];
  final achievements = [
    'First Workout',
    'Week Streak',
    'Month Streak',
    'Goal Achieved',
    'Personal Record'
  ];

  final userAchievements = <String>[];
  final numAchievements = random.nextInt(achievements.length + 1);
  for (int i = 0; i < numAchievements; i++) {
    final achievement = achievements[random.nextInt(achievements.length)];
    if (!userAchievements.contains(achievement)) {
      userAchievements.add(achievement);
    }
  }

  return {
    'displayPreferences': {
      'theme': themes[random.nextInt(themes.length)],
      'language': languages[random.nextInt(languages.length)],
      'showTips': random.nextBool(),
      'compactView': random.nextBool(),
    },
    'privacySettings': {
      'shareProgress': random.nextBool(),
      'publicProfile': random.nextBool(),
      'dataCollection': random.nextBool(),
      'notifications': random.nextBool(),
    },
    'achievements': userAchievements,
    'statistics': {
      'totalWorkouts': random.nextInt(200),
      'totalCaloriesLogged': random.nextInt(50000),
      'daysActive': random.nextInt(365),
      'streakRecord': random.nextInt(30),
    },
  };
}
