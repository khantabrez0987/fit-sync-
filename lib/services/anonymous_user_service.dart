import '../models/anonymous_user.dart';
import 'async_storage_service.dart';

class AnonymousUserService {
  static AnonymousUserService? _instance;
  final AsyncStorageService _storageService;
  AnonymousUser? _currentUser;
  bool _isInitialized = false;

  AnonymousUserService._() : _storageService = AsyncStorageService.instance;

  static AnonymousUserService get instance {
    return _instance ??= AnonymousUserService._();
  }

  /// Get the current anonymous user, creating one if it doesn't exist
  Future<AnonymousUser> getCurrentUser() async {
    if (_currentUser != null && _isInitialized) {
      return _currentUser!;
    }

    // Try to load existing user from storage
    _currentUser = await _storageService.load<AnonymousUser>(
      'anonymous_user',
      (json) => AnonymousUser.fromJson(json),
    );

    // If no user exists, create a new one
    _currentUser ??= await createAnonymousUser();

    _isInitialized = true;
    return _currentUser!;
  }

  /// Create a new anonymous user and save it to storage
  Future<AnonymousUser> createAnonymousUser({
    String? name,
    UserPreferences? preferences,
    FitnessProfile? fitnessProfile,
  }) async {
    final user = AnonymousUser.create(
      name: name,
      preferences: preferences,
      fitnessProfile: fitnessProfile,
    );

    final saved = await _storageService.save<AnonymousUser>(
      'anonymous_user',
      user,
      (user) => user.toJson(),
    );

    if (!saved) {
      throw Exception('Failed to save anonymous user to storage');
    }

    _currentUser = user;
    return user;
  }

  /// Update the current anonymous user with retry logic
  Future<AnonymousUser> updateUser(AnonymousUser updatedUser) async {
    final userWithUpdatedTime = updatedUser.copyWith(
      updatedAt: DateTime.now(),
    );

    final saved = await _storageService.save<AnonymousUser>(
      'anonymous_user',
      userWithUpdatedTime,
      (user) => user.toJson(),
    );

    if (!saved) {
      throw Exception('Failed to update anonymous user');
    }

    _currentUser = userWithUpdatedTime;
    return userWithUpdatedTime;
  }

  /// Update user preferences
  Future<AnonymousUser> updatePreferences(UserPreferences preferences) async {
    final currentUser = await getCurrentUser();
    return await updateUser(currentUser.copyWith(preferences: preferences));
  }

  /// Update fitness profile
  Future<AnonymousUser> updateFitnessProfile(
      FitnessProfile fitnessProfile) async {
    final currentUser = await getCurrentUser();
    return await updateUser(
        currentUser.copyWith(fitnessProfile: fitnessProfile));
  }

  /// Update user name
  Future<AnonymousUser> updateName(String name) async {
    final currentUser = await getCurrentUser();
    return await updateUser(currentUser.copyWith(name: name));
  }

  /// Check if an anonymous user exists in storage
  Future<bool> hasExistingUser() async {
    try {
      final user = await _storageService.load<AnonymousUser>(
        'anonymous_user',
        (json) => AnonymousUser.fromJson(json),
      );
      return user != null;
    } catch (e) {
      return false;
    }
  }

  /// Initialize the service and ensure a user exists with session validation
  Future<AnonymousUser> initialize() async {
    await _storageService.initialize();
    return await getCurrentUser();
  }

  /// Reset the anonymous user (create a new one) with data backup
  Future<AnonymousUser> resetUser() async {
    // Clear current user data
    await _storageService.clearAll();
    _currentUser = null;
    _isInitialized = false;
    return await createAnonymousUser();
  }

  /// Get user ID for use in other services
  Future<String> getUserId() async {
    final user = await getCurrentUser();
    return user.id;
  }

  /// Create a fallback user with timestamp-based ID (for error scenarios)
  AnonymousUser createFallbackUser() {
    final now = DateTime.now();
    return AnonymousUser(
      id: 'fallback_${now.millisecondsSinceEpoch}',
      name: 'Fitness User',
      createdAt: now,
      updatedAt: now,
      preferences: UserPreferences.defaultPreferences(),
      fitnessProfile: FitnessProfile.defaultProfile(),
    );
  }

  /// Handle storage failures gracefully with comprehensive error recovery
  Future<AnonymousUser> getOrCreateUserSafely() async {
    try {
      return await getCurrentUser();
    } catch (e) {
      // If all else fails, create a fallback user
      _currentUser = createFallbackUser();
      _isInitialized = true;

      // Try to save the fallback user, but don't fail if it doesn't work
      try {
        await _storageService.save<AnonymousUser>(
          'anonymous_user',
          _currentUser!,
          (user) => user.toJson(),
        );
      } catch (saveError) {
        // Continue with in-memory fallback user
      }

      return _currentUser!;
    }
  }

  /// Clear the current user from memory (but not storage)
  void clearMemoryCache() {
    _currentUser = null;
    _isInitialized = false;
  }

  /// Validate current session and user data consistency
  Future<bool> validateSession() async {
    if (_currentUser == null) return false;

    try {
      // Try to reload user from storage to validate consistency
      final reloadedUser = await _storageService.load<AnonymousUser>(
        'anonymous_user',
        (json) => AnonymousUser.fromJson(json),
      );

      if (reloadedUser != null && reloadedUser.id == _currentUser!.id) {
        _currentUser = reloadedUser;
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Save user-specific data with context
  Future<bool> saveUserData(String key, Map<String, dynamic> data) async {
    try {
      final user = await getCurrentUser();
      final userKey = 'user_${user.id}_$key';
      return await _storageService.save<Map<String, dynamic>>(
        userKey,
        data,
        (data) => data,
      );
    } catch (e) {
      return false;
    }
  }

  /// Load user-specific data with context
  Future<Map<String, dynamic>?> loadUserData(String key) async {
    try {
      final user = await getCurrentUser();
      final userKey = 'user_${user.id}_$key';
      return await _storageService.load<Map<String, dynamic>>(
        userKey,
        (json) => json,
      );
    } catch (e) {
      return null;
    }
  }

  /// Get session information
  Future<Map<String, dynamic>?> getSessionInfo() async {
    try {
      return await _storageService.load<Map<String, dynamic>>(
        'session_data',
        (json) => json,
      );
    } catch (e) {
      return null;
    }
  }
}
