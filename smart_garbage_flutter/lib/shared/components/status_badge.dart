import 'package:flutter/material.dart';
import '../../core/theme.dart';

enum BadgeType { success, warning, error, info, neutral }

class StatusBadge extends StatelessWidget {
  final String text;
  final BadgeType type;

  const StatusBadge({
    super.key,
    required this.text,
    this.type = BadgeType.neutral,
  });

  Color get _backgroundColor {
    switch (type) {
      case BadgeType.success:
        return AppTheme.success.withValues(alpha: 0.1);
      case BadgeType.warning:
        return AppTheme.warning.withValues(alpha: 0.1);
      case BadgeType.error:
        return AppTheme.error.withValues(alpha: 0.1);
      case BadgeType.info:
        return AppTheme.secondary.withValues(alpha: 0.1);
      case BadgeType.neutral:
        return AppTheme.onSurface.withValues(alpha: 0.1);
    }
  }

  Color get _textColor {
    switch (type) {
      case BadgeType.success:
        return AppTheme.success;
      case BadgeType.warning:
        return const Color(0xFFE69B38); // Darker warning for readability
      case BadgeType.error:
        return AppTheme.error;
      case BadgeType.info:
        return AppTheme.secondary;
      case BadgeType.neutral:
        return AppTheme.onSurface;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: _textColor,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
