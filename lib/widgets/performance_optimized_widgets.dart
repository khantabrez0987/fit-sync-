import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Performance-optimized card widget with efficient rendering
class OptimizedCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final double? elevation;
  final ShapeBorder? shape;
  final bool semanticContainer;

  const OptimizedCard({
    super.key,
    required this.child,
    this.margin,
    this.padding,
    this.color,
    this.elevation,
    this.shape,
    this.semanticContainer = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardTheme = theme.cardTheme;

    return Container(
      margin: margin ?? cardTheme.margin ?? const EdgeInsets.all(4.0),
      child: Material(
        type: MaterialType.card,
        color: color ?? cardTheme.color ?? theme.cardColor,
        elevation: elevation ?? cardTheme.elevation ?? 1.0,
        shape: shape ??
            cardTheme.shape ??
            const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(4.0)),
            ),
        child: semanticContainer
            ? Container(
                padding: padding,
                child: child,
              )
            : Padding(
                padding: padding ?? EdgeInsets.zero,
                child: child,
              ),
      ),
    );
  }
}

/// Optimized expansion tile with lazy loading
class OptimizedExpansionTile extends StatefulWidget {
  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final List<Widget> Function()? childrenBuilder;
  final List<Widget>? children;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  const OptimizedExpansionTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.childrenBuilder,
    this.children,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
  }) : assert(
          (childrenBuilder != null) ^ (children != null),
          'Either childrenBuilder or children must be provided, but not both',
        );

  @override
  State<OptimizedExpansionTile> createState() => _OptimizedExpansionTileState();
}

class _OptimizedExpansionTileState extends State<OptimizedExpansionTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _iconTurns;
  late Animation<double> _heightFactor;

  bool _isExpanded = false;
  List<Widget>? _cachedChildren;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _iconTurns = Tween<double>(begin: 0.0, end: 0.5).animate(_controller);
    _heightFactor = _controller.drive(CurveTween(curve: Curves.easeIn));
    _isExpanded = widget.initiallyExpanded;
    if (_isExpanded) {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
    widget.onExpansionChanged?.call(_isExpanded);
  }

  Widget _buildChildren() {
    if (_cachedChildren != null) {
      return Column(children: _cachedChildren!);
    }

    final children = widget.children ?? widget.childrenBuilder?.call() ?? [];
    _cachedChildren = children;

    return Column(children: children);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller.view,
      builder: (context, child) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: widget.leading,
              title: widget.title,
              subtitle: widget.subtitle,
              trailing: widget.trailing ??
                  RotationTransition(
                    turns: _iconTurns,
                    child: const Icon(Icons.expand_more),
                  ),
              onTap: _handleTap,
            ),
            ClipRect(
              child: Align(
                alignment: Alignment.center,
                heightFactor: _heightFactor.value,
                child: child,
              ),
            ),
          ],
        );
      },
      child: _isExpanded ? _buildChildren() : const SizedBox.shrink(),
    );
  }
}

/// Optimized tab view with lazy loading
class OptimizedTabView extends StatefulWidget {
  final List<Tab> tabs;
  final List<Widget Function()> tabBuilders;
  final TabController? controller;
  final bool isScrollable;
  final EdgeInsetsGeometry? labelPadding;

  const OptimizedTabView({
    super.key,
    required this.tabs,
    required this.tabBuilders,
    this.controller,
    this.isScrollable = false,
    this.labelPadding,
  }) : assert(tabs.length == tabBuilders.length);

  @override
  State<OptimizedTabView> createState() => _OptimizedTabViewState();
}

class _OptimizedTabViewState extends State<OptimizedTabView>
    with TickerProviderStateMixin {
  late TabController _controller;
  final Map<int, Widget> _cachedTabs = {};

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ??
        TabController(
          length: widget.tabs.length,
          vsync: this,
        );
    _controller.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    } else {
      _controller.removeListener(_onTabChanged);
    }
    super.dispose();
  }

  void _onTabChanged() {
    if (mounted) {
      setState(() {
        // Trigger rebuild to load new tab if needed
      });
    }
  }

  Widget _buildTab(int index) {
    if (_cachedTabs.containsKey(index)) {
      return _cachedTabs[index]!;
    }

    final tab = widget.tabBuilders[index]();
    _cachedTabs[index] = tab;
    return tab;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TabBar(
          controller: _controller,
          tabs: widget.tabs,
          isScrollable: widget.isScrollable,
          labelPadding: widget.labelPadding,
        ),
        Expanded(
          child: TabBarView(
            controller: _controller,
            children: List.generate(
              widget.tabs.length,
              (index) => _buildTab(index),
            ),
          ),
        ),
      ],
    );
  }
}

/// Optimized refresh indicator with debouncing
class OptimizedRefreshIndicator extends StatefulWidget {
  final Widget child;
  final Future<void> Function() onRefresh;
  final Duration debounceTime;
  final double displacement;
  final Color? color;
  final Color? backgroundColor;

  const OptimizedRefreshIndicator({
    super.key,
    required this.child,
    required this.onRefresh,
    this.debounceTime = const Duration(milliseconds: 500),
    this.displacement = 40.0,
    this.color,
    this.backgroundColor,
  });

  @override
  State<OptimizedRefreshIndicator> createState() =>
      _OptimizedRefreshIndicatorState();
}

class _OptimizedRefreshIndicatorState extends State<OptimizedRefreshIndicator> {
  DateTime? _lastRefreshTime;
  bool _isRefreshing = false;

  Future<void> _handleRefresh() async {
    final now = DateTime.now();

    // Debounce rapid refresh attempts
    if (_lastRefreshTime != null &&
        now.difference(_lastRefreshTime!) < widget.debounceTime) {
      return;
    }

    if (_isRefreshing) return;

    setState(() {
      _isRefreshing = true;
    });

    try {
      await widget.onRefresh();
      _lastRefreshTime = now;
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      displacement: widget.displacement,
      color: widget.color,
      backgroundColor: widget.backgroundColor,
      child: widget.child,
    );
  }
}

/// Optimized search bar with debounced input
class OptimizedSearchBar extends StatefulWidget {
  final String? hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Duration debounceTime;
  final TextEditingController? controller;
  final Widget? leading;
  final Widget? trailing;

  const OptimizedSearchBar({
    super.key,
    this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.debounceTime = const Duration(milliseconds: 300),
    this.controller,
    this.leading,
    this.trailing,
  });

  @override
  State<OptimizedSearchBar> createState() => _OptimizedSearchBarState();
}

class _OptimizedSearchBarState extends State<OptimizedSearchBar> {
  late TextEditingController _controller;
  DateTime? _lastChangeTime;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    } else {
      _controller.removeListener(_onTextChanged);
    }
    super.dispose();
  }

  void _onTextChanged() {
    _lastChangeTime = DateTime.now();

    // Debounce the onChange callback
    Future.delayed(widget.debounceTime, () {
      if (_lastChangeTime != null &&
          DateTime.now().difference(_lastChangeTime!) >= widget.debounceTime) {
        widget.onChanged?.call(_controller.text);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      decoration: InputDecoration(
        hintText: widget.hintText ?? 'Search...',
        prefixIcon: widget.leading ?? const Icon(Icons.search),
        suffixIcon: widget.trailing ??
            (_controller.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _controller.clear();
                      widget.onChanged?.call('');
                    },
                  )
                : null),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      onSubmitted: widget.onSubmitted,
    );
  }
}
