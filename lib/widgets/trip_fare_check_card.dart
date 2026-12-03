import 'package:flutter/material.dart';

import '../services/trip_analysis.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Offline fare-check card shown under a recorded trip.
///
/// The verdict is computed by [analyzeTripRecord] on the device and never
/// waits for a network call. The only optional online step in FareFair is the
/// server-side narrative, which can re-word this card but cannot change it.
class TripFareCheckCard extends StatelessWidget {
  final TripAnalysis analysis;

  const TripFareCheckCard({super.key, required this.analysis});

  @override
  Widget build(BuildContext context) {
    final _RiskStyle style = _styleFor(analysis.risk);
    final List<TripFinding> findings = analysis.findings
        .take(3)
        .toList(growable: false);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: style.border, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(style.icon, size: 17, color: style.accent),
              const SizedBox(width: 7),
              const Text(
                'Fare check',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: style.accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: style.accent.withValues(alpha: 0.32),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  analysis.risk.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                    color: style.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            analysis.headline,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyMd.copyWith(
              fontSize: 12.5,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurface,
            ),
          ),
          if (findings.isNotEmpty) ...[
            const SizedBox(height: 9),
            for (final TripFinding finding in findings)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: _severityColor(finding.severity),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        finding.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 9),
          Row(
            children: [
              const Icon(
                Icons.offline_bolt,
                size: 12,
                color: AppColors.outline,
              ),
              const SizedBox(width: 4),
              const Expanded(
                child: Text(
                  'Computed on this device · works offline',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: AppColors.outline),
                ),
              ),
              Text(
                'Confidence ${(analysis.confidence * 100).round()}%',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.outline,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _severityColor(TripSeverity severity) => switch (severity) {
    TripSeverity.high => AppColors.error,
    TripSeverity.medium => AppColors.tertiaryContainer,
    TripSeverity.low => AppColors.outline,
  };
}

class _RiskStyle {
  const _RiskStyle({
    required this.accent,
    required this.background,
    required this.border,
    required this.icon,
  });

  final Color accent;
  final Color background;
  final Color border;
  final IconData icon;
}

_RiskStyle _styleFor(TripRisk risk) => switch (risk) {
  TripRisk.clear => const _RiskStyle(
    accent: AppColors.primary,
    background: AppColors.activeCardBg,
    border: AppColors.primaryFixedDim,
    icon: Icons.verified_outlined,
  ),
  TripRisk.watch => const _RiskStyle(
    accent: AppColors.onTertiaryFixedVariant,
    background: AppColors.tertiaryFixed,
    border: AppColors.tertiaryFixedDim,
    icon: Icons.visibility_outlined,
  ),
  TripRisk.review => const _RiskStyle(
    accent: AppColors.tertiaryContainer,
    background: Color(0xFFFFF2E4),
    border: AppColors.tertiaryFixedDim,
    icon: Icons.report_problem_outlined,
  ),
  TripRisk.serious => const _RiskStyle(
    accent: AppColors.error,
    background: AppColors.errorContainer,
    border: Color(0xFFF3B6B0),
    icon: Icons.gpp_bad_outlined,
  ),
};
