import 'package:flutter/material.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../services/exercise_service.dart';
import '../services/anonymous_user_service.dart';
import '../models/anonymous_user.dart';

class WorkoutProvider extends ChangeNotifier {
  final ExerciseService _exerciseService = ExerciseService();
  final AnonymousUserService _userService = AnonymousUserService.instance;

  List<Exercise> _exercises = [];
  List<Workout> _workouts = [];
  List<WorkoutSession> _workoutSessions = [];
  WorkoutSession? _currentSession;
  bool _isLoading = false;
  String? _error;
  AnonymousUser? _currentUser;
  bool _isInitialized = false;

  // Getters
  List<Exercise> get exercises => _exercises;
  List<Workout> get workouts => _workouts;
  List<WorkoutSession> get workoutSessions => _workoutSessions;
  WorkoutSession? get currentSession => _currentSession;
  bool get isLoading => _isLoading;
  String? get error => _error;
  AnonymousUser? get currentUser => _currentUser;
  bool get isInitialized => _isInitialized;

  // Initialize data
  Future<void> initialize() async {
    if (_isInitialized) return;

    _setLoading(true);
    try {
      // Get current user from service (should already be initialized)
      _currentUser = await _userService.getCurrentUser();

      await loadExercises();
      await loadWorkouts();
      await loadWorkoutSessions();
      _isInitialized = true;
    } catch (e) {
      _setError('Failed to initialize workout data: $e');
      // Continue with empty data rather than failing completely
      _isInitialized = true;
    } finally {
      _setLoading(false);
    }
  }

  // Load exercises
  Future<void> loadExercises() async {
    try {
      _exercises = await _exerciseService.getAllExercises();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load exercises: $e');
    }
  }

  // Load workouts
  Future<void> loadWorkouts() async {
    try {
      _workouts = await _exerciseService.getAllWorkouts();
      notifyListeners();
    } catch (e) {
      _setError('Failed to load workouts: $e');
    }
  }

  // Load workout sessions with user context
  Future<void> loadWorkoutSessions() async {
    try {
      // Load user-specific workout sessions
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
    } catch (e) {
      _setError('Failed to load workout sessions: $e');
    }
  }

  // Get exercises by category
  List<Exercise> getExercisesByCategory(String category) {
    return _exercises
        .where((exercise) =>
            exercise.category.toLowerCase() == category.toLowerCase())
        .toList();
  }

  // Get exercises by difficulty
  List<Exercise> getExercisesByDifficulty(String difficulty) {
    return _exercises
        .where((exercise) =>
            exercise.difficulty.toLowerCase() == difficulty.toLowerCase())
        .toList();
  }

  // Get exercises by muscle group
  List<Exercise> getExercisesByMuscleGroup(String muscleGroup) {
    return _exercises
        .where((exercise) => exercise.muscleGroups
            .toLowerCase()
            .contains(muscleGroup.toLowerCase()))
        .toList();
  }

  // Search exercises
  List<Exercise> searchExercises(String query) {
    if (query.isEmpty) return _exercises;
    return _exercises
        .where((exercise) =>
            exercise.name.toLowerCase().contains(query.toLowerCase()) ||
            exercise.description.toLowerCase().contains(query.toLowerCase()) ||
            exercise.muscleGroups.toLowerCase().contains(query.toLowerCase()))
        .toList();
  }

  // Start workout session
  Future<void> startWorkoutSession(String workoutId) async {
    try {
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
    } catch (e) {
      _setError('Failed to start workout session: $e');
    }
  }

  // Complete exercise set
  Future<void> completeExerciseSet(ExerciseSet exerciseSet) async {
    if (_currentSession != null) {
      _currentSession!.completedSets.add(exerciseSet);
      notifyListeners();
    }
  }

  // End workout session with persistence
  Future<void> endWorkoutSession() async {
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

      // Persist workout sessions with user context
      await _saveWorkoutSessions();

      _currentSession = null;
      notifyListeners();
    }
  }

  /// Save workout sessions to storage with user context
  Future<void> _saveWorkoutSessions() async {
    try {
      final sessionData = {
        'sessions':
            _workoutSessions.map((session) => session.toJson()).toList(),
        'lastUpdated': DateTime.now().toIso8601String(),
      };

      final success =
          await _userService.saveUserData('workout_sessions', sessionData);
      if (!success) {
        _setError('Failed to save workout sessions to storage');
      }
    } catch (e) {
      _setError('Error saving workout sessions: $e');
    }
  }

  // Calculate calories burned
  int _calculateCaloriesBurned() {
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
  }

  // Get today's workout sessions
  List<WorkoutSession> getTodaySessions() {
    final today = DateTime.now();
    return _workoutSessions
        .where((session) =>
            session.startTime.year == today.year &&
            session.startTime.month == today.month &&
            session.startTime.day == today.day)
        .toList();
  }

  // Get this week's workout sessions
  List<WorkoutSession> getThisWeekSessions() {
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 6));

    return _workoutSessions
        .where((session) =>
            session.startTime.isAfter(weekStart) &&
            session.startTime.isBefore(weekEnd))
        .toList();
  }

  // Get workout statistics
  Map<String, dynamic> getWorkoutStats() {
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
  }

  // Helper methods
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
