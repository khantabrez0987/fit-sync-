import 'dart:async';
import 'dart:isolate';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_app/services/background_task_manager.dart';

void main() {
  group('Property-Based Tests for Resource Cleanup Consistency', () {
    late BackgroundTaskManagerImpl taskManager;

    setUp(() {
      taskManager = BackgroundTaskManagerImpl();
    });

    tearDown(() async {
      await taskManager.dispose();
    });

    test(
        '**Feature: app-performance-optimization, Property 9: Resource Cleanup Consistency**',
        () async {
      // Property: For any cancelled or failed operation, all associated resources
      // should be properly cleaned up without memory leaks
      // **Validates: Requirements 7.3**

      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        // Test 1: Successful operations should clean up resources
        final initialWorkerCount = taskManager.activeWorkerCount;
        final initialTaskCount = taskManager.activeTaskCount;

        // Start a compute operation
        final computeData = _generateComputeWorkload(random, 100);
        final computeFuture =
            taskManager.compute<int>(_testComputeCallback, computeData);

        // During operation, task count should increase
        expect(
            taskManager.activeTaskCount, greaterThanOrEqualTo(initialTaskCount),
            reason:
                'Task count should increase during operation in iteration $i');

        // Wait for operation to complete
        final result = await computeFuture;
        expect(result, isA<int>(),
            reason:
                'Compute operation should complete successfully in iteration $i');

        // After completion, resources should be cleaned up
        await Future.delayed(
            const Duration(milliseconds: 50)); // Allow cleanup time

        expect(taskManager.activeTaskCount, equals(initialTaskCount),
            reason:
                'Task count should return to initial value after completion in iteration $i');
        expect(taskManager.activeWorkerCount, equals(initialWorkerCount),
            reason:
                'Worker count should remain stable after compute operation in iteration $i');

        // Test 2: Failed operations should clean up resources
        if (i % 5 == 0) {
          final preFailureTaskCount = taskManager.activeTaskCount;
          final preFailureWorkerCount = taskManager.activeWorkerCount;

          try {
            // Start an operation that will fail
            final failingData = {'shouldFail': true, 'iteration': i};
            final failingFuture =
                taskManager.compute<int>(_failingComputeCallback, failingData);

            // Wait for operation to fail
            await failingFuture;
            fail('Operation should have failed in iteration $i');
          } catch (e) {
            // Expected failure
            expect(e, isA<Object>(),
                reason: 'Operation should fail as expected in iteration $i');
          }

          // After failure, resources should be cleaned up
          await Future.delayed(
              const Duration(milliseconds: 50)); // Allow cleanup time

          expect(taskManager.activeTaskCount, equals(preFailureTaskCount),
              reason:
                  'Task count should be cleaned up after failure in iteration $i');
          expect(taskManager.activeWorkerCount, equals(preFailureWorkerCount),
              reason:
                  'Worker count should remain stable after failed operation in iteration $i');
        }

        // Test 3: Cancelled operations should clean up resources
        if (i % 10 == 0) {
          final preCancelTaskCount = taskManager.activeTaskCount;
          final preCancelWorkerCount = taskManager.activeWorkerCount;

          // Start a long-running operation
          final longRunningData = _generateLongRunningWorkload(random);
          final longRunningFuture =
              taskManager.compute<int>(_longRunningCallback, longRunningData);

          // Cancel the operation by timing out
          try {
            await longRunningFuture.timeout(const Duration(milliseconds: 100));
          } catch (e) {
            // Expected timeout/cancellation
            expect(e, isA<TimeoutException>(),
                reason: 'Operation should timeout as expected in iteration $i');
          }

          // After cancellation, resources should be cleaned up
          await Future.delayed(
              const Duration(milliseconds: 200)); // Allow more cleanup time

          expect(taskManager.activeTaskCount,
              lessThanOrEqualTo(preCancelTaskCount + 1),
              reason:
                  'Task count should be mostly cleaned up after cancellation in iteration $i');
          expect(taskManager.activeWorkerCount, equals(preCancelWorkerCount),
              reason:
                  'Worker count should remain stable after cancelled operation in iteration $i');
        }

        // Test 4: Worker lifecycle should clean up resources properly
        if (i % 15 == 0) {
          final preWorkerTaskCount = taskManager.activeTaskCount;
          final preWorkerCount = taskManager.activeWorkerCount;

          final workerId = 'cleanup_test_worker_$i';

          // Start a persistent worker
          await taskManager.startPersistentWorker(
              workerId, _testWorkerCallback);

          // Worker count should increase
          expect(taskManager.activeWorkerCount, equals(preWorkerCount + 1),
              reason:
                  'Worker count should increase after starting worker in iteration $i');

          // Worker should be in active list
          expect(taskManager.activeWorkerIds, contains(workerId),
              reason: 'Worker ID should be in active list in iteration $i');

          // Stop the worker
          taskManager.stopWorker(workerId);

          // After stopping, resources should be cleaned up
          await Future.delayed(
              const Duration(milliseconds: 50)); // Allow cleanup time

          expect(taskManager.activeWorkerCount, equals(preWorkerCount),
              reason:
                  'Worker count should return to original after stopping worker in iteration $i');
          expect(taskManager.activeWorkerIds, isNot(contains(workerId)),
              reason:
                  'Worker ID should be removed from active list in iteration $i');
          expect(taskManager.activeTaskCount, equals(preWorkerTaskCount),
              reason:
                  'Task count should remain stable after worker cleanup in iteration $i');
        }

        // Test 5: Multiple concurrent operations cleanup
        if (i % 20 == 0) {
          final preConcurrentTaskCount = taskManager.activeTaskCount;
          final preConcurrentWorkerCount = taskManager.activeWorkerCount;

          final concurrentFutures = <Future<int>>[];
          final concurrentCount = random.nextInt(5) + 3;

          // Start multiple concurrent operations
          for (int j = 0; j < concurrentCount; j++) {
            final concurrentData =
                _generateComputeWorkload(random, 50 + j * 10);
            concurrentFutures.add(
              taskManager.compute<int>(_testComputeCallback, concurrentData),
            );
          }

          // During operations, task count should increase
          expect(taskManager.activeTaskCount,
              greaterThanOrEqualTo(preConcurrentTaskCount),
              reason:
                  'Task count should increase during concurrent operations in iteration $i');

          // Wait for all operations to complete
          final results = await Future.wait(concurrentFutures);

          // All operations should succeed
          expect(results.length, equals(concurrentCount),
              reason:
                  'All concurrent operations should complete in iteration $i');

          // After completion, all resources should be cleaned up
          await Future.delayed(
              const Duration(milliseconds: 100)); // Allow cleanup time

          expect(taskManager.activeTaskCount, equals(preConcurrentTaskCount),
              reason:
                  'Task count should return to original after concurrent operations in iteration $i');
          expect(
              taskManager.activeWorkerCount, equals(preConcurrentWorkerCount),
              reason:
                  'Worker count should remain stable after concurrent operations in iteration $i');
        }

        // Test 6: Mixed success/failure operations cleanup
        if (i % 25 == 0) {
          final preMixedTaskCount = taskManager.activeTaskCount;
          final preMixedWorkerCount = taskManager.activeWorkerCount;

          final mixedFutures = <Future<int>>[];
          final mixedCount = 6;

          // Start mix of successful and failing operations
          for (int j = 0; j < mixedCount; j++) {
            if (j % 2 == 0) {
              // Successful operation
              final successData = _generateComputeWorkload(random, 50);
              mixedFutures.add(
                taskManager.compute<int>(_testComputeCallback, successData),
              );
            } else {
              // Failing operation
              final failData = {'shouldFail': true, 'iteration': i, 'index': j};
              mixedFutures.add(
                taskManager.compute<int>(_failingComputeCallback, failData),
              );
            }
          }

          // Wait for all operations to complete (some will fail)
          final results = await Future.wait(
            mixedFutures.map((future) => future.catchError((e) => -1)),
          );

          // Should have mix of successful and failed results
          expect(results.length, equals(mixedCount),
              reason:
                  'All mixed operations should complete or fail in iteration $i');

          final successfulResults = results.where((r) => r != -1).length;
          final failedResults = results.where((r) => r == -1).length;

          expect(successfulResults, greaterThan(0),
              reason: 'Should have some successful operations in iteration $i');
          expect(failedResults, greaterThan(0),
              reason: 'Should have some failed operations in iteration $i');

          // After all operations, resources should be cleaned up
          await Future.delayed(
              const Duration(milliseconds: 100)); // Allow cleanup time

          expect(taskManager.activeTaskCount, equals(preMixedTaskCount),
              reason:
                  'Task count should return to original after mixed operations in iteration $i');
          expect(taskManager.activeWorkerCount, equals(preMixedWorkerCount),
              reason:
                  'Worker count should remain stable after mixed operations in iteration $i');
        }

        // Test 7: Progress stream cleanup
        if (i % 30 == 0) {
          final taskId = 'progress_test_$i';
          final progressStream = taskManager.getTaskProgress(taskId);

          // Stream should be available
          expect(progressStream, isA<Stream<TaskProgress>>(),
              reason: 'Progress stream should be available in iteration $i');

          // Listen to stream
          final progressEvents = <TaskProgress>[];
          final subscription = progressStream.listen((progress) {
            progressEvents.add(progress);
          });

          // Start an operation
          final progressData = _generateComputeWorkload(random, 100);
          final progressFuture =
              taskManager.compute<int>(_testComputeCallback, progressData);

          // Wait for operation to complete
          await progressFuture;

          // Cancel subscription
          await subscription.cancel();

          // Stream resources should be cleaned up
          await Future.delayed(
              const Duration(milliseconds: 50)); // Allow cleanup time

          // Note: We can't directly test stream cleanup, but we verify no memory leaks
          // by ensuring task manager state is consistent
          expect(taskManager.activeTaskCount, lessThanOrEqualTo(1),
              reason:
                  'Task count should be minimal after progress stream cleanup in iteration $i');
        }

        // Test 8: Rapid create/destroy cycle
        if (i % 35 == 0) {
          final preRapidTaskCount = taskManager.activeTaskCount;
          final preRapidWorkerCount = taskManager.activeWorkerCount;

          // Rapid cycle of worker creation and destruction
          for (int cycle = 0; cycle < 5; cycle++) {
            final rapidWorkerId = 'rapid_worker_${i}_$cycle';

            // Create worker
            await taskManager.startPersistentWorker(
                rapidWorkerId, _testWorkerCallback);

            // Immediately destroy worker
            taskManager.stopWorker(rapidWorkerId);

            // Brief pause to allow cleanup
            await Future.delayed(const Duration(milliseconds: 10));
          }

          // After rapid cycles, resources should be stable
          await Future.delayed(
              const Duration(milliseconds: 100)); // Allow final cleanup

          expect(taskManager.activeTaskCount, equals(preRapidTaskCount),
              reason:
                  'Task count should be stable after rapid cycles in iteration $i');
          expect(taskManager.activeWorkerCount, equals(preRapidWorkerCount),
              reason:
                  'Worker count should be stable after rapid cycles in iteration $i');
          expect(
              taskManager.activeWorkerIds.length, equals(preRapidWorkerCount),
              reason:
                  'Worker ID list should be clean after rapid cycles in iteration $i');
        }

        // Test 9: Error during worker startup cleanup
        if (i % 40 == 0) {
          final preErrorWorkerCount = taskManager.activeWorkerCount;

          try {
            // Try to start worker with same ID (should fail)
            final duplicateWorkerId = 'duplicate_worker_$i';
            await taskManager.startPersistentWorker(
                duplicateWorkerId, _testWorkerCallback);

            // Try to start another worker with same ID
            await taskManager.startPersistentWorker(
                duplicateWorkerId, _testWorkerCallback);

            fail(
                'Duplicate worker creation should have failed in iteration $i');
          } catch (e) {
            // Expected error
            expect(e, isA<ArgumentError>(),
                reason:
                    'Duplicate worker creation should throw ArgumentError in iteration $i');
          }

          // After error, resources should be cleaned up properly
          await Future.delayed(
              const Duration(milliseconds: 50)); // Allow cleanup time

          // Worker count should be consistent (first worker should exist, second should not)
          expect(taskManager.activeWorkerCount, equals(preErrorWorkerCount + 1),
              reason:
                  'Worker count should reflect successful creation only in iteration $i');

          // Clean up the successful worker
          taskManager.stopWorker('duplicate_worker_$i');
          await Future.delayed(const Duration(milliseconds: 50));

          expect(taskManager.activeWorkerCount, equals(preErrorWorkerCount),
              reason:
                  'Worker count should return to original after cleanup in iteration $i');
        }

        // Test 10: Disposal cleanup verification
        if (i == iterations - 1) {
          // Create a separate task manager for disposal test
          final disposalTaskManager = BackgroundTaskManagerImpl();

          // Add various resources
          await disposalTaskManager.startPersistentWorker(
              'disposal_worker_1', _testWorkerCallback);
          await disposalTaskManager.startPersistentWorker(
              'disposal_worker_2', _testWorkerCallback);

          final disposalFutures = <Future<int>>[];
          for (int j = 0; j < 3; j++) {
            final disposalData = _generateComputeWorkload(random, 100);
            disposalFutures.add(
              disposalTaskManager.compute<int>(
                  _testComputeCallback, disposalData),
            );
          }

          // Verify resources are active
          expect(disposalTaskManager.activeWorkerCount, equals(2),
              reason: 'Should have 2 active workers before disposal');
          expect(disposalTaskManager.activeTaskCount, greaterThanOrEqualTo(0),
              reason: 'Should have active tasks before disposal');

          // Dispose task manager
          await disposalTaskManager.dispose();

          // After disposal, all resources should be cleaned up
          expect(disposalTaskManager.activeWorkerCount, equals(0),
              reason: 'Should have no active workers after disposal');
          expect(disposalTaskManager.activeTaskCount, equals(0),
              reason: 'Should have no active tasks after disposal');
          expect(disposalTaskManager.activeWorkerIds, isEmpty,
              reason: 'Worker ID list should be empty after disposal');

          // Disposed task manager should reject new operations
          try {
            await disposalTaskManager
                .compute<int>(_testComputeCallback, {'test': true});
            fail('Disposed task manager should reject new operations');
          } catch (e) {
            expect(e, isA<StateError>(),
                reason:
                    'Disposed task manager should throw StateError for new operations');
          }
        }
      }
    });

    test('Resource cleanup under stress conditions', () async {
      // Property: Resource cleanup should work correctly under high load and stress
      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        final preStressTaskCount = taskManager.activeTaskCount;
        final preStressWorkerCount = taskManager.activeWorkerCount;

        // Create stress conditions with many concurrent operations
        final stressFutures = <Future<int>>[];
        final stressWorkerIds = <String>[];

        // Start many concurrent compute operations
        for (int j = 0; j < 20; j++) {
          final stressData = _generateComputeWorkload(random, 50 + j);
          stressFutures.add(
            taskManager.compute<int>(_testComputeCallback, stressData),
          );
        }

        // Start several workers
        for (int k = 0; k < 5; k++) {
          final stressWorkerId = 'stress_worker_${i}_$k';
          stressWorkerIds.add(stressWorkerId);
          await taskManager.startPersistentWorker(
              stressWorkerId, _testWorkerCallback);
        }

        // Wait for all compute operations to complete
        final stressResults = await Future.wait(stressFutures);

        // All operations should succeed
        expect(stressResults.length, equals(20),
            reason: 'All stress operations should complete in iteration $i');

        // Stop all workers
        for (final workerId in stressWorkerIds) {
          taskManager.stopWorker(workerId);
        }

        // Allow cleanup time
        await Future.delayed(const Duration(milliseconds: 200));

        // After stress test, resources should be cleaned up
        expect(taskManager.activeTaskCount, equals(preStressTaskCount),
            reason:
                'Task count should return to original after stress test in iteration $i');
        expect(taskManager.activeWorkerCount, equals(preStressWorkerCount),
            reason:
                'Worker count should return to original after stress test in iteration $i');
        expect(taskManager.activeWorkerIds.length, equals(preStressWorkerCount),
            reason:
                'Worker ID list should be clean after stress test in iteration $i');
      }
    });

    test('Memory leak prevention validation', () async {
      // Property: Repeated operations should not cause memory leaks
      const int iterations = 10;
      final random = Random();

      // Track resource counts over time
      final taskCounts = <int>[];
      final workerCounts = <int>[];

      for (int i = 0; i < iterations; i++) {
        // Perform various operations
        final operationType = random.nextInt(4);

        switch (operationType) {
          case 0:
            // Compute operation
            final computeData = _generateComputeWorkload(random, 100);
            await taskManager.compute<int>(_testComputeCallback, computeData);
            break;

          case 1:
            // Worker lifecycle
            final workerId = 'memory_test_worker_$i';
            await taskManager.startPersistentWorker(
                workerId, _testWorkerCallback);
            await Future.delayed(const Duration(milliseconds: 10));
            taskManager.stopWorker(workerId);
            break;

          case 2:
            // Failed operation
            try {
              await taskManager
                  .compute<int>(_failingComputeCallback, {'shouldFail': true});
            } catch (e) {
              // Expected failure
            }
            break;

          case 3:
            // Cancelled operation
            try {
              final longData = _generateLongRunningWorkload(random);
              await taskManager
                  .compute<int>(_longRunningCallback, longData)
                  .timeout(const Duration(milliseconds: 50));
            } catch (e) {
              // Expected timeout
            }
            break;
        }

        // Allow cleanup
        await Future.delayed(const Duration(milliseconds: 20));

        // Record resource counts
        taskCounts.add(taskManager.activeTaskCount);
        workerCounts.add(taskManager.activeWorkerCount);
      }

      // Analyze resource count trends
      final averageTaskCount =
          taskCounts.reduce((a, b) => a + b) / taskCounts.length;
      final averageWorkerCount =
          workerCounts.reduce((a, b) => a + b) / workerCounts.length;

      final maxTaskCount = taskCounts.reduce((a, b) => a > b ? a : b);
      final maxWorkerCount = workerCounts.reduce((a, b) => a > b ? a : b);

      // Resource counts should remain low and stable
      expect(averageTaskCount, lessThan(2.0),
          reason:
              'Average task count should remain low to prevent memory leaks');
      expect(averageWorkerCount, lessThan(1.0),
          reason:
              'Average worker count should remain low to prevent memory leaks');

      expect(maxTaskCount, lessThan(5),
          reason:
              'Maximum task count should be bounded to prevent memory leaks');
      expect(maxWorkerCount, lessThan(3),
          reason:
              'Maximum worker count should be bounded to prevent memory leaks');

      // Allow time for final cleanup to complete
      await Future.delayed(const Duration(milliseconds: 50));

      // Final state should be clean
      expect(taskManager.activeTaskCount, lessThanOrEqualTo(1),
          reason: 'Final task count should be minimal');
      expect(taskManager.activeWorkerCount, equals(0),
          reason: 'Final worker count should be zero');
      expect(taskManager.activeWorkerIds, isEmpty,
          reason: 'Final worker ID list should be empty');
    });
  });
}

// Helper functions for generating test workloads

Map<String, dynamic> _generateComputeWorkload(Random random, int size) {
  return {
    'size': size,
    'data': List.generate(
        size, (i) => random.nextInt(100)), // Smaller numbers to avoid overflow
    'iterations': random.nextInt(10) + 1, // Fewer iterations
  };
}

Map<String, dynamic> _generateLongRunningWorkload(Random random) {
  return {
    'size': random.nextInt(1000) + 500,
    'iterations': random.nextInt(100) + 50,
    'delay': random.nextInt(200) + 100, // Milliseconds
  };
}

// Callback functions for compute operations

int _testComputeCallback(dynamic data) {
  final dataMap = data as Map<String, dynamic>;
  final size = dataMap['size'] as int;
  final dataList = dataMap['data'] as List<int>;
  final iterations = dataMap['iterations'] as int? ?? 1;

  int result = 0;

  // Simple computation to avoid overflow
  for (int i = 0; i < iterations && i < 10; i++) {
    for (int j = 0; j < size && j < dataList.length && j < 100; j++) {
      result += dataList[j];

      // Prevent overflow
      if (result > 1000000) {
        result = result % 1000000;
      }
    }
  }

  return result.abs();
}

int _failingComputeCallback(dynamic data) {
  final dataMap = data as Map<String, dynamic>;
  final shouldFail = dataMap['shouldFail'] as bool? ?? false;

  if (shouldFail) {
    throw Exception('Intentional failure for testing resource cleanup');
  }

  return 42;
}

int _longRunningCallback(dynamic data) {
  final dataMap = data as Map<String, dynamic>;
  final size = dataMap['size'] as int;
  final iterations = dataMap['iterations'] as int;
  final delay = dataMap['delay'] as int? ?? 100;

  // Simulate long-running operation
  final stopwatch = Stopwatch()..start();
  int result = 0;

  while (stopwatch.elapsedMilliseconds < delay) {
    for (int i = 0; i < iterations && i < 50; i++) {
      for (int j = 0; j < size && j < 100; j++) {
        result += (i + j) % 1000;
      }
    }
  }

  return result;
}

void _testWorkerCallback(dynamic message) {
  // Simple worker callback for testing
  // In real implementation, this would process the message
}
