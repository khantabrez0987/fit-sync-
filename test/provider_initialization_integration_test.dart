import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import '../lib/services/progressive_provider_loader.dart';
import '../lib/services/error_boundary.dart';
import '../lib/config/provider_config.dart';
import '../lib/providers/user_provider.dart';
import '../lib/providers/workout_provider.dart';
import '../lib/providers/nutrition_provider.dart';

void main() {
  group('Provider Initialization Integration Tests', () {
    late ProgressiveProviderLoader providerLoader;
    late ErrorBoundaryService errorBoundary;

    setUp(() {
      providerLoader = ProgressiveProviderLoader();
      errorBoundary = ErrorBoundaryService();
    });

    tearDown(() {
      providerLoader.dispose();
      // Don't dispose error boundary as it might be used by other tests
    });

    test('should register all providers with correct priorities', () {
      // Register providers using the configuration
      ProviderConfig.registerProviders(providerLoader);

      // Verify all providers are registered
      expect(providerLoader.loadingStates.containsKey('UserProvider'), isTrue);
      expect(
          providerLoader.loadingStates.containsKey('WorkoutProvider'), isTrue);
      expect(providerLoader.loadingStates.containsKey('NutritionProvider'),
          isTrue);

      // Verify initial states
      expect(providerLoader.loadingStates['UserProvider']?.status,
          LoadingStatus.pending);
      expect(providerLoader.loadingStates['WorkoutProvider']?.status,
          LoadingStatus.pending);
      expect(providerLoader.loadingStates['NutritionProvider']?.status,
          LoadingStatus.pending);
    });

    test('should initialize core providers first', () async {
      // Register providers
      ProviderConfig.registerProviders(providerLoader);

      // Initialize core providers
      await providerLoader.initializeCore();

      // Verify UserProvider (critical) is loaded
      expect(providerLoader.isProviderLoaded('UserProvider'), isTrue);
      expect(providerLoader.loadingStates['UserProvider']?.status,
          LoadingStatus.loaded);

      // Verify secondary providers are not yet loaded
      expect(providerLoader.isProviderLoaded('WorkoutProvider'), isFalse);
      expect(providerLoader.isProviderLoaded('NutritionProvider'), isFalse);
    });

    test('should initialize all providers together', () async {
      // Register providers
      ProviderConfig.registerProviders(providerLoader);

      // Initialize all providers at once
      await providerLoader.initializeAll();

      // Verify all providers are loaded
      expect(providerLoader.isProviderLoaded('UserProvider'), isTrue);
      expect(providerLoader.isProviderLoaded('WorkoutProvider'), isTrue);
      expect(providerLoader.isProviderLoaded('NutritionProvider'), isTrue);

      // Verify all have loaded status
      expect(providerLoader.loadingStates['UserProvider']?.status,
          LoadingStatus.loaded);
      expect(providerLoader.loadingStates['WorkoutProvider']?.status,
          LoadingStatus.loaded);
      expect(providerLoader.loadingStates['NutritionProvider']?.status,
          LoadingStatus.loaded);
    });

    test('should handle provider initialization errors gracefully', () async {
      // Create a custom registration that will fail
      final failingRegistration = ProviderRegistration<UserProvider>(
        name: 'FailingProvider',
        factory: () => UserProvider(),
        priority: ProviderPriority.critical,
        initializer: (provider) async {
          throw Exception('Initialization failed');
        },
      );

      providerLoader.registerProvider(failingRegistration);

      // Initialize and expect error handling
      try {
        await providerLoader.initializeCore();
      } catch (e) {
        // Expected to throw
      }

      // Verify the provider is in error state
      expect(providerLoader.loadingStates['FailingProvider']?.status,
          LoadingStatus.error);
      expect(providerLoader.loadingStates['FailingProvider']?.error,
          contains('Initialization failed'));
    });

    test('should provide loading state stream updates', () async {
      final loadingStates = <ProviderLoadingState>[];

      // Listen to loading state stream
      final subscription = providerLoader.loadingStateStream.listen((state) {
        loadingStates.add(state);
      });

      // Register and initialize providers
      ProviderConfig.registerProviders(providerLoader);
      await providerLoader.initializeCore();

      // Wait for stream updates
      await Future.delayed(const Duration(milliseconds: 100));

      // Verify we received loading state updates
      expect(loadingStates.isNotEmpty, isTrue);

      // Verify we have loading and loaded states for UserProvider
      final userProviderStates = loadingStates
          .where((state) => state.providerName == 'UserProvider')
          .toList();

      expect(
          userProviderStates
              .any((state) => state.status == LoadingStatus.loading),
          isTrue);
      expect(
          userProviderStates
              .any((state) => state.status == LoadingStatus.loaded),
          isTrue);

      await subscription.cancel();
    });

    test('should handle lazy loading of providers', () async {
      // Register providers
      ProviderConfig.registerProviders(providerLoader);

      // Load a specific provider on demand
      final userProvider =
          await providerLoader.loadProvider<UserProvider>('UserProvider');

      // Verify the provider is loaded
      expect(userProvider, isNotNull);
      expect(providerLoader.isProviderLoaded('UserProvider'), isTrue);
      expect(userProvider!.isInitialized, isTrue);
    });

    test('should handle error boundary integration', () async {
      final errorEvents = <ErrorEvent>[];

      // Listen to error events
      final subscription = errorBoundary.errorStream.listen((event) {
        errorEvents.add(event);
      });

      // Simulate an error
      errorBoundary.handleError(
        Exception('Test error'),
        StackTrace.current,
        'Provider Initialization Test',
      );

      // Wait for error processing
      await Future.delayed(const Duration(milliseconds: 50));

      // Verify error was captured
      expect(errorEvents.length, 1);
      expect(errorEvents.first.context, 'Provider Initialization Test');
      expect(errorEvents.first.error.toString(), contains('Test error'));

      await subscription.cancel();
    });

    test('should complete initialization within performance requirements',
        () async {
      // Register providers
      ProviderConfig.registerProviders(providerLoader);

      // Measure core initialization time
      final coreStartTime = DateTime.now();
      await providerLoader.initializeCore();
      final coreEndTime = DateTime.now();
      final coreDuration = coreEndTime.difference(coreStartTime);

      // Verify core initialization is reasonable (should be under 1000ms for tests)
      expect(coreDuration.inMilliseconds, lessThan(1000));

      // Measure total initialization time
      final totalStartTime = DateTime.now();
      await providerLoader.initializeSecondary();
      final totalEndTime = DateTime.now();
      final totalDuration = totalEndTime.difference(totalStartTime);

      // Verify total initialization is reasonable (should be under 2000ms for tests)
      expect(totalDuration.inMilliseconds, lessThan(2000));
    });

    test('should maintain provider state consistency', () async {
      // Register providers
      ProviderConfig.registerProviders(providerLoader);

      // Initialize all providers
      await providerLoader.initializeAll();

      // Get providers
      final userProvider =
          providerLoader.getProvider<UserProvider>('UserProvider');
      final workoutProvider =
          providerLoader.getProvider<WorkoutProvider>('WorkoutProvider');
      final nutritionProvider =
          providerLoader.getProvider<NutritionProvider>('NutritionProvider');

      // Verify providers are not null and initialized
      expect(userProvider, isNotNull);
      expect(workoutProvider, isNotNull);
      expect(nutritionProvider, isNotNull);

      expect(userProvider!.isInitialized, isTrue);
      expect(workoutProvider!.isInitialized, isTrue);
      expect(nutritionProvider!.isInitialized, isTrue);

      // Verify providers are not loading
      expect(userProvider.isLoading, isFalse);
      expect(workoutProvider.isLoading, isFalse);
      expect(nutritionProvider.isLoading, isFalse);
    });
  });
}
