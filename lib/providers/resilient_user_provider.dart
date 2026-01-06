import 'package:flutter/material.dart';
import '../services/resilient_provider.dart';
import '../services/anonymous_user_service.dart';
import '../models/anonymous_user.dart';

class ResilientUserProvider extends ResilientProvider {
  final AnonymousUserService _userService = AnonymousUserService.instance;

  AnonymousUser? _user;
  bool _isLoading = false;

  AnonymousUser? get user => _user;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _user != null;

  @override
  Future<void> performInitialization() async {
    _setLoading(true);
    try {
      _user = await _userService.initialize();
      await validateUserSession();
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  @override
  Future<void> enableGracefulDegradation() async {
    // In degraded mode, create a minimal anonymous user
    try {
      _user = await _userService.getOrCreateUserSafely();
      notifyListeners();
    } catch (e) {
      // Create absolute minimal user as last resort
      _user = AnonymousUser.create();
      notifyListeners();
    }
  }

  /// Validate user session with error isolation
  Future<void> validateUserSession() async {
    if (_user == null) return;

    await executeWithErrorIsolation(
      () async {
        final isValid = await _userService.validateSession();
        if (!isValid) {
          await loadUser();
        }
      },
      'validateUserSession',
    );
  }

  /// Load user with error isolation
  Future<void> loadUser() async {
    await executeWithErrorIsolation(
      () async {
        _setLoading(true);
        _user = await _userService.initialize();
        notifyListeners();
      },
      'loadUser',
      fallbackValue: null,
    );
    _setLoading(false);
  }

  /// Update user with timeout and error handling
  Future<void> updateUser(AnonymousUser updatedUser) async {
    final result = await executeWithTimeout(
      () => _userService.updateUser(updatedUser),
      'updateUser',
      const Duration(seconds: 10),
      fallbackValue: _user,
    );

    if (result != null) {
      _user = result;
      notifyListeners();
    }
  }

  /// Update profile with error isolation
  Future<void> updateProfile({
    String? name,
    double? weight,
    double? height,
    String? fitnessLevel,
    List<String>? goals,
    String? gender,
    DateTime? dateOfBirth,
  }) async {
    if (_user == null) return;

    await executeWithErrorIsolation(
      () async {
        final updatedFitnessProfile = _user!.fitnessProfile.copyWith(
          weight: weight,
          height: height,
          fitnessLevel: fitnessLevel,
          goals: goals,
          gender: gender,
          dateOfBirth: dateOfBirth,
        );

        final updatedUser = _user!.copyWith(
          name: name ?? _user!.name,
          fitnessProfile: updatedFitnessProfile,
        );

        await updateUser(updatedUser);
      },
      'updateProfile',
    );
  }

  /// Update preferences with error isolation
  Future<void> updatePreferences(UserPreferences preferences) async {
    final result = await executeWithTimeout(
      () => _userService.updatePreferences(preferences),
      'updatePreferences',
      const Duration(seconds: 5),
      fallbackValue: _user,
    );

    if (result != null) {
      _user = result;
      notifyListeners();
    }
  }

  /// Update name with error isolation
  Future<void> updateName(String name) async {
    final result = await executeWithTimeout(
      () => _userService.updateName(name),
      'updateName',
      const Duration(seconds: 5),
      fallbackValue: _user,
    );

    if (result != null) {
      _user = result;
      notifyListeners();
    }
  }

  /// Reset user with error isolation
  Future<void> resetUser() async {
    final result = await executeWithTimeout(
      () => _userService.resetUser(),
      'resetUser',
      const Duration(seconds: 10),
      fallbackValue: _user,
    );

    if (result != null) {
      _user = result;
      notifyListeners();
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }
}
