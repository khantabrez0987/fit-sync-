import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import '../lib/services/progressive_provider_loader.dart';

// Test provider classes with timing tracking
class TimedProvider extends ChangeNotifier {
  final String name;
  final Duration initializationDelay;
  bool _isInitialized = false;
  DateTime? _initStartTime;
  DateTime? _initEndTime;

  TimedProvider(this.name,
      {this.initializationDelay = const Duration(milliseconds: 50)});

  bool get isInitialized => _isInitialized;
  Duration? get initializationTime =>
      _initStartTime != null && _initEndTime != null
          ? _initEndTime!.difference(_initStartTime!)
          : null;

  Future<void> initialize() async {
    _initStartTime = DateTime.now();
    await Future.delayed(initializationDelay);
    _isInitialized = true;
    _initEndTime = DateTime.now();
    notifyListeners();
  }
}

class FastProvider extends TimedProvider {
  FastProvider(String name)
      : super(name, initializationDelay: const Duration(milliseconds: 20));
}

class SlowProvider extends TimedProvider {
  SlowProvider(String name)
      : super(name, initializationDelay: const Duration(milliseconds: 100));
}

void main() {
  group('Parallel Operation Optimization Property Tests', () {
    late ProgressiveProviderLoader loader;

    setUp(() {
      loader = ProgressiveProviderLoader();
    });

    tearDown(() {
      loader.dispose();
    });

    test(
        'Property 6: Parallel Operation Optimization - **Validates: Requirements 3.2, 1.5**',
        () async {
      // **Feature: app-performance-optimization, Property 6: Parallel Operation Optimization**

      // Register multiple independent providers with same priority
      final providerNames = [
        'provider_1',
        'provider_2',
        'provider_3',
        'provider_4'
      ];
      final providers = <TimedProvider>[];

      for (final name in providerNames) {
        final provider = FastProvider(name);
        providers.add(provider);

        loader.registerProvider(ProviderRegistration<FastProvider>(
          name: name,
          factory: () => provider,
          priority: ProviderPriority.important,
          initializer: (p) => (p as FastProvider).initialize(),
        ));
      }

      // Property: For any set of independent operations with the same priority,
      // they should execute in parallel rather than sequentially

      final startTime = DateTime.now();
      await loader.initializeSecondary();
      final endTime = DateTime.now();

      final totalTime = endTime.difference(startTime);

      // Verify all providers are loaded
      for (final name in providerNames) {
        expect(loader.isProviderLoaded(name), isTrue,
            reason: 'Provider $name should be loaded');

        final provider = loader.getProvider<FastProvider>(name);
        expect(provider!.isInitialized, isTrue,
            reason: 'Provider $name should be initialized');
      }

      // Property verification: Parallel execution should be faster than sequential
      // If executed sequentially: 4 providers × 20ms = 80ms minimum
      // If executed in parallel: ~20ms (plus overhead)
      const sequentialTime = Duration(milliseconds: 80);
      const parallelTimeThreshold =
          Duration(milliseconds: 40); // Allow for overhead

      expect(totalTime.inMilliseconds, lessThan(sequentialTime.inMilliseconds),
          reason:
              'Parallel execution should be faster than sequential execution. '
              'Total time: ${totalTime.inMilliseconds}ms, Sequential would be: ${sequentialTime.inMilliseconds}ms');

      expect(totalTime.inMilliseconds,
          lessThan(parallelTimeThreshold.inMilliseconds),
          reason:
              'Parallel execution should complete within reasonable time threshold. '
              'Total time: ${totalTime.inMilliseconds}ms, Threshold: ${parallelTimeThreshold.inMilliseconds}ms');
    });

    test('Property 6 Extended: Mixed priority parallel optimization', () async {
      // **Feature: app-performance-optimization, Property 6: Parallel Operation Optimization**

      // Register providers with different priorities
      final criticalProviders = ['critical_1', 'critical_2'];
      final importantProviders = ['important_1', 'important_2', 'important_3'];

      // Critical providers (should load first, in parallel)
      for (final name in criticalProviders) {
        loader.registerProvider(ProviderRegistration<FastProvider>(
          name: name,
          factory: () => FastProvider(name),
          priority: ProviderPriority.critical,
          initializer: (p) => (p as FastProvider).initialize(),
        ));
      }

      // Important providers (should load after critical, in parallel among themselves)
      for (final name in importantProviders) {
        loader.registerProvider(ProviderRegistration<FastProvider>(
          name: name,
          factory: () => FastProvider(name),
          priority: ProviderPriority.important,
          initializer: (p) => (p as FastProvider).initialize(),
        ));
      }

      // Property: For any providers within the same priority group,
      // they should execute in parallel, but different priority groups should execute sequentially

      final startTime = DateTime.now();
      await loader.initializeAll();
      final endTime = DateTime.now();

      final totalTime = endTime.difference(startTime);

      // Verify all providers are loaded
      for (final name in [...criticalProviders, ...importantProviders]) {
        expect(loader.isProviderLoaded(name), isTrue,
            reason: 'Provider $name should be loaded');
      }

      // Expected time: 2 sequential phases (critical then important) × ~20ms = ~40ms
      // If all were sequential: 5 providers × 20ms = 100ms
      const expectedParallelTime = Duration(milliseconds: 60); // Allow overhead
      const wouldBeSequentialTime = Duration(milliseconds: 100);

      expect(totalTime.inMilliseconds,
          lessThan(wouldBeSequentialTime.inMilliseconds),
          reason:
              'Mixed priority parallel execution should be faster than full sequential. '
              'Total time: ${totalTime.inMilliseconds}ms');

      expect(totalTime.inMilliseconds,
          lessThan(expectedParallelTime.inMilliseconds),
          reason:
              'Mixed priority execution should complete within expected time. '
              'Total time: ${totalTime.inMilliseconds}ms');
    });

    test(
        'Property 6 Dependency Constraint: Parallel optimization with dependencies',
        () async {
      // **Feature: app-performance-optimization, Property 6: Parallel Operation Optimization**

      // Register providers with dependencies
      loader.registerProvider(ProviderRegistration<FastProvider>(
        name: 'dependency',
        factory: () => FastProvider('dependency'),
        priority: ProviderPriority.important,
        initializer: (p) => (p as FastProvider).initialize(),
      ));

      // These should run in parallel after dependency is loaded
      final dependentNames = ['dependent_1', 'dependent_2', 'dependent_3'];
      for (final name in dependentNames) {
        loader.registerProvider(ProviderRegistration<FastProvider>(
          name: name,
          factory: () => FastProvider(name),
          priority: ProviderPriority.important,
          dependencies: ['dependency'],
          initializer: (p) => (p as FastProvider).initialize(),
        ));
      }

      // Property: For any set of providers with the same dependencies,
      // they should execute in parallel after their dependencies are satisfied

      final startTime = DateTime.now();
      await loader.initializeSecondary();
      final endTime = DateTime.now();

      final totalTime = endTime.difference(startTime);

      // Verify all providers are loaded
      expect(loader.isProviderLoaded('dependency'), isTrue);
      for (final name in dependentNames) {
        expect(loader.isProviderLoaded(name), isTrue,
            reason: 'Dependent provider $name should be loaded');
      }

      // Expected time: dependency (20ms) + dependents in parallel (20ms) = ~40ms
      // If all sequential: 4 providers × 20ms = 80ms
      const expectedTime = Duration(milliseconds: 60); // Allow overhead
      const sequentialTime = Duration(milliseconds: 80);

      expect(totalTime.inMilliseconds, lessThan(sequentialTime.inMilliseconds),
          reason:
              'Dependent providers should execute in parallel after dependency. '
              'Total time: ${totalTime.inMilliseconds}ms');

      expect(totalTime.inMilliseconds, lessThan(expectedTime.inMilliseconds),
          reason:
              'Dependency-constrained parallel execution should complete within expected time. '
              'Total time: ${totalTime.inMilliseconds}ms');
    });

    test(
        'Property 6 Heavy Operations: Parallel optimization for heavy computations',
        () async {
      // **Feature: app-performance-optimization, Property 6: Parallel Operation Optimization**

      // Register providers that simulate heavy operations
      final heavyProviderNames = ['heavy_1', 'heavy_2'];

      for (final name in heavyProviderNames) {
        loader.registerProvider(ProviderRegistration<SlowProvider>(
          name: name,
          factory: () => SlowProvider(name),
          priority: ProviderPriority.optional,
          initializer: (p) => (p as SlowProvider).initialize(),
        ));
      }

      // Property: For any heavy operations that are independent,
      // parallel execution should provide significant time savings

      final startTime = DateTime.now();
      await loader.initializeSecondary();
      final endTime = DateTime.now();

      final totalTime = endTime.difference(startTime);

      // Verify providers are loaded
      for (final name in heavyProviderNames) {
        expect(loader.isProviderLoaded(name), isTrue,
            reason: 'Heavy provider $name should be loaded');
      }

      // Expected parallel time: ~100ms (duration of slowest)
      // Sequential time would be: 2 × 100ms = 200ms
      const parallelThreshold = Duration(milliseconds: 150); // Allow overhead
      const sequentialTime = Duration(milliseconds: 200);

      expect(totalTime.inMilliseconds, lessThan(sequentialTime.inMilliseconds),
          reason: 'Heavy operations should benefit from parallel execution. '
              'Total time: ${totalTime.inMilliseconds}ms, Sequential would be: ${sequentialTime.inMilliseconds}ms');

      expect(
          totalTime.inMilliseconds, lessThan(parallelThreshold.inMilliseconds),
          reason:
              'Heavy operations in parallel should complete within threshold. '
              'Total time: ${totalTime.inMilliseconds}ms');
    });
  });
}
