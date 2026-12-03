import 'package:flutter/material.dart';

import '../services/city_registry.dart';
import '../services/survey_mode.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../state/trip_state.dart';
import '../utils/haptics.dart';
import 'farefair_logo.dart';

class FareFairAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final bool showBackButton;
  final VoidCallback? onBack;
  final TripState? tripState;

  const FareFairAppBar({
    super.key,
    this.title,
    this.showBackButton = false,
    this.onBack,
    this.tripState,
  });

  @override
  Size get preferredSize => const Size.fromHeight(60);

  void _showCitySelector(BuildContext context) {
    showCitySelector(context, tripState: tripState);
  }

  /// Shared Agusan del Norte city-selector bottom sheet, also used by the floating
  /// liquid glass header deck on the Fare Map home screen.
  static void showCitySelector(BuildContext context, {TripState? tripState}) {
    // City catalog from the data-driven registry: the active focus city
    // (Cabadbaran) first, then every deployable candidate city.
    final cities = CityRegistry.instance.allCities
        .map((profile) => profile.displayName)
        .toList(growable: false);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceWarmCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Select Agusan del Norte City',
                      style: AppTypography.headlineSm,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Adapts the fare reference and the active city matrix',
                      style: AppTypography.bodyMd,
                    ),
                    const SizedBox(height: 18),
                    // Users — the app-wide audience switch. Choosing a role here
                    // changes the framing (which instrument governs) on every tab;
                    // it never changes the selected city below.
                    Text(
                      'USERS',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<SurveyMode>(
                      valueListenable: SurveyModeStore.mode,
                      builder: (context, current, _) {
                        return Row(
                          children: [
                            Expanded(
                              child: _SurveyRoleCard(
                                icon: Icons.account_balance_outlined,
                                label: SurveyMode.lgu.label,
                                caption: 'Ordinance',
                                selected: current == SurveyMode.lgu,
                                onTap: () =>
                                    SurveyModeStore.set(SurveyMode.lgu),
                                semanticsLabel:
                                    '${SurveyMode.lgu.label}, ordinance view',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _SurveyRoleCard(
                                icon: Icons.electric_rickshaw_outlined,
                                label: SurveyMode.driver.label,
                                caption: 'Matrix',
                                selected: current == SurveyMode.driver,
                                onTap: () =>
                                    SurveyModeStore.set(SurveyMode.driver),
                                semanticsLabel:
                                    '${SurveyMode.driver.label}, matrix view',
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'CITIES',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (int index = 0; index < cities.length; index++) ...[
                      if (index > 0)
                        const Divider(
                          height: 1,
                          color: AppColors.surfaceContainer,
                        ),
                      Builder(
                        builder: (context) {
                          final city = cities[index];
                          final isSelected = tripState?.selectedCity == city;
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.secondaryContainer
                                    : AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.location_city,
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.onSurfaceVariant,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              city,
                              style: AppTypography.labelMd.copyWith(
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.onSurface,
                              ),
                            ),
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle,
                                    color: AppColors.primary,
                                    size: 20,
                                  )
                                : null,
                            onTap: () {
                              tripState?.setSelectedCity(city);
                              Navigator.pop(ctx);
                            },
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface.withAlpha(235),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              if (showBackButton) ...[
                IconButton(
                  icon: const Icon(
                    Icons.arrow_back,
                    color: AppColors.onSurface,
                    size: 24,
                  ),
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 4),
              ] else ...[
                // Brand Logo Badge
                const FareFairLogoMark(),
                const SizedBox(width: 12),
              ],

              // Title & City Subtitle (FittedBox: extreme accessibility
              // text scaling compresses the two-line brand lockup instead of
              // overflowing the deck's fixed height.)
              Expanded(
                child: title != null
                    ? Text(
                        title!,
                        style: AppTypography.headlineSm,
                        overflow: TextOverflow.ellipsis,
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Flexible(
                                  child: Text(
                                    'FareFair',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.onSurface,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'AGUSAN DEL NORTE',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.location_on,
                                  size: 13,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 2),
                                Flexible(
                                  child: Text(
                                    tripState?.selectedCity ??
                                        CityRegistry
                                            .instance
                                            .activeProfile
                                            .displayName,
                                    style: AppTypography.labelSm.copyWith(
                                      color: AppColors.onSurfaceVariant,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
              ),

              // Right Actions
              Row(
                children: [
                  IconButton(
                    tooltip: 'Select City / Municipality',
                    icon: const Icon(
                      Icons.tune,
                      color: AppColors.onSurfaceVariant,
                      size: 22,
                    ),
                    onPressed: () => _showCitySelector(context),
                  ),
                  GestureDetector(
                    onTap: () => _showCitySelector(context),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person,
                        color: AppColors.onPrimary,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the two audience cards in the selector sheet. The selected card
/// fills with the app's primary ink, the icon chip inverts, and the caption
/// under the label names what that role reads (ordinance vs. matrix).
class _SurveyRoleCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String caption;
  final bool selected;
  final VoidCallback onTap;
  final String semanticsLabel;

  const _SurveyRoleCard({
    required this.icon,
    required this.label,
    required this.caption,
    required this.selected,
    required this.onTap,
    required this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final Color foreground = selected
        ? AppColors.onPrimary
        : AppColors.onSurface;
    final Color captionColor = selected
        ? AppColors.onPrimary.withValues(alpha: 0.7)
        : AppColors.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      child: GestureDetector(
        onTap: () {
          Haptics.selection();
          onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : AppColors.outlineVariant.withValues(alpha: 0.5),
            ),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x2217304D),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.onPrimary.withValues(alpha: 0.16)
                      : AppColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: foreground),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: AppTypography.labelMd.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSm.copyWith(
                        color: captionColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
