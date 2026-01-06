import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../providers/nutrition_provider.dart';
import '../services/progressive_provider_loader.dart';

/// Configuration for all app providers
class ProviderConfig {
  static void registerProviders(ProgressiveProviderLoader loader) {
    // Register UserProvider as critical (needed for app to function)
    loader.registerProvider<UserProvider>(
      ProviderRegistration<UserProvider>(
        name: 'UserProvider',
        factory: () => UserProvider(),
        priority: ProviderPriority.critical,
        initializer: (provider) async {
          final userProvider = provider as UserProvider;
          await userProvider.initialize();
        },
      ),
    );

    // Register WorkoutProvider as important (needed for main features)
    loader.registerProvider<WorkoutProvider>(
      ProviderRegistration<WorkoutProvider>(
        name: 'WorkoutProvider',
        factory: () => WorkoutProvider(),
        priority: ProviderPriority.important,
        dependencies: ['UserProvider'], // Depends on user being initialized
        initializer: (provider) async {
          final workoutProvider = provider as WorkoutProvider;
          await workoutProvider.initialize();
        },
      ),
    );

    // Register NutritionProvider as important (needed for main features)
    loader.registerProvider<NutritionProvider>(
      ProviderRegistration<NutritionProvider>(
        name: 'NutritionProvider',
        factory: () => NutritionProvider(),
        priority: ProviderPriority.important,
        dependencies: ['UserProvider'], // Depends on user being initialized
        initializer: (provider) async {
          final nutritionProvider = provider as NutritionProvider;
          await nutritionProvider.initialize();
        },
      ),
    );
  }
}
