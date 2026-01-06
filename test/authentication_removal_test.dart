import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'dart:io';

import '../lib/main.dart';
import '../lib/core/routes/app_router.dart';

/// Unit tests to verify authentication components have been removed
/// Requirements: 4.1, 4.2, 4.5
void main() {
  group('Authentication Removal Tests', () {
    testWidgets('AuthProvider is not in provider tree',
        (WidgetTester tester) async {
      // Build the app widget
      await tester.pumpWidget(const FitnessApp());

      // Verify that MultiProvider exists and has the expected structure
      expect(find.byType(MultiProvider), findsOneWidget);

      // The main verification is that the app builds successfully without AuthProvider
      // and that we can find the expected MaterialApp in the tree
      expect(find.byType(MaterialApp), findsOneWidget);

      // Verify the app structure doesn't contain any auth-related widgets
      expect(find.text('Login'), findsNothing);
      expect(find.text('Sign Up'), findsNothing);
    });

    test('Login and signup pages do not exist in codebase', () {
      // Check that login page files don't exist
      final loginPageFile = File('lib/screens/auth/login_page.dart');
      final signupPageFile = File('lib/screens/auth/signup_page.dart');
      final authLoginFile =
          File('lib/features/auth/presentation/pages/login_page.dart');
      final authSignupFile =
          File('lib/features/auth/presentation/pages/signup_page.dart');

      expect(loginPageFile.existsSync(), isFalse,
          reason: 'login_page.dart should not exist');
      expect(signupPageFile.existsSync(), isFalse,
          reason: 'signup_page.dart should not exist');
      expect(authLoginFile.existsSync(), isFalse,
          reason: 'auth login_page.dart should not exist');
      expect(authSignupFile.existsSync(), isFalse,
          reason: 'auth signup_page.dart should not exist');
    });

    test('Authentication routes are not defined in app router', () {
      final router = AppRouter.router;

      // Get all route paths from the router configuration
      final routePaths = <String>[];
      for (final route in router.configuration.routes) {
        if (route is GoRoute) {
          routePaths.add(route.path);
        }
      }

      // Verify no authentication-related routes exist
      expect(routePaths, isNot(contains('/login')));
      expect(routePaths, isNot(contains('/signup')));
      expect(routePaths, isNot(contains('/auth')));
      expect(routePaths, isNot(contains('/otp')));
      expect(routePaths, isNot(contains('/verify')));

      // Verify only expected routes exist (onboarding and home)
      expect(routePaths, contains('/onboarding'));
      expect(routePaths, contains('/home'));

      // Ensure we have a minimal set of routes (no auth routes)
      expect(routePaths.length, equals(2));
    });

    test('Authentication imports are cleaned up from main.dart', () {
      // Read main.dart file content
      final mainFile = File('lib/main.dart');
      expect(mainFile.existsSync(), isTrue, reason: 'main.dart should exist');

      final mainContent = mainFile.readAsStringSync();

      // Verify no authentication-related imports
      expect(mainContent, isNot(contains('firebase_auth')));
      expect(mainContent, isNot(contains('firebase_core')));
      expect(mainContent, isNot(contains('AuthProvider')));
      expect(mainContent, isNot(contains('auth_provider')));
      expect(mainContent, isNot(contains('login_page')));
      expect(mainContent, isNot(contains('signup_page')));

      // Verify expected imports are present
      expect(mainContent, contains('provider/provider.dart'));
      expect(mainContent, contains('anonymous_user_service'));
      expect(mainContent, contains('UserProvider'));
      expect(mainContent, contains('WorkoutProvider'));
      expect(mainContent, contains('NutritionProvider'));
    });

    test('AuthProvider class does not exist in codebase', () {
      // Check common locations where AuthProvider might exist
      final authProviderFiles = [
        'lib/providers/auth_provider.dart',
        'lib/features/auth/data/providers/auth_provider.dart',
        'lib/features/auth/presentation/providers/auth_provider.dart',
        'lib/core/providers/auth_provider.dart',
        'lib/services/auth_provider.dart',
      ];

      for (final filePath in authProviderFiles) {
        final file = File(filePath);
        expect(file.existsSync(), isFalse,
            reason: '$filePath should not exist');
      }
    });

    test('OTP-related code has been removed', () {
      // Check that OTP-related files don't exist
      final otpFiles = [
        'lib/services/otp_service.dart',
        'lib/utils/otp_utils.dart',
        'lib/features/auth/data/services/otp_service.dart',
        'lib/core/services/otp_service.dart',
      ];

      for (final filePath in otpFiles) {
        final file = File(filePath);
        expect(file.existsSync(), isFalse,
            reason: '$filePath should not exist');
      }
    });

    test('App router has simplified structure without auth routes', () {
      // Verify app_routes.dart only contains non-auth routes
      final appRouterFile = File('lib/core/routes/app_router.dart');
      expect(appRouterFile.existsSync(), isTrue,
          reason: 'app_router.dart should exist');

      final appRouterContent = appRouterFile.readAsStringSync();

      // Verify no authentication route constants or imports
      expect(appRouterContent, isNot(contains('login')));
      expect(appRouterContent, isNot(contains('signup')));
      expect(appRouterContent, isNot(contains('LoginPage')));
      expect(appRouterContent, isNot(contains('SignupPage')));
      expect(appRouterContent, isNot(contains('otp')));
      expect(appRouterContent, isNot(contains('verify')));

      // Verify expected routes are present
      expect(appRouterContent, contains('onboarding'));
      expect(appRouterContent, contains('home'));
    });

    test('Firebase authentication dependencies have been removed', () {
      // Verify Firebase auth dependencies have been removed from pubspec.yaml
      final pubspecFile = File('pubspec.yaml');
      expect(pubspecFile.existsSync(), isTrue,
          reason: 'pubspec.yaml should exist');

      final pubspecContent = pubspecFile.readAsStringSync();

      // Verify Firebase auth dependencies are removed
      expect(pubspecContent, isNot(contains('firebase_auth')),
          reason: 'firebase_auth dependency should be removed');
      expect(pubspecContent, isNot(contains('firebase_core')),
          reason: 'firebase_core dependency should be removed');
      expect(pubspecContent, isNot(contains('cloud_firestore')),
          reason: 'cloud_firestore dependency should be removed');
    });

    test('Main.dart does not reference AuthProvider in MultiProvider', () {
      final mainFile = File('lib/main.dart');
      expect(mainFile.existsSync(), isTrue, reason: 'main.dart should exist');

      final mainContent = mainFile.readAsStringSync();

      // Verify MultiProvider exists but doesn't include AuthProvider
      expect(mainContent, contains('MultiProvider'));
      expect(mainContent, contains('UserProvider()'));
      expect(mainContent, contains('WorkoutProvider()'));
      expect(mainContent, contains('NutritionProvider()'));

      // Verify no AuthProvider in the provider list
      expect(mainContent, isNot(contains('AuthProvider()')));
      expect(mainContent, isNot(contains('create: (_) => AuthProvider')));

      // Verify anonymous user initialization is present
      expect(mainContent, contains('userProvider.initialize()'));
    });
  });
}
