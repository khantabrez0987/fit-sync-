import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fitness_app/main.dart';
import 'package:fitness_app/services/anonymous_user_service.dart';
import 'package:fitness_app/providers/user_provider.dart';
import 'package:fitness_app/providers/workout_provider.dart';
import 'package:fitness_app/providers/nutrition_provider.dart';

/// **Task 8.1: Integration tests for complete user journey**
/// Tests end-to-end flow from app launch to feature usage
/// Verifies cross-feature functionality with anonymous user
/// Tests app restart scenarios and data persistence
/// **Requirements: 2.5, 3.4**
void main() {
  group('Complete User Journey Integration Tests - Task 8.1', () {
    late AnonymousUserService userService;

    setUpAll(() async {
      // Initialize SharedPreferences for testing
      SharedPreferences.setMockInitialValues({});
    });

    setUp(() async {
      // Reset the singleton instance for each test
      AnonymousUserService.instance.clearMemoryCache();
      userService = AnonymousUserService.instance;
    });

    testWidgets('End-to-end user journey: App launch → Home → All Features',
        (WidgetTester tester) async {
      // **Requirement 2.5**: Test complete user journey from app launch to feature usage

      // Step 1: App Launch
      final stopwatch = Stopwatch()..start();
      await tester.pumpWidget(const FitnessApp());
      await tester.pump(); // Initial pump
      await tester
          .pump(const Duration(seconds: 2)); // Allow providers to initialize
      stopwatch.stop();

      // Verify fast startup without authentication delays
      expect(stopwatch.elapsedMilliseconds, lessThan(10000),
          reason: 'App should start quickly without authentication overhead');

      // Verify app is functional - should have a Scaffold or MaterialApp
      final hasScaffold = find.byType(Scaffold).evaluate().isNotEmpty;
      final hasMaterialApp = find.byType(MaterialApp).evaluate().isNotEmpty;

      expect(hasScaffold || hasMaterialApp, isTrue,
          reason: 'App should show functional UI');

      // Verify no authentication screens
      expect(find.textContaining('login'), findsNothing,
          reason: 'No login screens should be present');
      expect(find.textContaining('authentication'), findsNothing,
          reason: 'No authentication screens should be present');

      // Step 2: Verify anonymous user is created
      final userService = AnonymousUserService.instance;
      final user = await userService.getCurrentUser();
      expect(user.id, isNotEmpty,
          reason: 'Anonymous user should be created on app launch');
    });

    testWidgets('Cross-feature data consistency with anonymous user',
        (WidgetTester tester) async {
      // **Requirement 2.5**: Verify cross-feature functionality with anonymous user

      await tester.pumpWidget(const FitnessApp());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // Allow initialization

      // Verify anonymous user is created and consistent across features
      final user = await userService.getCurrentUser();
      expect(user.id, isNotEmpty,
          reason: 'Anonymous user should have valid ID');

      // Test that all providers use the same anonymous user
      final userProvider = UserProvider();
      await userProvider.initialize();
      expect(userProvider.user?.id, equals(user.id),
          reason: 'UserProvider should use same anonymous user');

      final workoutProvider = WorkoutProvider();
      await workoutProvider.initialize();
      expect(workoutProvider.currentUser?.id, equals(user.id),
          reason: 'WorkoutProvider should use same anonymous user');

      final nutritionProvider = NutritionProvider();
      await nutritionProvider.initialize();
      expect(nutritionProvider.currentUser?.id, equals(user.id),
          reason: 'NutritionProvider should use same anonymous user');

      // Test data operations work across features
      await userService.updateName('Test User Journey');
      await userService.saveUserData('workout_test', {'sessions': []});
      await userService.saveUserData('nutrition_test', {'logs': []});

      // Verify data is accessible across features
      final workoutData = await userService.loadUserData('workout_test');
      final nutritionData = await userService.loadUserData('nutrition_test');
      expect(workoutData, isNotNull,
          reason: 'Workout data should be accessible');
      expect(nutritionData, isNotNull,
          reason: 'Nutrition data should be accessible');
    });

    testWidgets('App restart scenarios with data persistence',
        (WidgetTester tester) async {
      // **Requirement 3.4**: Test app restart scenarios and data persistence

      // First app session - create and modify user data
      await tester.pumpWidget(const FitnessApp());
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      // Create user data in first session
      final originalUser = await userService.getCurrentUser();
      final originalUserId = originalUser.id;

      // Modify user data
      await userService.updateName('Persistent User');
      await userService.saveUserData('session_test', {
        'session_id': 'session_1',
        'data': 'persistent_data',
        'timestamp': DateTime.now().toIso8601String()
      });

      // Verify data is saved
      final savedData = await userService.loadUserData('session_test');
      expect(savedData?['data'], equals('persistent_data'));

      // Simulate app restart by clearing memory cache
      userService.clearMemoryCache();

      // Second app session - verify data persistence
      await tester.pumpWidget(const FitnessApp());
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      // Verify user data persisted across restart
      final restoredUser = await userService.getCurrentUser();
      expect(restoredUser.id, equals(originalUserId),
          reason: 'User ID should persist across app restarts');
      expect(restoredUser.name, equals('Persistent User'),
          reason: 'User name should persist across app restarts');

      // Verify custom data persisted
      final restoredData = await userService.loadUserData('session_test');
      expect(restoredData, isNotNull, reason: 'Custom data should persist');
      expect(restoredData?['data'], equals('persistent_data'),
          reason: 'Custom data content should persist');
      expect(restoredData?['session_id'], equals('session_1'),
          reason: 'Session data should persist');

      // Test multiple restart cycles
      for (int i = 0; i < 3; i++) {
        userService.clearMemoryCache();
        final cycleUser = await userService.getCurrentUser();
        expect(cycleUser.id, equals(originalUserId),
            reason: 'User ID should persist through multiple restarts');
      }
    });

    test('Complete provider initialization with anonymous user', () async {
      // **Requirement 2.5**: Verify all providers work with anonymous user

      // Initialize SharedPreferences for testing
      SharedPreferences.setMockInitialValues({});
      AnonymousUserService.instance.clearMemoryCache();

      // Test UserProvider initialization
      final userProvider = UserProvider();
      await userProvider.initialize();

      expect(userProvider.user, isNotNull,
          reason: 'UserProvider should have user');
      expect(userProvider.isLoggedIn, isTrue,
          reason: 'User should be logged in with anonymous user');
      expect(userProvider.error, isNull,
          reason: 'UserProvider should not have errors');
      expect(userProvider.user!.id, isNotEmpty,
          reason: 'Anonymous user should have valid ID');

      // Test WorkoutProvider initialization
      final workoutProvider = WorkoutProvider();
      await workoutProvider.initialize();

      expect(workoutProvider.currentUser, isNotNull,
          reason: 'WorkoutProvider should have user');
      expect(workoutProvider.error, isNull,
          reason: 'WorkoutProvider should not have errors');
      expect(workoutProvider.currentUser!.id, equals(userProvider.user!.id),
          reason: 'WorkoutProvider should use same anonymous user');

      // Test NutritionProvider initialization
      final nutritionProvider = NutritionProvider();
      await nutritionProvider.initialize();

      expect(nutritionProvider.currentUser, isNotNull,
          reason: 'NutritionProvider should have user');
      expect(nutritionProvider.error, isNull,
          reason: 'NutritionProvider should not have errors');
      expect(nutritionProvider.currentUser!.id, equals(userProvider.user!.id),
          reason: 'NutritionProvider should use same anonymous user');

      // Test cross-provider data consistency
      await userProvider.updateName('Cross Provider Test');

      // Verify all providers see the updated user
      final updatedUser = await AnonymousUserService.instance.getCurrentUser();
      expect(updatedUser.name, equals('Cross Provider Test'),
          reason: 'User name update should be visible across providers');
    });

    test('Data persistence across multiple operations and sessions', () async {
      // **Requirement 3.4**: Test data consistency across app sessions

      SharedPreferences.setMockInitialValues({});
      userService.clearMemoryCache();

      // Session 1: Create and populate data
      final user1 = await userService.initialize();
      final originalId = user1.id;

      // Perform multiple data operations
      await userService.updateName('Multi Session User');
      await userService.saveUserData('workout_sessions', {
        'sessions': [
          {'id': '1', 'name': 'Morning Workout', 'duration': 30},
          {'id': '2', 'name': 'Evening Run', 'duration': 45}
        ]
      });
      await userService.saveUserData('nutrition_logs', {
        'logs': [
          {'date': '2024-01-01', 'calories': 2000},
          {'date': '2024-01-02', 'calories': 1800}
        ]
      });
      await userService.saveUserData('user_preferences',
          {'theme': 'dark', 'units': 'metric', 'notifications': true});

      // Session 2: Clear memory and verify persistence
      userService.clearMemoryCache();
      final user2 = await userService.getCurrentUser();

      expect(user2.id, equals(originalId), reason: 'User ID should persist');
      expect(user2.name, equals('Multi Session User'),
          reason: 'User name should persist');

      // Verify all data persisted
      final workoutData = await userService.loadUserData('workout_sessions');
      final nutritionData = await userService.loadUserData('nutrition_logs');
      final preferencesData =
          await userService.loadUserData('user_preferences');

      expect(workoutData?['sessions'], hasLength(2),
          reason: 'Workout sessions should persist');
      expect(nutritionData?['logs'], hasLength(2),
          reason: 'Nutrition logs should persist');
      expect(preferencesData?['theme'], equals('dark'),
          reason: 'User preferences should persist');

      // Session 3: Modify existing data
      await userService.saveUserData('workout_sessions', {
        'sessions': [
          {'id': '1', 'name': 'Morning Workout', 'duration': 30},
          {'id': '2', 'name': 'Evening Run', 'duration': 45},
          {'id': '3', 'name': 'Strength Training', 'duration': 60}
        ]
      });

      // Session 4: Verify modifications persisted
      userService.clearMemoryCache();
      final updatedWorkoutData =
          await userService.loadUserData('workout_sessions');
      expect(updatedWorkoutData?['sessions'], hasLength(3),
          reason: 'Updated workout sessions should persist');
      expect(updatedWorkoutData?['sessions'][2]['name'],
          equals('Strength Training'),
          reason: 'New workout session should persist');
    });

    test('Error handling and recovery in user journey', () async {
      // Test graceful error handling throughout user journey

      SharedPreferences.setMockInitialValues({});
      userService.clearMemoryCache();

      // Test fallback user creation
      final fallbackUser = userService.createFallbackUser();
      expect(fallbackUser, isNotNull,
          reason: 'Fallback user should be created');
      expect(fallbackUser.id, startsWith('fallback_'),
          reason: 'Fallback user should have fallback ID');
      expect(fallbackUser.name, equals('Fitness User'),
          reason: 'Fallback user should have default name');

      // Test safe user creation
      final safeUser = await userService.getOrCreateUserSafely();
      expect(safeUser, isNotNull, reason: 'Safe user creation should work');
      expect(safeUser.id, isNotEmpty, reason: 'Safe user should have valid ID');

      // Test session validation
      final user = await userService.initialize();
      final isValid = await userService.validateSession();
      expect(isValid, isTrue,
          reason: 'Session should be valid after initialization');

      // Test session info retrieval
      final sessionInfo = await userService.getSessionInfo();
      expect(sessionInfo, isNotNull,
          reason: 'Session info should be available');
    });

    testWidgets('Performance consistency across app restarts',
        (WidgetTester tester) async {
      // Test that performance improvements are maintained across restarts

      final performanceTimes = <int>[];

      // Test multiple app startup cycles
      for (int cycle = 0; cycle < 3; cycle++) {
        // Clear memory to simulate fresh start
        AnonymousUserService.instance.clearMemoryCache();

        final stopwatch = Stopwatch()..start();
        await tester.pumpWidget(const FitnessApp());
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        stopwatch.stop();

        performanceTimes.add(stopwatch.elapsedMilliseconds);

        // Verify app is functional
        final hasScaffold = find.byType(Scaffold).evaluate().isNotEmpty;
        final hasMaterialApp = find.byType(MaterialApp).evaluate().isNotEmpty;
        expect(hasScaffold || hasMaterialApp, isTrue,
            reason: 'App should be functional after startup');
      }

      // Verify consistent performance across all cycles
      for (final time in performanceTimes) {
        expect(time, lessThan(5000),
            reason: 'Each app startup should be fast (< 5 seconds)');
      }

      // Verify performance doesn't degrade significantly
      final avgTime =
          performanceTimes.reduce((a, b) => a + b) / performanceTimes.length;
      expect(avgTime, lessThan(3000),
          reason: 'Average startup time should be under 3 seconds');
    });

    test('Anonymous user service integration with app lifecycle', () async {
      // Test that anonymous user service integrates properly with app lifecycle
      SharedPreferences.setMockInitialValues({});
      userService.clearMemoryCache();

      // Test service initialization
      final user = await userService.initialize();
      expect(user, isNotNull, reason: 'Service should initialize successfully');
      expect(user.id, isNotEmpty, reason: 'User should have valid ID');
      expect(user.name, isNotEmpty, reason: 'User should have valid name');
      expect(user.createdAt, isNotNull,
          reason: 'User should have creation timestamp');
      expect(user.preferences, isNotNull,
          reason: 'User should have preferences');
      expect(user.fitnessProfile, isNotNull,
          reason: 'User should have fitness profile');

      // Test service methods work correctly
      final sessionValid = await userService.validateSession();
      expect(sessionValid, isTrue, reason: 'Session should be valid');

      final sessionInfo = await userService.getSessionInfo();
      expect(sessionInfo, isNotNull,
          reason: 'Session info should be available');

      final userId = await userService.getUserId();
      expect(userId, equals(user.id), reason: 'User ID should match');
    });

    test('Data consistency maintained across complex operations', () async {
      // **Requirement 3.4**: Test data consistency across app sessions
      SharedPreferences.setMockInitialValues({});
      userService.clearMemoryCache();

      final user = await userService.initialize();
      final originalId = user.id;

      // Perform complex sequence of operations
      await userService.updateName('Complex Operations User');

      // Save multiple data types
      final workoutData = {
        'sessions': [
          {'id': '1', 'type': 'cardio', 'duration': 30},
          {'id': '2', 'type': 'strength', 'duration': 45}
        ],
        'preferences': {'difficulty': 'intermediate'}
      };

      final nutritionData = {
        'logs': [
          {
            'date': '2024-01-01',
            'meals': ['breakfast', 'lunch', 'dinner']
          },
          {
            'date': '2024-01-02',
            'meals': ['breakfast', 'snack', 'dinner']
          }
        ],
        'goals': {'calories': 2000, 'protein': 150}
      };

      await userService.saveUserData('workouts', workoutData);
      await userService.saveUserData('nutrition', nutritionData);
      await userService
          .saveUserData('settings', {'theme': 'dark', 'units': 'metric'});

      // Validate session after operations
      final isValid = await userService.validateSession();
      expect(isValid, isTrue,
          reason: 'Session should remain valid after operations');

      // Check data consistency
      final currentUser = await userService.getCurrentUser();
      expect(currentUser.id, equals(originalId),
          reason: 'User ID should remain consistent');
      expect(currentUser.name, equals('Complex Operations User'),
          reason: 'User name should be updated');

      // Verify all data is accessible
      final loadedWorkouts = await userService.loadUserData('workouts');
      final loadedNutrition = await userService.loadUserData('nutrition');
      final loadedSettings = await userService.loadUserData('settings');

      expect(loadedWorkouts?['sessions'], hasLength(2),
          reason: 'Workout sessions should be saved');
      expect(loadedNutrition?['logs'], hasLength(2),
          reason: 'Nutrition logs should be saved');
      expect(loadedSettings?['theme'], equals('dark'),
          reason: 'Settings should be saved');

      // Test data persistence after memory clear
      userService.clearMemoryCache();

      final persistedWorkouts = await userService.loadUserData('workouts');
      final persistedNutrition = await userService.loadUserData('nutrition');
      final persistedSettings = await userService.loadUserData('settings');

      expect(persistedWorkouts?['sessions'][0]['type'], equals('cardio'),
          reason: 'Workout data should persist after memory clear');
      expect(persistedNutrition?['goals']['calories'], equals(2000),
          reason: 'Nutrition data should persist after memory clear');
      expect(persistedSettings?['units'], equals('metric'),
          reason: 'Settings should persist after memory clear');
    });
  });
}
