import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/anonymous_user.dart';

class LocalStorageService {
  static const String _anonymousUserKey = 'anonymous_user';
  static const String _userDataKey = 'user_data';
  static const String _sessionKey = 'session_data';
  static const String _dataVersionKey = 'data_version';
  static const String _lastSyncKey = 'last_sync';

  static const int _currentDataVersion = 1;

  static LocalStorageService? _instance;
  SharedPreferences? _prefs;

  LocalStorageService._();

  static LocalStorageService get instance {
    return _instance ??= LocalStorageService._();
  }

  Future<void> initialize() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _performDataConsistencyCheck();
  }

  Future<void> _ensureInitialized() async {
    if (_prefs == null) {
      await initialize();
    }
  }

  /// Perform data consistency checks on initialization
  Future<void> _performDataConsistencyCheck() async {
    try {
      // Check data version for migration needs
      final storedVersion = _prefs!.getInt(_dataVersionKey) ?? 0;
      if (storedVersion < _currentDataVersion) {
        await _migrateData(storedVersion, _currentDataVersion);
      }

      // Validate anonymous user data integrity
      await _validateAnonymousUserData();

      // Update last sync timestamp
      await _prefs!.setString(_lastSyncKey, DateTime.now().toIso8601String());
    } catch (e) {
      // Log error but don't fail initialization
      print('Data consistency check failed: $e');
    }
  }

  /// Validate anonymous user data integrity
  Future<void> _validateAnonymousUserData() async {
    try {
      final userJson = _prefs!.getString(_anonymousUserKey);
      if (userJson != null) {
        // Try to parse the user data to ensure it's valid
        final userMap = json.decode(userJson) as Map<String, dynamic>;
        final user = AnonymousUser.fromJson(userMap);

        // Validate required fields
        if (user.id.isEmpty || user.createdAt.isAfter(DateTime.now())) {
          throw Exception('Invalid user data detected');
        }
      }
    } catch (e) {
      // If user data is corrupted, remove it so a new user can be created
      await _prefs!.remove(_anonymousUserKey);
      print('Corrupted user data removed: $e');
    }
  }

  /// Migrate data between versions
  Future<void> _migrateData(int fromVersion, int toVersion) async {
    // For now, just update the version number
    // In future versions, add specific migration logic here
    await _prefs!.setInt(_dataVersionKey, toVersion);
  }

  /// Save anonymous user to local storage with error handling and backup
  Future<bool> saveAnonymousUser(AnonymousUser user) async {
    try {
      await _ensureInitialized();

      // Create backup of existing user data before saving
      final existingUserJson = _prefs!.getString(_anonymousUserKey);
      if (existingUserJson != null) {
        await _prefs!
            .setString('${_anonymousUserKey}_backup', existingUserJson);
      }

      final userJson = json.encode(user.toJson());
      final success = await _prefs!.setString(_anonymousUserKey, userJson);

      if (success) {
        // Update session data
        await _updateSessionData(user.id);
        return true;
      }

      return false;
    } catch (e) {
      // Try to restore from backup if save failed
      await _restoreUserFromBackup();
      return false;
    }
  }

  /// Load anonymous user from local storage with fallback handling
  Future<AnonymousUser?> loadAnonymousUser() async {
    try {
      await _ensureInitialized();
      final userJson = _prefs!.getString(_anonymousUserKey);

      if (userJson != null) {
        final userMap = json.decode(userJson) as Map<String, dynamic>;
        final user = AnonymousUser.fromJson(userMap);

        // Validate user data
        if (_isValidUser(user)) {
          await _updateSessionData(user.id);
          return user;
        } else {
          // Invalid user data, try backup
          return await _loadUserFromBackup();
        }
      }
      return null;
    } catch (e) {
      // Try to load from backup
      return await _loadUserFromBackup();
    }
  }

  /// Validate user data integrity
  bool _isValidUser(AnonymousUser user) {
    return user.id.isNotEmpty &&
        user.name.isNotEmpty &&
        user.createdAt
            .isBefore(DateTime.now().add(const Duration(minutes: 1))) &&
        user.updatedAt
            .isAfter(user.createdAt.subtract(const Duration(minutes: 1)));
  }

  /// Update session data for consistency tracking
  Future<void> _updateSessionData(String userId) async {
    try {
      final sessionData = {
        'userId': userId,
        'lastAccess': DateTime.now().toIso8601String(),
        'sessionId': DateTime.now().millisecondsSinceEpoch.toString(),
      };
      await _prefs!.setString(_sessionKey, json.encode(sessionData));
    } catch (e) {
      // Session data is not critical, so we don't fail on errors
      print('Failed to update session data: $e');
    }
  }

  /// Restore user from backup
  Future<AnonymousUser?> _loadUserFromBackup() async {
    try {
      final backupJson = _prefs!.getString('${_anonymousUserKey}_backup');
      if (backupJson != null) {
        final userMap = json.decode(backupJson) as Map<String, dynamic>;
        final user = AnonymousUser.fromJson(userMap);

        if (_isValidUser(user)) {
          // Restore the backup as the main user data
          await _prefs!.setString(_anonymousUserKey, backupJson);
          await _updateSessionData(user.id);
          return user;
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Restore user from backup (for save failures)
  Future<void> _restoreUserFromBackup() async {
    try {
      final backupJson = _prefs!.getString('${_anonymousUserKey}_backup');
      if (backupJson != null) {
        await _prefs!.setString(_anonymousUserKey, backupJson);
      }
    } catch (e) {
      // Ignore restore errors
    }
  }

  /// Check if anonymous user exists in storage
  Future<bool> hasAnonymousUser() async {
    try {
      await _ensureInitialized();
      return _prefs!.containsKey(_anonymousUserKey);
    } catch (e) {
      return false;
    }
  }

  /// Remove anonymous user from storage
  Future<bool> removeAnonymousUser() async {
    try {
      await _ensureInitialized();
      return await _prefs!.remove(_anonymousUserKey);
    } catch (e) {
      return false;
    }
  }

  /// Save generic user data (for workout, nutrition, etc.) with user context
  Future<bool> saveUserData(String key, Map<String, dynamic> data,
      {String? userId}) async {
    try {
      await _ensureInitialized();

      // Include user context and timestamp in the data
      final enrichedData = {
        ...data,
        'userId': userId,
        'savedAt': DateTime.now().toIso8601String(),
        'dataVersion': _currentDataVersion,
      };

      final dataJson = json.encode(enrichedData);
      final fullKey = userId != null
          ? '${_userDataKey}_${userId}_$key'
          : '${_userDataKey}_$key';

      return await _prefs!.setString(fullKey, dataJson);
    } catch (e) {
      return false;
    }
  }

  /// Load generic user data with user context validation
  Future<Map<String, dynamic>?> loadUserData(String key,
      {String? userId}) async {
    try {
      await _ensureInitialized();
      final fullKey = userId != null
          ? '${_userDataKey}_${userId}_$key'
          : '${_userDataKey}_$key';
      final dataJson = _prefs!.getString(fullKey);

      if (dataJson != null) {
        final data = json.decode(dataJson) as Map<String, dynamic>;

        // Validate user context if provided
        if (userId != null && data['userId'] != userId) {
          // Data belongs to different user, return null
          return null;
        }

        return data;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Get session information
  Future<Map<String, dynamic>?> getSessionData() async {
    try {
      await _ensureInitialized();
      final sessionJson = _prefs!.getString(_sessionKey);
      if (sessionJson != null) {
        return json.decode(sessionJson) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Check data consistency across app sessions
  Future<bool> isDataConsistent(String userId) async {
    try {
      final sessionData = await getSessionData();
      if (sessionData == null) return false;

      final sessionUserId = sessionData['userId'] as String?;
      return sessionUserId == userId;
    } catch (e) {
      return false;
    }
  }

  /// Get all user-specific data keys
  Future<List<String>> getUserDataKeys(String userId) async {
    try {
      await _ensureInitialized();
      final allKeys = _prefs!.getKeys();
      final userPrefix = '${_userDataKey}_${userId}_';

      return allKeys
          .where((key) => key.startsWith(userPrefix))
          .map((key) => key.substring(userPrefix.length))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Clear all user data (for reset scenarios)
  Future<bool> clearAllUserData({String? userId}) async {
    try {
      await _ensureInitialized();
      final keys = _prefs!.getKeys();

      if (userId != null) {
        // Clear only data for specific user
        final userDataKeys = keys.where((key) =>
            key.startsWith('${_userDataKey}_${userId}_') ||
            key == _anonymousUserKey);

        for (final key in userDataKeys) {
          await _prefs!.remove(key);
        }
      } else {
        // Clear all user data
        final userDataKeys = keys.where(
            (key) => key.startsWith(_userDataKey) || key == _anonymousUserKey);

        for (final key in userDataKeys) {
          await _prefs!.remove(key);
        }
      }

      // Clear session data
      await _prefs!.remove(_sessionKey);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Backup all user data to a single JSON structure
  Future<Map<String, dynamic>?> backupUserData(String userId) async {
    try {
      await _ensureInitialized();
      final backup = <String, dynamic>{};

      // Backup anonymous user
      final userJson = _prefs!.getString(_anonymousUserKey);
      if (userJson != null) {
        backup['anonymousUser'] = json.decode(userJson);
      }

      // Backup all user-specific data
      final userDataKeys = await getUserDataKeys(userId);
      final userData = <String, dynamic>{};

      for (final key in userDataKeys) {
        final data = await loadUserData(key, userId: userId);
        if (data != null) {
          userData[key] = data;
        }
      }

      backup['userData'] = userData;
      backup['backupTimestamp'] = DateTime.now().toIso8601String();
      backup['dataVersion'] = _currentDataVersion;

      return backup;
    } catch (e) {
      return null;
    }
  }

  /// Restore user data from backup
  Future<bool> restoreUserData(
      Map<String, dynamic> backup, String userId) async {
    try {
      await _ensureInitialized();

      // Validate backup structure
      if (!backup.containsKey('anonymousUser') ||
          !backup.containsKey('userData')) {
        return false;
      }

      // Restore anonymous user
      final userJson = json.encode(backup['anonymousUser']);
      await _prefs!.setString(_anonymousUserKey, userJson);

      // Restore user data
      final userData = backup['userData'] as Map<String, dynamic>;
      for (final entry in userData.entries) {
        await saveUserData(entry.key, entry.value as Map<String, dynamic>,
            userId: userId);
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Get all stored keys for debugging
  Future<Set<String>> getAllKeys() async {
    try {
      await _ensureInitialized();
      return _prefs!.getKeys();
    } catch (e) {
      return <String>{};
    }
  }
}
