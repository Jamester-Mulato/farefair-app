import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../admin_scope.dart';
import '../data/admin_data_source.dart';
import '../data/admin_models.dart';
import '../data/admin_store.dart';
import '../theme/admin_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/trip_detail_dialog.dart';

class TripsPage extends StatelessWidget {
  const TripsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    final data = store.data;
    if (data == null) return const AdminLoading();

    final trips = store.trips;
    final list = store.filteredTrips();
    final discounted = trips.where((trip) => trip.discountType != DiscountType.none).length;
    final review = trips.where((trip) => trip.status != TripStatus.completed).length;
    final avg = store.tripAverage;
    final vehicleIds = data.vehicleIds;

    final totalPages = math.max(1, (list.length / AdminStore.tripsPerPage).ceil());
    final page = math.min(math.max(store.tripPage, 1), totalPages);
    final start = (page - 1) * AdminStore.tripsPerPage;
    final slice = list.skip(start).take(AdminStore.tripsPerPage).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AdminPageHead(
          title: 'Recorded trips',
          subtitle:
              'Fare estimates from the last seven days. Filter, inspect and export the dataset.',
          actions: <Widget>[
            FilledButton(
              onPressed: () => _exportTrips(context, store, list),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(AdminIcons.download, size: 16),
                  SizedBox(width: 6),
                  Text('Export CSV'),
                ],
              ),
            ),
          ],
        ),
        AdminStatStrip(
          items: <(String, String)>[
            ('Records', '${trips.length}'),
            ('Avg estimate', AdminFormat.peso(avg, 2)),
            (
              'Discounted',
              AdminFormat.percent(trips.isEmpty ? 0 : discounted / trips.length),
            ),
            ('Need review', '$review'),
          ],
        ),
        AdminToolbar(
          search: AdminSearchBox(
            hint: 'Search trip ID, route or city',
            initialText: store.tripQuery,
            ariaLabel: 'Search trip records',
            onChanged: (value) => store.update(() {
              store.tripQuery = value;
              store.tripPage = 1;
            }),
          ),
          filters: <Widget>[
            AdminSelect(
              value: store.tripCityId,
              ariaLabel: 'Filter by city',
              items: <(String, String)>[
                ('all', 'All cities'),
                for (final city in store.sortedCities)
                  (city.id, city.displayName),
              ],
              onChanged: (value) => store.update(() {
                store.tripCityId = value;
                store.tripPage = 1;
              }),
            ),
            AdminSelect(
              value: store.tripVehicleId,
              ariaLabel: 'Filter by vehicle',
              items: <(String, String)>[
                ('all', 'All vehicles'),
                for (final id in vehicleIds) (id, VehicleMeta.name(id)),
              ],
              onChanged: (value) => store.update(() {
                store.tripVehicleId = value;
                store.tripPage = 1;
              }),
            ),
            AdminSelect(
              value: store.tripStatus?.name ?? 'all',
              ariaLabel: 'Filter by status',
              items: const <(String, String)>[
                ('all', 'All statuses'),
                ('completed', 'Completed'),
                ('flagged', 'Flagged'),
                ('disputed', 'Disputed'),
              ],
              onChanged: (value) => store.update(() {
                store.tripStatus =
                    value == 'all' ? null : TripStatus.values.byName(value);
                store.tripPage = 1;
              }),
            ),
          ],
          trailing: Text(
            '${list.length} matching record${list.length == 1 ? '' : 's'}',
            style: const TextStyle(fontSize: 11.7, color: AdminColors.muted),
          ),
        ),
        if (list.isEmpty)
          const AdminCard(
            child: AdminEmptyState(
              icon: AdminIcons.route,
              title: 'No trip records match',
              message: 'Clear a filter or try another search term.',
            ),
          )
        else
          AdminCard(
            clip: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AdminDataTable(
                  minWidth: 880,
                  columns: const <AdminColumn>[
                    AdminColumn('Trip', width: 150),
                    AdminColumn('Route', flex: 3),
                    AdminColumn('City / vehicle', width: 158),
                    AdminColumn('Estimate', width: 98, numeric: true),
                    AdminColumn('Status', width: 128),
                    AdminColumn('', width: 92),
                  ],
                  rows: <List<Widget?>>[
                    for (final trip in slice)
                      <Widget?>[
                        AdminPrimaryCell(
                          trip.id,
                          subtitle: AdminFormat.dateTime(trip.timestamp),
                        ),
                        AdminPrimaryCell(
                          '${trip.origin} → ${trip.destination}',
                          subtitle:
                              '${AdminFormat.km(trip.distanceKm)} · ${trip.durationMin} min · '
                              '${trip.passengers} pax${trip.pakyaw ? ' · pakyaw' : ''}',
                        ),
                        AdminPrimaryCell(
                          _cityShort(trip.cityName),
                          subtitle: trip.vehicleName,
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              AdminFormat.peso(trip.estimate, 2),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AdminColors.ink,
                              ),
                            ),
                            Text(
                              trip.discountType.label,
                              style: const TextStyle(
                                fontSize: 10.1,
                                color: AdminColors.muted,
                              ),
                            ),
                          ],
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Tooltip(
                            message: trip.flagReason.isEmpty
                                ? 'Within customary range'
                                : trip.flagReason,
                            child: tripStatusBadge(trip.status),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton(
                            onPressed: () => showTripDetailDialog(context, trip),
                            style: adminSmallButtonStyle,
                            child: const Text('View'),
                          ),
                        ),
                      ],
                  ],
                ),
                AdminPagination(
                  showing:
                      'Showing ${start + 1}–${math.min(start + AdminStore.tripsPerPage, list.length)} of ${list.length}',
                  page: page,
                  totalPages: totalPages,
                  onPrevious:
                      page <= 1 ? null : () => store.update(() => store.tripPage = page - 1),
                  onNext: page >= totalPages
                      ? null
                      : () => store.update(() => store.tripPage = page + 1),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static String _cityShort(String displayName) {
    final comma = displayName.indexOf(',');
    return comma == -1 ? displayName : displayName.substring(0, comma);
  }

  static void _exportTrips(BuildContext context, AdminStore store, List<TripRecord> list) {
    if (list.isEmpty) {
      store.toast('No trip records match the current filters.', ToastKind.info);
      return;
    }
    final filename = 'farefair-trips-${AdminFormat.dateKey(DateTime.now())}.csv';
    AdminCsv.download(filename, AdminCsv.tripRows(list));
    store.record('export.trips', 'Exported ${list.length} trip records to CSV');
    store.toast('Exported ${list.length} trip records.');
  }
}
