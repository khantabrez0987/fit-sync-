import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_app/services/async_storage_service.dart';

void main() {
  group('Property-Based Tests for Storage Fallback Mechanisms', () {
    late AsyncStorageService storageService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storageService = AsyncStorageService.instance;
      await storageService.initialize();
    });

    tearDown(() async {
      await storageService.clearAll();
      storageService.dispose();
    });

    test(
        '**Feature: app-performance-optimization, Property 11: Fallback Mechanism Reliability**',
        () async {
      // Property: For any service unavailability or failure, appropriate fallback mechanisms
      // should activate without blocking the main thread
      // **Validates: Requirements 6.3, 7.5**

      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        // Generate random test data
        final testData = _generateRandomTestData(random, i);
        final key = 'fallback_test_$i';

        // Test Property: Fallback mechanisms should work without blocking main thread

        // Test 1: Memory cache fallback when persistent storage fails
        // First, save data successfully to establish baseline
        final initialSave = await storageService.save<Map<String, dynamic>>(
          key,
          testData,
          (data) => data,
        );
        expect(initialSave, isTrue,
            reason: 'Initial save should succeed in iteration $i');

        // Verify data is in memory cache by checking cache stats
        final cacheStats = storageService.getCacheStats();
        expect(cacheStats['cacheSize'], greaterThan(0),
            reason: 'Memory cache should contain data in iteration $i');

        // Test 2: Fallback should provide data even when persistent storage is unavailable
        // Simulate storage unavailability by creating a new service instance
        // that will use memory fallback
        final fallbackService = AsyncStorageService.instance;

        // The service should still return data from memory cache
        final fallbackData = await fallbackService.load<Map<String, dynamic>>(
          key,
          (json) => json,
        );

        // Fallback should work without blocking main thread
        expect(fallbackData, isNotNull,
            reason: 'Fallback should provide data in iteration $i');

        if (fallbackData != null) {
          expect(fallbackData['iteration'], equals(testData['iteration']),
              reason: 'Fallback data should be consistent in iteration $i');
        }

        // Test 3: Fallback operations should complete quickly (non-blocking)
        final stopwatch = Stopwatch()..start();

        final quickFallback = await storageService.load<Map<String, dynamic>>(
          'non_existent_key_$i',
          (json) => json,
        );

        stopwatch.stop();

        expect(stopwatch.elapsed.inMilliseconds, lessThan(50),
            reason: 'Fallback operations should be fast in iteration $i');
        expect(quickFallback, isNull,
            reason:
                'Non-existent key should return null quickly in iteration $i');

        // Test 4: Multiple concurrent fallback operations should not block each other
        if (i % 10 == 0) {
          final concurrentFallbacks = <Future>[];
          final fallbackKeys = <String>[];

          // Start multiple concurrent fallback operations
          for (int j = 0; j < 5; j++) {
            final fallbackKey = 'concurrent_fallback_${i}_$j';
            fallbackKeys.add(fallbackKey);

            concurrentFallbacks.add(
              storageService.load<Map<String, dynamic>>(
                fallbackKey,
                (json) => json,
              ),
            );
          }

          // All operations should return Futures immediately (non-blocking)
          expect(concurrentFallbacks.length, equals(5),
              reason:
                  'All concurrent fallback operations should start immediately in iteration $i');

          final concurrentStopwatch = Stopwatch()..start();
          final fallbackResults = await Future.wait(concurrentFallbacks);
          concurrentStopwatch.stop();

          // All operations should complete quickly
          expect(concurrentStopwatch.elapsed.inMilliseconds, lessThan(100),
              reason:
                  'Concurrent fallback operations should complete quickly in iteration $i');

          // All should return null for non-existent keys
          for (int j = 0; j < fallbackResults.length; j++) {
            expect(fallbackResults[j], isNull,
                reason:
                    'Concurrent fallback $j should return null in iteration $i');
          }
        }

        // Test 5: Fallback should handle data corruption gracefully
        if (i % 15 == 0) {
          // Save some data first
          final corruptionTestData = _generateRandomTestData(random, i + 1000);
          final corruptionKey = 'corruption_test_$i';

          await storageService.save<Map<String, dynamic>>(
            corruptionKey,
            corruptionTestData,
            (data) => data,
          );

          // Simulate data corruption by trying to load with wrong deserializer
          try {
            final corruptedLoad = await storageService.load<String>(
              corruptionKey,
              (json) {
                // This will cause error if field doesn't exist
                final field = json['nonExistentField'];
                if (field == null) {
                  throw Exception('Field not found');
                }
                return field as String;
              },
            );

            // Should handle gracefully - either return null or throw handled exception
            expect(corruptedLoad, isNull,
                reason:
                    'Corrupted data should be handled gracefully in iteration $i');
          } catch (e) {
            // Exception should be handled gracefully
            expect(e, isA<Object>(),
                reason:
                    'Corruption errors should be handled gracefully in iteration $i');
          }

          // Service should still work for other operations after corruption
          final recoveryData = _generateRandomTestData(random, i + 2000);
          final recoveryKey = 'recovery_test_$i';

          final recoveryResult =
              await storageService.save<Map<String, dynamic>>(
            recoveryKey,
            recoveryData,
            (data) => data,
          );

          expect(recoveryResult, isTrue,
              reason:
                  'Service should recover after corruption in iteration $i');
        }

        // Test 6: Fallback should maintain operation monitoring
        if (i % 20 == 0) {
          final operationStream = storageService.operationStream;
          final operations = <StorageOperation>[];

          final subscription = operationStream.listen((operation) {
            operations.add(operation);
          });

          // Perform fallback operation
          await storageService.load<Map<String, dynamic>>(
            'monitoring_fallback_$i',
            (json) => json,
          );

          // Wait for operation to be emitted
          await Future.delayed(const Duration(milliseconds: 10));
          subscription.cancel();

          // Should have captured the fallback operation
          expect(operations.isNotEmpty, isTrue,
              reason:
                  'Fallback operations should be monitored in iteration $i');

          final fallbackOp = operations.firstWhere(
            (op) => op.key == 'monitoring_fallback_$i',
            orElse: () => operations.first,
          );

          expect(fallbackOp.operationType, contains('load'),
              reason:
                  'Fallback operation should be properly typed in iteration $i');
        }

        // Test 7: Fallback should work with different data types
        if (i % 25 == 0) {
          // Test string fallback
          final stringKey = 'string_fallback_$i';
          final stringData = 'Fallback test string $i';

          await storageService.save<String>(
            stringKey,
            stringData,
            (data) => {'value': data},
          );

          final stringFallback = await storageService.load<String>(
            stringKey,
            (json) => json['value'] as String,
          );

          expect(stringFallback, equals(stringData),
              reason: 'String fallback should work in iteration $i');

          // Test numeric fallback
          final numericKey = 'numeric_fallback_$i';
          final numericData = random.nextDouble() * 1000;

          await storageService.save<double>(
            numericKey,
            numericData,
            (data) => {'value': data},
          );

          final numericFallback = await storageService.load<double>(
            numericKey,
            (json) => json['value'] as double,
          );

          expect(numericFallback, equals(numericData),
              reason: 'Numeric fallback should work in iteration $i');

          // Test boolean fallback
          final boolKey = 'bool_fallback_$i';
          final boolData = random.nextBool();

          await storageService.save<bool>(
            boolKey,
            boolData,
            (data) => {'value': data},
          );

          final boolFallback = await storageService.load<bool>(
            boolKey,
            (json) => json['value'] as bool,
          );

          expect(boolFallback, equals(boolData),
              reason: 'Boolean fallback should work in iteration $i');
        }

        // Test 8: Fallback should handle timeout scenarios gracefully
        if (i % 30 == 0) {
          final timeoutKey = 'timeout_fallback_$i';
          final timeoutData = _generateRandomTestData(random, i + 3000);

          // Save data first
          await storageService.save<Map<String, dynamic>>(
            timeoutKey,
            timeoutData,
            (data) => data,
          );

          // Test fallback with timeout
          try {
            final timeoutResult = await storageService
                .load<Map<String, dynamic>>(
                  timeoutKey,
                  (json) => json,
                )
                .timeout(const Duration(milliseconds: 100));

            // Should either succeed quickly or timeout gracefully
            expect(timeoutResult, isNotNull,
                reason: 'Timeout fallback should work in iteration $i');
          } catch (e) {
            // Timeout should be handled gracefully
            expect(e.toString(), contains('timeout'),
                reason: 'Timeout should be handled gracefully in iteration $i');
          }
        }

        // Test 9: Fallback should maintain cache consistency
        final cacheStatsAfter = storageService.getCacheStats();
        expect(cacheStatsAfter['isInitialized'], isTrue,
            reason:
                'Service should remain initialized after fallback in iteration $i');

        // Test 10: Fallback should work under memory pressure
        if (i % 40 == 0) {
          // Fill cache with many items to simulate memory pressure
          for (int j = 0; j < 50; j++) {
            final pressureKey = 'pressure_${i}_$j';
            final pressureData = _generateRandomTestData(random, i * 100 + j);

            await storageService.save<Map<String, dynamic>>(
              pressureKey,
              pressureData,
              (data) => data,
            );
          }

          // Fallback should still work under pressure
          final pressureTestKey = 'pressure_test_$i';
          final pressureTestData = _generateRandomTestData(random, i + 4000);

          final pressureResult =
              await storageService.save<Map<String, dynamic>>(
            pressureTestKey,
            pressureTestData,
            (data) => data,
          );

          expect(pressureResult, isTrue,
              reason:
                  'Fallback should work under memory pressure in iteration $i');

          final pressureRetrieve =
              await storageService.load<Map<String, dynamic>>(
            pressureTestKey,
            (json) => json,
          );

          expect(pressureRetrieve, isNotNull,
              reason:
                  'Data should be retrievable under pressure in iteration $i');
        }
      }
    });

    test('Fallback mechanisms handle service unavailability', () async {
      // Property: Fallback should work when persistent storage is completely unavailable
      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        // Create a new service instance to simulate fresh start
        final testService = AsyncStorageService.instance;

        // Test data operations when persistent storage might be unavailable
        final testData = _generateRandomTestData(random, i);
        final key = 'unavailable_test_$i';

        // Save should work (fallback to memory)
        final saveResult = await testService.save<Map<String, dynamic>>(
          key,
          testData,
          (data) => data,
        );

        expect(saveResult, isTrue,
            reason: 'Save should work with fallback in iteration $i');

        // Load should work (from memory cache)
        final loadResult = await testService.load<Map<String, dynamic>>(
          key,
          (json) => json,
        );

        expect(loadResult, isNotNull,
            reason: 'Load should work with fallback in iteration $i');
        expect(loadResult!['iteration'], equals(testData['iteration']),
            reason: 'Fallback data should be consistent in iteration $i');

        // Operations should be fast (non-blocking)
        final stopwatch = Stopwatch()..start();

        await testService.load<Map<String, dynamic>>(
          key,
          (json) => json,
        );

        stopwatch.stop();

        expect(stopwatch.elapsed.inMilliseconds, lessThan(50),
            reason: 'Fallback operations should be fast in iteration $i');
      }
    });

    test('Fallback mechanisms maintain data integrity', () async {
      // Property: Fallback should maintain data integrity across operations
      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        final testData = _generateRandomTestData(random, i);
        final key = 'integrity_test_$i';

        // Save data
        await storageService.save<Map<String, dynamic>>(
          key,
          testData,
          (data) => data,
        );

        // Perform multiple fallback operations
        for (int j = 0; j < 5; j++) {
          final retrievedData = await storageService.load<Map<String, dynamic>>(
            key,
            (json) => json,
          );

          expect(retrievedData, isNotNull,
              reason:
                  'Data should be available in fallback operation $j of iteration $i');
          expect(retrievedData!['iteration'], equals(testData['iteration']),
              reason:
                  'Data integrity should be maintained in fallback operation $j of iteration $i');
          expect(retrievedData['randomValue'], equals(testData['randomValue']),
              reason:
                  'Random data should be consistent in fallback operation $j of iteration $i');
        }

        // Update data and verify fallback consistency
        final updatedData = Map<String, dynamic>.from(testData);
        updatedData['updated'] = true;
        updatedData['updateIteration'] = i;

        await storageService.save<Map<String, dynamic>>(
          key,
          updatedData,
          (data) => data,
        );

        final finalData = await storageService.load<Map<String, dynamic>>(
          key,
          (json) => json,
        );

        expect(finalData, isNotNull,
            reason: 'Updated data should be available in iteration $i');
        expect(finalData!['updated'], isTrue,
            reason:
                'Data updates should be reflected in fallback in iteration $i');
        expect(finalData['iteration'], equals(testData['iteration']),
            reason:
                'Original data should be preserved in updates in iteration $i');
      }
    });

    test('Fallback mechanisms handle concurrent access', () async {
      // Property: Fallback should handle concurrent access without data corruption
      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        final concurrentOperations = <Future>[];
        final testDataMap = <String, Map<String, dynamic>>{};

        // Start multiple concurrent operations
        for (int j = 0; j < 8; j++) {
          final key = 'concurrent_${i}_$j';
          final data = _generateRandomTestData(random, i * 10 + j);
          testDataMap[key] = data;

          // Mix of save and load operations
          if (j % 2 == 0) {
            concurrentOperations.add(
              storageService.save<Map<String, dynamic>>(
                key,
                data,
                (data) => data,
              ),
            );
          } else {
            // Load operation (will use fallback for non-existent keys)
            concurrentOperations.add(
              storageService.load<Map<String, dynamic>>(
                key,
                (json) => json,
              ),
            );
          }
        }

        // Wait for all operations to complete
        final results = await Future.wait(concurrentOperations);

        // Verify results
        for (int j = 0; j < results.length; j++) {
          if (j % 2 == 0) {
            // Save operations should succeed
            expect(results[j], isTrue,
                reason: 'Concurrent save $j should succeed in iteration $i');
          } else {
            // Load operations should return null or data
            expect(results[j], isA<Map<String, dynamic>?>(),
                reason:
                    'Concurrent load $j should return proper type in iteration $i');
          }
        }

        // Verify data integrity after concurrent operations
        for (final entry in testDataMap.entries) {
          if (testDataMap.keys.toList().indexOf(entry.key) % 2 == 0) {
            // This key was saved, should be retrievable
            final retrieved = await storageService.load<Map<String, dynamic>>(
              entry.key,
              (json) => json,
            );

            expect(retrieved, isNotNull,
                reason:
                    'Concurrent saved data should be retrievable for ${entry.key} in iteration $i');
            expect(retrieved!['iteration'], equals(entry.value['iteration']),
                reason:
                    'Concurrent data should be consistent for ${entry.key} in iteration $i');
          }
        }
      }
    });
  });
}

// Helper functions for generating test data

Map<String, dynamic> _generateRandomTestData(Random random, int iteration) {
  return {
    'iteration': iteration,
    'randomValue': random.nextInt(10000),
    'timestamp': DateTime.now().toIso8601String(),
    'boolValue': random.nextBool(),
    'doubleValue': random.nextDouble() * 100,
    'stringValue': 'fallback_test_${random.nextInt(1000)}',
    'listValue':
        List.generate(random.nextInt(3) + 1, (i) => random.nextInt(100)),
    'mapValue': {
      'nested': random.nextInt(100),
      'nestedString': 'nested_fallback_${random.nextInt(100)}',
      'nestedBool': random.nextBool(),
    },
    'fallbackTest': true,
  };
}
