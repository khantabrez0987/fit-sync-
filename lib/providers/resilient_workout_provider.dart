import 'package:flutter/material.dart';
import '../services/resilient_provider.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../services/exercise_service.dart';
import '../services/anonymous_user_service.dart';
import '../models/anonymous_user.dart';

class ResilientWorkoutProvider extends ResilientProvider {
  final ExerciseService _exerciseService = ExerciseService();
  final AnonymousUserService _userService = AnonymousUserService.instance;

  List<Exercise> _exercises = [];
  List<Workout> _workouts = [];
  List<WorkoutSession> _workoutSessions = [];
  WorkoutSession? _currentSession;
  bool _isLoading = false;
  AnonymousUser? _currentUser;

  // Getters
  List<Exercise> get exercises => _exercises;
  List<Workout> get workouts => _workouts;
  List<WorkoutSession> get workoutSessions => _workoutSessions;
  WorkoutSession? get currentSession => _currentSession;
  bool get isLoading => _isLoading;
  AnonymousUser? get currentUser => _currentUser;

  @override
  Future<void> performInitialization() async {
    _setLoading(true);
    try {
      // Initialize user first
      _currentUser = await _userService.initialize();

      // Load data in parallel where possible
      await Future.wait([
        loadExercises(),
        loadWorkouts(),
        loadWorkoutSessions(),
      ]);
    } finally {
      _setLoading(false);
    }
  }

  @override
  Future<void> enableGracefulDegradation() async {
    // In degraded mode, provide minimal functionality
    _currentUser = await _userService.getOrCreateUserSafely();

    // Load basic exercises if possible
    await executeWithErrorIsolation(
      () => loadExercises(),
      'loadBasicExercises',
    );

    // Provide empty collections if loading fails
    _exercises = _exercises.isEmpty ? _getMinimalExercises() : _exercises;
    _workouts = _workouts.isEmpty ? _getMinimalWorkouts() : _workouts;
    _workoutSessions = [];

    notifyListeners();
  }

  /// Load exercises with error isolation
  Future<void> loadExercises() async {
    final result = await executeWithTimeout(
      () => _exerciseService.getAllExercises(),
      'loadExercises',
      const Duration(seconds: 10),
      fallbackValue: <Exercise>[],
    );

    if (result != null) {
      _exercises = result;
      notifyListeners();
    }
  }

  /// Load workouts with error isolation
  Future<void> loadWorkouts() async {
    final result = await executeWithTimeout(
      () => _exerciseService.getAllWorkouts(),
      'loadWorkouts',
      const Duration(seconds: 10),
      fallbackValue: <Workout>[],
    );

    if (result != null) {
      _workouts = result;
      notifyListeners();
    }
  }

  /// Load workout sessions with error isolation
  Future<void> loadWorkoutSessions() async {
    await executeWithErrorIsolation(
      () async {
        final userData = await _userService.loadUserData('workout_sessions');
        if (userData != null && userData['sessions'] != null) {
          final sessionsList = userData['sessions'] as List<dynamic>;
          _workoutSessions = sessionsList
              .map((sessionData) => WorkoutSession.fromJson(sessionData))
              .toList();
        } else {
          _workoutSessions = await _exerciseService.getWorkoutSessions();
        }
        notifyListeners();
      },
      'loadWorkoutSessions',
    );
  }

  /// Get exercises by category with error isolation
  List<Exercise> getExercisesByCategory(String category) {
    try {
      return _exercises
          .where((exercise) =>
              exercise.category.toLowerCase() == category.toLowerCase())
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Get exercises by difficulty with error isolation
  List<Exercise> getExercisesByDifficulty(String difficulty) {
    try {
      return _exercises
          .where((exercise) =>
              exercise.difficulty.toLowerCase() == difficulty.toLowerCase())
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Get exercises by muscle group with error isolation
  List<Exercise> getExercisesByMuscleGroup(String muscleGroup) {
    try {
      return _exercises
          .where((exercise) => exercise.muscleGroups
              .toLowerCase()
              .contains(muscleGroup.toLowerCase()))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Search exercises with error isolation
  List<Exercise> searchExercises(String query) {
    try {
      if (query.isEmpty) return _exercises;
      return _exercises
          .where((exercise) =>
              exercise.name.toLowerCase().contains(query.toLowerCase()) ||
              exercise.description
                  .toLowerCase()
                  .contains(query.toLowerCase()) ||
              exercise.muscleGroups.toLowerCase().contains(query.toLowerCase()))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Start workout session with error isolation
  Future<void> startWorkoutSession(String workoutId) async {
    await executeWithErrorIsolation(
      () async {
        final workout = _workouts.firstWhere((w) => w.id == workoutId);
        _currentSession = WorkoutSession(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          workoutId: workoutId,
          workoutName: workout.name,
          startTime: DateTime.now(),
          duration: 0,
          caloriesBurned: 0,
          completedSets: [],
          notes: '',
          isCompleted: false,
        );
        notifyListeners();
      },
      'startWorkoutSession',
    );
  }

  /// Complete exercise set with error isolation
  Future<void> completeExerciseSet(ExerciseSet exerciseSet) async {
    await executeWithErrorIsolation(
      () async {
        if (_currentSession != null) {
          _currentSession!.completedSets.add(exerciseSet);
          notifyListeners();
        }
      },
      'completeExerciseSet',
    );
  }

  /// End workout session with error isolation and persistence
  Future<void> endWorkoutSession() async {
    await executeWithErrorIsolation(
      () async {
        if (_currentSession != null) {
          _currentSession = WorkoutSession(
            id: _currentSession!.id,
            workoutId: _currentSession!.workoutId,
            workoutName: _currentSession!.workoutName,
            startTime: _currentSession!.startTime,
            endTime: DateTime.now(),
            duration:
                DateTime.now().difference(_currentSession!.startTime).inMinutes,
            caloriesBurned: _calculateCaloriesBurned(),
            completedSets: _currentSession!.completedSets,
            notes: _currentSession!.notes,
            isCompleted: true,
          );

          _workoutSessions.add(_currentSession!);
          await _saveWorkoutSessions();
          _currentSession = null;
          notifyListeners();
        }
      },
      'endWorkoutSession',
    );
  }

  /// Save workout sessions with error isolation
  Future<void> _saveWorkoutSessions() async {
    await executeWithTimeout(
      () async {
        final sessionData = {
          'sessions':
              _workoutSessions.map((session) => session.toJson()).toList(),
          'lastUpdated': DateTime.now().toIso8601String(),
        };

        final success =
            await _userService.saveUserData('workout_sessions', sessionData);
        if (!success) {
          throw Exception('Failed to save workout sessions to storage');
        }
      },
      'saveWorkoutSessions',
      const Duration(seconds: 5),
    );
  }

  /// Calculate calories burned with error isolation
  int _calculateCaloriesBurned() {
    try {
      if (_currentSession == null) return 0;

      int totalCalories = 0;
      for (final set in _currentSession!.completedSets) {
        final exercise = _exercises.firstWhere((e) => e.id == set.exerciseId);
        if (exercise.caloriesPerMinute != null) {
          totalCalories +=
              (exercise.caloriesPerMinute! * (set.duration / 60)).round();
        }
      }
      return totalCalories;
    } catch (e) {
      return 0; // Return 0 if calculation fails
    }
  }

  /// Get today's sessions with error isolation
  List<WorkoutSession> getTodaySessions() {
    try {
      final today = DateTime.now();
      return _workoutSessions
          .where((session) =>
              session.startTime.year == today.year &&
              session.startTime.month == today.month &&
              session.startTime.day == today.day)
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Get this week's sessions with error isolation
  List<WorkoutSession> getThisWeekSessions() {
    try {
      final now = DateTime.now();
      final weekStart = now.subtract(Duration(days: now.weekday - 1));
      final weekEnd = weekStart.add(const Duration(days: 6));

      return _workoutSessions
          .where((session) =>
              session.startTime.isAfter(weekStart) &&
              session.startTime.isBefore(weekEnd))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Get workout statistics with error isolation
  Map<String, dynamic> getWorkoutStats() {
    try {
      final thisWeekSessions = getThisWeekSessions();
      final totalDuration =
          thisWeekSessions.fold(0, (sum, session) => sum + session.duration);
      final totalCalories = thisWeekSessions.fold(
          0, (sum, session) => sum + session.caloriesBurned);

      return {
        'sessionsThisWeek': thisWeekSessions.length,
        'totalDuration': totalDuration,
        'totalCalories': totalCalories,
        'averageDuration': thisWeekSessions.isNotEmpty
            ? totalDuration / thisWeekSessions.length
            : 0,
      };
    } catch (e) {
      return {
        'sessionsThisWeek': 0,
        'totalDuration': 0,
        'totalCalories': 0,
        'averageDuration': 0,
      };
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  /// Provide minimal exercises for degraded mode
  List<Exercise> _getMinimalExercises() {
    return [
      Exercise(
        id: 'basic_1',
        name: 'Push-ups',
        description: 'Basic bodyweight exercise',
        category: 'Strength',
        difficulty: 'Beginner',
        muscleGroups: 'Chest, Arms',
        equipment: 'None',
        instructions: ['Start in plank position', 'Lower body', 'Push up'],
        tips: [],
        caloriesPerMinute: 8,
      ),
      Exercise(
        id: 'basic_2',
        name: 'Squats',
        description: 'Basic leg exercise',
        category: 'Strength',
        difficulty: 'Beginner',
        muscleGroups: 'Legs, Glutes',
        equipment: 'None',
        instructions: ['Stand with feet apart', 'Lower into squat', 'Stand up'],
        tips: [],
        caloriesPerMinute: 6,
      ),
    ];
  }

  /// Provide minimal workouts for degraded mode
  List<Workout> _getMinimalWorkouts() {
    final now = DateTime.now();
    return [
      Workout(
        id: 'basic_workout_1',
        name: 'Basic Bodyweight',
        description: 'Simple bodyweight exercises',
        category: 'Strength',
        difficulty: 'Beginner',
        estimatedDuration: 15,
        exercises: [],
        imageUrl: null,
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }
}
