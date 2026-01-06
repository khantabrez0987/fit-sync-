import 'dart:async';
import 'package:flutter/foundation.dart';
import 'performance_manager.dart';

/// Priority levels for provider initialization
enum ProviderPriority { critical, important, optional }

/// Loading status for providers
enum LoadingStatus { pending, loading, loaded, error }

/// State information for provider loading
class ProviderLoadingState {
  final String providerName;
  final LoadingStatus status;
  final String? error;
  final double progress;

  const ProviderLoadingState({
    required this.providerName,
    required this.status,
    this.error,
    this.progress = 0.0,
  });

  ProviderLoadingState copyWith({
    String? providerName,
    LoadingStatus? status,
    String? error,
    double? progress,
  }) {
    return ProviderLoadingState(
      providerName: providerName ?? this.providerName,
      status: status ?? this.status,
      error: error ?? this.error,
      progress: progress ?? this.progress,
    );
  }
}

/// Provider registration information
class ProviderRegistration<T extends ChangeNotifier> {
  final String name;
  final T Function() factory;
  final ProviderPriority priority;
  final List<String> dependencies;
  final Future<void> Function(ChangeNotifier)? initializer;

  const ProviderRegistration({
    required this.name,
    required this.factory,
    required this.priority,
    this.dependencies = const [],
    this.initializer,
  });
}

/// Progressive Provider Loader implementation
class ProgressiveProviderLoader {
  final Map<String, ProviderRegistration> _registrations = {};
  final Map<String, ChangeNotifier> _loadedProviders = {};
  final Map<String, ProviderLoadingState> _loadingStates = {};
  final StreamController<ProviderLoadingState> _loadingStateController =
      StreamController<ProviderLoadingState>.broadcast();

  // Performance monitoring integration
  late final PerformanceManagerImpl _performanceManager;

  ProgressiveProviderLoader() {
    _performanceManager = PerformanceManagerImpl.instance;
  }

  /// Stream of provider loading states
  Stream<ProviderLoadingState> get loadingStateStream =>
      _loadingStateController.stream;

  /// Get current loading states
  Map<String, ProviderLoadingState> get loadingStates =>
      Map.unmodifiable(_loadingStates);

  /// Register a provider with the loader
  void registerProvider<T extends ChangeNotifier>(
      ProviderRegistration<T> registration) {
    _registrations[registration.name] = registration;
    _loadingStates[registration.name] = ProviderLoadingState(
      providerName: registration.name,
      status: LoadingStatus.pending,
    );
  }

  /// Initialize core (critical) providers only
  Future<void> initializeCore() async {
    final coreProviders = _registrations.values
        .where((reg) => reg.priority == ProviderPriority.critical)
        .toList();

    await _performanceManager.trackOperation(
      'Core_Provider_Initialization',
      () => _initializeProviders(coreProviders),
    );
  }

  /// Initialize secondary (important and optional) providers
  Future<void> initializeSecondary() async {
    final secondaryProviders = _registrations.values
        .where((reg) => reg.priority != ProviderPriority.critical)
        .toList();

    await _performanceManager.trackOperation(
      'Secondary_Provider_Initialization',
      () => _initializeProviders(secondaryProviders),
    );
  }

  /// Initialize all providers
  Future<void> initializeAll() async {
    await initializeCore();
    await initializeSecondary();
  }

  /// Get a loaded provider by name
  T? getProvider<T extends ChangeNotifier>(String name) {
    return _loadedProviders[name] as T?;
  }

  /// Check if a provider is loaded
  bool isProviderLoaded(String name) {
    return _loadedProviders.containsKey(name) &&
        _loadingStates[name]?.status == LoadingStatus.loaded;
  }

  /// Load a specific provider on demand (lazy loading)
  Future<T?> loadProvider<T extends ChangeNotifier>(String name) async {
    // Return if already loaded
    if (isProviderLoaded(name)) {
      return _loadedProviders[name] as T?;
    }

    final registration = _registrations[name];
    if (registration == null) {
      throw ArgumentError('Provider $name is not registered');
    }

    // Load dependencies first
    await _loadDependencies(registration.dependencies);

    // Load the provider
    await _loadSingleProvider(registration);

    return _loadedProviders[name] as T?;
  }

  /// Initialize a list of providers with dependency resolution
  Future<void> _initializeProviders(
      List<ProviderRegistration> providers) async {
    // Sort providers by dependencies (topological sort)
    final sortedProviders = _topologicalSort(providers);

    // Group providers by priority for parallel loading within same priority
    final priorityGroups = <ProviderPriority, List<ProviderRegistration>>{};
    for (final provider in sortedProviders) {
      priorityGroups.putIfAbsent(provider.priority, () => []).add(provider);
    }

    // Load critical providers first, then others
    final priorities = [
      ProviderPriority.critical,
      ProviderPriority.important,
      ProviderPriority.optional
    ];

    for (final priority in priorities) {
      final group = priorityGroups[priority];
      if (group != null && group.isNotEmpty) {
        // Load providers in parallel within the same priority group
        await _loadProvidersInParallel(group);
      }
    }
  }

  /// Load providers in parallel, respecting dependencies
  Future<void> _loadProvidersInParallel(
      List<ProviderRegistration> providers) async {
    // Group providers by their dependency sets to enable parallel loading
    // within groups that have the same dependencies
    final dependencyGroups = <String, List<ProviderRegistration>>{};

    for (final provider in providers) {
      final depKey = provider.dependencies.join(',');
      dependencyGroups.putIfAbsent(depKey, () => []).add(provider);
    }

    // Process each dependency group
    for (final group in dependencyGroups.values) {
      // Ensure dependencies are loaded for this group
      if (group.isNotEmpty) {
        await _loadDependencies(group.first.dependencies);

        // Now load all providers in this group in parallel
        final futures = group.map((provider) => _loadSingleProvider(provider));
        await Future.wait(futures);
      }
    }
  }

  /// Load a single provider
  Future<void> _loadSingleProvider(ProviderRegistration registration) async {
    final name = registration.name;

    // Skip if already loaded
    if (isProviderLoaded(name)) {
      return;
    }

    // Update state to loading
    _updateLoadingState(name, LoadingStatus.loading);

    try {
      await _performanceManager.trackOperation(
        'Load_Provider_$name',
        () async {
          // Create the provider instance
          final provider = registration.factory();
          _loadedProviders[name] = provider;

          // Run initializer if provided
          if (registration.initializer != null) {
            await registration.initializer!(provider);
          }
        },
      );

      // Update state to loaded
      _updateLoadingState(name, LoadingStatus.loaded, progress: 1.0);
    } catch (error) {
      // Update state to error
      _updateLoadingState(name, LoadingStatus.error, error: error.toString());
      rethrow;
    }
  }

  /// Load dependencies for a provider
  Future<void> _loadDependencies(List<String> dependencies) async {
    for (final dependency in dependencies) {
      if (!isProviderLoaded(dependency)) {
        await loadProvider(dependency);
      }
    }
  }

  /// Check if all dependencies are loaded
  bool _areDependenciesLoaded(List<String> dependencies) {
    return dependencies.every((dep) => isProviderLoaded(dep));
  }

  /// Perform topological sort to resolve dependencies
  List<ProviderRegistration> _topologicalSort(
      List<ProviderRegistration> providers) {
    final result = <ProviderRegistration>[];
    final visited = <String>{};
    final visiting = <String>{};

    void visit(ProviderRegistration provider) {
      if (visiting.contains(provider.name)) {
        throw StateError(
            'Circular dependency detected involving ${provider.name}');
      }

      if (visited.contains(provider.name)) {
        return;
      }

      visiting.add(provider.name);

      // Visit dependencies first - look in all registrations, not just current providers
      for (final depName in provider.dependencies) {
        final dependency = _registrations[depName];
        if (dependency == null) {
          throw ArgumentError(
              'Dependency $depName not found for ${provider.name}');
        }

        // Only visit if the dependency is in the current providers list
        final dependencyInList = providers.any((p) => p.name == depName);
        if (dependencyInList) {
          visit(dependency);
        }
      }

      visiting.remove(provider.name);
      visited.add(provider.name);
      result.add(provider);
    }

    for (final provider in providers) {
      if (!visited.contains(provider.name)) {
        visit(provider);
      }
    }

    return result;
  }

  /// Update loading state and notify listeners
  void _updateLoadingState(String name, LoadingStatus status,
      {String? error, double? progress}) {
    final currentState = _loadingStates[name];
    if (currentState == null) return;

    final newState = currentState.copyWith(
      status: status,
      error: error,
      progress: progress,
    );

    _loadingStates[name] = newState;

    // Only add to stream if not closed
    if (!_loadingStateController.isClosed) {
      _loadingStateController.add(newState);
    }
  }

  /// Dispose of all resources
  void dispose() {
    for (final provider in _loadedProviders.values) {
      provider.dispose();
    }
    _loadedProviders.clear();
    _loadingStates.clear();
    _registrations.clear();
    if (!_loadingStateController.isClosed) {
      _loadingStateController.close();
    }
  }
}
