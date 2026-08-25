import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../../core/api_client.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';

/// Connectivity state
enum HealthStatus { loading, connected, error }

class HealthState {
  final HealthStatus status;
  final String message;
  final String? detail;
  const HealthState(this.status, this.message, {this.detail});
}

/// Provider that pings the Node /health endpoint
final healthProvider = FutureProvider<HealthState>((ref) async {
  final dio = ref.watch(apiClientProvider);
  try {
    final response = await dio.get(AppConstants.healthEndpoint);
    if (response.statusCode == 200 && response.data['status'] == 'ok') {
      final mongo = response.data['mongodb'] ?? 'unknown';
      return HealthState(
        HealthStatus.connected,
        'Connected to backend: OK',
        detail: 'MongoDB: $mongo',
      );
    }
    return const HealthState(HealthStatus.error, 'Backend returned unexpected response');
  } on DioException catch (e) {
    return HealthState(
      HealthStatus.error,
      'Cannot reach backend',
      detail: e.message,
    );
  }
});

/// Banner widget shown on splash/home showing backend connectivity
class HealthBanner extends ConsumerWidget {
  const HealthBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final healthAsync = ref.watch(healthProvider);

    return healthAsync.when(
      loading: () => _buildBanner(
        context,
        icon: Icons.sync_rounded,
        color: AppTheme.warning,
        title: 'Connecting to backend...',
        subtitle: AppConstants.apiBaseUrl,
        spinning: true,
      ),
      data: (health) {
        final isHealthy = health.status == HealthStatus.connected;
        return _buildBanner(
          context,
          icon: isHealthy ? Icons.check_circle_rounded : Icons.error_rounded,
          color: isHealthy ? AppTheme.success : AppTheme.error,
          title: health.message,
          subtitle: health.detail ?? '',
          spinning: false,
        );
      },
      error: (e, _) => _buildBanner(
        context,
        icon: Icons.error_rounded,
        color: AppTheme.error,
        title: 'Backend unreachable',
        subtitle: e.toString(),
        spinning: false,
      ),
    );
  }

  Widget _buildBanner(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required bool spinning,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          spinning
              ? SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                )
              : Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: color.withValues(alpha: 0.7),
                        ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
