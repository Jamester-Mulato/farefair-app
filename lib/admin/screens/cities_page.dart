import 'package:flutter/material.dart';

import '../admin_scope.dart';
import '../auth/admin_credentials.dart';
import '../data/admin_data_source.dart';
import '../data/admin_store.dart';
import '../theme/admin_theme.dart';
import '../widgets/admin_ui.dart';

class CitiesPage extends StatelessWidget {
  const CitiesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    final data = store.data;
    if (data == null) return const AdminLoading();

    final cities = store.sortedCities;
    final filtered = store.filteredCities();
    final active = store.activeCity;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AdminPageHead(
              title: 'Dataset directory',
              subtitle:
                  'Every city bundled with FareFair. Open a dataset to inspect policy, vehicles and provenance.',
              actions: <Widget>[
                if (store.provisionalCount > 0)
                  OutlinedButton(
                    onPressed: () => store.update(() {
                      store.cityStatus = CityStatusFilter.provisional;
                    }),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(AdminIcons.alert, size: 16),
                        SizedBox(width: 6),
                        Text('Review provisional'),
                      ],
                    ),
                  ),
              ],
            ),
            AdminStatStrip(
              items: <(String, String)>[
                ('Datasets', '${cities.length}'),
                ('Live dataset', active?.shortName ?? '—'),
                ('Provisional', '${store.provisionalCount}'),
                ('Active vehicles', '${store.totalActiveVehicles}'),
              ],
            ),
            AdminToolbar(
              search: AdminSearchBox(
                hint: 'Search city, province or region',
                initialText: store.cityQuery,
                ariaLabel: 'Search city datasets',
                onChanged: (value) => store.update(() => store.cityQuery = value),
              ),
              filters: <Widget>[
                AdminSelect(
                  value: store.cityStatus.name,
                  ariaLabel: 'Filter by status',
                  items: const <(String, String)>[
                    ('all', 'All statuses'),
                    ('active', 'Active dataset'),
                    ('candidate', 'Candidates'),
                    ('provisional', 'Provisional'),
                  ],
                  onChanged: (value) => store.update(() {
                    store.cityStatus = CityStatusFilter.values.byName(value);
                  }),
                ),
              ],
              trailing: Text(
                '${filtered.length} of ${cities.length} datasets',
                style: const TextStyle(fontSize: 11.7, color: AdminColors.muted),
              ),
            ),
            if (filtered.isEmpty)
              const AdminCard(
                child: AdminEmptyState(
                  icon: AdminIcons.search,
                  title: 'No datasets match',
                  message: 'Try a different city, province or status filter.',
                ),
              )
            else
              AdminCard(
                clip: true,
                child: AdminDataTable(
                  minWidth: 1040,
                  columns: const <AdminColumn>[
                    AdminColumn('City', flex: 3, width: 232),
                    AdminColumn('Region', flex: 2),
                    AdminColumn('Access', width: 112),
                    AdminColumn('Status', width: 124),
                    AdminColumn('Vehicles', width: 88, numeric: true),
                    AdminColumn('Ordinances', width: 112, numeric: true),
                    AdminColumn('Last verified', width: 118),
                    AdminColumn('', width: 170),
                  ],
                  rows: <List<Widget?>>[
                    for (final city in filtered)
                      <Widget?>[
                        AdminPrimaryCell(
                          city.displayName,
                          subtitle:
                              '${city.province}${city.provenance.provisional ? ' · provisional' : ''}',
                        ),
                        Text(city.region.isEmpty ? '—' : city.region),
                        _AccessTag(cityId: city.id),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: city.id == store.activeCityId
                              ? const AdminBadge('Active', tone: AdminTone.ok)
                              : const AdminBadge('Candidate', tone: AdminTone.warn),
                        ),
                        Text('${city.activeVehicles}/${city.vehicles.length}'),
                        Text('${city.ordinances.length}'),
                        Text(_verified(city.provenance.lastVerified)),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 4,
                            runSpacing: 4,
                            children: <Widget>[
                              OutlinedButton(
                                onPressed: () => _openCityDialog(context, store, city.id),
                                style: adminSmallButtonStyle,
                                child: const Text('View'),
                              ),
                              if (store.can(AdminAction.cityActivate) &&
                                  city.id != store.activeCityId)
                                TextButton(
                                  onPressed: () => store.setActiveCity(city.id),
                                  style: adminSmallButtonStyle,
                                  child: const Text('Set live'),
                                ),
                            ],
                          ),
                        ),
                      ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  static String _verified(String? raw) {
    if (raw == null || raw.isEmpty) return 'Not verified';
    final parsed = DateTime.tryParse(raw);
    return parsed == null ? raw : AdminFormat.date(parsed);
  }
}

class _AccessTag extends StatelessWidget {
  const _AccessTag({required this.cityId});

  final String cityId;

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    final user = store.user;
    if (user == null) return const SizedBox.shrink();
    if (user.role == AdminRole.analyst) {
      return const Text(
        'Read-only',
        style: TextStyle(fontSize: 11.2, color: AdminColors.muted),
      );
    }
    if (user.role == AdminRole.superAdmin) {
      return const Text(
        'Full access',
        style: TextStyle(fontSize: 11.2, color: AdminColors.muted),
      );
    }
    return AdminAuth.inScope(user, cityId)
        ? const AdminBadge('In scope', tone: AdminTone.info)
        : const AdminBadge('Outside scope');
  }
}

void _openCityDialog(BuildContext context, AdminStore store, String cityId) {
  final city = store.city(cityId);
  if (city == null) return;
  final policy = city.farePolicy;
  final provenance = city.provenance;
  final isLive = city.id == store.activeCityId;
  final canEdit = store.can(AdminAction.fareEdit, cityId: city.id);
  final canActivate = store.can(AdminAction.cityActivate) && !isLive;

  showAdminDialog<void>(
    context,
    eyebrow: 'City dataset',
    title: city.displayName,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        provenance.provisional
            ? AdminNotice(
                tone: AdminTone.warn,
                title: 'Provisional dataset.',
                text: provenance.source.isEmpty
                    ? 'Awaiting official LGU fare ordinance.'
                    : provenance.source,
              )
            : AdminNotice(
                tone: AdminTone.ok,
                text: provenance.source.isEmpty ? 'Verified LGU dataset.' : provenance.source,
              ),
        const SizedBox(height: 14),
        AdminDetailGrid(
          items: <AdminDetailItem>[
            AdminDetailItem(
              'Dataset ID',
              Text(city.id, style: AdminText.mono),
            ),
            AdminDetailItem('Province', Text(city.province.isEmpty ? '—' : city.province)),
            AdminDetailItem('Region', Text(city.region.isEmpty ? '—' : city.region)),
            AdminDetailItem(
              'Last verified',
              Text(
                provenance.lastVerified == null
                    ? 'Not verified'
                    : CitiesPage._verified(provenance.lastVerified),
              ),
            ),
            AdminDetailItem(
              'Centre',
              Text(
                '${city.centerLat.toStringAsFixed(4)}, ${city.centerLng.toStringAsFixed(4)}',
              ),
            ),
            AdminDetailItem(
              'Centro label',
              Text(city.centroLabel.isEmpty ? '—' : city.centroLabel),
            ),
          ],
        ),
        const AdminDivider(),
        const AdminEyebrow('Fare policy'),
        const SizedBox(height: 10),
        AdminDetailGrid(
          items: <AdminDetailItem>[
            AdminDetailItem(
              'Statutory discount',
              Text(AdminFormat.percent(policy.discountRate)),
            ),
            AdminDetailItem(
              'Customary band',
              Text(
                '${AdminFormat.percent(policy.customaryLeewayMin)} – ${AdminFormat.percent(policy.customaryLeewayMax)}',
              ),
            ),
            AdminDetailItem(
              'Passenger range',
              Text('${policy.minPassengers} – ${policy.maxPassengers}'),
            ),
            AdminDetailItem('Pakyaw seat cap', Text('${policy.pakyawSeatCap}')),
          ],
        ),
        const AdminDivider(),
        AdminEyebrow('Vehicles · ${city.activeVehicles} of ${city.vehicles.length} active'),
        const SizedBox(height: 10),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            border: Border.all(color: AdminColors.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: AdminDataTable(
            minWidth: 520,
            columns: const <AdminColumn>[
              AdminColumn('Vehicle', flex: 3),
              AdminColumn('Base', width: 82, numeric: true),
              AdminColumn('Covered', width: 92, numeric: true),
              AdminColumn('Per km', width: 82, numeric: true),
              AdminColumn('Status', width: 92),
            ],
            rows: <List<Widget?>>[
              for (final vehicle in city.vehicles)
                <Widget?>[
                  Text(vehicle.displayName),
                  Text(AdminFormat.peso(vehicle.baseFare, 2)),
                  Text(AdminFormat.km(vehicle.baseDistanceKm)),
                  Text(AdminFormat.peso(vehicle.perKmRate, 2)),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: vehicle.active
                        ? const AdminBadge('Active', tone: AdminTone.ok)
                        : const AdminBadge('Inactive'),
                  ),
                ],
            ],
          ),
        ),
      ],
    ),
    actions: <Widget>[
      OutlinedButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
      if (canEdit)
        OutlinedButton(
          onPressed: () {
            Navigator.of(context).pop();
            store.selectFareCity(city.id);
            store.navigate(AdminRoute.fares);
          },
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(AdminIcons.edit, size: 16),
              SizedBox(width: 6),
              Text('Edit fares'),
            ],
          ),
        ),
      if (canActivate)
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop();
            store.setActiveCity(city.id);
          },
          child: const Text('Make live dataset'),
        ),
      if (isLive) const AdminBadge('Live dataset', tone: AdminTone.ok),
    ],
  );
}
