import 'package:flutter/material.dart';

/// Optimized ListView with efficient item recycling and caching
class OptimizedListView<T> extends StatefulWidget {
  final List<T> items;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final ScrollController? controller;
  final EdgeInsetsGeometry? padding;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final double? itemExtent;
  final Widget? separator;

  const OptimizedListView({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.controller,
    this.padding,
    this.shrinkWrap = false,
    this.physics,
    this.itemExtent,
    this.separator,
  });

  @override
  State<OptimizedListView<T>> createState() => _OptimizedListViewState<T>();
}

class _OptimizedListViewState<T> extends State<OptimizedListView<T>>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (widget.items.isEmpty) {
      return const SizedBox.shrink();
    }

    // Use ListView.builder for efficient item recycling
    if (widget.separator != null) {
      return ListView.separated(
        controller: widget.controller,
        padding: widget.padding,
        shrinkWrap: widget.shrinkWrap,
        physics: widget.physics,
        itemCount: widget.items.length,
        itemBuilder: (context, index) {
          final item = widget.items[index];
          return _OptimizedListItem<T>(
            key: ValueKey('${item.hashCode}_$index'),
            item: item,
            index: index,
            builder: widget.itemBuilder,
          );
        },
        separatorBuilder: (context, index) => widget.separator!,
      );
    } else {
      return ListView.builder(
        controller: widget.controller,
        padding: widget.padding,
        shrinkWrap: widget.shrinkWrap,
        physics: widget.physics,
        itemExtent: widget.itemExtent,
        itemCount: widget.items.length,
        itemBuilder: (context, index) {
          final item = widget.items[index];
          return _OptimizedListItem<T>(
            key: ValueKey('${item.hashCode}_$index'),
            item: item,
            index: index,
            builder: widget.itemBuilder,
          );
        },
      );
    }
  }
}

/// Optimized list item with memoization and rebuild prevention
class _OptimizedListItem<T> extends StatefulWidget {
  final T item;
  final int index;
  final Widget Function(BuildContext context, T item, int index) builder;

  const _OptimizedListItem({
    super.key,
    required this.item,
    required this.index,
    required this.builder,
  });

  @override
  State<_OptimizedListItem<T>> createState() => _OptimizedListItemState<T>();
}

class _OptimizedListItemState<T> extends State<_OptimizedListItem<T>>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  Widget? _cachedWidget;
  T? _cachedItem;
  int? _cachedIndex;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    // Use cached widget if item and index haven't changed
    if (_cachedWidget != null &&
        _cachedItem == widget.item &&
        _cachedIndex == widget.index) {
      return _cachedWidget!;
    }

    // Build new widget and cache it
    _cachedWidget = widget.builder(context, widget.item, widget.index);
    _cachedItem = widget.item;
    _cachedIndex = widget.index;

    return _cachedWidget!;
  }
}

/// Optimized grid view with efficient item recycling
class OptimizedGridView<T> extends StatefulWidget {
  final List<T> items;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final SliverGridDelegate gridDelegate;
  final ScrollController? controller;
  final EdgeInsetsGeometry? padding;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  const OptimizedGridView({
    super.key,
    required this.items,
    required this.itemBuilder,
    required this.gridDelegate,
    this.controller,
    this.padding,
    this.shrinkWrap = false,
    this.physics,
  });

  @override
  State<OptimizedGridView<T>> createState() => _OptimizedGridViewState<T>();
}

class _OptimizedGridViewState<T> extends State<OptimizedGridView<T>>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (widget.items.isEmpty) {
      return const SizedBox.shrink();
    }

    return GridView.builder(
      controller: widget.controller,
      padding: widget.padding,
      shrinkWrap: widget.shrinkWrap,
      physics: widget.physics,
      gridDelegate: widget.gridDelegate,
      itemCount: widget.items.length,
      itemBuilder: (context, index) {
        final item = widget.items[index];
        return _OptimizedListItem<T>(
          key: ValueKey('${item.hashCode}_$index'),
          item: item,
          index: index,
          builder: widget.itemBuilder,
        );
      },
    );
  }
}

/// Optimized sliver list for use in CustomScrollView
class OptimizedSliverList<T> extends StatefulWidget {
  final List<T> items;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final double? itemExtent;

  const OptimizedSliverList({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.itemExtent,
  });

  @override
  State<OptimizedSliverList<T>> createState() => _OptimizedSliverListState<T>();
}

class _OptimizedSliverListState<T> extends State<OptimizedSliverList<T>>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (widget.items.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final item = widget.items[index];
          return _OptimizedListItem<T>(
            key: ValueKey('${item.hashCode}_$index'),
            item: item,
            index: index,
            builder: widget.itemBuilder,
          );
        },
        childCount: widget.items.length,
      ),
    );
  }
}
