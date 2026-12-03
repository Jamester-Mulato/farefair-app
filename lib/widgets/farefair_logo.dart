import 'package:flutter/material.dart';

/// The FareFair brand mark.
///
/// Renders the shipped logo from `assets/images/farefair_logo.png`. If the
/// asset has not been dropped in yet, it falls back to the app's original
/// tricycle badge so a missing file can never break the header.
class FareFairLogoMark extends StatelessWidget {
  final double size;
  final double radius;

  const FareFairLogoMark({
    super.key,
    this.size = 40,
    this.radius = 12,
  });

  static const String assetPath = 'assets/images/farefair_logo.png';

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF1B5E3F),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Image.asset(
        assetPath,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
          return Icon(
            Icons.local_taxi,
            color: Colors.white,
            size: size * 0.55,
          );
        },
      ),
    );
  }
}
