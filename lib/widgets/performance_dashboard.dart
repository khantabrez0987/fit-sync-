import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../services/performance_manager.dart';

/// Performance Dashboard Widget for debugging and monitoring
class PerformanceDashboard extends StatefulWidget {
  const PerformanceDashboard({super.key});

  @override
  State<PerformanceDashboard> createState() => _PerformanceDashboardState();
}

class _PerformanceDashboardState extends State<PerformanceDashboard> {
  late final PerformanceManagerImpl _performanceManager;
  Map<String, dynamic>? _dashboardData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _performanceManager = PerformanceManagerImpl.instance;
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final data = _performanceManager.getPerformanceDashboard();
      setState(() {
        _dashboardData = data;
        _isLoading = false;
      });
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Error loading dashboard data: $error');
      }
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Performance Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboardData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _dashboardData == null
              ? const Center(child: Text('Failed to load dashboard data'))
              : _buildDashboard(),
    );
  }

  Widget _buildDashboard() {
    final data = _dashboardData!;
    final systemHealth = data['systemHealth'] as Map<String, dynamic>;
    final recommendations = data['recommendations'] as List<String>;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSystemHealthCard(systemHealth),
          const SizedBox(height: 16),
          _buildCurrentMetricsCard(
              data['currentMetrics'] as PerformanceMetrics),
          const SizedBox(height: 16),
          _buildOperationStatsCard(
              data['operationStats'] as Map<String, dynamic>),
          const SizedBox(height: 16),
          _buildBlockingOperationsCard(
              data['blockingOperations'] as Map<String, Duration>),
          const SizedBox(height: 16),
          _buildErrorStatsCard(data['errorCounts'] as Map<String, dynamic>),
          const SizedBox(height: 16),
          _buildRecommendationsCard(recommendations),
          const SizedBox(height: 16),
          _buildOperationHistoryCard(
              data['operationHistory'] as Map<String, dynamic>),
        ],
      ),
    );
  }

  Widget _buildSystemHealthCard(Map<String, dynamic> health) {
    final status = health['status'] as String;
    final color = _getHealthColor(status);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.health_and_safety, color: color),
                const SizedBox(width: 8),
                Text(
                  'System Health: ${status.toUpperCase()}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildHealthMetric(
                'Total Errors', health['totalErrors'].toString()),
            _buildHealthMetric('Memory Usage', '${health['memoryUsageMB']} MB'),
            _buildHealthMetric('Frame Drops',
                '${health['frameDropPercentage'].toStringAsFixed(1)}%'),
            _buildHealthMetric('Blocking Operations',
                health['hasBlockingOperations'] ? 'Yes' : 'No'),
          ],
        ),
      ),
    );
  }

  Widget _buildHealthMetric(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Color _getHealthColor(String status) {
    switch (status) {
      case 'excellent':
        return Colors.green;
      case 'good':
        return Colors.lightGreen;
      case 'fair':
        return Colors.orange;
      case 'poor':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget _buildCurrentMetricsCard(PerformanceMetrics metrics) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Current Metrics',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            _buildMetricRow('Main Thread Blocking',
                '${metrics.mainThreadBlockingTime.inMilliseconds} ms'),
            _buildMetricRow('Memory Usage', '${metrics.memoryUsageMB} MB'),
            _buildMetricRow('Frame Drop Rate',
                '${metrics.frameDropPercentage.toStringAsFixed(2)}%'),
            _buildMetricRow(
                'Tracked Operations', '${metrics.operationTimes.length}'),
            _buildMetricRow('Timestamp', _formatTimestamp(metrics.timestamp)),
          ],
        ),
      ),
    );
  }

  Widget _buildOperationStatsCard(Map<String, dynamic> stats) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Operation Statistics',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            _buildMetricRow('Total Operations', '${stats['totalOperations']}'),
            _buildMetricRow('Average Duration',
                _formatDuration(stats['averageDuration'] as Duration)),
            _buildMetricRow('Max Duration',
                _formatDuration(stats['maxDuration'] as Duration)),
            _buildMetricRow('Min Duration',
                _formatDuration(stats['minDuration'] as Duration)),
          ],
        ),
      ),
    );
  }

  Widget _buildBlockingOperationsCard(Map<String, Duration> blockingOps) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Blocking Operations (>16ms)',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            if (blockingOps.isEmpty)
              const Text('No blocking operations detected')
            else
              ...blockingOps.entries.map((entry) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            entry.key,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                        Text(
                          '${entry.value.inMilliseconds} ms',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorStatsCard(Map<String, dynamic> errorCounts) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Error Statistics',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            if (errorCounts.isEmpty)
              const Text('No errors recorded')
            else
              ...errorCounts.entries.map((entry) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text(entry.key)),
                        Text(
                          '${entry.value}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _buildRecommendationsCard(List<String> recommendations) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recommendations',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            ...recommendations.map((recommendation) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lightbulb_outline, size: 16),
                      const SizedBox(width: 8),
                      Expanded(child: Text(recommendation)),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildOperationHistoryCard(Map<String, dynamic> history) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Operation History',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            if (history.isEmpty)
              const Text('No operation history available')
            else
              ...history.entries.take(10).map((entry) {
                final stats = entry.value as Map<String, dynamic>;
                return ExpansionTile(
                  title: Text(entry.key),
                  subtitle: Text(
                      'Count: ${stats['count']}, Avg: ${_formatDuration(stats['average'] as Duration)}'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _buildMetricRow('Count', '${stats['count']}'),
                          _buildMetricRow('Average',
                              _formatDuration(stats['average'] as Duration)),
                          _buildMetricRow(
                              'Min', _formatDuration(stats['min'] as Duration)),
                          _buildMetricRow(
                              'Max', _formatDuration(stats['max'] as Duration)),
                          _buildMetricRow('Median',
                              _formatDuration(stats['median'] as Duration)),
                          _buildMetricRow('95th Percentile',
                              _formatDuration(stats['p95'] as Duration)),
                        ],
                      ),
                    ),
                  ],
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    if (duration.inMilliseconds < 1) {
      return '${duration.inMicroseconds}μs';
    } else if (duration.inSeconds < 1) {
      return '${duration.inMilliseconds}ms';
    } else {
      return '${duration.inSeconds}s';
    }
  }

  String _formatTimestamp(DateTime timestamp) {
    return '${timestamp.hour.toString().padLeft(2, '0')}:'
        '${timestamp.minute.toString().padLeft(2, '0')}:'
        '${timestamp.second.toString().padLeft(2, '0')}';
  }
}

/// Floating Action Button for quick access to performance dashboard
class PerformanceDashboardFAB extends StatelessWidget {
  const PerformanceDashboardFAB({super.key});

  @override
  Widget build(BuildContext context) {
    // Only show in debug mode
    if (!kDebugMode) {
      return const SizedBox.shrink();
    }

    return FloatingActionButton(
      mini: true,
      backgroundColor: Colors.orange,
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const PerformanceDashboard(),
          ),
        );
      },
      child: const Icon(Icons.speed, color: Colors.white),
    );
  }
}
