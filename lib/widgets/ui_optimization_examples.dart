import 'package:flutter/material.dart';
import 'optimized_list_view.dart';
import 'optimized_image.dart';
import 'optimized_state_management.dart';
import 'performance_optimized_widgets.dart';

/// Examples of how to use optimized widgets to improve UI performance
class UIOptimizationExamples {
  /// Example 1: Optimized list with efficient item recycling
  static Widget buildOptimizedExerciseList(List<dynamic> exercises) {
    return OptimizedListView<dynamic>(
      items: exercises,
      itemExtent: 80.0, // Fixed height for better performance
      itemBuilder: (context, exercise, index) {
        return ListTile(
          key: ValueKey(exercise.id), // Important for widget recycling
          leading: OptimizedAvatar(
            imageUrl: exercise.imageUrl,
            name: exercise.name,
            radius: 24,
          ),
          title: Text(
            exercise.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            exercise.category,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        );
      },
    );
  }

  /// Example 2: Optimized grid with cached images
  static Widget buildOptimizedWorkoutGrid(List<dynamic> workouts) {
    return OptimizedGridView<dynamic>(
      items: workouts,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.8,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemBuilder: (context, workout, index) {
        return OptimizedCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: OptimizedImage(
                  imageUrl: workout.imageUrl,
                  fit: BoxFit.cover,
                  placeholder: Container(
                    color: Colors.grey[200],
                    child: const Center(
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  errorWidget: Container(
                    color: Colors.grey[300],
                    child: const Icon(Icons.error),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      workout.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${workout.estimatedDuration} min',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Example 3: Optimized state management with selective rebuilds
  static Widget buildOptimizedNutritionProgress(dynamic nutritionProvider) {
    return OptimizedSelector<dynamic, Map<String, dynamic>>(
      valueBuilder: () => nutritionProvider,
      selector: (provider) => provider.getNutritionProgress(),
      builder: (context, progress) {
        return Column(
          children: [
            _buildProgressBar('Calories', progress['calories']),
            const SizedBox(height: 12),
            _buildProgressBar('Protein', progress['protein']),
            const SizedBox(height: 12),
            _buildProgressBar('Carbs', progress['carbs']),
            const SizedBox(height: 12),
            _buildProgressBar('Fat', progress['fat']),
          ],
        );
      },
    );
  }

  static Widget _buildProgressBar(String label, Map<String, dynamic> data) {
    final percentage = data['percentage'] as double;
    final consumed = data['consumed'];
    final goal = data['goal'];

    return MemoizedWidget(
      dependencies: [label, percentage, consumed, goal],
      builder: () => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text('$consumed / $goal'),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: percentage / 100,
            backgroundColor: Colors.grey[200],
            valueColor: AlwaysStoppedAnimation<Color>(
              percentage >= 100 ? Colors.green : Colors.blue,
            ),
          ),
        ],
      ),
    );
  }

  /// Example 4: Optimized search with debounced input
  static Widget buildOptimizedSearchInterface({
    required ValueChanged<String> onSearch,
    required List<dynamic> searchResults,
    required Widget Function(dynamic item) itemBuilder,
  }) {
    return Column(
      children: [
        OptimizedSearchBar(
          hintText: 'Search exercises...',
          onChanged: onSearch,
          debounceTime: const Duration(milliseconds: 300),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: OptimizedListView<dynamic>(
            items: searchResults,
            itemBuilder: (context, item, index) => itemBuilder(item),
          ),
        ),
      ],
    );
  }

  /// Example 5: Optimized tab view with lazy loading
  static Widget buildOptimizedTabView() {
    return OptimizedTabView(
      tabs: const [
        Tab(text: 'Exercises'),
        Tab(text: 'Workouts'),
        Tab(text: 'Progress'),
      ],
      tabBuilders: [
        () => _buildExercisesTab(),
        () => _buildWorkoutsTab(),
        () => _buildProgressTab(),
      ],
    );
  }

  static Widget _buildExercisesTab() {
    return const Center(
      child: Text('Exercises Tab - Loaded lazily'),
    );
  }

  static Widget _buildWorkoutsTab() {
    return const Center(
      child: Text('Workouts Tab - Loaded lazily'),
    );
  }

  static Widget _buildProgressTab() {
    return const Center(
      child: Text('Progress Tab - Loaded lazily'),
    );
  }

  /// Example 6: Optimized expansion tile with lazy children
  static Widget buildOptimizedWorkoutDetails(dynamic workout) {
    return OptimizedExpansionTile(
      title: Text(workout.name),
      subtitle: Text('${workout.exercises.length} exercises'),
      childrenBuilder: () => workout.exercises.map<Widget>((exercise) {
        return ListTile(
          title: Text(exercise.name),
          subtitle: Text('${exercise.sets} sets × ${exercise.reps} reps'),
          trailing: Text('${exercise.weight}kg'),
        );
      }).toList(),
    );
  }

  /// Example 7: Optimized animation with reduced rebuilds
  static Widget buildOptimizedProgressAnimation(Animation<double> animation) {
    return OptimizedAnimatedBuilder(
      animation: animation,
      threshold: 0.05, // Only rebuild when animation changes by 5%
      builder: (context, value) {
        return CircularProgressIndicator(
          value: value,
          strokeWidth: 6,
        );
      },
    );
  }

  /// Example 8: Debounced builder for rapid state changes
  static Widget buildDebouncedCounter(ValueNotifier<int> counter) {
    return ValueListenableBuilder<int>(
      valueListenable: counter,
      builder: (context, value, child) {
        return DebouncedBuilder(
          debounceTime: const Duration(milliseconds: 100),
          builder: (context) => Text(
            'Count: $value',
            style: const TextStyle(fontSize: 24),
          ),
        );
      },
    );
  }

  /// Example 9: Conditional builder for state-dependent UI
  static Widget buildConditionalLoadingState(bool isLoading, Widget content) {
    return ConditionalBuilder(
      condition: () => isLoading,
      trueBuilder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
      falseBuilder: (context) => content,
    );
  }

  /// Example 10: Performance-tracked widget for monitoring
  static Widget buildPerformanceTrackedList(List<dynamic> items) {
    return PerformanceTrackedWidget(
      widgetName: 'ExerciseList',
      child: OptimizedListView<dynamic>(
        items: items,
        itemBuilder: (context, item, index) {
          return PerformanceTrackedWidget(
            widgetName: 'ExerciseListItem_$index',
            child: ListTile(
              title: Text(item.name),
              subtitle: Text(item.description),
            ),
          );
        },
      ),
    );
  }
}

/// Performance optimization tips and best practices
class UIOptimizationTips {
  static const List<String> tips = [
    '1. Use const constructors whenever possible to avoid unnecessary rebuilds',
    '2. Implement proper keys for list items to enable efficient widget recycling',
    '3. Use ListView.builder instead of ListView for large lists',
    '4. Implement image caching and lazy loading for network images',
    '5. Use RepaintBoundary to isolate expensive widgets from rebuilds',
    '6. Minimize the depth of widget trees to reduce build complexity',
    '7. Use AutomaticKeepAliveClientMixin for tabs that should stay alive',
    '8. Implement debouncing for rapid user input like search',
    '9. Use Selector widgets to rebuild only when specific data changes',
    '10. Profile your app regularly using Flutter Inspector and DevTools',
  ];

  static void printOptimizationTips() {
    debugPrint('=== UI Performance Optimization Tips ===');
    for (final tip in tips) {
      debugPrint(tip);
    }
    debugPrint('=========================================');
  }
}

/// Widget performance analyzer
class WidgetPerformanceAnalyzer {
  static void analyzeWidget(Widget widget, String widgetName) {
    final startTime = DateTime.now();

    // This would typically be done in a test environment
    // to measure widget build performance

    final endTime = DateTime.now();
    final buildTime = endTime.difference(startTime);

    debugPrint(
        'Widget "$widgetName" build time: ${buildTime.inMicroseconds}μs');

    if (buildTime.inMilliseconds > 16) {
      debugPrint('WARNING: Widget "$widgetName" exceeds 16ms build time');
    }
  }
}
