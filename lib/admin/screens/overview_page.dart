import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../admin_scope.dart';
import '../data/admin_data_source.dart';
import '../data/admin_models.dart';
import '../data/admin_store.dart';
import '../theme/admin_theme.dart';
import '../widgets/admin_ui.dart';
import '../widgets/trip_chart.dart';
import '../widgets/trip_detail_dialog.dart';

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    final data = store.data;
    if (data == null) {
      return store.dataError == null
          ? const AdminLoading()
          : _DataError(message: store.dataError!);
    }

    final cities = store.sortedCities;
    final active = store.activeCity;
    final provisional = store.provisionalCount;
    final activeVehicles = store.totalActiveVehicles;
    final classes = data.vehicleIds.length;
    final trips = store.trips;
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 18
            ? 'Good afternoon'
            : 'Good evening';
    final firstName = store.user?.name.split(' ').first ?? 'there';
    final activeName = active?.shortName ?? '—';

    return LayoutBuilder(
      builder: (context, _) {
        final viewport = MediaQuery.sizeOf(context).width;
        final kpiColumns = viewport >= AdminBreakpoints.wide
            ? 4
            : (viewport >= AdminBreakpoints.small ? 2 : 1);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AdminPageHead(
              title: '$greeting, $firstName',
              subtitle: 'Here is how the ${cities.length}-city network is looking this week.',
              actions: <Widget>[
                OutlinedButton(
                  onPressed: () {
                    store.update(() {
                      store.cityStatus = CityStatusFilter.provisional;
                    });
                    store.navigate(AdminRoute.cities);
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(AdminIcons.alert, size: 16),
                      const SizedBox(width: 6),
                      Text('$provisional provisional'),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => store.navigate(AdminRoute.trips),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(AdminIcons.route, size: 16),
                      SizedBox(width: 6),
                      Text('Trip records'),
                    ],
                  ),
                ),
              ],
            ),
            AdminWrapGrid(
              columns: kpiColumns,
              spacing: 15,
              runSpacing: 15,
              children: <Widget>[
                _KpiCard(
                  label: 'City datasets',
                  value: '${cities.length}',
                  unit: 'datasets',
                  icon: AdminIcons.city,
                  note: '$activeName is the live dataset',
                  noteIcon: AdminIcons.pin,
                  noteTone: AdminTone.ok,
                ),
                _KpiCard(
                  label: 'Active vehicles',
                  value: '$activeVehicles',
                  unit: 'in service',
                  icon: AdminIcons.fare,
                  tone: AdminTone.info,
                  note: '$classes vehicle classes across the network',
                  noteIcon: AdminIcons.trend,
                ),
                _KpiCard(
                  label: 'Provisional',
                  value: '$provisional',
                  unit: 'datasets',
                  icon: AdminIcons.alert,
                  tone: AdminTone.warn,
                  note: provisional > 0
                      ? 'Awaiting LGU verification'
                      : 'All datasets verified',
                  noteIcon: AdminIcons.alert,
                  noteTone: provisional > 0 ? AdminTone.warn : AdminTone.ok,
                ),
                _KpiCard(
                  label: 'Trips this week',
                  value: '${trips.length}',
                  unit: 'records',
                  icon: AdminIcons.route,
                  note: 'Avg ${AdminFormat.peso(store.tripAverage, 2)} per estimate',
                  noteIcon: AdminIcons.trend,
                  noteTone: AdminTone.ok,
                ),
              ],
            ),
            const SizedBox(height: 16),
            AdminTwoColumn(
              first: _TripVolumeCard(trips: trips, flagged: store.flaggedTrips),
              second: _FareSnapshotCard(
                city: active,
                activeName: activeName,
                vehicles: active?.vehicles ?? const <VehicleTariff>[],
                onOpenMatrix: () {
                  store.ensureDraft();
                  store.navigate(AdminRoute.fares);
                },
              ),
            ),
            const SizedBox(height: 16),
            AdminTwoColumn(
              first: _RecentTripsCard(trips: trips),
              second: _ReadinessCard(
                cities: cities,
                liveCityId: store.activeCityId,
                provisional: provisional,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DataError extends StatelessWidget {
  const _DataError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(20),
      child: AdminNotice(
        tone: AdminTone.danger,
        title: 'Datasets could not be loaded.',
        text: message,
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
    this.tone = AdminTone.ok,
    required this.note,
    this.noteIcon,
    this.noteTone,
  });

  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final AdminTone tone;
  final String note;
  final IconData? noteIcon;
  final AdminTone? noteTone;

  @override
  Widget build(BuildContext context) {
    final noteColor = (noteTone ?? AdminTone.neutral).foreground;
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 16),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -46,
            top: -52,
            child: Container(
              width: 110,
              height: 110,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[Color(0x29ABD0AF), Color(0x00ABD0AF)],
                  stops: <double>[0, 0.7],
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.2,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: AdminColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tone.background,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 18, color: tone.foreground),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 30.4,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -1.05,
                      height: 1.05,
                      color: AdminColors.ink,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      unit,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: AdminColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  if (noteIcon != null) ...<Widget>[
                    Icon(noteIcon, size: 13, color: noteColor),
                    const SizedBox(width: 5),
                  ],
                  Expanded(
                    child: Text(
                      note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.4,
                        height: 1.4,
                        color: noteColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TripVolumeCard extends StatelessWidget {
  const _TripVolumeCard({required this.trips, required this.flagged});

  final List<TripRecord> trips;
  final int flagged;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AdminCardHead(
            title: 'Trip volume',
            subtitle: 'Estimates recorded per day · last 7 days',
            trailing: AdminPill('${trips.length} total'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            child: TripVolumeChart(trips: trips),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 14,
              runSpacing: 6,
              children: <Widget>[
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _LegendDot(),
                    SizedBox(width: 6),
                    Text(
                      'Recorded trips',
                      style: TextStyle(fontSize: 11.2, color: AdminColors.muted),
                    ),
                  ],
                ),
                Text(
                  '$flagged need review',
                  style: const TextStyle(fontSize: 11.2, color: AdminColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: const BoxDecoration(
        color: AdminColors.forest600,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _FareSnapshotCard extends StatelessWidget {
  const _FareSnapshotCard({
    required this.city,
    required this.activeName,
    required this.vehicles,
    required this.onOpenMatrix,
  });

  final CityDataset? city;
  final String activeName;
  final List<VehicleTariff> vehicles;
  final VoidCallback onOpenMatrix;

  @override
  Widget build(BuildContext context) {
    final sorted = vehicles.toList(growable: false)
      ..sort((a, b) => b.baseFare.compareTo(a.baseFare));
    final maxBase = sorted.fold<double>(
      1,
      (max, vehicle) => math.max(max, vehicle.baseFare),
    );

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AdminCardHead(
            title: 'Fare snapshot',
            subtitle: 'Base fare · $activeName',
            trailing: AdminBadge(
              '${vehicles.length} vehicles',
              plain: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20).copyWith(top: 18, bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (sorted.isEmpty)
                  const Text(
                    'No vehicles configured for this city.',
                    style: TextStyle(fontSize: 12.5, color: AdminColors.muted),
                  )
                else
                  for (var i = 0; i < sorted.length; i += 1) ...<Widget>[
                    AdminBarRow(
                      label: sorted[i].displayName,
                      value: AdminFormat.peso(sorted[i].baseFare),
                      fraction: sorted[i].baseFare / maxBase,
                    ),
                    if (i != sorted.length - 1) const SizedBox(height: 11),
                  ],
                const AdminDivider(),
                Row(
                  children: <Widget>[
                    OutlinedButton(
                      onPressed: onOpenMatrix,
                      style: adminSmallButtonStyle,
                      child: const Text('Open fare matrix'),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Per-km rates and caps live in the editor.',
                        style: TextStyle(fontSize: 11, color: AdminColors.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentTripsCard extends StatelessWidget {
  const _RecentTripsCard({required this.trips});

  final List<TripRecord> trips;

  @override
  Widget build(BuildContext context) {
    final recent = trips.take(6).toList(growable: false);
    final store = AdminScope.of(context);

    return AdminCard(
      clip: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AdminCardHead(
            title: 'Recent trip records',
            subtitle: 'Latest estimates across all cities',
            trailing: OutlinedButton(
              onPressed: () => store.navigate(AdminRoute.trips),
              style: adminSmallButtonStyle,
              child: const Text('View all'),
            ),
          ),
          if (recent.isEmpty)
            const AdminEmptyState(
              icon: AdminIcons.route,
              title: 'No trips recorded yet',
              message: 'Trip estimates will appear here once passengers record fares.',
            )
          else
            AdminDataTable(
              minWidth: 620,
              columns: const <AdminColumn>[
                AdminColumn('Trip', width: 96),
                AdminColumn('Route', flex: 3),
                AdminColumn('Vehicle', width: 104),
                AdminColumn('Estimate', width: 96, numeric: true),
                AdminColumn('Status', width: 112),
                AdminColumn('', width: 92),
              ],
              rows: <List<Widget?>>[
                for (final trip in recent)
                  <Widget?>[
                    AdminPrimaryCell(
                      trip.id,
                      subtitle: AdminFormat.time(trip.timestamp),
                    ),
                    AdminPrimaryCell(
                      '${trip.origin} → ${trip.destination}',
                      subtitle: '${_cityShort(trip.cityName)} · ${AdminFormat.km(trip.distanceKm)}',
                    ),
                    Text(trip.vehicleName, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      AdminFormat.peso(trip.estimate, 2),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AdminColors.ink,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: tripStatusBadge(trip.status),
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
        ],
      ),
    );
  }
}

String _cityShort(String displayName) {
  final comma = displayName.indexOf(',');
  return comma == -1 ? displayName : displayName.substring(0, comma);
}

class _ReadinessCard extends StatelessWidget {
  const _ReadinessCard({
    required this.cities,
    required this.liveCityId,
    required this.provisional,
  });

  final List<CityDataset> cities;
  final String? liveCityId;
  final int provisional;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AdminCardHead(
            title: 'Dataset readiness',
            subtitle: 'Active vehicles and verification state',
            trailing: provisional > 0
                ? AdminBadge('$provisional provisional', tone: AdminTone.warn)
                : const AdminBadge('All verified', tone: AdminTone.ok),
          ),
          Padding(
            padding: const EdgeInsets.all(20).copyWith(top: 18, bottom: 18),
            child: Column(
              children: <Widget>[
                for (var i = 0; i < cities.length; i += 1) ...<Widget>[
                  _CityReadinessRow(
                    city: cities[i],
                    live: cities[i].id == liveCityId,
                  ),
                  if (i != cities.length - 1)
                    Container(
                      height: 1,
                      margin: const EdgeInsets.symmetric(vertical: 11),
                      color: AdminColors.lineSoft,
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CityReadinessRow extends StatelessWidget {
  const _CityReadinessRow({required this.city, required this.live});

  final CityDataset city;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final active = city.activeVehicles;
    final total = city.vehicles.length;
    return Row(
      children: <Widget>[
        AdminStatusDot(ok: live),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                city.shortName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.8,
                  fontWeight: FontWeight.w600,
                  color: AdminColors.ink,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                '$active/$total vehicles · ${city.region.isEmpty ? city.province : city.region}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10.9, color: AdminColors.muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        AdminBadge(
          live ? 'Live' : 'Candidate',
          tone: live ? AdminTone.ok : AdminTone.warn,
        ),
      ],
    );
  }
}
