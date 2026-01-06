import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_app/models/anonymous_user.dart';
import 'package:fitness_app/services/anonymous_user_service.dart';
import 'package:fitness_app/services/local_storage_service.dart';

void main() {
  group('Anonymous User System Tests', () {
    setUp(() async {
      // Clear shared preferences before each test
      SharedPreferences.setMockInitialValues({});
      // Clear the singleton's memory cache
      AnonymousUserService.instance.clearMemoryCache();
      // Reinitialize storage service with clean state
      await LocalStorageService.instance.initialize();
    });

    test('should create anonymous user with default values', () {
      final user = AnonymousUser.create();

      expect(user.id, isNotEmpty);
      expect(user.name, equals('Fitness User'));
      expect(user.preferences.theme, equals('system'));
      expect(user.preferences.units, equals('metric'));
      expect(user.preferences.notifications, isTrue);
      expect(user.fitnessProfile.fitnessLevel, equals('beginner'));
      expect(user.fitnessProfile.goals, isEmpty);
    });

    test('should create anonymous user with custom values', () {
      final customPrefs = UserPreferences(
        theme: 'dark',
        units: 'imperial',
        notifications: false,
      );

      final customProfile = FitnessProfile(
        height: 180.0,
        weight: 75.0,
        fitnessLevel: 'intermediate',
        goals: ['lose_weight', 'build_muscle'],
        gender: 'male',
      );

      final user = AnonymousUser.create(
        name: 'Test User',
        preferences: customPrefs,
        fitnessProfile: customProfile,
      );

      expect(user.name, equals('Test User'));
      expect(user.preferences.theme, equals('dark'));
      expect(user.preferences.units, equals('imperial'));
      expect(user.preferences.notifications, isFalse);
      expect(user.fitnessProfile.height, equals(180.0));
      expect(user.fitnessProfile.weight, equals(75.0));
      expect(user.fitnessProfile.fitnessLevel, equals('intermediate'));
      expect(user.fitnessProfile.goals, contains('lose_weight'));
      expect(user.fitnessProfile.goals, contains('build_muscle'));
    });

    test('should serialize and deserialize anonymous user correctly', () {
      final originalUser = AnonymousUser.create(
        name: 'Serialization Test',
        preferences: UserPreferences(
          theme: 'light',
          units: 'metric',
          notifications: true,
        ),
        fitnessProfile: FitnessProfile(
          height: 170.0,
          weight: 65.0,
          fitnessLevel: 'advanced',
          goals: ['maintain_fitness'],
          gender: 'female',
        ),
      );

      final json = originalUser.toJson();
      final deserializedUser = AnonymousUser.fromJson(json);

      expect(deserializedUser.id, equals(originalUser.id));
      expect(deserializedUser.name, equals(originalUser.name));
      expect(deserializedUser.preferences.theme,
          equals(originalUser.preferences.theme));
      expect(deserializedUser.fitnessProfile.height,
          equals(originalUser.fitnessProfile.height));
      expect(deserializedUser.fitnessProfile.goals,
          equals(originalUser.fitnessProfile.goals));
    });

    test('should calculate BMI correctly', () {
      final user = AnonymousUser.create(
        fitnessProfile: FitnessProfile(
          height: 180.0, // 1.8m
          weight: 72.0, // 72kg
          fitnessLevel: 'intermediate',
          goals: [],
        ),
      );

      final expectedBmi = 72.0 / (1.8 * 1.8); // ~22.22
      expect(user.bmi, closeTo(expectedBmi, 0.01));
      expect(user.bmiCategory, equals('Normal'));
    });

    test('should handle null height/weight for BMI calculation', () {
      final user = AnonymousUser.create();

      expect(user.bmi, isNull);
      expect(user.bmiCategory, equals('Unknown'));
    });

    test('should save and load anonymous user from storage', () async {
      final storageService = LocalStorageService.instance;
      await storageService.initialize();

      final originalUser = AnonymousUser.create(name: 'Storage Test');

      // Save user
      final saved = await storageService.saveAnonymousUser(originalUser);
      expect(saved, isTrue);

      // Load user
      final loadedUser = await storageService.loadAnonymousUser();
      expect(loadedUser, isNotNull);
      expect(loadedUser!.id, equals(originalUser.id));
      expect(loadedUser.name, equals(originalUser.name));
    });

    test('should create and manage anonymous user through service', () async {
      final service = AnonymousUserService.instance;

      // Initialize service
      final user = await service.initialize();
      expect(user, isNotNull);
      expect(user.id, isNotEmpty);

      // Get same user again
      final sameUser = await service.getCurrentUser();
      expect(sameUser.id, equals(user.id));

      // Update user name
      final updatedUser = await service.updateName('Updated Name');
      expect(updatedUser.name, equals('Updated Name'));
      expect(updatedUser.id, equals(user.id));
    });

    test('should handle storage failures gracefully', () async {
      final service = AnonymousUserService.instance;

      // Reset the user to ensure we start fresh
      await service.resetUser();

      // This should create a fallback user if storage fails
      final user = await service.getOrCreateUserSafely();
      expect(user, isNotNull);
      expect(user.id, isNotEmpty);
      expect(user.name, equals('Fitness User'));
    });
  });
}
