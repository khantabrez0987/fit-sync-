import 'package:flutter/material.dart';
import '../services/resilient_provider.dart';
import '../models/nutrition.dart';
import '../services/anonymous_user_service.dart';
import '../models/anonymous_user.dart';

class ResilientNutritionProvider extends ResilientProvider {
  final AnonymousUserService _userService = AnonymousUserService.instance;

  List<FoodItem> _foodItems = [];
  List<Meal> _meals = [];
  List<NutritionLog> _nutritionLogs = [];
  UserNutritionGoals _goals = UserNutritionGoals.defaultGoals();
  bool _isLoading = false;
  AnonymousUser? _currentUser;

  // Getters
  List<FoodItem> get foodItems => _foodItems;
  List<Meal> get meals => _meals;
  List<NutritionLog> get nutritionLogs => _nutritionLogs;
  UserNutritionGoals get goals => _goals;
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
        loadFoodItems(),
        loadMeals(),
        loadNutritionLogs(),
      ]);
    } finally {
      _setLoading(false);
    }
  }

  @override
  Future<void> enableGracefulDegradation() async {
    // In degraded mode, provide minimal functionality
    _currentUser = await _userService.getOrCreateUserSafely();

    // Provide basic food items and meals
    _foodItems = _getDefaultFoodItems();
    _meals = _getDefaultMeals();
    _nutritionLogs = [];
    _goals = UserNutritionGoals.defaultGoals();

    notifyListeners();
  }

  /// Load food items with error isolation
  Future<void> loadFoodItems() async {
    await executeWithErrorIsolation(
      () async {
        _foodItems = _getDefaultFoodItems();
        notifyListeners();
      },
      'loadFoodItems',
    );
  }

  /// Load meals with error isolation
  Future<void> loadMeals() async {
    await executeWithErrorIsolation(
      () async {
        _meals = _getDefaultMeals();
        notifyListeners();
      },
      'loadMeals',
    );
  }

  /// Load nutrition logs with error isolation
  Future<void> loadNutritionLogs() async {
    await executeWithErrorIsolation(
      () async {
        // Load user-specific nutrition logs
        final userData = await _userService.loadUserData('nutrition_logs');
        if (userData != null && userData['logs'] != null) {
          final logsList = userData['logs'] as List<dynamic>;
          _nutritionLogs = logsList
              .map((logData) => NutritionLog.fromJson(logData))
              .toList();
        } else {
          _nutritionLogs = _getDefaultNutritionLogs();
        }

        // Load user-specific nutrition goals
        final goalsData = await _userService.loadUserData('nutrition_goals');
        if (goalsData != null && goalsData['goals'] != null) {
          _goals = UserNutritionGoals.fromJson(goalsData['goals']);
        }

        notifyListeners();
      },
      'loadNutritionLogs',
    );
  }

  /// Get today's nutrition log with error isolation
  NutritionLog? getTodayLog() {
    try {
      final today = DateTime.now();
      return _nutritionLogs.firstWhere((log) =>
          log.date.year == today.year &&
          log.date.month == today.month &&
          log.date.day == today.day);
    } catch (e) {
      return null;
    }
  }

  /// Add water to today's log with error isolation and persistence
  Future<void> addWaterToLog(double amount) async {
    await executeWithErrorIsolation(
      () async {
        final today = DateTime.now();

        // Find or create today's log
        NutritionLog? todayLog = getTodayLog();
        bool isNewLog = false;
        if (todayLog == null) {
          todayLog = NutritionLog(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            date: today,
            meals: [],
            totalCalories: 0,
            totalProtein: 0,
            totalCarbs: 0,
            totalFat: 0,
            waterIntake: 0,
          );
          _nutritionLogs.add(todayLog);
          isNewLog = true;
        }

        // Add water to the log
        final newWaterIntake = todayLog.waterIntake + amount;

        // Create new NutritionLog with updated water intake
        final updatedLog = NutritionLog(
          id: todayLog.id,
          date: todayLog.date,
          meals: todayLog.meals,
          totalCalories: todayLog.totalCalories,
          totalProtein: todayLog.totalProtein,
          totalCarbs: todayLog.totalCarbs,
          totalFat: todayLog.totalFat,
          waterIntake: newWaterIntake,
        );

        // Replace the old log with the new one
        if (!isNewLog) {
          final logIndex =
              _nutritionLogs.indexWhere((log) => log.id == todayLog!.id);
          if (logIndex != -1) {
            _nutritionLogs[logIndex] = updatedLog;
          }
        } else {
          _nutritionLogs[_nutritionLogs.length - 1] = updatedLog;
        }

        // Persist nutrition logs with user context
        await _saveNutritionLogs();
        notifyListeners();
      },
      'addWaterToLog',
    );
  }

  /// Add manual calorie entry with error isolation
  Future<void> addManualCalorieEntry(
      int calories, String mealType, String description) async {
    await executeWithErrorIsolation(
      () async {
        final today = DateTime.now();

        // Find or create today's log
        NutritionLog? todayLog = getTodayLog();
        bool isNewLog = false;
        if (todayLog == null) {
          todayLog = NutritionLog(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            date: today,
            meals: [],
            totalCalories: 0,
            totalProtein: 0,
            totalCarbs: 0,
            totalFat: 0,
            waterIntake: 0,
          );
          _nutritionLogs.add(todayLog);
          isNewLog = true;
        }

        // Create manual food entry
        final foodEntry = FoodEntry(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          foodId: 'manual_${DateTime.now().millisecondsSinceEpoch}',
          foodName: description,
          quantity: 1.0,
          unit: 'serving',
          calories: calories,
          protein: 0,
          carbs: 0,
          fat: 0,
          mealType: mealType,
          loggedAt: DateTime.now(),
        );

        // Create new meals list with the added food
        final updatedMeals = List<FoodEntry>.from(todayLog.meals)
          ..add(foodEntry);

        // Calculate totals
        final totalCalories =
            updatedMeals.fold(0, (sum, meal) => sum + meal.calories);
        final totalProtein =
            updatedMeals.fold(0.0, (sum, meal) => sum + meal.protein);
        final totalCarbs =
            updatedMeals.fold(0.0, (sum, meal) => sum + meal.carbs);
        final totalFat = updatedMeals.fold(0.0, (sum, meal) => sum + meal.fat);

        // Create new NutritionLog with updated data
        final updatedLog = NutritionLog(
          id: todayLog.id,
          date: todayLog.date,
          meals: updatedMeals,
          totalCalories: totalCalories,
          totalProtein: totalProtein,
          totalCarbs: totalCarbs,
          totalFat: totalFat,
          waterIntake: todayLog.waterIntake,
        );

        // Replace the old log with the new one
        if (!isNewLog) {
          final logIndex =
              _nutritionLogs.indexWhere((log) => log.id == todayLog!.id);
          if (logIndex != -1) {
            _nutritionLogs[logIndex] = updatedLog;
          }
        } else {
          _nutritionLogs[_nutritionLogs.length - 1] = updatedLog;
        }

        notifyListeners();
      },
      'addManualCalorieEntry',
    );
  }

  /// Calculate recipe calories with error isolation
  Map<String, double> calculateRecipeCalories(
      List<Map<String, dynamic>> ingredients) {
    try {
      double totalCalories = 0;
      double totalProtein = 0;
      double totalCarbs = 0;
      double totalFat = 0;

      for (final ingredient in ingredients) {
        final foodId = ingredient['foodId'] as String;
        final quantity = ingredient['quantity'] as double;

        try {
          final food = _foodItems.firstWhere((f) => f.id == foodId);
          totalCalories += food.caloriesPerUnit * quantity;
          totalProtein += food.proteinPerUnit * quantity;
          totalCarbs += food.carbsPerUnit * quantity;
          totalFat += food.fatPerUnit * quantity;
        } catch (e) {
          // Skip if food not found
          continue;
        }
      }

      return {
        'calories': totalCalories,
        'protein': totalProtein,
        'carbs': totalCarbs,
        'fat': totalFat,
      };
    } catch (e) {
      return {
        'calories': 0.0,
        'protein': 0.0,
        'carbs': 0.0,
        'fat': 0.0,
      };
    }
  }

  /// Get activity calories with error isolation
  Map<String, int> getActivityCalories() {
    try {
      return {
        'Walking (3 mph)': 4,
        'Running (6 mph)': 10,
        'Cycling (12 mph)': 8,
        'Swimming': 7,
        'Weight Training': 5,
        'Yoga': 3,
        'Dancing': 6,
        'Basketball': 8,
        'Tennis': 7,
        'Soccer': 9,
      };
    } catch (e) {
      return {};
    }
  }

  /// Add food to today's log with error isolation
  Future<void> addFoodToLog(
      String foodId, double quantity, String mealType) async {
    await executeWithErrorIsolation(
      () async {
        final food = _foodItems.firstWhere((f) => f.id == foodId);
        final today = DateTime.now();

        // Find or create today's log
        NutritionLog? todayLog = getTodayLog();
        bool isNewLog = false;
        if (todayLog == null) {
          todayLog = NutritionLog(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            date: today,
            meals: [],
            totalCalories: 0,
            totalProtein: 0,
            totalCarbs: 0,
            totalFat: 0,
            waterIntake: 0,
          );
          _nutritionLogs.add(todayLog);
          isNewLog = true;
        }

        // Add food to the log
        final foodEntry = FoodEntry(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          foodId: foodId,
          foodName: food.name,
          quantity: quantity,
          unit: food.unit,
          calories: (food.caloriesPerUnit * quantity).round(),
          protein: (food.proteinPerUnit * quantity).roundToDouble(),
          carbs: (food.carbsPerUnit * quantity).roundToDouble(),
          fat: (food.fatPerUnit * quantity).roundToDouble(),
          mealType: mealType,
          loggedAt: DateTime.now(),
        );

        // Create new meals list with the added food
        final updatedMeals = List<FoodEntry>.from(todayLog.meals)
          ..add(foodEntry);

        // Calculate totals
        final totalCalories =
            updatedMeals.fold(0, (sum, meal) => sum + meal.calories);
        final totalProtein =
            updatedMeals.fold(0.0, (sum, meal) => sum + meal.protein);
        final totalCarbs =
            updatedMeals.fold(0.0, (sum, meal) => sum + meal.carbs);
        final totalFat = updatedMeals.fold(0.0, (sum, meal) => sum + meal.fat);

        // Create new NutritionLog with updated data
        final updatedLog = NutritionLog(
          id: todayLog.id,
          date: todayLog.date,
          meals: updatedMeals,
          totalCalories: totalCalories,
          totalProtein: totalProtein,
          totalCarbs: totalCarbs,
          totalFat: totalFat,
          waterIntake: todayLog.waterIntake,
        );

        // Replace the old log with the new one
        if (!isNewLog) {
          final logIndex =
              _nutritionLogs.indexWhere((log) => log.id == todayLog!.id);
          if (logIndex != -1) {
            _nutritionLogs[logIndex] = updatedLog;
          }
        } else {
          _nutritionLogs[_nutritionLogs.length - 1] = updatedLog;
        }

        notifyListeners();
      },
      'addFoodToLog',
    );
  }

  /// Update nutrition goals with error isolation and persistence
  void updateGoals(UserNutritionGoals newGoals) {
    executeWithErrorIsolation(
      () async {
        _goals = newGoals;
        await _saveNutritionGoals();
        notifyListeners();
      },
      'updateGoals',
    );
  }

  /// Save nutrition logs with error isolation
  Future<void> _saveNutritionLogs() async {
    await executeWithTimeout(
      () async {
        final logData = {
          'logs': _nutritionLogs.map((log) => log.toJson()).toList(),
          'lastUpdated': DateTime.now().toIso8601String(),
        };

        final success =
            await _userService.saveUserData('nutrition_logs', logData);
        if (!success) {
          throw Exception('Failed to save nutrition logs to storage');
        }
      },
      'saveNutritionLogs',
      const Duration(seconds: 5),
    );
  }

  /// Save nutrition goals with error isolation
  Future<void> _saveNutritionGoals() async {
    await executeWithTimeout(
      () async {
        final goalsData = {
          'goals': _goals.toJson(),
          'lastUpdated': DateTime.now().toIso8601String(),
        };

        final success =
            await _userService.saveUserData('nutrition_goals', goalsData);
        if (!success) {
          throw Exception('Failed to save nutrition goals to storage');
        }
      },
      'saveNutritionGoals',
      const Duration(seconds: 5),
    );
  }

  /// Get nutrition progress with error isolation
  Map<String, dynamic> getNutritionProgress() {
    try {
      final todayLog = getTodayLog();
      if (todayLog == null) {
        return {
          'calories': {
            'consumed': 0,
            'goal': _goals.dailyCalories,
            'percentage': 0.0
          },
          'protein': {
            'consumed': 0,
            'goal': _goals.dailyProtein,
            'percentage': 0.0
          },
          'carbs': {
            'consumed': 0,
            'goal': _goals.dailyCarbs,
            'percentage': 0.0
          },
          'fat': {'consumed': 0, 'goal': _goals.dailyFat, 'percentage': 0.0},
          'water': {
            'consumed': 0,
            'goal': _goals.dailyWater,
            'percentage': 0.0
          },
        };
      }

      return {
        'calories': {
          'consumed': todayLog.totalCalories,
          'goal': _goals.dailyCalories,
          'percentage': (todayLog.totalCalories / _goals.dailyCalories * 100)
              .clamp(0, 100),
        },
        'protein': {
          'consumed': todayLog.totalProtein,
          'goal': _goals.dailyProtein,
          'percentage':
              (todayLog.totalProtein / _goals.dailyProtein * 100).clamp(0, 100),
        },
        'carbs': {
          'consumed': todayLog.totalCarbs,
          'goal': _goals.dailyCarbs,
          'percentage':
              (todayLog.totalCarbs / _goals.dailyCarbs * 100).clamp(0, 100),
        },
        'fat': {
          'consumed': todayLog.totalFat,
          'goal': _goals.dailyFat,
          'percentage':
              (todayLog.totalFat / _goals.dailyFat * 100).clamp(0, 100),
        },
        'water': {
          'consumed': todayLog.waterIntake,
          'goal': _goals.dailyWater,
          'percentage':
              (todayLog.waterIntake / _goals.dailyWater * 100).clamp(0, 100),
        },
      };
    } catch (e) {
      return {
        'calories': {'consumed': 0, 'goal': 2000, 'percentage': 0.0},
        'protein': {'consumed': 0, 'goal': 150, 'percentage': 0.0},
        'carbs': {'consumed': 0, 'goal': 250, 'percentage': 0.0},
        'fat': {'consumed': 0, 'goal': 65, 'percentage': 0.0},
        'water': {'consumed': 0, 'goal': 8, 'percentage': 0.0},
      };
    }
  }

  /// Search food items with error isolation
  List<FoodItem> searchFoodItems(String query) {
    try {
      if (query.isEmpty) return _foodItems;
      return _foodItems
          .where((food) =>
              food.name.toLowerCase().contains(query.toLowerCase()) ||
              food.category.toLowerCase().contains(query.toLowerCase()))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Get food items by category with error isolation
  List<FoodItem> getFoodItemsByCategory(String category) {
    try {
      return _foodItems
          .where(
              (food) => food.category.toLowerCase() == category.toLowerCase())
          .toList();
    } catch (e) {
      return [];
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  // Default data methods
  List<FoodItem> _getDefaultFoodItems() {
    return [
      FoodItem(
        id: '1',
        name: 'Chicken Breast',
        category: 'Protein',
        caloriesPerUnit: 165,
        proteinPerUnit: 31,
        carbsPerUnit: 0,
        fatPerUnit: 3.6,
        unit: '100g',
        description: 'Lean protein source',
      ),
      FoodItem(
        id: '2',
        name: 'Brown Rice',
        category: 'Carbs',
        caloriesPerUnit: 111,
        proteinPerUnit: 2.6,
        carbsPerUnit: 23,
        fatPerUnit: 0.9,
        unit: '100g',
        description: 'Whole grain carbohydrate',
      ),
      FoodItem(
        id: '3',
        name: 'Avocado',
        category: 'Healthy Fats',
        caloriesPerUnit: 160,
        proteinPerUnit: 2,
        carbsPerUnit: 9,
        fatPerUnit: 15,
        unit: '100g',
        description: 'Healthy monounsaturated fats',
      ),
      FoodItem(
        id: '4',
        name: 'Banana',
        category: 'Fruits',
        caloriesPerUnit: 89,
        proteinPerUnit: 1.1,
        carbsPerUnit: 23,
        fatPerUnit: 0.3,
        unit: '100g',
        description: 'Natural energy source',
      ),
      FoodItem(
        id: '5',
        name: 'Greek Yogurt',
        category: 'Dairy',
        caloriesPerUnit: 59,
        proteinPerUnit: 10,
        carbsPerUnit: 3.6,
        fatPerUnit: 0.4,
        unit: '100g',
        description: 'High protein dairy product',
      ),
    ];
  }

  List<Meal> _getDefaultMeals() {
    return [
      Meal(
        id: '1',
        name: 'Breakfast',
        description: 'Start your day right',
        imageUrl: null,
        foods: [],
      ),
      Meal(
        id: '2',
        name: 'Lunch',
        description: 'Midday fuel',
        imageUrl: null,
        foods: [],
      ),
      Meal(
        id: '3',
        name: 'Dinner',
        description: 'Evening meal',
        imageUrl: null,
        foods: [],
      ),
      Meal(
        id: '4',
        name: 'Snacks',
        description: 'Healthy snacks',
        imageUrl: null,
        foods: [],
      ),
    ];
  }

  List<NutritionLog> _getDefaultNutritionLogs() {
    return [];
  }
}
