import 'package:fitness_app/models/anonymous_user.dart';
import 'package:fitness_app/services/anonymous_user_service.dart';

/// Example demonstrating how to use the Anonymous User Management System
/// This shows the basic workflow for creating and managing anonymous users
void main() async {
  print('=== Anonymous User Management System Example ===\n');

  try {
    final service = AnonymousUserService.instance;

    // Step 1: Initialize the service (creates user if none exists)
    print('1. Initializing anonymous user service...');
    final user = await service.initialize();
    print('   Created user: ${user.name} (ID: ${user.id})');
    print('   Default theme: ${user.preferences.theme}');
    print('   Default fitness level: ${user.fitnessProfile.fitnessLevel}\n');

    // Step 2: Update user preferences
    print('2. Updating user preferences...');
    final newPreferences = UserPreferences(
      theme: 'dark',
      units: 'imperial',
      notifications: false,
    );
    final updatedUser = await service.updatePreferences(newPreferences);
    print('   Updated theme: ${updatedUser.preferences.theme}');
    print('   Updated units: ${updatedUser.preferences.units}');
    print('   Notifications: ${updatedUser.preferences.notifications}\n');

    // Step 3: Update fitness profile
    print('3. Updating fitness profile...');
    final newProfile = FitnessProfile(
      height: 180.0,
      weight: 75.0,
      fitnessLevel: 'intermediate',
      goals: ['lose_weight', 'build_muscle', 'improve_endurance'],
      gender: 'male',
      dateOfBirth: DateTime(1990, 6, 15),
    );
    final userWithProfile = await service.updateFitnessProfile(newProfile);
    print('   Height: ${userWithProfile.fitnessProfile.height} cm');
    print('   Weight: ${userWithProfile.fitnessProfile.weight} kg');
    print('   Fitness level: ${userWithProfile.fitnessProfile.fitnessLevel}');
    print('   Goals: ${userWithProfile.fitnessProfile.goals.join(', ')}');
    print(
        '   BMI: ${userWithProfile.bmi?.toStringAsFixed(1)} (${userWithProfile.bmiCategory})\n');

    // Step 4: Update user name
    print('4. Updating user name...');
    final namedUser = await service.updateName('Fitness Enthusiast');
    print('   New name: ${namedUser.name}\n');

    // Step 5: Demonstrate persistence by clearing memory and reloading
    print('5. Testing persistence (clearing memory and reloading)...');
    service.clearMemoryCache();
    final reloadedUser = await service.getCurrentUser();
    print('   Reloaded user: ${reloadedUser.name}');
    print('   Theme still: ${reloadedUser.preferences.theme}');
    print('   Weight still: ${reloadedUser.fitnessProfile.weight} kg');
    print(
        '   Goals still: ${reloadedUser.fitnessProfile.goals.length} goals\n');

    // Step 6: Get user ID for other services
    print('6. Getting user ID for other services...');
    final userId = await service.getUserId();
    print('   User ID: $userId\n');

    // Step 7: Demonstrate user reset
    print('7. Demonstrating user reset...');
    final resetUser = await service.resetUser();
    print('   Reset user name: ${resetUser.name}');
    print('   Reset user ID: ${resetUser.id}');
    print('   Back to default theme: ${resetUser.preferences.theme}');
    print(
        '   Back to default fitness level: ${resetUser.fitnessProfile.fitnessLevel}\n');

    print('=== Example completed successfully! ===');
  } catch (e) {
    print('Error: $e');
  }
}
