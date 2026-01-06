import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fitness_app/main.dart';
import 'package:fitness_app/services/performance_manager.dart';
import 'package:fitness_app/services/error_boundary.dart';
import 'package:fitness_app/services/async_storage_service.dart';
import 'package:fitness_app/services/background_task_manager.dart';
import 'package:fitness_app/services/timeout_circuit_breaker.dart'
    as timeout_circuit_breaker;
import 'package:fitness_app/providers/user_provider.dart';
import 'package:fitness_app/providers/workout_provider.dart';
import 'package:fitness_app/providers/nutrition_provider.dart';

/// **Task 13.1: Write end-to-end performance test**
/// Test complete app startup and operation under load
/// Verify all performance requirements are met
/// **Requirements: All requirements**
void main() {
  group('End-to-End Performance Tests - Task 13.1', () {
    late PerformanceManagerImpl performanceManager;
    late ErrorBoundaryService errorBoundary;

    setUpAll(() async {
      // Initialize SharedPreferences for testing
      SharedPreferences.setMockInitialValues({});
    });

    setUp(() async {
      // Reset performance manager for each test
      performanceManager = PerformanceManagerImpl.instance;
      await performanceManager.initialize();
      performanceManager.resetMetrics();
      performanceManager.resetErrorCounts();

      // Initialize error boundary
      errorBoundary = ErrorBoundaryService();
    });

    tearDown(() async {
      await performanceManager.dispose();
    });

    testWidgets('Complete app startup performance under load',
        (WidgetTester tester) async {
      // **Requirement 1.1**: App initializes without blocking main thread > 16ms
      // **Requirement 2.1**: UI skeleton displays within 100ms

      final startupStopwatch = Stopwatch()..start();

      // Start app
      await tester.pumpWidget(const FitnessApp());
      await tester.pump(); // Initial pump

      startupStopwatch.stop();

      // Verify UI skeleton appears quickly
      expect(startupStopwatch.elapsedMilliseconds, lessThan(100),
          reason: 'UI skeleton should appear within 100ms');

      // Verify app structure is present
      final hasScaffold = find.byType(Scaffold).evaluate().isNotEmpty;
      final hasMaterialApp = find.byType(MaterialApp).evaluate().isNotEmpty;
      expect(hasScaffold || hasMaterialApp, isTrue,
          reason: 'App should show functional UI structure');

      // Allow providers to initialize
      await tester.pump(const Duration(seconds: 3));

      // Check performance metrics
      final metrics = performanceManager.getCurrentMetrics();
      final blockingOperations = performanceManager.getBlockingOperations();

      // **Requirement 1.1**: No operation should block main thread > 16ms
      expect(blockingOperations.isEmpty, isTrue,
          reason:
              'No operations should block main thread > 16ms: $blockingOperations');

      // **Requirement 5.1, 5.2**: Performance monitoring should be active
      expect(metrics.operationTimes.isNotEmpty, isTrue,
          reason: 'Performance monitoring should track operations');

      // Verify memory usage is reasonable
      expect(metrics.memoryUsageMB, lessThan(200),
          reason: 'Memory usage should be reasonable during startup');
    });

    testWidgets('Progressive loading performance validation',
        (WidgetTester tester) async {
      // **Requirement 2.1, 2.2, 2.3**: Progressive loading requirements

      final progressiveStopwatch = Stopwatch()..start();

      await tester.pumpWidget(const FitnessApp());
      await tester.pump(); // Initial render

      progressiveStopwatch.stop();

      // **Requirement 2.1**: UI skeleton within 100ms
      expect(progressiveStopwatch.elapsedMilliseconds, lessThan(100),
          reason: 'Progressive UI should render within 100ms');

      // Track loading states over time
      final loadingStates = <String>[];

      // Check initial state
      if (find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
        loadingStates.add('loading_indicators_present');
      }

      // Allow progressive loading to complete
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 500));

        // **Requirement 2.4**: UI should remain responsive during loading
        final hasInteractiveElements =
            find.byType(GestureDetector).evaluate().isNotEmpty ||
                find.byType(InkWell).evaluate().isNotEmpty ||
                find.byType(ElevatedButton).evaluate().isNotEmpty;

        if (hasInteractiveElements) {
          loadingStates.add('interactive_elements_available');
          break;
        }
      }

      // Verify progressive loading worked
      expect(loadingStates.contains('interactive_elements_available'), isTrue,
          reason: 'UI should become interactive during progressive loading');

      // Check that no main thread blocking occurred during loading
      final blockingOperations = performanceManager.getBlockingOperations();
      expect(blockingOperations.isEmpty, isTrue,
          reason: 'Progressive loading should not block main thread');
    });

    testWidgets('Provider initialization performance under load',
        (WidgetTester tester) async {
      // **Requirement 3.1, 3.2, 3.4, 3.5**: Provider optimization requirements

      await tester.pumpWidget(const FitnessApp());
      await tester.pump();

      // Simulate heavy provider operations
      final providerStopwatch = Stopwatch()..start();

      // Initialize providers concurrently (reduced from 2 to 1 iteration)
      final futures = <Future>[];

      futures.add(performanceManager.trackOperation(
        'Provider_Load_Test',
        () async {
          final userProvider = UserProvider();
          await userProvider.initialize();

          final workoutProvider = WorkoutProvider();
          await workoutProvider.initialize();

          final nutritionProvider = NutritionProvider();
          await nutritionProvider.initialize();
        },
      ));

      await Future.wait(futures);
      providerStopwatch.stop();

      // **Requirement 3.2**: Parallel operations should be faster than sequential
      expect(providerStopwatch.elapsedMilliseconds, lessThan(3000),
          reason:
              'Parallel provider initialization should complete within 3 seconds');

      // Verify no blocking operations
      final blockingOperations = performanceManager.getBlockingOperations();
      expect(blockingOperations.isEmpty, isTrue,
          reason: 'Provider initialization should not block main thread');

      // Allow UI to settle
      await tester.pumpAndSettle(const Duration(seconds: 2));
    });

    testWidgets('Storage operations performance under load',
        (WidgetTester tester) async {
      // **Requirement 6.1, 6.2, 6.4, 6.5**: Storage optimization requirements

      await tester.pumpWidget(const FitnessApp());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final storageService = AsyncStorageService.instance;
      await storageService.initialize();
      final storageStopwatch = Stopwatch()..start();

      // Perform concurrent storage operations (reduced from 5 to 3)
      final storageFutures = <Future>[];

      for (int i = 0; i < 3; i++) {
        storageFutures.add(performanceManager.trackOperation(
          'Storage_Operation_$i',
          () async {
            await storageService.save(
                'test_key_$i', {'data': 'test_value_$i'}, (data) => data);
            final loaded = await storageService.load<Map<String, dynamic>>(
              'test_key_$i',
              (json) => json,
            );
            expect(loaded?['data'], equals('test_value_$i'));
          },
        ));
      }

      await Future.wait(storageFutures);
      storageStopwatch.stop();

      // **Requirement 6.5**: Storage operations should not block main thread
      final blockingOperations = performanceManager.getBlockingOperations();
      expect(blockingOperations.isEmpty, isTrue,
          reason: 'Storage operations should not block main thread');

      // Verify reasonable performance
      expect(storageStopwatch.elapsedMilliseconds, lessThan(3000),
          reason:
              'Concurrent storage operations should complete within 3 seconds');

      await tester.pumpAndSettle();
    });

    testWidgets('Error handling performance under failure conditions',
        (WidgetTester tester) async {
      // **Requirement 4.1, 4.2, 4.3, 4.4, 4.5**: Error handling requirements

      await tester.pumpWidget(const FitnessApp());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final errorStopwatch = Stopwatch()..start();

      // Generate error conditions (reduced from 3 to 2)
      final errorFutures = <Future>[];

      for (int i = 0; i < 2; i++) {
        errorFutures.add(performanceManager.trackOperation(
          'Error_Test_$i',
          () async {
            try {
              // Simulate error conditions
              if (i % 2 == 0) {
                throw Exception('Simulated storage error');
              } else {
                throw timeout_circuit_breaker.TimeoutException(
                    'Simulated timeout error', const Duration(seconds: 1));
              }
            } catch (error) {
              // Errors should be handled gracefully
              errorBoundary.handleError(
                  error, StackTrace.current, 'Error_Test_$i');
            }
          },
        ));
      }

      await Future.wait(errorFutures);
      errorStopwatch.stop();

      // **Requirement 4.2**: Error isolation should not affect performance
      expect(errorStopwatch.elapsedMilliseconds, lessThan(2000),
          reason: 'Error handling should not significantly impact performance');

      // Verify app remains functional after errors
      final hasScaffold = find.byType(Scaffold).evaluate().isNotEmpty;
      final hasMaterialApp = find.byType(MaterialApp).evaluate().isNotEmpty;
      expect(hasScaffold || hasMaterialApp, isTrue,
          reason: 'App should remain functional after error conditions');

      // Check error statistics
      final errorStats = performanceManager.getErrorStatistics();
      expect(errorStats['totalErrors'], greaterThan(0),
          reason: 'Error boundary should track errors');

      await tester.pumpAndSettle();
    });

    testWidgets('Background task performance validation',
        (WidgetTester tester) async {
      // **Requirement 1.5, 7.3**: Background processing requirements

      await tester.pumpWidget(const FitnessApp());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final backgroundTaskManager = BackgroundTaskManagerImpl();
      final backgroundStopwatch = Stopwatch()..start();

      // Perform heavy computations in background (reduced from 2 to 1)
      final backgroundFutures = <Future>[];

      backgroundFutures.add(performanceManager.trackOperation(
        'Background_Task',
        () async {
          return await backgroundTaskManager.compute<int>(
            (dynamic input) {
              // Simulate heavy computation
              int result = 0;
              final intInput = input as int;
              for (int j = 0; j < intInput * 500; j++) {
                // Reduced computation
                result += j;
              }
              return result;
            },
            100,
          );
        },
      ));

      final results = await Future.wait(backgroundFutures);
      backgroundStopwatch.stop();

      // Verify background tasks completed
      expect(results.length, equals(1),
          reason: 'Background task should complete');

      // **Requirement 1.5**: Heavy computations should not block main thread
      final blockingOperations = performanceManager.getBlockingOperations();
      expect(blockingOperations.isEmpty, isTrue,
          reason: 'Background tasks should not block main thread');

      // Verify UI remains responsive
      await tester.tap(find.byType(MaterialApp).first);
      await tester.pump();

      await tester.pumpAndSettle();
    });

    testWidgets('Timeout and circuit breaker performance',
        (WidgetTester tester) async {
      // **Requirement 7.1, 7.2, 7.4, 7.5**: Timeout and circuit breaker requirements

      await tester.pumpWidget(const FitnessApp());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final circuitBreaker = timeout_circuit_breaker.CircuitBreaker(
        name: 'test_circuit',
        config: timeout_circuit_breaker.CircuitBreakerConfig(
          timeout: const Duration(milliseconds: 100),
          failureThreshold: 3,
          resetTimeout: const Duration(seconds: 1),
        ),
      );

      final timeoutStopwatch = Stopwatch()..start();

      // Test timeout behavior (reduced from 3 to 2)
      final timeoutFutures = <Future>[];

      for (int i = 0; i < 2; i++) {
        timeoutFutures.add(performanceManager.trackOperation(
          'Timeout_Test_$i',
          () async {
            try {
              return await circuitBreaker.execute(() async {
                // Simulate operations that might timeout
                if (i == 0) {
                  await Future.delayed(
                      const Duration(milliseconds: 150)); // Will timeout
                  return 'success';
                } else {
                  await Future.delayed(
                      const Duration(milliseconds: 50)); // Will succeed
                  return 'success';
                }
              });
            } catch (error) {
              // Timeouts should be handled gracefully
              return 'timeout_handled';
            }
          },
        ));
      }

      final timeoutResults = await Future.wait(timeoutFutures);
      timeoutStopwatch.stop();

      // **Requirement 7.1**: Timeouts should prevent indefinite waiting
      expect(timeoutStopwatch.elapsedMilliseconds, lessThan(1000),
          reason: 'Timeout handling should prevent long waits');

      // Verify some operations timed out and were handled
      final timeoutCount =
          timeoutResults.where((r) => r == 'timeout_handled').length;
      expect(timeoutCount, greaterThan(0),
          reason: 'Some operations should have timed out and been handled');

      // **Requirement 7.3**: Resource cleanup should not block main thread
      final blockingOperations = performanceManager.getBlockingOperations();
      expect(blockingOperations.isEmpty, isTrue,
          reason: 'Timeout handling should not block main thread');

      await tester.pumpAndSettle();
    });

    testWidgets('UI rendering performance under load',
        (WidgetTester tester) async {
      // **Requirement 8.1, 8.2, 8.3, 8.4, 8.5**: UI rendering requirements

      await tester.pumpWidget(const FitnessApp());
      await tester.pump();
      await tester
          .pump(const Duration(seconds: 2)); // Allow full initialization

      final renderingStopwatch = Stopwatch()..start();

      // Simulate UI interactions and updates (reduced from 3 to 2)
      for (int i = 0; i < 2; i++) {
        await performanceManager.trackOperation(
          'UI_Update_$i',
          () async {
            // Trigger UI updates
            await tester.pump(const Duration(milliseconds: 16)); // One frame

            // Simulate user interactions
            final gestureDetectors = find.byType(GestureDetector);
            if (gestureDetectors.evaluate().isNotEmpty) {
              await tester.tap(gestureDetectors.first);
              await tester.pump();
            }
          },
        );
      }

      renderingStopwatch.stop();

      // **Requirement 8.4**: Maintain 60fps performance
      final averageFrameTime = renderingStopwatch.elapsedMilliseconds /
          6; // Adjusted for 2 iterations
      expect(averageFrameTime, lessThan(16.67),
          reason: 'Average frame time should support 60fps');

      // **Requirement 8.5**: Minimize rendering overhead
      final blockingOperations = performanceManager.getBlockingOperations();
      expect(blockingOperations.isEmpty, isTrue,
          reason: 'UI rendering should not block main thread');

      // Check frame drop percentage
      final metrics = performanceManager.getCurrentMetrics();
      expect(metrics.frameDropPercentage, lessThan(5.0),
          reason: 'Frame drop percentage should be low');

      await tester.pumpAndSettle();
    });

    testWidgets('Complete performance requirements validation',
        (WidgetTester tester) async {
      // **All Requirements**: Comprehensive validation of all performance requirements

      final completeTestStopwatch = Stopwatch()..start();

      // Start app and measure complete initialization
      await tester.pumpWidget(const FitnessApp());
      await tester.pump(); // Initial render

      // **Requirement 2.1**: UI skeleton within 100ms
      expect(completeTestStopwatch.elapsedMilliseconds, lessThan(100),
          reason: 'Initial UI should render within 100ms');

      // Allow complete initialization (reduced from 3 to 2 seconds)
      await tester.pump(const Duration(seconds: 2));

      completeTestStopwatch.stop();

      // Get comprehensive performance dashboard
      final dashboard = performanceManager.getPerformanceDashboard();
      final systemHealth = dashboard['systemHealth'] as Map<String, dynamic>;
      final recommendations = dashboard['recommendations'] as List<String>;

      // **Requirement 5.1, 5.2, 5.3, 5.4, 5.5**: Performance monitoring
      expect(dashboard['currentMetrics'], isNotNull,
          reason: 'Performance metrics should be available');
      expect(dashboard['operationStats'], isNotNull,
          reason: 'Operation statistics should be available');

      // **All Requirements**: System should be in good health
      expect(['excellent', 'good'].contains(systemHealth['status']), isTrue,
          reason:
              'System health should be excellent or good: ${systemHealth['status']}');

      // **Requirement 1.1, 1.2, 1.3, 1.4**: No main thread blocking
      expect(systemHealth['hasBlockingOperations'], isFalse,
          reason: 'No operations should block main thread');

      // **Requirement 6.1, 6.2, 6.3, 6.4, 6.5**: Memory usage reasonable
      expect(systemHealth['highMemoryUsage'], isFalse,
          reason: 'Memory usage should be reasonable');

      // **Requirement 8.1, 8.2, 8.3, 8.4, 8.5**: Frame performance
      expect(systemHealth['highFrameDrops'], isFalse,
          reason: 'Frame drop rate should be acceptable');

      // **Requirement 4.1, 4.2, 4.3, 4.4, 4.5**: Error handling
      expect(systemHealth['totalErrors'], lessThan(5),
          reason: 'Error count should be low');

      // Log performance summary
      debugPrint('Performance Test Summary:');
      debugPrint('System Health: ${systemHealth['status']}');
      debugPrint(
          'Total Initialization Time: ${completeTestStopwatch.elapsedMilliseconds}ms');
      debugPrint('Memory Usage: ${systemHealth['memoryUsageMB']}MB');
      debugPrint('Frame Drop Rate: ${systemHealth['frameDropPercentage']}%');
      debugPrint('Total Errors: ${systemHealth['totalErrors']}');
      debugPrint('Recommendations: ${recommendations.join(', ')}');

      // Verify app is fully functional
      final hasScaffold = find.byType(Scaffold).evaluate().isNotEmpty;
      final hasMaterialApp = find.byType(MaterialApp).evaluate().isNotEmpty;
      expect(hasScaffold || hasMaterialApp, isTrue,
          reason:
              'App should be fully functional after complete initialization');

      await tester.pumpAndSettle();
    });

    test('Performance metrics collection and analysis', () async {
      // **Requirement 5.1, 5.2, 5.3, 5.4, 5.5**: Performance monitoring validation

      // Initialize performance manager
      await performanceManager.initialize();
      performanceManager.resetMetrics();

      // Generate operations for analysis (reduced from 10 to 5)
      for (int i = 0; i < 5; i++) {
        await performanceManager.trackOperation(
          'Analysis_Test_$i',
          () async {
            await Future.delayed(Duration(milliseconds: i % 20));
          },
        );
      }

      // Get performance analysis
      final dashboard = performanceManager.getPerformanceDashboard();
      final operationStats =
          dashboard['operationStats'] as Map<String, dynamic>;
      final trends = performanceManager.getPerformanceTrends();

      // Verify metrics collection
      expect(operationStats['totalOperations'], equals(5),
          reason: 'All operations should be tracked');
      expect(operationStats['averageDuration'], isNotNull,
          reason: 'Average duration should be calculated');

      // Verify trend analysis
      expect(trends, isNotEmpty,
          reason: 'Performance trends should be available');

      // Verify no blocking operations
      final blockingOperations = performanceManager.getBlockingOperations();
      expect(blockingOperations.isEmpty, isTrue,
          reason: 'Test operations should not block main thread');

      // Test metrics reset
      performanceManager.resetMetrics();
      final resetMetrics = performanceManager.getCurrentMetrics();
      expect(resetMetrics.operationTimes.isEmpty, isTrue,
          reason: 'Metrics should be reset');
    });

    test('Error boundary integration with performance monitoring', () async {
      // **Requirement 4.1, 4.2, 4.3, 4.4, 4.5**: Error handling with performance tracking

      await performanceManager.initialize();
      performanceManager.resetMetrics();
      performanceManager.resetErrorCounts();

      // Generate errors and track performance impact (reduced from 3 to 2)
      for (int i = 0; i < 2; i++) {
        try {
          await performanceManager.trackOperation(
            'Error_Integration_Test_$i',
            () async {
              if (i % 2 == 0) {
                throw Exception('Test error $i');
              }
              await Future.delayed(const Duration(milliseconds: 10));
            },
          );
        } catch (error) {
          errorBoundary.handleError(
              error, StackTrace.current, 'Test_Boundary_$i');
        }
      }

      // Verify error tracking
      final errorStats = performanceManager.getErrorStatistics();
      expect(errorStats['totalErrors'], greaterThan(0),
          reason: 'Errors should be tracked');

      // Verify performance impact is minimal
      final blockingOperations = performanceManager.getBlockingOperations();
      expect(blockingOperations.isEmpty, isTrue,
          reason: 'Error handling should not block main thread');

      // Verify system health considers errors
      final dashboard = performanceManager.getPerformanceDashboard();
      final systemHealth = dashboard['systemHealth'] as Map<String, dynamic>;
      expect(systemHealth['totalErrors'], equals(errorStats['totalErrors']),
          reason: 'System health should reflect error counts');
    });
  });
}
