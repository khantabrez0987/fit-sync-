import 'package:flutter/material.dart';
import '../services/progressive_provider_loader.dart';

/// UI skeleton components for immediate display during loading
class SkeletonLoader extends StatelessWidget {
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  const SkeletonLoader({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        borderRadius: borderRadius ?? BorderRadius.circular(8),
      ),
      child: const _ShimmerEffect(),
    );
  }
}

/// Shimmer effect for skeleton loading
class _ShimmerEffect extends StatefulWidget {
  const _ShimmerEffect();

  @override
  State<_ShimmerEffect> createState() => _ShimmerEffectState();
}

class _ShimmerEffectState extends State<_ShimmerEffect>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _animation = Tween<double>(begin: -1.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Colors.grey[300]!,
                Colors.grey[100]!,
                Colors.grey[300]!,
              ],
              stops: [
                (_animation.value - 0.3).clamp(0.0, 1.0),
                _animation.value.clamp(0.0, 1.0),
                (_animation.value + 0.3).clamp(0.0, 1.0),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton for exercise cards
class ExerciseCardSkeleton extends StatelessWidget {
  const ExerciseCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160,
      margin: const EdgeInsets.only(right: 16),
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image skeleton
              SkeletonLoader(
                width: double.infinity,
                height: 80,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(height: 12),
              // Title skeleton
              const SkeletonLoader(
                width: double.infinity,
                height: 16,
              ),
              const SizedBox(height: 8),
              // Category skeleton
              const SkeletonLoader(
                width: 80,
                height: 12,
              ),
              const SizedBox(height: 8),
              // Rating skeleton
              const SkeletonLoader(
                width: 60,
                height: 12,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Skeleton for workout cards
class WorkoutCardSkeleton extends StatelessWidget {
  const WorkoutCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListTile(
          leading: SkeletonLoader(
            width: 50,
            height: 50,
            borderRadius: BorderRadius.circular(8),
          ),
          title: const SkeletonLoader(
            width: double.infinity,
            height: 16,
          ),
          subtitle: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 8),
              SkeletonLoader(
                width: double.infinity,
                height: 12,
              ),
              SizedBox(height: 4),
              SkeletonLoader(
                width: 120,
                height: 12,
              ),
            ],
          ),
          trailing: const SkeletonLoader(
            width: 16,
            height: 16,
          ),
        ),
      ),
    );
  }
}

/// Skeleton for nutrition bars
class NutritionBarSkeleton extends StatelessWidget {
  const NutritionBarSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SkeletonLoader(width: 60, height: 14),
            const SkeletonLoader(width: 80, height: 14),
          ],
        ),
        const SizedBox(height: 4),
        SkeletonLoader(
          width: double.infinity,
          height: 4,
          borderRadius: BorderRadius.circular(2),
        ),
      ],
    );
  }
}

/// Progressive loading wrapper that shows skeleton while loading
class ProgressiveLoadingWrapper extends StatelessWidget {
  final Widget child;
  final Widget skeleton;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;

  const ProgressiveLoadingWrapper({
    super.key,
    required this.child,
    required this.skeleton,
    required this.isLoading,
    this.errorMessage,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    if (errorMessage != null) {
      return _buildErrorState(context);
    }

    if (isLoading) {
      return skeleton;
    }

    return child;
  }

  Widget _buildErrorState(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 48,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'Failed to load',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.grey[600],
                ),
          ),
          const SizedBox(height: 8),
          Text(
            errorMessage!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey[500],
                ),
            textAlign: TextAlign.center,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Provider loading indicator that shows the status of provider initialization
class ProviderLoadingIndicator extends StatelessWidget {
  final ProgressiveProviderLoader loader;
  final List<String> providerNames;
  final bool showDetails;

  const ProviderLoadingIndicator({
    super.key,
    required this.loader,
    required this.providerNames,
    this.showDetails = false,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<ProviderLoadingState>(
      stream: loader.loadingStateStream,
      builder: (context, snapshot) {
        final states = loader.loadingStates;
        final relevantStates = states.entries
            .where((entry) => providerNames.contains(entry.key))
            .map((entry) => entry.value)
            .toList();

        if (relevantStates.isEmpty) {
          return const SizedBox.shrink();
        }

        final loadingCount = relevantStates
            .where((state) => state.status == LoadingStatus.loading)
            .length;
        final errorCount = relevantStates
            .where((state) => state.status == LoadingStatus.error)
            .length;
        final loadedCount = relevantStates
            .where((state) => state.status == LoadingStatus.loaded)
            .length;

        if (showDetails) {
          return _buildDetailedIndicator(
              context, relevantStates, loadingCount, errorCount, loadedCount);
        } else {
          return _buildSimpleIndicator(
              context, loadingCount, errorCount, loadedCount);
        }
      },
    );
  }

  Widget _buildSimpleIndicator(
      BuildContext context, int loadingCount, int errorCount, int loadedCount) {
    if (loadingCount > 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.blue[50],
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.blue[600]!),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Loading...',
              style: TextStyle(
                color: Colors.blue[600],
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (errorCount > 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.red[50],
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 16,
              color: Colors.red[600],
            ),
            const SizedBox(width: 8),
            Text(
              'Error loading data',
              style: TextStyle(
                color: Colors.red[600],
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildDetailedIndicator(
      BuildContext context,
      List<ProviderLoadingState> states,
      int loadingCount,
      int errorCount,
      int loadedCount) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.settings,
                size: 20,
                color: Colors.grey[600],
              ),
              const SizedBox(width: 8),
              Text(
                'Initializing App',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...states.map((state) => _buildProviderStateRow(context, state)),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: states.isNotEmpty
                ? (loadedCount + errorCount) / states.length
                : 0,
            backgroundColor: Colors.grey[300],
            valueColor: AlwaysStoppedAnimation<Color>(
              errorCount > 0 ? Colors.orange : Colors.green,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProviderStateRow(
      BuildContext context, ProviderLoadingState state) {
    IconData icon;
    Color color;
    String statusText;

    switch (state.status) {
      case LoadingStatus.pending:
        icon = Icons.pending;
        color = Colors.grey;
        statusText = 'Pending';
        break;
      case LoadingStatus.loading:
        icon = Icons.hourglass_empty;
        color = Colors.blue;
        statusText = 'Loading';
        break;
      case LoadingStatus.loaded:
        icon = Icons.check_circle;
        color = Colors.green;
        statusText = 'Ready';
        break;
      case LoadingStatus.error:
        icon = Icons.error;
        color = Colors.red;
        statusText = 'Error';
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${state.providerName.toUpperCase()} Provider',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Text(
            statusText,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w500,
                ),
          ),
        ],
      ),
    );
  }
}

/// Loading state manager for coordinating UI updates during progressive loading
class LoadingStateManager extends ChangeNotifier {
  final Map<String, bool> _loadingStates = {};
  final Map<String, String?> _errorStates = {};

  bool isLoading(String key) => _loadingStates[key] ?? false;
  String? getError(String key) => _errorStates[key];

  void setLoading(String key, bool loading) {
    if (_loadingStates[key] != loading) {
      _loadingStates[key] = loading;
      if (loading) {
        _errorStates[key] = null; // Clear error when starting to load
      }
      notifyListeners();
    }
  }

  void setError(String key, String? error) {
    if (_errorStates[key] != error) {
      _errorStates[key] = error;
      _loadingStates[key] = false; // Stop loading when error occurs
      notifyListeners();
    }
  }

  void clearState(String key) {
    _loadingStates.remove(key);
    _errorStates.remove(key);
    notifyListeners();
  }

  void clearAllStates() {
    _loadingStates.clear();
    _errorStates.clear();
    notifyListeners();
  }
}
