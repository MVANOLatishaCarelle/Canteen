import 'package:flutter/material.dart';

import '../core/theme.dart';

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accentColor = AppColors.ember500,
    this.footnote,
    this.compact = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;
  final Widget? footnote;

  /// Carte basse (accueil du gestionnaire) : marges réduites et note sur une
  /// seule ligne.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
          : const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.ink200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(compact ? 6 : 8),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink500,
                  ),
                  maxLines: 2,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 6 : 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 22 : 24,
              fontWeight: FontWeight.w800,
              color: AppColors.ink900,
            ),
          ),
          if (footnote != null) ...[
            SizedBox(height: compact ? 2 : 6),
            DefaultTextStyle(
              maxLines: compact ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.ink500),
              child: footnote!,
            ),
          ],
        ],
      ),
    );
  }
}
