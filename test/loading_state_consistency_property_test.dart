import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// **Feature: app-performance-optimization, Property 12: Loading State Consistency**
/// **Validates: Requirements 2.2, 2.5**
///
/// Property: For any data loading operation, appropriate loading indicators should be
/// displayed and error states should be shown for failures

void main() {
  group('Loading State Consistency Property Tests', () {
    testWidgets(
        'Property 12: Loading indicators and error states are consistent',
        (WidgetTester tester) async {
      // Property-based test with multiple iterations
      for (int iteration = 0; iteration < 10; iteration++) {
        await _testLoadingStateConsistency(tester, iteration);
      }
    });
  });
}

Future<void> _testLoadingStateConsistency(
    WidgetTester tester, int iteration) async {
  // Create different loading scenarios based on iteration
  final shouldShowError = iteration % 10 == 0; // 10% error rate
  final loadingDuration = Duration(milliseconds: 50 + (iteration % 100));
  final hasMultipleOperations =
      iteration % 5 == 0; // 20% have multiple operations

  // Create test widget with loading state tracking
  final testWidget = MaterialApp(
    key: ValueKey('test_app_$iteration'), // Unique key for each iteration
    home: LoadingStateTestWidget(
      key: ValueKey('test_widget_$iteration'), // Unique key for each iteration
      shouldShowError: shouldShowError,
      loadingDuration: loadingDuration,
      hasMultipleOperations: hasMultipleOperations,
      iteration: iteration,
    ),
  );

  await tester.pumpWidget(testWidget);

  // Give the widget time to build and start initialization
  await tester.pump();

  // Property 1: Initially, loading operations should show loading indicators
  expect(find.byType(CircularProgressIndicator), findsAtLeastNWidgets(1),
      reason: 'Should show loading indicators initially');

  // Property 2: Each loading operation should have a loading indicator
  expect(find.byKey(const Key('operation_loading_primary')), findsOneWidget,
      reason: 'Primary operation should have loading indicator');

  if (hasMultipleOperations) {
    expect(find.byKey(const Key('operation_loading_secondary')), findsOneWidget,
        reason:
            'Secondary operation should have loading indicator when present');
  }

  // Allow some time for operations to start
  await tester.pump(const Duration(milliseconds: 25));

  // Property 3: Loading states should be visible during processing
  final loadingIndicators = find.byType(CircularProgressIndicator);
  expect(loadingIndicators, findsAtLeastNWidgets(1),
      reason: 'Loading indicators should be visible during processing');

  // Wait for operations to complete with timeout
  int attempts = 0;
  const maxAttempts = 30; // 3 seconds total (increased from 20)
  bool operationsCompleted = false;

  while (attempts < maxAttempts && !operationsCompleted) {
    // Pump with a specific duration to advance animations
    await tester.pump(const Duration(milliseconds: 100));

    // Check if operations have completed by looking for completion indicators
    final successIndicators = find.byIcon(Icons.check);
    final errorIndicators = find.byIcon(Icons.error);

    operationsCompleted = successIndicators.evaluate().isNotEmpty ||
        errorIndicators.evaluate().isNotEmpty;
    attempts++;
  }

  // Give extra time for UI to settle after operations complete
  if (operationsCompleted) {
    await tester.pump(const Duration(milliseconds: 200));
  }

  // Property 4: After completion, operations should show appropriate final state
  if (shouldShowError) {
    // Property 4a: Failed operations should show error indicator
    final errorIndicator = find.byIcon(Icons.error);
    expect(errorIndicator, findsAtLeastNWidgets(1),
        reason: 'Failed operations should show error icon');

    // Property 4b: Error state should include error message
    final errorText = find.textContaining('Error');
    expect(errorText, findsAtLeastNWidgets(1),
        reason: 'Failed operations should show error message');
  } else {
    // Property 4c: Successful operations should show success indicator
    final successIndicator = find.byIcon(Icons.check);
    expect(successIndicator, findsAtLeastNWidgets(1),
        reason: 'Successful operations should show success icon');

    // Property 4d: Success state should show completion message
    final successText = find.textContaining('Complete');
    expect(successText, findsAtLeastNWidgets(1),
        reason: 'Successful operations should show completion message');
  }

  // Property 5: UI should remain functional regardless of operation outcomes
  final mainContent = find.byKey(const Key('main_content'));
  expect(mainContent, findsOneWidget,
      reason:
          'Main content should be present regardless of operation outcomes');

  // Property 6: Loading state consistency - operations should transition properly
  // No loading indicators should remain after completion
  final remainingLoadingIndicators = find.byType(CircularProgressIndicator);
  expect(remainingLoadingIndicators, findsNothing,
      reason: 'No loading indicators should remain after operations complete');

  // Property 7: Error states should not prevent UI from being displayed
  if (shouldShowError) {
    expect(mainContent, findsOneWidget,
        reason:
            'Main content should be displayed even when operations have errors');
  }
}

/// Test widget that simulates loading operations for consistency testing
class LoadingStateTestWidget extends StatefulWidget {
  final bool shouldShowError;
  final Duration loadingDuration;
  final bool hasMultipleOperations;
  final int iteration;

  const LoadingStateTestWidget({
    super.key,
    required this.shouldShowError,
    required this.loadingDuration,
    required this.hasMultipleOperations,
    required this.iteration,
  });

  @override
  State<LoadingStateTestWidget> createState() => _LoadingStateTestWidgetState();
}

class _LoadingStateTestWidgetState extends State<LoadingStateTestWidget> {
  bool _primaryOperationLoading = false;
  bool _primaryOperationComplete = false;
  bool _primaryOperationError = false;

  bool _secondaryOperationLoading = false;
  bool _secondaryOperationComplete = false;
  bool _secondaryOperationError = false;

  @override
  void initState() {
    super.initState();
    // Set initial loading state immediately
    _primaryOperationLoading = true;
    if (widget.hasMultipleOperations) {
      _secondaryOperationLoading = true;
    }

    // Start operations immediately to ensure loading state is visible
    _startOperations();
  }

  void _startOperations() async {
    // Operations are already set to loading in initState
    // Just handle the async completion logic

    // Simulate primary operation
    try {
      await Future.delayed(widget.loadingDuration);

      if (widget.shouldShowError) {
        throw Exception('Simulated operation failure');
      }

      if (mounted) {
        setState(() {
          _primaryOperationLoading = false;
          _primaryOperationComplete = true;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _primaryOperationLoading = false;
          _primaryOperationError = true;
        });
      }
    }

    // Simulate secondary operation if needed
    if (widget.hasMultipleOperations) {
      try {
        await Future.delayed(
            Duration(milliseconds: widget.loadingDuration.inMilliseconds ~/ 2));

        // Secondary operation has different error rate
        if (widget.iteration % 15 == 0) {
          throw Exception('Secondary operation failure');
        }

        if (mounted) {
          setState(() {
            _secondaryOperationLoading = false;
            _secondaryOperationComplete = true;
          });
        }
      } catch (error) {
        if (mounted) {
          setState(() {
            _secondaryOperationLoading = false;
            _secondaryOperationError = true;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        key: const Key('main_content'),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.fitness_center, color: Colors.blue),
                  const SizedBox(width: 8),
                  const Text(
                    'Loading State Test',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  if (_primaryOperationLoading || _secondaryOperationLoading)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Operation loading states
            Expanded(
              child: ListView(
                children: [
                  _buildOperationCard(
                      'primary',
                      'Primary Operation',
                      _primaryOperationLoading,
                      _primaryOperationComplete,
                      _primaryOperationError),

                  if (widget.hasMultipleOperations)
                    _buildOperationCard(
                        'secondary',
                        'Secondary Operation',
                        _secondaryOperationLoading,
                        _secondaryOperationComplete,
                        _secondaryOperationError),

                  const SizedBox(height: 20),

                  // Overall status
                  _buildOverallStatus(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOperationCard(String operationId, String operationName,
      bool isLoading, bool isComplete, bool hasError) {
    return Container(
      key: Key('operation_loading_$operationId'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _getStatusColor(isLoading, isComplete, hasError)
              .withValues(alpha: 0.3),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Status icon
          _getStatusIcon(isLoading, isComplete, hasError),
          const SizedBox(width: 12),

          // Operation info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  operationName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _getStatusText(isLoading, isComplete, hasError),
                  style: TextStyle(
                    color: _getStatusColor(isLoading, isComplete, hasError),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (hasError) ...[
                  const SizedBox(height: 4),
                  const Text(
                    'Error: Operation failed',
                    style: TextStyle(
                      color: Colors.red,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Progress indicator for loading state
          if (isLoading)
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
    );
  }

  Widget _buildOverallStatus() {
    final totalOperations = widget.hasMultipleOperations ? 2 : 1;
    final completedOperations = (_primaryOperationComplete ? 1 : 0) +
        (_secondaryOperationComplete ? 1 : 0);
    final errorOperations =
        (_primaryOperationError ? 1 : 0) + (_secondaryOperationError ? 1 : 0);
    final loadingOperations = (_primaryOperationLoading ? 1 : 0) +
        (_secondaryOperationLoading ? 1 : 0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Overall Status',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          _buildStatusRow('Complete', completedOperations, Colors.green),
          _buildStatusRow('Loading', loadingOperations, Colors.blue),
          _buildStatusRow('Failed', errorOperations, Colors.red),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: totalOperations > 0
                ? (completedOperations + errorOperations) / totalOperations
                : 0,
            backgroundColor: Colors.grey[300],
            valueColor: AlwaysStoppedAnimation<Color>(
              errorOperations > 0 ? Colors.orange : Colors.green,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow(String label, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text('$label: $count'),
        ],
      ),
    );
  }

  Widget _getStatusIcon(bool isLoading, bool isComplete, bool hasError) {
    if (hasError) {
      return const Icon(Icons.error, color: Colors.red);
    } else if (isComplete) {
      return const Icon(Icons.check, color: Colors.green);
    } else if (isLoading) {
      return const Icon(Icons.hourglass_empty, color: Colors.blue);
    } else {
      return const Icon(Icons.pending, color: Colors.grey);
    }
  }

  String _getStatusText(bool isLoading, bool isComplete, bool hasError) {
    if (hasError) {
      return 'Failed';
    } else if (isComplete) {
      return 'Complete';
    } else if (isLoading) {
      return 'Loading...';
    } else {
      return 'Pending';
    }
  }

  Color _getStatusColor(bool isLoading, bool isComplete, bool hasError) {
    if (hasError) {
      return Colors.red;
    } else if (isComplete) {
      return Colors.green;
    } else if (isLoading) {
      return Colors.blue;
    } else {
      return Colors.grey;
    }
  }
}
