import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:flutter/foundation.dart';

import 'core/theme/app_theme.dart';
import 'services/ui_performance_manager.dart';
import 'services/performance_manager.dart';
import 'services/progressive_provider_loader.dart';
import 'services/error_boundary.dart';
import 'services/async_storage_service.dart';
import 'services/background_task_manager.dart';
import 'services/timeout_circuit_breaker.dart';
import 'config/provider_config.dart';
import 'screens/progressive_home_screen.dart';
import 'screens/splash_screen.dart';
import 'providers/user_provider.dart';
import 'providers/workout_provider.dart';
import 'providers/nutrition_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize core services in proper order - no blocking operations
  try {
    // 1. Initialize performance monitoring first
    await PerformanceManagerImpl.instance.initialize();

    // 2. Initialize UI performance manager
    UIPerformanceManager.instance.initialize();

    // 3. Initialize async storage service
    await AsyncStorageService.instance.initialize();

    // 4. Initialize background task manager
    // (No initialization needed - it's lazy)

    // 5. Initialize timeout/circuit breaker manager
    // (No initialization needed - it's lazy)

    // 6. Initialize mobile ads (can be done in parallel)
    await MobileAds.instance.initialize();

    if (kDebugMode) {
      debugPrint('FitnessApp: All core services initialized successfully');
    }
  } catch (error, stackTrace) {
    // Handle initialization errors gracefully
    ErrorBoundaryService().handleError(
      error,
      stackTrace,
      'Core_Services_Initialization',
    );

    if (kDebugMode) {
      debugPrint('FitnessApp: Core services initialization failed: $error');
    }
    // Continue with app startup even if some services fail
  }

  runApp(const FitnessApp());
}

class FitnessApp extends StatefulWidget {
  const FitnessApp({super.key});

  @override
  State<FitnessApp> createState() => _FitnessAppState();
}

class _FitnessAppState extends State<FitnessApp> {
  late final ProgressiveProviderLoader _providerLoader;
  late final PerformanceManagerImpl _performanceManager;
  late final ErrorBoundaryService _errorBoundary;
  late final TimeoutCircuitBreakerManager _circuitBreakerManager;
  late final BackgroundTaskManagerImpl _backgroundTaskManager;

  bool _coreProvidersInitialized = false;
  bool _allServicesReady = false;
  String? _initializationError;

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  Future<void> _initializeServices() async {
    try {
      // Initialize service instances
      _performanceManager = PerformanceManagerImpl.instance;
      _errorBoundary = ErrorBoundaryService();
      _circuitBreakerManager = TimeoutCircuitBreakerManager();
      _backgroundTaskManager = BackgroundTaskManagerSingleton.instance;
      _providerLoader = ProgressiveProviderLoader();

      await _initializeProviders();
    } catch (error, stackTrace) {
      // Handle service initialization errors
      _errorBoundary.handleError(
        error,
        stackTrace,
        'Service_Initialization',
      );

      if (mounted) {
        setState(() {
          _initializationError = error.toString();
          _allServicesReady =
              true; // Allow app to continue with limited functionality
        });
      }

      if (kDebugMode) {
        debugPrint('FitnessApp: Service initialization failed: $error');
      }
    }
  }

  Future<void> _initializeProviders() async {
    try {
      // Track provider initialization performance
      await _performanceManager.trackOperation(
        'Provider_Initialization',
        () async {
          // Register all providers with the loader
          ProviderConfig.registerProviders(_providerLoader);

          // Initialize core providers first (non-blocking)
          await _providerLoader.initializeCore();

          if (mounted) {
            setState(() {
              _coreProvidersInitialized = true;
            });
          }

          // Initialize secondary providers in background
          await _providerLoader.initializeSecondary();

          if (mounted) {
            setState(() {
              _allServicesReady = true;
            });
          }
        },
      );
    } catch (error, stackTrace) {
      // Handle initialization errors gracefully
      _errorBoundary.handleError(
        error,
        stackTrace,
        'Provider_Initialization',
      );

      // Still allow app to continue with partial functionality
      if (mounted) {
        setState(() {
          _coreProvidersInitialized = true;
          _allServicesReady = true;
          _initializationError = error.toString();
        });
      }

      if (kDebugMode) {
        debugPrint('FitnessApp: Provider initialization failed: $error');
      }
    }
  }

  @override
  void dispose() {
    // Dispose services in reverse order
    _providerLoader.dispose();
    _circuitBreakerManager.dispose();
    BackgroundTaskManagerSingleton.dispose();
    AsyncStorageService.instance.dispose();
    _performanceManager.dispose();
    _errorBoundary.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ErrorBoundaryWidget(
      boundaryName: 'App_Root',
      errorBoundary: _errorBoundary,
      child: MultiProvider(
        providers: [
          // Wrap each provider with error boundaries and circuit breaker protection
          ChangeNotifierProvider<UserProvider>.value(
            value: _providerLoader.getProvider<UserProvider>('UserProvider') ??
                UserProvider(),
          ),
          ChangeNotifierProvider<WorkoutProvider>.value(
            value: _providerLoader
                    .getProvider<WorkoutProvider>('WorkoutProvider') ??
                WorkoutProvider(),
          ),
          ChangeNotifierProvider<NutritionProvider>.value(
            value: _providerLoader
                    .getProvider<NutritionProvider>('NutritionProvider') ??
                NutritionProvider(),
          ),

          // Provide service instances for widgets that need them
          Provider<PerformanceManagerImpl>.value(
            value: _performanceManager,
          ),
          Provider<ErrorBoundaryService>.value(
            value: _errorBoundary,
          ),
          Provider<TimeoutCircuitBreakerManager>.value(
            value: _circuitBreakerManager,
          ),
          Provider<BackgroundTaskManagerImpl>.value(
            value: _backgroundTaskManager,
          ),
          Provider<AsyncStorageService>.value(
            value: AsyncStorageService.instance,
          ),
        ],
        child: MaterialApp(
          title: 'Fit Sync',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.system,
          home: _buildHome(),
          // Add global error handling
          builder: (context, child) {
            return ErrorBoundaryWidget(
              boundaryName: 'Material_App',
              errorBoundary: _errorBoundary,
              child: child ?? const SizedBox.shrink(),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHome() {
    // Show initialization error if services failed to start
    if (_initializationError != null && !_coreProvidersInitialized) {
      return ErrorBoundaryWidget(
        boundaryName: 'Initialization_Error',
        errorBoundary: _errorBoundary,
        errorWidgetBuilder: (error, stackTrace) =>
            _buildInitializationErrorWidget(),
        child: const SizedBox.shrink(),
      );
    }

    // Show splash screen while core providers are initializing
    if (!_coreProvidersInitialized || !_allServicesReady) {
      return ErrorBoundaryWidget(
        boundaryName: 'Splash_Screen',
        errorBoundary: _errorBoundary,
        child: SplashScreen(
          onInitializationComplete: () {
            // This callback is no longer needed since we handle initialization in initState
          },
        ),
      );
    }

    // Show main app with progressive loading
    return ErrorBoundaryWidget(
      boundaryName: 'Home_Screen',
      errorBoundary: _errorBoundary,
      child: const ProgressiveHomeScreen(),
    );
  }

  Widget _buildInitializationErrorWidget() {
    return Scaffold(
      body: Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red,
            ),
            const SizedBox(height: 24),
            Text(
              'Initialization Error',
              style: Theme.of(context).textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Text(
              'The app encountered an error during startup. Some features may not work properly.',
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                // Restart the app
                setState(() {
                  _coreProvidersInitialized = false;
                  _allServicesReady = false;
                  _initializationError = null;
                });
                _initializeServices();
              },
              child: const Text('Retry'),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                // Continue with limited functionality
                setState(() {
                  _coreProvidersInitialized = true;
                  _allServicesReady = true;
                });
              },
              child: const Text('Continue Anyway'),
            ),
            if (kDebugMode) ...[
              const SizedBox(height: 24),
              ExpansionTile(
                title: const Text('Error Details'),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      _initializationError ?? 'Unknown error',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                          ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
