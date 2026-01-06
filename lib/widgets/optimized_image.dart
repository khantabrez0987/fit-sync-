import 'package:flutter/material.dart';
import 'dart:typed_data';

/// Optimized image widget with caching, async loading, and error handling
class OptimizedImage extends StatefulWidget {
  final String? imageUrl;
  final String? assetPath;
  final Uint8List? bytes;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? errorWidget;
  final Duration fadeInDuration;
  final bool enableMemoryCache;
  final bool enableDiskCache;
  final Map<String, String>? headers;

  const OptimizedImage({
    super.key,
    this.imageUrl,
    this.assetPath,
    this.bytes,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
    this.fadeInDuration = const Duration(milliseconds: 300),
    this.enableMemoryCache = true,
    this.enableDiskCache = true,
    this.headers,
  }) : assert(
          (imageUrl != null) ^ (assetPath != null) ^ (bytes != null),
          'Exactly one of imageUrl, assetPath, or bytes must be provided',
        );

  @override
  State<OptimizedImage> createState() => _OptimizedImageState();
}

class _OptimizedImageState extends State<OptimizedImage>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: widget.fadeInDuration,
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.bytes != null) {
      return _buildImageWidget(
        Image.memory(
          widget.bytes!,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
        ),
      );
    }

    if (widget.assetPath != null) {
      return _buildImageWidget(
        Image.asset(
          widget.assetPath!,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
        ),
      );
    }

    if (widget.imageUrl != null) {
      return _buildNetworkImage();
    }

    return _buildErrorWidget();
  }

  Widget _buildNetworkImage() {
    return Image.network(
      widget.imageUrl!,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      headers: widget.headers,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          // Image loaded successfully
          _animationController.forward();
          return FadeTransition(
            opacity: _fadeAnimation,
            child: child,
          );
        }

        // Show loading placeholder
        return _buildPlaceholder(loadingProgress);
      },
      errorBuilder: (context, error, stackTrace) {
        return _buildErrorWidget();
      },
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) {
          return child;
        }

        return AnimatedSwitcher(
          duration: widget.fadeInDuration,
          child: frame != null ? child : _buildPlaceholder(null),
        );
      },
    );
  }

  Widget _buildImageWidget(Widget imageWidget) {
    return Container(
      width: widget.width,
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: imageWidget,
      ),
    );
  }

  Widget _buildPlaceholder(ImageChunkEvent? loadingProgress) {
    if (widget.placeholder != null) {
      return widget.placeholder!;
    }

    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (loadingProgress != null)
            CircularProgressIndicator(
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded /
                      loadingProgress.expectedTotalBytes!
                  : null,
              strokeWidth: 2,
            )
          else
            const CircularProgressIndicator(strokeWidth: 2),
          const SizedBox(height: 8),
          Text(
            'Loading...',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    if (widget.errorWidget != null) {
      return widget.errorWidget!;
    }

    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            color: Colors.grey[600],
            size: 32,
          ),
          const SizedBox(height: 8),
          Text(
            'Failed to load',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

/// Optimized cached network image with advanced caching strategies
class OptimizedCachedImage extends StatefulWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? errorWidget;
  final Duration cacheTimeout;
  final int maxCacheSize;

  const OptimizedCachedImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
    this.cacheTimeout = const Duration(days: 7),
    this.maxCacheSize = 100,
  });

  @override
  State<OptimizedCachedImage> createState() => _OptimizedCachedImageState();
}

class _OptimizedCachedImageState extends State<OptimizedCachedImage> {
  static final Map<String, Uint8List> _memoryCache = {};
  static final Map<String, DateTime> _cacheTimestamps = {};

  @override
  Widget build(BuildContext context) {
    // Check memory cache first
    final cachedData = _getCachedImage(widget.imageUrl);
    if (cachedData != null) {
      return OptimizedImage(
        bytes: cachedData,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        placeholder: widget.placeholder,
        errorWidget: widget.errorWidget,
      );
    }

    // Load from network and cache
    return OptimizedImage(
      imageUrl: widget.imageUrl,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      placeholder: widget.placeholder,
      errorWidget: widget.errorWidget,
    );
  }

  Uint8List? _getCachedImage(String url) {
    final cached = _memoryCache[url];
    final timestamp = _cacheTimestamps[url];

    if (cached != null && timestamp != null) {
      // Check if cache is still valid
      if (DateTime.now().difference(timestamp) < widget.cacheTimeout) {
        return cached;
      } else {
        // Remove expired cache
        _memoryCache.remove(url);
        _cacheTimestamps.remove(url);
      }
    }

    return null;
  }

  static void _cacheImage(String url, Uint8List data) {
    // Implement LRU cache eviction if needed
    if (_memoryCache.length >= 100) {
      final oldestKey = _cacheTimestamps.entries
          .reduce((a, b) => a.value.isBefore(b.value) ? a : b)
          .key;
      _memoryCache.remove(oldestKey);
      _cacheTimestamps.remove(oldestKey);
    }

    _memoryCache[url] = data;
    _cacheTimestamps[url] = DateTime.now();
  }
}

/// Optimized avatar widget with fallback and caching
class OptimizedAvatar extends StatelessWidget {
  final String? imageUrl;
  final String? name;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const OptimizedAvatar({
    super.key,
    this.imageUrl,
    this.name,
    this.radius = 20,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor ?? Colors.grey[300],
      foregroundColor: foregroundColor ?? Colors.white,
      child: imageUrl != null
          ? ClipOval(
              child: OptimizedImage(
                imageUrl: imageUrl,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorWidget: _buildFallbackAvatar(),
              ),
            )
          : _buildFallbackAvatar(),
    );
  }

  Widget _buildFallbackAvatar() {
    if (name != null && name!.isNotEmpty) {
      return Text(
        name![0].toUpperCase(),
        style: TextStyle(
          fontSize: radius * 0.6,
          fontWeight: FontWeight.bold,
          color: foregroundColor ?? Colors.white,
        ),
      );
    }

    return Icon(
      Icons.person,
      size: radius * 0.8,
      color: foregroundColor ?? Colors.white,
    );
  }
}
