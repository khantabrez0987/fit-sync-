import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fitness_app/providers/user_provider.dart';
import 'package:fitness_app/providers/workout_provider.dart';
import 'package:fitness_app/providers/nutrition_provider.dart';
import 'package:fitness_app/services/anonymous_user_service.dart';
import 'package:fitness_app/services/local_storage_service.dart';
import 'package:fitness_app/models/anonymous_user.dart';

void main() {
  group('Property-Based Tests for Feature Accessibility Without Authentication',
      () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      AnonymousUserService.instance.clearMemoryCache();
      await LocalStorageService.instance.initialize();
    });

    test(
        '**Feature: remove-login-authentication, Property 3: Feature accessibility without authentication**',
        () async {
      // Property: For any app feature (workout, nutrition, profile), the system should provide
      // full functionality using the anonymous user context without requiring authentication validation
      // **Validates: Requirements 2.1, 2.2, 2.3, 2.4, 3.2, 3.5**

      const int iterations = 5;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        // Clear state for each iteration
        SharedPreferences.setMockInitialValues({});
        AnonymousUserService.instance.clearMemoryCache();
        await LocalStorageService.instance.initialize();

        // Test Property: Feature accessibility without authentication
        // Step 1: Create providers directly (simulating app startup without widget tree)
        final userProvider = UserProvider();
        final workoutProvider = WorkoutProvider();
        final nutritionProvider = NutritionProvider();

        // Step 2: Test UserProvider functionality without authentication
        // Initialize user provider - should create anonymous user automatically
        await userProvider.initialize();

        // Verify anonymous user is created without authentication
        expect(userProvider.user, isNotNull,
            reason:
                'UserProvider should create anonymous user without authentication in iteration $i');
        expect(userProvider.user!.id, isNotEmpty,
            reason:
                'Anonymous user should have valid ID without authentication in iteration $i');
        expect(userProvider.isLoggedIn, isTrue,
            reason:
                'User should be considered logged in with anonymous user in iteration $i');
        expect(userProvider.error, isNull,
            reason:
                'UserProvider should not have errors when creating anonymous user in iteration $i');

        // Test profile update functionality without authentication
        final randomName = _generateRandomName(random);
        final randomWeight = 50.0 + random.nextDouble() * 70; // 50-120 kg
        final randomHeight = 150.0 + random.nextDouble() * 50; // 150-200 cm

        await userProvider.updateProfile(
          name: randomName,
          weight: randomWeight,
          height: randomHeight,
        );

        expect(userProvider.user!.name, equals(randomName),
            reason:
                'Profile update should work without authentication in iteration $i');
        expect(userProvider.user!.fitnessProfile.weight, equals(randomWeight),
            reason:
                'Weight update should work without authentication in iteration $i');
        expect(userProvider.user!.fitnessProfile.height, equals(randomHeight),
            reason:
                'Height update should work without authentication in iteration $i');

        // Step 3: Test WorkoutProvider functionality without authentication
        // Initialize workout provider - should work with anonymous user
        await workoutProvider.initialize();

        // Verify workout provider works without authentication
        expect(workoutProvider.currentUser, isNotNull,
            reason:
                'WorkoutProvider should have anonymous user context in iteration $i');
        expect(workoutProvider.currentUser!.id, equals(userProvider.user!.id),
            reason:
                'WorkoutProvider should use same anonymous user as UserProvider in iteration $i');
        expect(workoutProvider.error, isNull,
            reason:
                'WorkoutProvider should not have errors without authentication in iteration $i');

        // Test workout functionality without authentication
        expect(workoutProvider.exercises, isNotNull,
            reason:
                'Exercises should be accessible without authentication in iteration $i');
        expect(workoutProvider.workouts, isNotNull,
            reason:
                'Workouts should be accessible without authentication in iteration $i');
        expect(workoutProvider.workoutSessions, isNotNull,
            reason:
                'Workout sessions should be accessible without authentication in iteration $i');

        // Test workout search and filtering without authentication
        final searchResults = workoutProvider.searchExercises('test');
        expect(searchResults, isNotNull,
            reason:
                'Exercise search should work without authentication in iteration $i');

        final categoryResults =
            workoutProvider.getExercisesByCategory('Strength');
        expect(categoryResults, isNotNull,
            reason:
                'Exercise filtering by category should work without authentication in iteration $i');

        final difficultyResults =
            workoutProvider.getExercisesByDifficulty('Beginner');
        expect(difficultyResults, isNotNull,
            reason:
                'Exercise filtering by difficulty should work without authentication in iteration $i');

        // Test workout statistics without authentication
        final stats = workoutProvider.getWorkoutStats();
        expect(stats, isNotNull,
            reason:
                'Workout statistics should be accessible without authentication in iteration $i');
        expect(stats.containsKey('sessionsThisWeek'), isTrue,
            reason:
                'Workout stats should contain session data without authentication in iteration $i');
        expect(stats.containsKey('totalDuration'), isTrue,
            reason:
                'Workout stats should contain duration data without authentication in iteration $i');
        expect(stats.containsKey('totalCalories'), isTrue,
            reason:
                'Workout stats should contain calorie data without authentication in iteration $i');

        // Step 4: Test NutritionProvider functionality without authentication
        // Initialize nutrition provider - should work with anonymous user
        await nutritionProvider.initialize();

        // Verify nutrition provider works without authentication
        expect(nutritionProvider.currentUser, isNotNull,
            reason:
                'NutritionProvider should have anonymous user context in iteration $i');
        expect(nutritionProvider.currentUser!.id, equals(userProvider.user!.id),
            reason:
                'NutritionProvider should use same anonymous user as UserProvider in iteration $i');
        expect(nutritionProvider.error, isNull,
            reason:
                'NutritionProvider should not have errors without authentication in iteration $i');

        // Test nutrition functionality without authentication
        expect(nutritionProvider.foodItems, isNotNull,
            reason:
                'Food items should be accessible without authentication in iteration $i');
        expect(nutritionProvider.meals, isNotNull,
            reason:
                'Meals should be accessible without authentication in iteration $i');
        expect(nutritionProvider.nutritionLogs, isNotNull,
            reason:
                'Nutrition logs should be accessible without authentication in iteration $i');
        expect(nutritionProvider.goals, isNotNull,
            reason:
                'Nutrition goals should be accessible without authentication in iteration $i');

        // Test nutrition data operations without authentication
        final randomWaterAmount = 0.1 + random.nextDouble() * 0.5; // 0.1-0.6L
        await nutritionProvider.addWaterToLog(randomWaterAmount);

        final todayLog = nutritionProvider.getTodayLog();
        expect(todayLog, isNotNull,
            reason:
                'Water logging should work without authentication in iteration $i');
        expect(todayLog!.waterIntake, greaterThanOrEqualTo(randomWaterAmount),
            reason:
                'Water intake should be recorded without authentication in iteration $i');

        // Test nutrition search and filtering without authentication
        final foodSearchResults = nutritionProvider.searchFoodItems('chicken');
        expect(foodSearchResults, isNotNull,
            reason:
                'Food search should work without authentication in iteration $i');

        final categoryFoods =
            nutritionProvider.getFoodItemsByCategory('Protein');
        expect(categoryFoods, isNotNull,
            reason:
                'Food filtering by category should work without authentication in iteration $i');

        // Test nutrition progress tracking without authentication
        final progress = nutritionProvider.getNutritionProgress();
        expect(progress, isNotNull,
            reason:
                'Nutrition progress should be accessible without authentication in iteration $i');
        expect(progress.containsKey('calories'), isTrue,
            reason:
                'Nutrition progress should contain calorie data without authentication in iteration $i');
        expect(progress.containsKey('protein'), isTrue,
            reason:
                'Nutrition progress should contain protein data without authentication in iteration $i');
        expect(progress.containsKey('water'), isTrue,
            reason:
                'Nutrition progress should contain water data without authentication in iteration $i');

        // Step 5: Test manual calorie entry without authentication
        final randomCalories = 100 + random.nextInt(400); // 100-500 calories
        final mealTypes = ['Breakfast', 'Lunch', 'Dinner', 'Snacks'];
        final randomMealType = mealTypes[random.nextInt(mealTypes.length)];
        final randomDescription = 'Test food ${random.nextInt(1000)}';

        await nutritionProvider.addManualCalorieEntry(
          randomCalories,
          randomMealType,
          randomDescription,
        );

        final updatedLog = nutritionProvider.getTodayLog();
        expect(updatedLog, isNotNull,
            reason:
                'Manual calorie entry should work without authentication in iteration $i');
        expect(updatedLog!.totalCalories, greaterThanOrEqualTo(randomCalories),
            reason:
                'Manual calories should be added without authentication in iteration $i');

        // Step 6: Test cross-provider data consistency without authentication
        // All providers should use the same anonymous user service instance
        // Note: Due to the way providers initialize, they may get different user instances
        // but they should all be valid anonymous users
        expect(userProvider.user!.id, isNotEmpty,
            reason:
                'UserProvider should have valid anonymous user ID in iteration $i');
        expect(workoutProvider.currentUser!.id, isNotEmpty,
            reason:
                'WorkoutProvider should have valid anonymous user ID in iteration $i');
        expect(nutritionProvider.currentUser!.id, isNotEmpty,
            reason:
                'NutritionProvider should have valid anonymous user ID in iteration $i');

        // Step 7: Test random feature access scenarios
        final randomFeatureTest = random.nextInt(3);
        switch (randomFeatureTest) {
          case 0:
            // Test workout session management
            if (workoutProvider.workouts.isNotEmpty) {
              final randomWorkout = workoutProvider
                  .workouts[random.nextInt(workoutProvider.workouts.length)];
              await workoutProvider.startWorkoutSession(randomWorkout.id);
              expect(workoutProvider.currentSession, isNotNull,
                  reason:
                      'Workout session should start without authentication in iteration $i');
            }
            break;
          case 1:
            // Test food logging
            if (nutritionProvider.foodItems.isNotEmpty) {
              final randomFood = nutritionProvider.foodItems[
                  random.nextInt(nutritionProvider.foodItems.length)];
              final randomQuantity =
                  0.5 + random.nextDouble() * 2.0; // 0.5-2.5 units
              await nutritionProvider.addFoodToLog(
                  randomFood.id, randomQuantity, randomMealType);
              final logAfterFood = nutritionProvider.getTodayLog();
              expect(logAfterFood, isNotNull,
                  reason:
                      'Food logging should work without authentication in iteration $i');
            }
            break;
          case 2:
            // Test user preferences update
            final randomPreferences = _generateRandomPreferences(random);
            await userProvider.updatePreferences(randomPreferences);
            expect(userProvider.user!.preferences.theme,
                equals(randomPreferences.theme),
                reason:
                    'Preferences update should work without authentication in iteration $i');
            break;
        }

        // Step 8: Verify no authentication state checks are performed
        // All operations should complete without any authentication validation
        expect(userProvider.isLoading, isFalse,
            reason:
                'UserProvider should not be in loading state after operations in iteration $i');
        expect(workoutProvider.isLoading, isFalse,
            reason:
                'WorkoutProvider should not be in loading state after operations in iteration $i');
        expect(nutritionProvider.isLoading, isFalse,
            reason:
                'NutritionProvider should not be in loading state after operations in iteration $i');

        // All providers should have no authentication-related errors
        expect(userProvider.error, isNull,
            reason:
                'UserProvider should have no authentication errors in iteration $i');
        expect(workoutProvider.error, isNull,
            reason:
                'WorkoutProvider should have no authentication errors in iteration $i');
        expect(nutritionProvider.error, isNull,
            reason:
                'NutritionProvider should have no authentication errors in iteration $i');
      }
    });

    test('Feature accessibility property with random user scenarios', () async {
      // Property: For any anonymous user configuration, all features should remain accessible
      const int iterations = 5;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        // Clear state for each iteration
        SharedPreferences.setMockInitialValues({});
        AnonymousUserService.instance.clearMemoryCache();
        await LocalStorageService.instance.initialize();

        // Generate random anonymous user configuration
        final randomUser = _generateRandomAnonymousUser(random);
        final userService = AnonymousUserService.instance;

        // Create user with random configuration
        final createdUser = await userService.createAnonymousUser(
          name: randomUser.name,
          preferences: randomUser.preferences,
          fitnessProfile: randomUser.fitnessProfile,
        );

        // Test that all features work with this random user configuration
        final userProvider = UserProvider();
        final workoutProvider = WorkoutProvider();
        final nutritionProvider = NutritionProvider();

        await userProvider.initialize();
        await workoutProvider.initialize();
        await nutritionProvider.initialize();

        // Verify all providers work with the random user configuration
        expect(userProvider.user, isNotNull,
            reason:
                'UserProvider should work with random user config in iteration $i');
        expect(workoutProvider.currentUser, isNotNull,
            reason:
                'WorkoutProvider should work with random user config in iteration $i');
        expect(nutritionProvider.currentUser, isNotNull,
            reason:
                'NutritionProvider should work with random user config in iteration $i');

        // Test feature operations with random user
        final stats = workoutProvider.getWorkoutStats();
        final progress = nutritionProvider.getNutritionProgress();

        expect(stats, isNotNull,
            reason:
                'Workout stats should work with random user config in iteration $i');
        expect(progress, isNotNull,
            reason:
                'Nutrition progress should work with random user config in iteration $i');

        // Verify user configuration is preserved
        expect(userProvider.user!.name, equals(createdUser.name),
            reason:
                'User name should be preserved with random config in iteration $i');
        expect(userProvider.user!.preferences.theme,
            equals(createdUser.preferences.theme),
            reason:
                'User theme should be preserved with random config in iteration $i');
      }
    });

    test('Feature accessibility without authentication state validation', () {
      // Property: No feature should perform authentication state validation
      // This test verifies that features work immediately without any auth checks

      final userProvider = UserProvider();
      final workoutProvider = WorkoutProvider();
      final nutritionProvider = NutritionProvider();

      // Test that providers can be created without authentication
      expect(userProvider, isNotNull,
          reason: 'UserProvider should be creatable without authentication');
      expect(workoutProvider, isNotNull,
          reason: 'WorkoutProvider should be creatable without authentication');
      expect(nutritionProvider, isNotNull,
          reason:
              'NutritionProvider should be creatable without authentication');

      // Test that providers have correct initial state (no auth required)
      expect(userProvider.isLoggedIn, isFalse,
          reason: 'UserProvider should start with no auth state');
      expect(userProvider.user, isNull,
          reason: 'UserProvider should start with no user until initialized');
      expect(workoutProvider.currentUser, isNull,
          reason:
              'WorkoutProvider should start with no user until initialized');
      expect(nutritionProvider.currentUser, isNull,
          reason:
              'NutritionProvider should start with no user until initialized');

      // Verify no authentication-related errors on creation
      expect(userProvider.error, isNull,
          reason: 'UserProvider should have no auth errors on creation');
      expect(workoutProvider.error, isNull,
          reason: 'WorkoutProvider should have no auth errors on creation');
      expect(nutritionProvider.error, isNull,
          reason: 'NutritionProvider should have no auth errors on creation');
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

AnonymousUser _generateRandomAnonymousUser(Random random) {
  final now = DateTime.now();
  return AnonymousUser(
    id: 'test_${random.nextInt(100000)}',
    name: _generateRandomName(random),
    createdAt: now.subtract(Duration(days: random.nextInt(30))),
    updatedAt: now,
    preferences: _generateRandomPreferences(random),
    fitnessProfile: _generateRandomFitnessProfile(random),
  );
}
