import 'package:flutter/material.dart';

import '../state/trip_state.dart';
import '../theme/app_colors.dart';
import '../services/survey_mode.dart';
import '../utils/haptics.dart';
import 'choose_vehicle_screen.dart';
import 'fare_matrix_screen.dart';
import 'map_home_screen.dart';
import 'trip_history_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final TripState tripState;

  const MainNavigationScreen({super.key, required this.tripState});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // Rebuild the visible tab when the audience flips so the Ordinances
    // window switches between the 2020 ordinance and the driver matrix
    // without needing a tab change.
    SurveyModeStore.mode.addListener(_onModeChanged);
  }

  @override
  void dispose() {
    SurveyModeStore.mode.removeListener(_onModeChanged);
    super.dispose();
  }

  void _onModeChanged() {
    if (mounted) setState(() {});
  }

  void _onTabTapped(int index) {
    if (_currentIndex != index) {
      Haptics.selection();
      setState(() {
        _currentIndex = index;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      MapHomeScreen(tripState: widget.tripState, onNavigateTab: _onTabTapped),
      ChooseVehicleScreen(tripState: widget.tripState),
      FareMatrixScreen(tripState: widget.tripState),
      TripHistoryScreen(tripState: widget.tripState),
    ];

    return Scaffold(
      // Body extends behind the frosted glass navigation bar so the map and
      // scroll decks blur underneath it; the body's MediaQuery bottom padding
      // then carries the nav bar height for SafeArea-driven layouts.
      extendBody: true,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.02),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: KeyedSubtree(
          key: ValueKey<int>(_currentIndex),
          child: screens[_currentIndex],
        ),
      ),
      bottomNavigationBar: Container(
        // Genuine corner radius, fare-map style: a plain frosted panel
        // with NO backdrop blur (BackdropFilter smears past its clip).
        // The frost's rounded-top shape comes from the decoration's
        // borderRadius; the hairline is traced separately along only that
        // silhouette.
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Stack(
          children: [
            SafeArea(
              child: Container(
                height: 68,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavItem(
                      index: 0,
                      icon: Icons.map_outlined,
                      activeIcon: Icons.map_rounded,
                      label: 'Fare Map',
                    ),
                    _buildNavItem(
                      index: 1,
                      icon: Icons.electric_rickshaw_outlined,
                      activeIcon: Icons.electric_rickshaw_rounded,
                      label: 'Vehicles',
                    ),
                    _buildNavItem(
                      index: 2,
                      icon: Icons.receipt_long_outlined,
                      activeIcon: Icons.receipt_long_rounded,
                      label: 'Ordinances',
                    ),
                    _buildNavItem(
                      index: 3,
                      icon: Icons.history_outlined,
                      activeIcon: Icons.history_rounded,
                      label: 'History',
                    ),
                  ],
                ),
              ),
            ),
            // Hairline along the rounded-top silhouette only — never the
            // bottom edge at the physical screen end.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _NavbarTopHairlinePainter(
                    hairline: AppColors.outlineVariant.withValues(alpha: 0.35),
                    radius: 24,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;

    return Expanded(
      child: GestureDetector(
        onTap: () => _onTabTapped(index),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primaryContainer.withAlpha(28)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: isSelected ? 1.15 : 1.0,
                duration: const Duration(milliseconds: 260),
                curve: Curves.elasticOut,
                child: Icon(
                  isSelected ? activeIcon : icon,
                  size: 22,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: 'Plus Jakarta Sans',
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.onSurfaceVariant,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, maxLines: 1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Strokes the navbar's rounded-top silhouette ONLY — left edge, top-left
/// arc, top edge, top-right arc, right edge — never the bottom edge, so no
/// hairline can ever appear "extending across the end" of the screen
/// below the navbar.
class _NavbarTopHairlinePainter extends CustomPainter {
  final Color hairline;
  final double radius;

  _NavbarTopHairlinePainter({required this.hairline, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < radius * 2 || size.height < radius) return;
    final Path path = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, radius)
      // Both arcs use the default clockwise sweep — the short, outward
      // bulge for each corner (a counter-clockwise left arc would cave
      // inward through the navbar body).
      ..arcToPoint(Offset(radius, 0), radius: Radius.circular(radius))
      ..lineTo(size.width - radius, 0)
      ..arcToPoint(Offset(size.width, radius), radius: Radius.circular(radius))
      ..lineTo(size.width, size.height);
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = hairline;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_NavbarTopHairlinePainter old) =>
      old.hairline != hairline || old.radius != radius;
}
