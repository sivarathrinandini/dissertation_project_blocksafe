import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Central design system for BlockSafe
abstract class AppTheme {
  // ── Brand Colors ────────────────────────────────────────────────────────────
  static const Color primary      = Color(0xFF1A237E); // Deep navy-indigo
  static const Color primaryDark  = Color(0xFF0D1257);
  static const Color primaryLight = Color(0xFFE8EAF6); // Very light indigo tint
  static const Color accent       = Color(0xFFF59E0B); // Amber gold
  static const Color accentLight  = Color(0xFFFEF3C7);

  // ── Semantic Colors ─────────────────────────────────────────────────────────
  static const Color success      = Color(0xFF10B981); // Emerald green
  static const Color successLight = Color(0xFFD1FAE5);
  static const Color warning      = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color error        = Color(0xFFEF4444);
  static const Color errorLight   = Color(0xFFFEE2E2);
  static const Color info         = Color(0xFF3B82F6);
  static const Color infoLight    = Color(0xFFEFF6FF);

  // ── Neutral / Surface ───────────────────────────────────────────────────────
  static const Color background   = Color(0xFFF8FAFC);
  static const Color surface      = Color(0xFFFFFFFF);
  static const Color surfaceAlt   = Color(0xFFF1F5F9);
  static const Color inputFill    = Color(0xFFF8FAFC);
  static const Color border       = Color(0xFFE2E8F0);
  static const Color divider      = Color(0xFFF1F5F9);

  // ── Text ────────────────────────────────────────────────────────────────────
  static const Color textPrimary   = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textHint      = Color(0xFFCBD5E1);

  // ── Feature-specific accent colors ─────────────────────────────────────────
  static const Color sendColor     = Color(0xFF3B82F6); // Blue
  static const Color receiveColor  = Color(0xFF10B981); // Green
  static const Color vaultColor    = Color(0xFF8B5CF6); // Purple
  static const Color encodeColor   = Color(0xFFF59E0B); // Amber
  static const Color signColor     = Color(0xFFEF4444); // Red

  // ── Shadows ─────────────────────────────────────────────────────────────────
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: const Color(0xFF1A237E).withValues(alpha: 0.06),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ];

  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ];

  // ── Border Radius ───────────────────────────────────────────────────────────
  static const double radiusSm  = 8;
  static const double radiusMd  = 12;
  static const double radiusLg  = 16;
  static const double radiusXl  = 24;
  static const double radiusFull = 100;

  // ── Spacing ─────────────────────────────────────────────────────────────────
  static const double spaceSm  = 8;
  static const double spaceMd  = 16;
  static const double spaceLg  = 24;
  static const double spaceXl  = 32;

  // ── Gradient ────────────────────────────────────────────────────────────────
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF1A237E), Color(0xFF283593)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient accentGradient = LinearGradient(
    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

// ── Reusable Widgets ──────────────────────────────────────────────────────────

/// Styled section header
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            )),
        if (actionLabel != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              actionLabel!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ),
      ],
    );
  }
}

/// Pill/chip badge
class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color bgColor;

  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    required this.bgColor,
  });

  factory StatusBadge.success(String label) => StatusBadge(
        label: label,
        color: AppTheme.success,
        bgColor: AppTheme.successLight,
      );

  factory StatusBadge.warning(String label) => StatusBadge(
        label: label,
        color: AppTheme.warning,
        bgColor: AppTheme.warningLight,
      );

  factory StatusBadge.error(String label) => StatusBadge(
        label: label,
        color: AppTheme.error,
        bgColor: AppTheme.errorLight,
      );

  factory StatusBadge.info(String label) => StatusBadge(
        label: label,
        color: AppTheme.info,
        bgColor: AppTheme.infoLight,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// Styled info card with colored left border
class InfoCard extends StatelessWidget {
  final String title;
  final String body;
  final Color color;
  final IconData icon;

  const InfoCard({
    super.key,
    required this.title,
    required this.body,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border(left: BorderSide(color: color, width: 4)),
        boxShadow: AppTheme.softShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    )),
                const SizedBox(height: 2),
                Text(body,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Quick action square button
class QuickActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const QuickActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            ),
            child: Icon(icon, color: color, size: 26),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Hex mono-spaced display box with copy button
class HexDisplayBox extends StatelessWidget {
  final String value;
  final String? label;
  final Color? accentColor;

  const HexDisplayBox(this.value, {super.key, this.label, this.accentColor});

  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? AppTheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(label!,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              )),
          const SizedBox(height: 4),
        ],
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  value.isEmpty ? '—' : value,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: value.isEmpty
                        ? AppTheme.textHint
                        : AppTheme.textPrimary,
                  ),
                ),
              ),
              if (value.isNotEmpty) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: value));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Copied to clipboard'),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                  child: Icon(Icons.copy_rounded, size: 16, color: color),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
