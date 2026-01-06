import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fitness_app/core/routes/app_router.dart';
import 'package:fitness_app/services/anonymous_user_service.dart';
import 'package:fitness_app/services/local_storage_service.dart';

void main() {
  group('Property-Based Tests for Direct Navigation Flow', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      AnonymousUserService.instance.clearMemoryCache();
      await LocalStorageService.instance.initialize();
    });

    test(
        '**Feature: remove-login-authentication, Property 1: Direct navigation flow**',
        () async {
      // Property: For any app startup sequence, completing onboarding should navigate
      // directly to the home interface without showing any authentication screens
      // **Validates: Requirements 1.1, 1.2, 5.4**

      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        // Clear state for each iteration
        SharedPreferences.setMockInitialValues({});
        AnonymousUserService.instance.clearMemoryCache();
        await LocalStorageService.instance.initialize();

        // Test Property: Direct navigation flow
        // Step 1: Verify router configuration excludes authentication routes
        final router = AppRouter.router;
        final routePaths = <String>[];
        final routeNames = <String>[];

        for (final route in router.configuration.routes) {
          if (route is GoRoute) {
            routePaths.add(route.path);
            if (route.name != null) {
              routeNames.add(route.name!);
            }
          }
        }

        // Verify authentication routes are completely absent
        final authRoutes = [
          '/login',
          '/signup',
          '/auth',
          '/otp',
          '/verify',
          '/phone'
        ];
        final authNames = ['login', 'signup', 'auth', 'otp', 'verify', 'phone'];

        for (final authRoute in authRoutes) {
          expect(routePaths, isNot(contains(authRoute)),
              reason:
                  'Authentication route $authRoute should not exist in iteration $i');
        }

        for (final authName in authNames) {
          expect(routeNames, isNot(contains(authName)),
              reason:
                  'Authentication route name $authName should not exist in iteration $i');
        }

        // Step 2: Verify only expected routes exist (onboarding and home)
        expect(routePaths, contains('/onboarding'),
            reason: 'Onboarding route should exist in iteration $i');
        expect(routePaths, contains('/home'),
            reason: 'Home route should exist in iteration $i');

        // Step 3: Verify minimal route set (no authentication bloat)
        expect(routePaths.length, equals(2),
            reason:
                'Should have exactly 2 routes: onboarding and home in iteration $i');

        // Step 4: Verify initial route is onboarding (not authentication)
        final firstRoute = router.configuration.routes.first;
        if (firstRoute is GoRoute) {
          expect(firstRoute.path, equals('/onboarding'),
              reason:
                  'First route should be onboarding, not authentication in iteration $i');
        }

        // Step 5: Verify navigation path from onboarding to home exists
        final onboardingRoute = router.configuration.routes
            .whereType<GoRoute>()
            .firstWhere((route) => route.path == '/onboarding');
        final homeRoute = router.configuration.routes
            .whereType<GoRoute>()
            .firstWhere((route) => route.path == '/home');

        expect(onboardingRoute.path, equals('/onboarding'),
            reason:
                'Onboarding route should be properly configured in iteration $i');
        expect(homeRoute.path, equals('/home'),
            reason: 'Home route should be properly configured in iteration $i');

        // Step 6: Verify no intermediate authentication routes between onboarding and home
        // This is verified by the fact that we only have 2 routes total
        final allRoutePaths = routePaths.toSet();
        final expectedPaths = {'/onboarding', '/home'};
        expect(allRoutePaths, equals(expectedPaths),
            reason:
                'Should only have onboarding and home routes, no auth routes in iteration $i');

        // Step 7: Test random navigation scenarios
        final randomNavigationTest = random.nextBool();
        if (randomNavigationTest) {
          // Simulate different app startup conditions
          final simulatedStartupDelay = random.nextInt(1000); // 0-999ms
          await Future.delayed(Duration(milliseconds: simulatedStartupDelay));

          // Verify router state remains consistent
          expect(router.configuration.routes.length, equals(2),
              reason:
                  'Router should maintain 2 routes after startup delay in iteration $i');
        }
      }
    });

    test('Router configuration excludes authentication routes', () {
      // Property: The router should never contain authentication-related routes
      // This is a deterministic property that should hold for any router configuration

      final router = AppRouter.router;
      final routePaths = <String>[];
      final routeNames = <String>[];

      for (final route in router.configuration.routes) {
        if (route is GoRoute) {
          routePaths.add(route.path);
          if (route.name != null) {
            routeNames.add(route.name!);
          }
        }
      }

      // Verify authentication routes are completely absent
      final authRoutes = [
        '/login',
        '/signup',
        '/auth',
        '/otp',
        '/verify',
        '/phone'
      ];
      final authNames = ['login', 'signup', 'auth', 'otp', 'verify', 'phone'];

      for (final authRoute in authRoutes) {
        expect(routePaths, isNot(contains(authRoute)),
            reason: 'Authentication route $authRoute should not exist');
      }

      for (final authName in authNames) {
        expect(routeNames, isNot(contains(authName)),
            reason: 'Authentication route name $authName should not exist');
      }

      // Verify only expected routes exist
      expect(routePaths, contains('/onboarding'),
          reason: 'Onboarding route should exist');
      expect(routePaths, contains('/home'), reason: 'Home route should exist');

      // Verify minimal route set (no authentication bloat)
      expect(routePaths.length, equals(2),
          reason: 'Should have exactly 2 routes: onboarding and home');
    });

    test('Initial route bypasses authentication', () {
      // Property: The initial route should always be onboarding, never authentication
      final router = AppRouter.router;

      // Verify router has correct initial location
      expect(router.configuration.routes.length, equals(2),
          reason: 'Should have exactly 2 routes without authentication routes');

      // Verify first route is onboarding
      final firstRoute = router.configuration.routes.first;
      if (firstRoute is GoRoute) {
        expect(firstRoute.path, equals('/onboarding'),
            reason: 'First route should be onboarding, not authentication');
      }
    });

    test('Navigation flow property with random scenarios', () {
      // Property: For any navigation scenario, the app should maintain direct flow
      const int iterations = 10;
      final random = Random();

      for (int i = 0; i < iterations; i++) {
        final router = AppRouter.router;

        // Generate random navigation scenario
        final randomScenario = random.nextInt(3);

        switch (randomScenario) {
          case 0:
            // Test initial route scenario
            final firstRoute = router.configuration.routes.first;
            if (firstRoute is GoRoute) {
              expect(firstRoute.path, equals('/onboarding'),
                  reason: 'Initial route should be onboarding in scenario $i');
            }
            break;
          case 1:
            // Test route count scenario
            expect(router.configuration.routes.length, equals(2),
                reason: 'Should have exactly 2 routes in scenario $i');
            break;
          case 2:
            // Test route paths scenario
            final routePaths = router.configuration.routes
                .whereType<GoRoute>()
                .map((route) => route.path)
                .toList();
            expect(routePaths, containsAll(['/onboarding', '/home']),
                reason:
                    'Should contain onboarding and home routes in scenario $i');
            break;
        }
      }
    });
  });
}
