import 'package:uuid/uuid.dart';

class AnonymousUser {
  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final UserPreferences preferences;
  final FitnessProfile fitnessProfile;

  AnonymousUser({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.preferences,
    required this.fitnessProfile,
  });

  factory AnonymousUser.create({
    String? name,
    UserPreferences? preferences,
    FitnessProfile? fitnessProfile,
  }) {
    final now = DateTime.now();
    return AnonymousUser(
      id: const Uuid().v4(),
      name: name ?? 'Fitness User',
      createdAt: now,
      updatedAt: now,
      preferences: preferences ?? UserPreferences.defaultPreferences(),
      fitnessProfile: fitnessProfile ?? FitnessProfile.defaultProfile(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'preferences': preferences.toJson(),
      'fitnessProfile': fitnessProfile.toJson(),
    };
  }

  factory AnonymousUser.fromJson(Map<String, dynamic> json) {
    return AnonymousUser(
      id: json['id'],
      name: json['name'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt: DateTime.parse(json['updatedAt']),
      preferences: UserPreferences.fromJson(json['preferences']),
      fitnessProfile: FitnessProfile.fromJson(json['fitnessProfile']),
    );
  }

  AnonymousUser copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    DateTime? updatedAt,
    UserPreferences? preferences,
    FitnessProfile? fitnessProfile,
  }) {
    return AnonymousUser(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      preferences: preferences ?? this.preferences,
      fitnessProfile: fitnessProfile ?? this.fitnessProfile,
    );
  }

  // Computed properties for compatibility with existing User model
  double? get bmi {
    if (fitnessProfile.height != null && fitnessProfile.weight != null) {
      final heightInM = fitnessProfile.height! / 100;
      return fitnessProfile.weight! / (heightInM * heightInM);
    }
    return null;
  }

  String get bmiCategory {
    final bmiValue = bmi;
    if (bmiValue == null) return 'Unknown';
    if (bmiValue < 18.5) return 'Underweight';
    if (bmiValue < 25) return 'Normal';
    if (bmiValue < 30) return 'Overweight';
    return 'Obese';
  }
}

class UserPreferences {
  final String theme;
  final String units;
  final bool notifications;

  UserPreferences({
    required this.theme,
    required this.units,
    required this.notifications,
  });

  factory UserPreferences.defaultPreferences() {
    return UserPreferences(
      theme: 'system',
      units: 'metric',
      notifications: true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'theme': theme,
      'units': units,
      'notifications': notifications,
    };
  }

  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    return UserPreferences(
      theme: json['theme'] ?? 'system',
      units: json['units'] ?? 'metric',
      notifications: json['notifications'] ?? true,
    );
  }

  UserPreferences copyWith({
    String? theme,
    String? units,
    bool? notifications,
  }) {
    return UserPreferences(
      theme: theme ?? this.theme,
      units: units ?? this.units,
      notifications: notifications ?? this.notifications,
    );
  }
}

class FitnessProfile {
  final double? height;
  final double? weight;
  final String fitnessLevel;
  final List<String> goals;
  final DateTime? dateOfBirth;
  final String? gender;

  FitnessProfile({
    this.height,
    this.weight,
    required this.fitnessLevel,
    required this.goals,
    this.dateOfBirth,
    this.gender,
  });

  factory FitnessProfile.defaultProfile() {
    return FitnessProfile(
      fitnessLevel: 'beginner',
      goals: [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'height': height,
      'weight': weight,
      'fitnessLevel': fitnessLevel,
      'goals': goals,
      'dateOfBirth': dateOfBirth?.toIso8601String(),
      'gender': gender,
    };
  }

  factory FitnessProfile.fromJson(Map<String, dynamic> json) {
    return FitnessProfile(
      height: json['height']?.toDouble(),
      weight: json['weight']?.toDouble(),
      fitnessLevel: json['fitnessLevel'] ?? 'beginner',
      goals: List<String>.from(json['goals'] ?? []),
      dateOfBirth: json['dateOfBirth'] != null
          ? DateTime.parse(json['dateOfBirth'])
          : null,
      gender: json['gender'],
    );
  }

  FitnessProfile copyWith({
    double? height,
    double? weight,
    String? fitnessLevel,
    List<String>? goals,
    DateTime? dateOfBirth,
    String? gender,
  }) {
    return FitnessProfile(
      height: height ?? this.height,
      weight: weight ?? this.weight,
      fitnessLevel: fitnessLevel ?? this.fitnessLevel,
      goals: goals ?? this.goals,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
    );
  }
}
