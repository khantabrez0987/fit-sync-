import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_app/services/async_storage_service.dart';
import 'package:fitness_app/services/anonymous_user_service.dart';
import 'package:fitness_app/providers/nutrition_provider.dart';
import 'package:fitness_app/providers/workout_provider.dart';
import 'package:fitness_app/providers/user_provider.dart';
import 'package:fitness_app/models/anonymous_user.dart';

void main() {
  group('Storage Service Integration Tests', () {
    late AsyncStorageService storageService;
    late AnonymousUserService userService;
    late NutritionProvider nutritionProvider;
    late WorkoutProvider workoutProvider;
    late UserProvider userProvider;

    setUp(() async {
      // Initialize with clean state
      SharedPreferences.setMockInitialValues({});

      storageService = AsyncStorageService.instance;
      userService = AnonymousUserService.instance;
      nutritionProvider = NutritionProvider();
      workoutProvider = WorkoutProvider();
      userProvider = UserProvider();

      // Clear any existing state
      userService.clearMemoryCache();
      await storageService.initialize();
    });

    tearDown(() async {
      // Cancel all pending operations first
      await storageService.cancelAllOperations();

      // Clear storage
      await storageService.clearAll();

      // Dispose services to clean up timers
      storageService.dispose();

      // Wait a bit for cleanup
      await Future.delayed(const Duration(milliseconds: 10));
    });

    testWidgets('Storage operations under normal conditions', (tester) async {
      // Test storage operations work correctly under normal conditions
      // Requirements: 1.3, 6.1, 6.2, 6.3, 6.4, 6.5

      // Initialize user service
      await userService.initialize();
      final user = await userService.getCurrentUser();
      expect(user, isNotNull);
      expect(user.id, isNotEmpty);

      // Test user data persistence
      final testData = {
        'test_key': 'test_value',
        'timestamp': DateTime.now().toIso8601String(),
      };

      final saveSuccess = await userService.saveUserData('test_data', testData);
      expect(saveSuccess, isTrue);

      final loadedData = await userService.loadUserData('test_data');
      expect(loadedData, isNotNull);
      expect(loadedData!['test_key'], equals('test_value'));

      // Test provider initialization with storage
      await nutritionProvider.initialize();
      expect(nutritionProvider.isInitialized, isTrue);
      expect(nutritionProvider.error, isNull);

      await workoutProvider.initialize();
      expect(workoutProvider.isInitialized, isTrue);
      expect(workoutProvider.error, isNull);

      await userProvider.initialize();
      expect(userProvider.isInitialized, isTrue);
      expect(userProvider.error, isNull);
    });

    testWidgets('Storage operations under storage unavailability',
        (tester) async {
      // Test storage operations when SharedPreferences is unavailable
      // Requirements: 6.3, 7.5

      // Simulate storage unavailability by disposing the service
      await storageService.clearAll();
      storageService.dispose();

      // Create new service instance that will fail to initialize SharedPreferences
      final newStorageService = AsyncStorageService.instance;

      // Service should still work with memory fallback
      await newStorageService.initialize();

      // Test that operations still work with fallback
      final testUser = AnonymousUser.create(name: 'Test User');
      final saveSuccess = await newStorageService.save<AnonymousUser>(
        'test_user',
        testUser,
        (user) => user.toJson(),
      );
      expect(saveSuccess, isTrue); // Should succeed with memory cache

      final loadedUser = await newStorageService.load<AnonymousUser>(
        'test_user',
        (json) => AnonymousUser.fromJson(json),
      );
      expect(loadedUser, isNotNull);
      expect(loadedUser!.name, equals('Test User'));
    });

    testWidgets('Storage operations under data corruption', (tester) async {
      // Test storage operations when data is corrupted
      // Requirements: 6.2, 6.4

      await storageService.initialize();

      // Manually corrupt data in SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('anonymous_user', 'invalid_json_data');

      // Service should handle corruption gracefully
      userService.clearMemoryCache();
      final user = await userService.getOrCreateUserSafely();
      expect(user, isNotNull);
      expect(user.id, isNotEmpty);

      // Should be able to save new data after corruption
      final saveSuccess = await userService.saveUserData('recovery_test', {
        'recovered': true,
        'timestamp': DateTime.now().toIso8601String(),
      });
      expect(saveSuccess, isTrue);
    });

    testWidgets('Storage operations under high load', (tester) async {
      // Test storage operations under concurrent load
      // Requirements: 1.3, 6.5

      await storageService.initialize();
      await userService.initialize();

      // Perform multiple concurrent operations
      final futures = <Future>[];

      for (int i = 0; i < 10; i++) {
        futures.add(userService.saveUserData('concurrent_$i', {
          'index': i,
          'timestamp': DateTime.now().toIso8601String(),
        }));
      }

      final results = await Future.wait(futures);

      // All operations should succeed
      for (final result in results) {
        expect(result, isTrue);
      }

      // Verify all data was saved correctly
      for (int i = 0; i < 10; i++) {
        final data = await userService.loadUserData('concurrent_$i');
        expect(data, isNotNull);
        expect(data!['index'], equals(i));
      }
    });

    testWidgets('Storage operations with provider data persistence',
        (tester) async {
      // Test that provider data persists correctly through storage service
      // Requirements: 6.1, 6.4

      await userService.initialize();
      await nutritionProvider.initialize();
      await workoutProvider.initialize();

      // Add nutrition data
      await nutritionProvider.addWaterToLog(500.0);
      await nutritionProvider.addManualCalorieEntry(
          300, 'breakfast', 'Test meal');

      // Add workout data
      await workoutProvider.startWorkoutSession('test_workout');
      if (workoutProvider.currentSession != null) {
        await workoutProvider.endWorkoutSession();
      }

      // Create new provider instances to test persistence
      final newNutritionProvider = NutritionProvider();
      final newWorkoutProvider = WorkoutProvider();

      await newNutritionProvider.initialize();
      await newWorkoutProvider.initialize();

      // Verify data persisted
      final todayLog = newNutritionProvider.getTodayLog();
      expect(todayLog, isNotNull);
      expect(todayLog!.waterIntake, equals(500.0));
      expect(todayLog.meals.length, equals(1));
      expect(todayLog.meals.first.calories, equals(300));

      expect(newWorkoutProvider.workoutSessions.length, equals(1));
      expect(newWorkoutProvider.workoutSessions.first.isCompleted, isTrue);
    });

    testWidgets('Storage operations with timeout handling', (tester) async {
      // Test storage operations handle timeouts gracefully
      // Requirements: 7.1, 7.2, 7.4, 7.5

      await storageService.initialize();

      // Test that operations complete within reasonable time
      final stopwatch = Stopwatch()..start();

      final testData = {
        'large_data': List.generate(1000, (i) => 'data_item_$i'),
        'timestamp': DateTime.now().toIso8601String(),
      };

      final saveSuccess = await storageService.save<Map<String, dynamic>>(
        'timeout_test',
        testData,
        (data) => data,
      );

      stopwatch.stop();

      expect(saveSuccess, isTrue);
      expect(stopwatch.elapsedMilliseconds,
          lessThan(5000)); // Should complete within 5 seconds

      // Test loading with timeout
      stopwatch.reset();
      stopwatch.start();

      final loadedData = await storageService.load<Map<String, dynamic>>(
        'timeout_test',
        (json) => json,
      );

      stopwatch.stop();

      expect(loadedData, isNotNull);
      expect(stopwatch.elapsedMilliseconds, lessThan(5000));
      expect(loadedData!['large_data'], hasLength(1000));
    });

    testWidgets('Storage operations with error recovery', (tester) async {
      // Test storage operations recover from various error conditions
      // Requirements: 4.1, 4.2, 4.3, 4.4, 4.5

      await storageService.initialize();
      await userService.initialize();

      // Test recovery from invalid data
      final invalidData = <String, dynamic>{
        'invalid_date': 'not_a_date',
        'invalid_number': 'not_a_number',
      };

      // Should handle invalid data gracefully
      final saveSuccess =
          await userService.saveUserData('invalid_test', invalidData);
      expect(saveSuccess, isTrue);

      final loadedData = await userService.loadUserData('invalid_test');
      expect(loadedData, isNotNull);

      // Test provider error handling
      await nutritionProvider.initialize();

      // Provider should handle storage errors gracefully
      expect(nutritionProvider.error, isNull);
      expect(nutritionProvider.isInitialized, isTrue);

      // Should be able to continue operations even after errors
      await nutritionProvider.addWaterToLog(250.0);
      final todayLog = nutritionProvider.getTodayLog();
      expect(todayLog, isNotNull);
      expect(todayLog!.waterIntake, equals(250.0));
    });

    testWidgets('Storage service performance monitoring', (tester) async {
      // Test that storage operations are monitored for performance
      // Requirements: 5.1, 5.2, 5.3, 5.4, 5.5

      await storageService.initialize();

      // Listen to operation stream
      final operations = <StorageOperation>[];
      final subscription = storageService.operationStream.listen((operation) {
        operations.add(operation);
      });

      // Perform various operations
      await storageService.save<Map<String, dynamic>>(
        'perf_test',
        {'test': 'data'},
        (data) => data,
      );

      await storageService.load<Map<String, dynamic>>(
        'perf_test',
        (json) => json,
      );

      // Wait for operations to be recorded
      await Future.delayed(const Duration(milliseconds: 100));

      // Verify operations were monitored
      expect(operations.length, greaterThanOrEqualTo(2));

      final saveOperation = operations.firstWhere(
        (op) => op.operationType == 'save' && op.key == 'perf_test',
      );
      expect(saveOperation.status, equals(OperationStatus.completed));
      expect(saveOperation.duration.inMilliseconds, greaterThan(0));

      final loadOperation = operations.firstWhere(
        (op) => op.operationType.contains('load') && op.key == 'perf_test',
      );
      expect(loadOperation.status, equals(OperationStatus.completed));
      expect(loadOperation.duration.inMilliseconds, greaterThan(0));

      await subscription.cancel();
    });
  });
}
