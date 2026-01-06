import 'package:flutter/material.dart';

/// Optimized state management widget that minimizes rebuilds
class OptimizedBuilder<T> extends StatefulWidget {
  final T Function() valueBuilder;
  final Widget Function(BuildContext context, T value) builder;
  final bool Function(T previous, T current)? shouldRebuild;

  const OptimizedBuilder({
    super.key,
    required this.valueBuilder,
    required this.builder,
    this.shouldRebuild,
  });

  @override
  State<OptimizedBuilder<T>> createState() => _OptimizedBuilderState<T>();
}

class _OptimizedBuilderState<T> extends State<OptimizedBuilder<T>> {
  late T _currentValue;
  Widget? _cachedWidget;

  @override
  void initState() {
    super.initState();
    _currentValue = widget.valueBuilder();
  }

  @override
  Widget build(BuildContext context) {
    final newValue = widget.valueBuilder();

    // Check if rebuild is needed
    final shouldRebuild = widget.shouldRebuild?.call(_currentValue, newValue) ??
        (_currentValue != newValue);

    if (!shouldRebuild && _cachedWidget != null) {
      return _cachedWidget!;
    }

    // Update value and rebuild
    _currentValue = newValue;
    _cachedWidget = widget.builder(context, _currentValue);

    return _cachedWidget!;
  }
}

/// Optimized selector that only rebuilds when specific properties change
class OptimizedSelector<T, S> extends StatefulWidget {
  final T Function() valueBuilder;
  final S Function(T value) selector;
  final Widget Function(BuildContext context, S selected) builder;

  const OptimizedSelector({
    super.key,
    required this.valueBuilder,
    required this.selector,
    required this.builder,
  });

  @override
  State<OptimizedSelector<T, S>> createState() =>
      _OptimizedSelectorState<T, S>();
}

class _OptimizedSelectorState<T, S> extends State<OptimizedSelector<T, S>> {
  late S _selectedValue;
  Widget? _cachedWidget;

  @override
  void initState() {
    super.initState();
    _selectedValue = widget.selector(widget.valueBuilder());
  }

  @override
  Widget build(BuildContext context) {
    final currentValue = widget.valueBuilder();
    final newSelectedValue = widget.selector(currentValue);

    // Only rebuild if selected value changed
    if (newSelectedValue == _selectedValue && _cachedWidget != null) {
      return _cachedWidget!;
    }

    _selectedValue = newSelectedValue;
    _cachedWidget = widget.builder(context, _selectedValue);

    return _cachedWidget!;
  }
}

/// Optimized consumer that prevents unnecessary rebuilds
class OptimizedConsumer<T extends ChangeNotifier> extends StatefulWidget {
  final T notifier;
  final Widget Function(BuildContext context, T value) builder;
  final bool Function(T notifier)? shouldRebuild;

  const OptimizedConsumer({
    super.key,
    required this.notifier,
    required this.builder,
    this.shouldRebuild,
  });

  @override
  State<OptimizedConsumer<T>> createState() => _OptimizedConsumerState<T>();
}

class _OptimizedConsumerState<T extends ChangeNotifier>
    extends State<OptimizedConsumer<T>> {
  Widget? _cachedWidget;
  bool _hasBuilt = false;

  @override
  void initState() {
    super.initState();
    widget.notifier.addListener(_onNotifierChanged);
  }

  @override
  void dispose() {
    widget.notifier.removeListener(_onNotifierChanged);
    super.dispose();
  }

  void _onNotifierChanged() {
    if (mounted) {
      final shouldRebuild = widget.shouldRebuild?.call(widget.notifier) ?? true;
      if (shouldRebuild) {
        setState(() {
          _cachedWidget = null; // Invalidate cache
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cachedWidget != null && _hasBuilt) {
      return _cachedWidget!;
    }

    _cachedWidget = widget.builder(context, widget.notifier);
    _hasBuilt = true;

    return _cachedWidget!;
  }
}

/// Memoized widget that caches expensive computations
class MemoizedWidget extends StatefulWidget {
  final Widget Function() builder;
  final List<Object?> dependencies;

  const MemoizedWidget({
    super.key,
    required this.builder,
    required this.dependencies,
  });

  @override
  State<MemoizedWidget> createState() => _MemoizedWidgetState();
}

class _MemoizedWidgetState extends State<MemoizedWidget> {
  Widget? _cachedWidget;
  List<Object?>? _cachedDependencies;

  @override
  Widget build(BuildContext context) {
    // Check if dependencies have changed
    if (_cachedWidget != null &&
        _cachedDependencies != null &&
        _dependenciesEqual(_cachedDependencies!, widget.dependencies)) {
      return _cachedWidget!;
    }

    // Rebuild and cache
    _cachedWidget = widget.builder();
    _cachedDependencies = List.from(widget.dependencies);

    return _cachedWidget!;
  }

  bool _dependenciesEqual(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;

    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }

    return true;
  }
}

/// Optimized animation widget that reduces rebuilds during animations
class OptimizedAnimatedBuilder extends StatefulWidget {
  final Animation<double> animation;
  final Widget Function(BuildContext context, double value) builder;
  final double threshold;

  const OptimizedAnimatedBuilder({
    super.key,
    required this.animation,
    required this.builder,
    this.threshold =
        0.01, // Only rebuild if animation value changes by this amount
  });

  @override
  State<OptimizedAnimatedBuilder> createState() =>
      _OptimizedAnimatedBuilderState();
}

class _OptimizedAnimatedBuilderState extends State<OptimizedAnimatedBuilder> {
  double? _lastValue;
  Widget? _cachedWidget;

  @override
  void initState() {
    super.initState();
    widget.animation.addListener(_onAnimationChanged);
  }

  @override
  void dispose() {
    widget.animation.removeListener(_onAnimationChanged);
    super.dispose();
  }

  void _onAnimationChanged() {
    final currentValue = widget.animation.value;

    // Only rebuild if value changed significantly
    if (_lastValue == null ||
        (currentValue - _lastValue!).abs() >= widget.threshold) {
      if (mounted) {
        setState(() {
          _lastValue = currentValue;
          _cachedWidget = null; // Invalidate cache
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentValue = widget.animation.value;

    if (_cachedWidget != null && _lastValue == currentValue) {
      return _cachedWidget!;
    }

    _lastValue = currentValue;
    _cachedWidget = widget.builder(context, currentValue);

    return _cachedWidget!;
  }
}

/// Debounced builder that prevents rapid rebuilds
class DebouncedBuilder extends StatefulWidget {
  final Widget Function(BuildContext context) builder;
  final Duration debounceTime;
  final VoidCallback? onRebuild;

  const DebouncedBuilder({
    super.key,
    required this.builder,
    this.debounceTime = const Duration(milliseconds: 100),
    this.onRebuild,
  });

  @override
  State<DebouncedBuilder> createState() => _DebouncedBuilderState();
}

class _DebouncedBuilderState extends State<DebouncedBuilder> {
  Widget? _cachedWidget;
  DateTime? _lastRebuildTime;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    // Check if enough time has passed since last rebuild
    if (_cachedWidget != null &&
        _lastRebuildTime != null &&
        now.difference(_lastRebuildTime!) < widget.debounceTime) {
      return _cachedWidget!;
    }

    // Rebuild and cache
    _cachedWidget = widget.builder(context);
    _lastRebuildTime = now;
    widget.onRebuild?.call();

    return _cachedWidget!;
  }
}

/// Conditional builder that only rebuilds when condition changes
class ConditionalBuilder extends StatefulWidget {
  final bool Function() condition;
  final Widget Function(BuildContext context) trueBuilder;
  final Widget Function(BuildContext context) falseBuilder;

  const ConditionalBuilder({
    super.key,
    required this.condition,
    required this.trueBuilder,
    required this.falseBuilder,
  });

  @override
  State<ConditionalBuilder> createState() => _ConditionalBuilderState();
}

class _ConditionalBuilderState extends State<ConditionalBuilder> {
  bool? _lastCondition;
  Widget? _cachedWidget;

  @override
  Widget build(BuildContext context) {
    final currentCondition = widget.condition();

    // Only rebuild if condition changed
    if (_lastCondition == currentCondition && _cachedWidget != null) {
      return _cachedWidget!;
    }

    _lastCondition = currentCondition;
    _cachedWidget = currentCondition
        ? widget.trueBuilder(context)
        : widget.falseBuilder(context);

    return _cachedWidget!;
  }
}
