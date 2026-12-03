import 'package:flutter/material.dart';

import '../services/fare_matrix_selector.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Result of the printed-place sheet. A null [option] means the rider cleared
/// the choice and wants the barangay boundary to price the ride again.
class PrintedPlacePickerResult {
  const PrintedPlacePickerResult(this.option);

  final FarePlaceOption? option;
}

/// Lists every printed place the ordinance prices inside one barangay, with
/// the row and amount each choice would quote.
///
/// The sheet never invents a fare: every amount is the row that
/// [FareMatrixSelector.optionsFor] matched for that printed place.
class PrintedPlacePicker extends StatelessWidget {
  const PrintedPlacePicker({
    super.key,
    required this.title,
    required this.barangay,
    required this.options,
    this.selectedPlaceId,
  });

  final String title;
  final String barangay;
  final List<FarePlaceOption> options;
  final String? selectedPlaceId;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.66,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: AppTypography.headlineSm),
                  const SizedBox(height: 4),
                  Text(
                    'The GPS places this end only inside $barangay. The '
                    'ordinance prints ${options.length} '
                    '${options.length == 1 ? 'fare' : 'fares'} there, so the '
                    'sitio decides — choose the printed place you mean.',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.outline,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                shrinkWrap: true,
                itemCount: options.length,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(height: 6),
                itemBuilder: (BuildContext context, int index) {
                  final FarePlaceOption option = options[index];
                  final bool selected = option.placeId == selectedPlaceId;
                  return Material(
                    color: selected
                        ? AppColors.primaryFixed
                        : AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.pop(
                        context,
                        PrintedPlacePickerResult(option),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    option.label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Row ${option.row}: '
                                    '${option.printedFrom} → '
                                    '${option.printedTo}'
                                    '${option.isBareBarangay ? ' · whole barangay' : ''}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      height: 1.3,
                                      color: AppColors.outline,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '₱${option.regular.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                            if (selected) ...<Widget>[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: AppColors.primary,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: TextButton.icon(
                onPressed: () => Navigator.pop(
                  context,
                  const PrintedPlacePickerResult(null),
                ),
                icon: const Icon(Icons.location_on_outlined, size: 17),
                label: Text('Use the $barangay boundary only'),
                style: TextButton.styleFrom(foregroundColor: AppColors.outline),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
