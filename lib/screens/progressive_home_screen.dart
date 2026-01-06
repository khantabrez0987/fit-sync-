import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/workout_provider.dart';
import '../providers/nutrition_provider.dart';
import '../providers/user_provider.dart';
import '../services/progressive_provider_loader.dart';
import '../widgets/progressive_loading_ui.dart';
import '../widgets/performance_dashboard.dart';
import '../utils/app_theme.dart';
import 'exercise_detail_screen.dart';

/// Progressive loading home screen that shows UI skeleton immediately
/// and progressively loads content as providers initialize
class ProgressiveHomeScreen extends StatefulWidget {
  const ProgressiveHomeScreen({super.key});

  @override
  State<ProgressiveHomeScreen> createState() => _ProgressiveHomeScreenState();
}

class _ProgressiveHomeScreenState extends State<ProgressiveHomeScreen> {
  late ProgressiveProviderLoader _loader;
  late LoadingStateManager _loadingManager;

  @override
  void initState() {
    super.initState();
    _loadingManager = LoadingStateManager();
    _initializeProgressiveLoading();
  }

  void _initializeProgressiveLoading() {
    _loader = ProgressiveProviderLoader();

    // Register providers with priorities
    _loader.registerProvider(
      ProviderRegistration<UserProvider>(
        name: 'user',
        factory: () => UserProvider(),
        priority: ProviderPriority.critical,
        initializer: (provider) async {
          _loadingManager.setLoading('user', true);
          try {
            if (provider is UserProvider) {
              await provider.initialize();
            }
            _loadingManager.setLoading('user', false);
          } catch (error) {
            _loadingManager.setError('user', error.toString());
          }
        },
      ),
    );

    _loader.registerProvider(
      ProviderRegistration<WorkoutProvider>(
        name: 'workout',
        factory: () => WorkoutProvider(),
        priority: ProviderPriority.important,
        dependencies: ['user'],
        initializer: (provider) async {
          _loadingManager.setLoading('workout', true);
          try {
            if (provider is WorkoutProvider) {
              await provider.initialize();
            }
            _loadingManager.setLoading('workout', false);
          } catch (error) {
            _loadingManager.setError('workout', error.toString());
          }
        },
      ),
    );

    _loader.registerProvider(
      ProviderRegistration<NutritionProvider>(
        name: 'nutrition',
        factory: () => NutritionProvider(),
        priority: ProviderPriority.optional,
        dependencies: ['user'],
        initializer: (provider) async {
          _loadingManager.setLoading('nutrition', true);
          try {
            if (provider is NutritionProvider) {
              await provider.initialize();
            }
            _loadingManager.setLoading('nutrition', false);
          } catch (error) {
            _loadingManager.setError('nutrition', error.toString());
          }
        },
      ),
    );

    // Start progressive initialization
    _startProgressiveInitialization();
  }

  Future<void> _startProgressiveInitialization() async {
    // Initialize core providers first (critical)
    await _loader.initializeCore();

    // Then initialize secondary providers (important and optional)
    // This happens in the background without blocking UI
    _loader.initializeSecondary();
  }

  @override
  void dispose() {
    _loader.dispose();
    _loadingManager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _loadingManager,
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            _buildAppBar(),
            _buildProviderLoadingIndicator(),
            _buildQuickStats(),
            _buildQuickActions(),
            _buildFeaturedExercises(),
            _buildRecentWorkouts(),
            _buildNutritionOverview(),
          ],
        ),
        floatingActionButton: const PerformanceDashboardFAB(),
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 120,
      floating: false,
      pinned: true,
      backgroundColor: AppTheme.primaryColor,
      flexibleSpace: FlexibleSpaceBar(
        title: const Text(
          'FitTracker',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppTheme.primaryColor,
                AppTheme.secondaryColor,
              ],
            ),
          ),
          child: const Center(
            child: Icon(
              Icons.fitness_center,
              size: 40,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProviderLoadingIndicator() {
    return SliverToBoxAdapter(
      child: ProviderLoadingIndicator(
        loader: _loader,
        providerNames: ['user', 'workout', 'nutrition'],
        showDetails: false,
      ),
    );
  }

  Widget _buildQuickStats() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Consumer<LoadingStateManager>(
          builder: (context, loadingManager, child) {
            final userLoading = loadingManager.isLoading('user');
            final userError = loadingManager.getError('user');

            if (userLoading) {
              return _buildQuickStatsSkeleton();
            }

            if (userError != null) {
              return _buildQuickStatsError(userError);
            }

            return _buildQuickStatsContent();
          },
        ),
      ),
    );
  }

  Widget _buildQuickStatsSkeleton() {
    return Row(
      children: [
        Expanded(child: _buildStatCardSkeleton()),
        const SizedBox(width: 16),
        Expanded(child: _buildStatCardSkeleton()),
        const SizedBox(width: 16),
        Expanded(child: _buildStatCardSkeleton()),
      ],
    );
  }

  Widget _buildStatCardSkeleton() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: const Column(
        children: [
          SkeletonLoader(width: 24, height: 24),
          SizedBox(height: 8),
          SkeletonLoader(width: 40, height: 24),
          SizedBox(height: 4),
          SkeletonLoader(width: 60, height: 14),
          SizedBox(height: 2),
          SkeletonLoader(width: 50, height: 12),
        ],
      ),
    );
  }

  Widget _buildQuickStatsError(String error) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red[200]!),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Colors.red[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Failed to load stats',
                  style: TextStyle(
                    color: Colors.red[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  error,
                  style: TextStyle(
                    color: Colors.red[500],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStatsContent() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Workouts',
            '12',
            'This Week',
            Icons.fitness_center,
            AppTheme.primaryColor,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildStatCard(
            'Calories',
            '2,450',
            'Burned',
            Icons.local_fire_department,
            AppTheme.accentColor,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildStatCard(
            'Streak',
            '7',
            'Days',
            Icons.whatshot,
            AppTheme.successColor,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
      String title, String value, String subtitle, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
          ),
          Text(
            title,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.grey[600],
                ),
          ),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey[500],
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quick Actions',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildActionCard(
                    'Start Workout',
                    Icons.play_circle_fill,
                    AppTheme.primaryColor,
                    () {
                      // Navigate to workout screen
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildActionCard(
                    'Log Food',
                    Icons.restaurant,
                    AppTheme.secondaryColor,
                    () {
                      // Navigate to nutrition screen
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(
      String title, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeaturedExercises() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Featured Exercises',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                TextButton(
                  onPressed: () {
                    // Navigate to all exercises
                  },
                  child: const Text('View All'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Consumer<LoadingStateManager>(
              builder: (context, loadingManager, child) {
                final workoutLoading = loadingManager.isLoading('workout');
                final workoutError = loadingManager.getError('workout');

                return ProgressiveLoadingWrapper(
                  isLoading: workoutLoading,
                  errorMessage: workoutError,
                  onRetry: () => _loader.loadProvider('workout'),
                  skeleton: _buildFeaturedExercisesSkeleton(),
                  child: _buildFeaturedExercisesContent(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeaturedExercisesSkeleton() {
    return SizedBox(
      height: 200,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: 3,
        itemBuilder: (context, index) => const ExerciseCardSkeleton(),
      ),
    );
  }

  Widget _buildFeaturedExercisesContent() {
    final workoutProvider = _loader.getProvider<WorkoutProvider>('workout');
    if (workoutProvider == null) {
      return _buildFeaturedExercisesSkeleton();
    }

    final featuredExercises = workoutProvider.exercises.take(3).toList();

    return SizedBox(
      height: 200,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: featuredExercises.length,
        itemBuilder: (context, index) {
          final exercise = featuredExercises[index];
          return _buildExerciseCard(exercise);
        },
      ),
    );
  }

  Widget _buildExerciseCard(dynamic exercise) {
    return Container(
      width: 160,
      margin: const EdgeInsets.only(right: 16),
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ExerciseDetailScreen(exercise: exercise),
              ),
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.grey[200],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: exercise.imageUrl != null
                        ? Image.network(
                            exercise.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.fitness_center,
                                  color: AppTheme.primaryColor,
                                  size: 32,
                                ),
                              );
                            },
                          )
                        : Container(
                            decoration: BoxDecoration(
                              color:
                                  AppTheme.primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.fitness_center,
                              color: AppTheme.primaryColor,
                              size: 32,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  exercise.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  exercise.category,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.w500,
                      ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.star,
                      color: Colors.amber,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      exercise.difficulty,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey[600],
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecentWorkouts() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recent Workouts',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            Consumer<LoadingStateManager>(
              builder: (context, loadingManager, child) {
                final workoutLoading = loadingManager.isLoading('workout');
                final workoutError = loadingManager.getError('workout');

                return ProgressiveLoadingWrapper(
                  isLoading: workoutLoading,
                  errorMessage: workoutError,
                  onRetry: () => _loader.loadProvider('workout'),
                  skeleton: _buildRecentWorkoutsSkeleton(),
                  child: _buildRecentWorkoutsContent(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentWorkoutsSkeleton() {
    return Column(
      children: List.generate(
        2,
        (index) => const WorkoutCardSkeleton(),
      ),
    );
  }

  Widget _buildRecentWorkoutsContent() {
    final workoutProvider = _loader.getProvider<WorkoutProvider>('workout');
    if (workoutProvider == null) {
      return _buildRecentWorkoutsSkeleton();
    }

    final recentWorkouts = workoutProvider.workouts.take(2).toList();

    if (recentWorkouts.isEmpty) {
      return _buildEmptyState(
        'No recent workouts',
        'Start your first workout to see it here',
        Icons.fitness_center,
      );
    }

    return Column(
      children:
          recentWorkouts.map((workout) => _buildWorkoutCard(workout)).toList(),
    );
  }

  Widget _buildWorkoutCard(dynamic workout) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListTile(
          leading: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.fitness_center,
              color: AppTheme.primaryColor,
            ),
          ),
          title: Text(
            workout.name,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(workout.description),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.schedule, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    '${workout.estimatedDuration} min',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(width: 16),
                  Icon(Icons.signal_cellular_alt,
                      size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(
                    workout.difficulty,
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
            ],
          ),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () {
            // Navigate to workout detail
          },
        ),
      ),
    );
  }

  Widget _buildNutritionOverview() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Today\'s Nutrition',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            Consumer<LoadingStateManager>(
              builder: (context, loadingManager, child) {
                final nutritionLoading = loadingManager.isLoading('nutrition');
                final nutritionError = loadingManager.getError('nutrition');

                return ProgressiveLoadingWrapper(
                  isLoading: nutritionLoading,
                  errorMessage: nutritionError,
                  onRetry: () => _loader.loadProvider('nutrition'),
                  skeleton: _buildNutritionOverviewSkeleton(),
                  child: _buildNutritionOverviewContent(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNutritionOverviewSkeleton() {
    return const Column(
      children: [
        NutritionBarSkeleton(),
        SizedBox(height: 12),
        NutritionBarSkeleton(),
        SizedBox(height: 12),
        NutritionBarSkeleton(),
        SizedBox(height: 12),
        NutritionBarSkeleton(),
      ],
    );
  }

  Widget _buildNutritionOverviewContent() {
    final nutritionProvider =
        _loader.getProvider<NutritionProvider>('nutrition');
    if (nutritionProvider == null) {
      return _buildNutritionOverviewSkeleton();
    }

    final progress = nutritionProvider.getNutritionProgress();

    return Column(
      children: [
        _buildNutritionBar('Calories', progress['calories']),
        const SizedBox(height: 12),
        _buildNutritionBar('Protein', progress['protein']),
        const SizedBox(height: 12),
        _buildNutritionBar('Carbs', progress['carbs']),
        const SizedBox(height: 12),
        _buildNutritionBar('Fat', progress['fat']),
      ],
    );
  }

  Widget _buildNutritionBar(String label, Map<String, dynamic> data) {
    final percentage = data['percentage'] as double;
    final consumed = data['consumed'];
    final goal = data['goal'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label),
            Text('$consumed / $goal'),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: percentage / 100,
          backgroundColor: Colors.grey[200],
          valueColor: AlwaysStoppedAnimation<Color>(
            percentage >= 100 ? AppTheme.successColor : AppTheme.primaryColor,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(String title, String subtitle, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(icon, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.grey[600],
                ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.grey[500],
                ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
