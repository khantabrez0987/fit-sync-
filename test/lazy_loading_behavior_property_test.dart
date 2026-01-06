import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import '../lib/services/progressive_provider_loader.dart';

// Test provider classes
class TestProvider extends ChangeNotifier {
  final String name;
  bool _isInitialized = false;

  TestProvider(this.name);

  bool get isInitialized => _isInitialized;

  Future<void> initialize() async {
    await Future.delayed(const Duration(milliseconds: 10));
    _isInitialized = true;
    notifyListeners();
  }
}

class CriticalProvider extends TestProvider {
  CriticalProvider() : super('critical');
}

class OptionalProvider extends TestProvider {
  OptionalProvider() : super('optional');
}

class ImportantProvider extends TestProvider {
  ImportantProvider() : super('important');
}

void main() {
  group('Lazy Loading Behavior Property Tests', () {
    late ProgressiveProviderLoader loader;

    setUp(() {
      loader = ProgressiveProviderLoader();
    });

    tearDown(() {
      loader.dispose();
    });

    test(
        'Property 5: Lazy Loading Behavior - **Validates: Requirements 3.1, 3.5**',
        () async {
      // **Feature: app-performance-optimization, Property 5: Lazy Loading Behavior**

      // Register providers with different priorities
      loader.registerProvider(ProviderRegistration<CriticalProvider>(
        name: 'critical',
        factory: () => CriticalProvider(),
        priority: ProviderPriority.critical,
        initializer: (provider) => (provider as CriticalProvider).initialize(),
      ));

      loader.registerProvider(ProviderRegistration<OptionalProvider>(
        name: 'optional',
        factory: () => OptionalProvider(),
        priority: ProviderPriority.optional,
        initializer: (provider) => (provider as OptionalProvider).initialize(),
      ));

      loader.registerProvider(ProviderRegistration<ImportantProvider>(
        name: 'important',
        factory: () => ImportantProvider(),
        priority: ProviderPriority.important,
        initializer: (provider) => (provider as ImportantProvider).initialize(),
      ));

      // Property: For any provider marked as optional or important,
      // initialization should only occur when the component is actually needed

      // Test 1: Only critical providers should be loaded during core initialization
      await loader.initializeCore();

      expect(loader.isProviderLoaded('critical'), isTrue,
          reason:
              'Critical provider should be loaded during core initialization');
      expect(loader.isProviderLoaded('optional'), isFalse,
          reason:
              'Optional provider should NOT be loaded during core initialization');
      expect(loader.isProviderLoaded('important'), isFalse,
          reason:
              'Important provider should NOT be loaded during core initialization');

      // Test 2: Providers should only be loaded when explicitly requested (lazy loading)
      final optionalProvider =
          await loader.loadProvider<OptionalProvider>('optional');

      expect(loader.isProviderLoaded('optional'), isTrue,
          reason: 'Optional provider should be loaded after explicit request');
      expect(optionalProvider, isNotNull,
          reason: 'Loaded provider should be returned');
      expect(optionalProvider!.isInitialized, isTrue,
          reason: 'Provider should be properly initialized when loaded');

      // Test 3: Multiple requests for the same provider should return the same instance (no re-initialization)
      final optionalProvider2 =
          await loader.loadProvider<OptionalProvider>('optional');

      expect(identical(optionalProvider, optionalProvider2), isTrue,
          reason: 'Multiple requests should return the same provider instance');

      // Test 4: Important providers should remain unloaded until explicitly requested
      expect(loader.isProviderLoaded('important'), isFalse,
          reason: 'Important provider should remain unloaded until requested');

      final importantProvider =
          await loader.loadProvider<ImportantProvider>('important');

      expect(loader.isProviderLoaded('important'), isTrue,
          reason: 'Important provider should be loaded after explicit request');
      expect(importantProvider!.isInitialized, isTrue,
          reason:
              'Important provider should be properly initialized when loaded');
    });

    test('Property 5 Extended: Lazy loading with dependencies', () async {
      // **Feature: app-performance-optimization, Property 5: Lazy Loading Behavior**

      // Register providers with dependencies
      loader.registerProvider(ProviderRegistration<CriticalProvider>(
        name: 'dependency',
        factory: () => CriticalProvider(),
        priority: ProviderPriority.critical,
        initializer: (provider) => (provider as CriticalProvider).initialize(),
      ));

      loader.registerProvider(ProviderRegistration<OptionalProvider>(
        name: 'dependent',
        factory: () => OptionalProvider(),
        priority: ProviderPriority.optional,
        dependencies: ['dependency'],
        initializer: (provider) => (provider as OptionalProvider).initialize(),
      ));

      // Property: For any provider with dependencies, lazy loading should load dependencies first

      // Load only the dependent provider - should automatically load dependency
      final dependentProvider =
          await loader.loadProvider<OptionalProvider>('dependent');

      expect(loader.isProviderLoaded('dependency'), isTrue,
          reason: 'Dependency should be automatically loaded');
      expect(loader.isProviderLoaded('dependent'), isTrue,
          reason: 'Dependent provider should be loaded');
      expect(dependentProvider!.isInitialized, isTrue,
          reason: 'Dependent provider should be properly initialized');
    });

    test('Property 5 Stress Test: Lazy loading under concurrent access',
        () async {
      // **Feature: app-performance-optimization, Property 5: Lazy Loading Behavior**

      // Register multiple providers
      for (int i = 0; i < 10; i++) {
        loader.registerProvider(ProviderRegistration<TestProvider>(
          name: 'provider_$i',
          factory: () => TestProvider('provider_$i'),
          priority: ProviderPriority.optional,
          initializer: (provider) => (provider as TestProvider).initialize(),
        ));
      }

      // Property: For any number of concurrent requests for the same provider,
      // only one instance should be created and initialized

      final futures = <Future<TestProvider?>>[];
      for (int i = 0; i < 5; i++) {
        futures.add(loader.loadProvider<TestProvider>('provider_0'));
      }

      final results = await Future.wait(futures);

      // All results should be the same instance
      final firstProvider = results.first;
      for (final provider in results) {
        expect(identical(provider, firstProvider), isTrue,
            reason: 'All concurrent requests should return the same instance');
      }

      expect(firstProvider!.isInitialized, isTrue,
          reason:
              'Provider should be properly initialized despite concurrent access');
    });
  });
}
