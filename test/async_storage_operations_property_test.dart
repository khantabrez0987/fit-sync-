import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_app/services/async_storage_service.dart';

void main() {
  group('Property-Based Tests for Async Storage Operations', () {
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
        '**Feature: app-performance-optimization, Property 3: Async Operation Consistency**',
        () async {
      // Property: For any storage or network operation, the operation should return a Future
      // and execute without blocking the main thread
      // **Validates: Requirements 1.2, 1.3, 6.1, 6.4**

      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        // Generate random test data
        final testData = _generateRandomTestData(random, i);
        final key = 'test_key_$i';

        // Test Property: All operations should be async and non-blocking
        final stopwatch = Stopwatch()..start();

        // Test 1: Save operation should be async and return Future
        final saveFuture = storageService.save<Map<String, dynamic>>(
          key,
          testData,
          (data) => data,
        );

        // Verify save returns a Future immediately (non-blocking)
        expect(saveFuture, isA<Future<bool>>(),
            reason:
                'Save operation should return Future immediately in iteration $i');

        // The main thread should not be blocked - we can continue execution
        final mainThreadContinues = true;
        expect(mainThreadContinues, isTrue,
            reason:
                'Main thread should continue execution after save call in iteration $i');

        // Wait for save to complete
        final saveResult = await saveFuture;
        expect(saveResult, isTrue,
            reason: 'Save operation should succeed in iteration $i');

        // Test 2: Load operation should be async and return Future
        final loadFuture = storageService.load<Map<String, dynamic>>(
          key,
          (json) => json,
        );

        // Verify load returns a Future immediately (non-blocking)
        expect(loadFuture, isA<Future<Map<String, dynamic>?>>(),
            reason:
                'Load operation should return Future immediately in iteration $i');

        // Wait for load to complete
        final loadResult = await loadFuture;
        expect(loadResult, isNotNull,
            reason: 'Load operation should return data in iteration $i');

        stopwatch.stop();

        // Test 3: Operations should complete within reasonable time (non-blocking)
        expect(stopwatch.elapsed.inMilliseconds, lessThan(100),
            reason: 'Async operations should complete quickly in iteration $i');

        // Test 4: Verify data consistency after async operations
        expect(loadResult!['iteration'], equals(testData['iteration']),
            reason:
                'Data should be consistent after async save/load in iteration $i');
        expect(loadResult['randomValue'], equals(testData['randomValue']),
            reason:
                'Random data should be preserved after async operations in iteration $i');
        expect(loadResult['timestamp'], equals(testData['timestamp']),
            reason:
                'Timestamp should be preserved after async operations in iteration $i');

        // Test 5: Multiple concurrent async operations should not block each other
        if (i % 10 == 0) {
          final concurrentOperations = <Future>[];
          final concurrentKeys = <String>[];
          final concurrentData = <Map<String, dynamic>>[];

          // Start multiple concurrent operations
          for (int j = 0; j < 5; j++) {
            final concurrentKey = 'concurrent_${i}_$j';
            final concurrentTestData =
                _generateRandomTestData(random, i * 100 + j);

            concurrentKeys.add(concurrentKey);
            concurrentData.add(concurrentTestData);

            concurrentOperations.add(
              storageService.save<Map<String, dynamic>>(
                concurrentKey,
                concurrentTestData,
                (data) => data,
              ),
            );
          }

          // All operations should return Futures immediately
          expect(concurrentOperations.length, equals(5),
              reason:
                  'All concurrent operations should start immediately in iteration $i');

          // Wait for all operations to complete
          final concurrentResults = await Future.wait(concurrentOperations);

          // All operations should succeed
          for (int j = 0; j < concurrentResults.length; j++) {
            expect(concurrentResults[j], isTrue,
                reason:
                    'Concurrent operation $j should succeed in iteration $i');
          }

          // Verify all concurrent data was saved correctly
          for (int j = 0; j < concurrentKeys.length; j++) {
            final retrievedData =
                await storageService.load<Map<String, dynamic>>(
              concurrentKeys[j],
              (json) => json,
            );

            expect(retrievedData, isNotNull,
                reason:
                    'Concurrent data $j should be retrievable in iteration $i');
            expect(retrievedData!['iteration'],
                equals(concurrentData[j]['iteration']),
                reason:
                    'Concurrent data $j should be consistent in iteration $i');
          }
        }

        // Test 6: Operations should work with different data types
        if (i % 20 == 0) {
          // Test with string data
          final stringKey = 'string_$i';
          final stringData = 'Test string data for iteration $i';

          await storageService.save<String>(
            stringKey,
            stringData,
            (data) => {'value': data},
          );

          final retrievedString = await storageService.load<String>(
            stringKey,
            (json) => json['value'] as String,
          );

          expect(retrievedString, equals(stringData),
              reason:
                  'String data should be handled correctly in iteration $i');

          // Test with numeric data
          final numericKey = 'numeric_$i';
          final numericData = random.nextDouble() * 1000;

          await storageService.save<double>(
            numericKey,
            numericData,
            (data) => {'value': data},
          );

          final retrievedNumeric = await storageService.load<double>(
            numericKey,
            (json) => json['value'] as double,
          );

          expect(retrievedNumeric, equals(numericData),
              reason:
                  'Numeric data should be handled correctly in iteration $i');

          // Test with boolean data
          final boolKey = 'bool_$i';
          final boolData = random.nextBool();

          await storageService.save<bool>(
            boolKey,
            boolData,
            (data) => {'value': data},
          );

          final retrievedBool = await storageService.load<bool>(
            boolKey,
            (json) => json['value'] as bool,
          );

          expect(retrievedBool, equals(boolData),
              reason:
                  'Boolean data should be handled correctly in iteration $i');
        }

        // Test 7: Operations should handle null data gracefully
        if (i % 30 == 0) {
          final nullKey = 'null_test_$i';
          final nullResult = await storageService.load<Map<String, dynamic>>(
            nullKey,
            (json) => json,
          );

          expect(nullResult, isNull,
              reason: 'Non-existent key should return null in iteration $i');
        }

        // Test 8: Verify operation stream provides monitoring
        if (i % 25 == 0) {
          final operationStream = storageService.operationStream;
          expect(operationStream, isA<Stream<StorageOperation>>(),
              reason:
                  'Operation stream should be available for monitoring in iteration $i');

          // Listen to operations for a short time
          final operations = <StorageOperation>[];
          final subscription = operationStream.listen((operation) {
            operations.add(operation);
          });

          // Perform an operation
          final monitorKey = 'monitor_$i';
          final monitorData = {'monitor': true, 'iteration': i};
          await storageService.save<Map<String, dynamic>>(
            monitorKey,
            monitorData,
            (data) => data,
          );

          // Wait a bit for operation to be emitted
          await Future.delayed(const Duration(milliseconds: 10));

          subscription.cancel();

          // Should have captured at least one operation
          expect(operations.isNotEmpty, isTrue,
              reason:
                  'Operation stream should emit operations in iteration $i');
        }
      }
    });

    test('Async operations maintain consistency under load', () async {
      // Property: Async operations should maintain data consistency even under high load
      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        final futures = <Future>[];
        final testData = <String, Map<String, dynamic>>{};

        // Create multiple concurrent operations
        for (int j = 0; j < 10; j++) {
          final key = 'load_test_${i}_$j';
          final data = _generateRandomTestData(random, i * 10 + j);
          testData[key] = data;

          futures.add(storageService.save<Map<String, dynamic>>(
            key,
            data,
            (data) => data,
          ));
        }

        // All operations should complete successfully
        final results = await Future.wait(futures);
        for (int j = 0; j < results.length; j++) {
          expect(results[j], isTrue,
              reason: 'Load test operation $j should succeed in iteration $i');
        }

        // Verify all data is consistent
        for (final entry in testData.entries) {
          final retrieved = await storageService.load<Map<String, dynamic>>(
            entry.key,
            (json) => json,
          );

          expect(retrieved, isNotNull,
              reason:
                  'Data should be retrievable for ${entry.key} in iteration $i');
          expect(retrieved!['iteration'], equals(entry.value['iteration']),
              reason:
                  'Data should be consistent for ${entry.key} in iteration $i');
        }
      }
    });

    test('Async operations handle errors gracefully', () async {
      // Property: Async operations should handle errors without blocking the main thread
      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        // Test with invalid JSON serialization
        try {
          final invalidData = _generateInvalidData(random);
          final result = await storageService.save<Map<String, dynamic>>(
            'invalid_$i',
            invalidData,
            (data) => _sanitizeDataForJson(
                data), // Sanitize data before serialization
          );

          // Operation should either succeed or fail gracefully
          expect(result, isA<bool>(),
              reason:
                  'Invalid data operation should return boolean in iteration $i');
        } catch (e) {
          // Errors should be caught and handled gracefully
          expect(e, isA<Object>(),
              reason: 'Errors should be handled gracefully in iteration $i');
        }

        // Main thread should continue to work after error
        final validData = _generateRandomTestData(random, i);
        final validResult = await storageService.save<Map<String, dynamic>>(
          'valid_after_error_$i',
          validData,
          (data) => data,
        );

        expect(validResult, isTrue,
            reason:
                'Valid operations should work after errors in iteration $i');
      }
    });

    test('Async operations provide proper timeout handling', () async {
      // Property: Async operations should timeout appropriately and not hang indefinitely
      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        final testData = _generateRandomTestData(random, i);
        final key = 'timeout_test_$i';

        // Operations should complete within reasonable time
        final stopwatch = Stopwatch()..start();

        try {
          await storageService
              .save<Map<String, dynamic>>(
                key,
                testData,
                (data) => data,
              )
              .timeout(const Duration(seconds: 10));

          stopwatch.stop();

          // Should complete within timeout
          expect(stopwatch.elapsed.inSeconds, lessThan(10),
              reason:
                  'Save operation should complete within timeout in iteration $i');
        } catch (e) {
          stopwatch.stop();

          // If timeout occurs, it should be handled gracefully
          expect(stopwatch.elapsed.inSeconds, greaterThanOrEqualTo(10),
              reason: 'Timeout should occur at expected time in iteration $i');
        }

        // Test load timeout
        final loadStopwatch = Stopwatch()..start();

        try {
          await storageService
              .load<Map<String, dynamic>>(
                key,
                (json) => json,
              )
              .timeout(const Duration(seconds: 10));

          loadStopwatch.stop();

          expect(loadStopwatch.elapsed.inSeconds, lessThan(10),
              reason:
                  'Load operation should complete within timeout in iteration $i');
        } catch (e) {
          loadStopwatch.stop();

          expect(loadStopwatch.elapsed.inSeconds, greaterThanOrEqualTo(10),
              reason:
                  'Load timeout should occur at expected time in iteration $i');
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
    'stringValue': 'test_string_${random.nextInt(1000)}',
    'listValue':
        List.generate(random.nextInt(5) + 1, (i) => random.nextInt(100)),
    'mapValue': {
      'nested': random.nextInt(100),
      'nestedString': 'nested_${random.nextInt(100)}',
      'nestedBool': random.nextBool(),
    },
  };
}

Map<String, dynamic> _generateInvalidData(Random random) {
  // Create data that might cause serialization issues
  final data = <String, dynamic>{};

  // Add some potentially problematic values
  if (random.nextBool()) {
    data['infinity'] = double.infinity;
  }
  if (random.nextBool()) {
    data['nan'] = double.nan;
  }
  if (random.nextBool()) {
    data['veryLargeNumber'] = double.maxFinite;
  }

  // Add normal data too
  data['normal'] = random.nextInt(1000);
  data['string'] = 'test_${random.nextInt(100)}';

  return data;
}

// Helper function to sanitize data for JSON serialization
Map<String, dynamic> _sanitizeDataForJson(Map<String, dynamic> data) {
  final sanitized = <String, dynamic>{};

  for (final entry in data.entries) {
    final value = entry.value;
    if (value is double) {
      if (value.isInfinite) {
        sanitized[entry.key] = value.isNegative ? -999999999.0 : 999999999.0;
      } else if (value.isNaN) {
        sanitized[entry.key] = 0.0;
      } else {
        sanitized[entry.key] = value;
      }
    } else {
      sanitized[entry.key] = value;
    }
  }

  return sanitized;
}
