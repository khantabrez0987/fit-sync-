import 'package:flutter/material.dart';
import '../services/anonymous_user_service.dart';
import '../models/anonymous_user.dart';

class UserProvider extends ChangeNotifier {
  final AnonymousUserService _userService = AnonymousUserService.instance;

  AnonymousUser? _user;
  bool _isLoading = false;
  String? _error;
  bool _isInitialized = false;

  AnonymousUser? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isLoggedIn => _user != null;
  bool get isInitialized => _isInitialized;

  /// Initialize the provider asynchronously
  Future<void> initialize() async {
    if (_isInitialized) return;

    _setLoading(true);
    try {
      // Initialize anonymous user service first
      await _userService.initialize();
      await loadUser();
      // Validate session after loading user
      await validateUserSession();
      _isInitialized = true;
    } catch (e) {
      _setError('Failed to initialize user provider: $e');
      // Try to continue with fallback user
      try {
        _user = await _userService.getOrCreateUserSafely();
        _isInitialized = true;
        notifyListeners();
      } catch (fallbackError) {
        _setError('Failed to create fallback user: $fallbackError');
      }
    } finally {
      _setLoading(false);
    }
  }

  Future<void> loadUser() async {
    try {
      _user = await _userService.initialize();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load user: $e');
      // Try to get user safely as fallback
      try {
        _user = await _userService.getOrCreateUserSafely();
        notifyListeners();
      } catch (fallbackError) {
        _setError('Failed to create fallback user: $fallbackError');
      }
    }
  }

  /// Validate user session and data consistency
  Future<void> validateUserSession() async {
    if (_user == null) return;

    try {
      final isValid = await _userService.validateSession();
      if (!isValid) {
        // Session is invalid, try to reload user
        await loadUser();
      }
    } catch (e) {
      _setError('Session validation failed: $e');
    }
  }

  Future<void> updateUser(AnonymousUser updatedUser) async {
    _setLoading(true);
    try {
      _user = await _userService.updateUser(updatedUser);
      notifyListeners();
    } catch (e) {
      _setError('Failed to update user: $e');
    } finally {
      _setLoading(false);
    }
  }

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
  }

  Future<void> updatePreferences(UserPreferences preferences) async {
    _setLoading(true);
    try {
      _user = await _userService.updatePreferences(preferences);
      notifyListeners();
    } catch (e) {
      _setError('Failed to update preferences: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> updateName(String name) async {
    _setLoading(true);
    try {
      _user = await _userService.updateName(name);
      notifyListeners();
    } catch (e) {
      _setError('Failed to update name: $e');
    } finally {
      _setLoading(false);
    }
  }

  Future<void> resetUser() async {
    _setLoading(true);
    try {
      _user = await _userService.resetUser();
      notifyListeners();
    } catch (e) {
      _setError('Failed to reset user: $e');
    } finally {
      _setLoading(false);
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
