import 'package:flutter/material.dart';

import '../data/admin_data_source.dart';
import '../data/admin_models.dart';
import '../theme/admin_theme.dart';
import 'admin_ui.dart';

AdminBadge tripStatusBadge(TripStatus status) => switch (status) {
      TripStatus.completed => const AdminBadge('Completed', tone: AdminTone.ok),
      TripStatus.flagged => const AdminBadge('Flagged', tone: AdminTone.warn),
      TripStatus.disputed => const AdminBadge('Disputed', tone: AdminTone.danger),
    };

Future<void> showTripDetailDialog(BuildContext context, TripRecord trip) {
  return showAdminDialog<void>(
    context,
    eyebrow: 'Trip record',
    title: trip.id,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            tripStatusBadge(trip.status),
            const SizedBox(width: 10),
            Text(
              trip.recordedVia,
              style: const TextStyle(fontSize: 12, color: AdminColors.muted),
            ),
          ],
        ),
        if (trip.flagReason.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          AdminNotice(tone: AdminTone.warn, text: trip.flagReason),
        ],
        const SizedBox(height: 14),
        AdminDetailGrid(
          items: <AdminDetailItem>[
            AdminDetailItem('Date & time', Text(AdminFormat.dateTime(trip.timestamp))),
            AdminDetailItem('City', Text(trip.cityName)),
            AdminDetailItem('Vehicle', Text(trip.vehicleName)),
            AdminDetailItem('Distance', Text(AdminFormat.km(trip.distanceKm))),
            AdminDetailItem('Duration', Text('${trip.durationMin} min')),
            AdminDetailItem(
              'Passengers',
              Text('${trip.passengers}${trip.pakyaw ? ' · pakyaw' : ''}'),
            ),
            AdminDetailItem('Discount', Text(trip.discountType.label)),
            AdminDetailItem(
              'Estimate',
              Text(
                AdminFormat.peso(trip.estimate, 2),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            AdminDetailItem(
              'Customary range',
              Text(
                '${AdminFormat.peso(trip.fareMin, 2)} – ${AdminFormat.peso(trip.fareMax, 2)}',
              ),
            ),
            AdminDetailItem('Recorded via', Text(trip.recordedVia)),
          ],
        ),
        const AdminDivider(),
        const AdminEyebrow('Route'),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(text: trip.origin),
              const TextSpan(
                text: '  →  ',
                style: TextStyle(color: AdminColors.muted2),
              ),
              TextSpan(text: trip.destination),
            ],
          ),
          style: const TextStyle(fontSize: 14.4, color: AdminColors.ink),
        ),
        if (trip.discountType != DiscountType.none) ...<Widget>[
          const SizedBox(height: 10),
          const Text(
            'A statutory 20% discount was applied to this estimate.',
            style: TextStyle(fontSize: 10.7, color: AdminColors.muted2),
          ),
        ],
      ],
    ),
    actions: <Widget>[
      OutlinedButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
    ],
  );
}
