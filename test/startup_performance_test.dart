import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fitness_app/services/anonymous_user_service.dart';

void main() {
  group('Startup Performance Tests - Task 8', () {
    setUpAll(() async {
      // Initialize SharedPreferences for testing
      SharedPreferences.setMockInitialValues({});
    });

    setUp(() async {
      // Reset the singleton instance for each test
      AnonymousUserService.instance.clearMemoryCache();
    });

    test('App startup performance - anonymous user initialization is fast',
        () async {
      final stopwatch = Stopwatch()..start();

      // Initialize anonymous user service (simulating app startup)
      final userService = AnonymousUserService.instance;
      final user = await userService.initialize();

      stopwatch.stop();

      // Should initialize quickly without authentication overhead
      expect(stopwatch.elapsedMilliseconds, lessThan(500),
          reason: 'Anonymous user initialization should be very fast');

      // Verify user was created successfully
      expect(user, isNotNull);
      expect(user.id, isNotEmpty);
      expect(user.name, isNotEmpty);
    });

    test('Multiple user operations maintain performance', () async {
      final userService = AnonymousUserService.instance;
      await userService.initialize();

      final stopwatch = Stopwatch()..start();

      // Perform multiple operations that would be done during app usage
      await userService.updateName('Performance Test User');
      await userService.saveUserData('test_key1', {'data': 'value1'});
      await userService.saveUserData('test_key2', {'data': 'value2'});
      await userService.loadUserData('test_key1');
      await userService.validateSession();

      stopwatch.stop();

      // Multiple operations should still be fast
      expect(stopwatch.elapsedMilliseconds, lessThan(200),
          reason: 'Multiple user operations should be fast');
    });

    test('Session validation is fast', () async {
      final userService = AnonymousUserService.instance;
      await userService.initialize();

      final stopwatch = Stopwatch()..start();

      // Validate session multiple times
      for (int i = 0; i < 10; i++) {
        final isValid = await userService.validateSession();
        expect(isValid, isTrue);
      }

      stopwatch.stop();

      // Session validation should be very fast
      expect(stopwatch.elapsedMilliseconds, lessThan(100),
          reason: 'Session validation should be very fast');
    });

    test('Data persistence operations are efficient', () async {
      final userService = AnonymousUserService.instance;
      await userService.initialize();

      final stopwatch = Stopwatch()..start();

      // Save and load multiple data entries
      for (int i = 0; i < 5; i++) {
        await userService
            .saveUserData('key_$i', {'index': i, 'data': 'test_data_$i'});
      }

      for (int i = 0; i < 5; i++) {
        final data = await userService.loadUserData('key_$i');
        expect(data, isNotNull);
        expect(data!['index'], equals(i));
      }

      stopwatch.stop();

      // Data operations should be efficient
      expect(stopwatch.elapsedMilliseconds, lessThan(300),
          reason: 'Data persistence operations should be efficient');
    });

    test('Memory usage is optimized - no authentication overhead', () async {
      final userService = AnonymousUserService.instance;

      // Initialize user
      final user1 = await userService.initialize();
      expect(user1, isNotNull);

      // Clear memory cache (simulating memory optimization)
      userService.clearMemoryCache();

      // Re-initialize should be fast (loading from storage)
      final stopwatch = Stopwatch()..start();
      final user2 = await userService.initialize();
      stopwatch.stop();

      expect(user2, isNotNull);
      expect(user2.id, equals(user1.id));
      expect(stopwatch.elapsedMilliseconds, lessThan(300),
          reason: 'Re-initialization from storage should be fast');
    });
  });
}
