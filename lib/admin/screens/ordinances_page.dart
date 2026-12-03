import 'package:flutter/material.dart';

import '../admin_scope.dart';
import '../data/admin_data_source.dart';
import '../data/admin_models.dart';
import '../theme/admin_theme.dart';
import '../widgets/admin_ui.dart';

class OrdinancesPage extends StatelessWidget {
  const OrdinancesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    final data = store.data;
    if (data == null) return const AdminLoading();

    final list = store.filteredOrdinances();
    final total = data.ordinanceViews.length;
    final cityIds = data.cities.keys.toList(growable: false);
    if (store.ordinanceCityId != 'all' && !cityIds.contains(store.ordinanceCityId)) {
      store.ordinanceCityId = 'all';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AdminPageHead(
          title: 'Tariff library',
          subtitle:
              '$total ordinance and provisional tariff records across the network.',
          actions: <Widget>[
            const AdminPill(
              'Read-only archive',
              icon: AdminIcons.doc,
            ),
          ],
        ),
        AdminToolbar(
          search: AdminSearchBox(
            hint: 'Search title, number or discount terms',
            initialText: store.ordinanceQuery,
            ariaLabel: 'Search ordinances',
            onChanged: (value) => store.update(() => store.ordinanceQuery = value),
          ),
          filters: <Widget>[
            AdminSelect(
              value: store.ordinanceCityId,
              ariaLabel: 'Filter by city',
              items: <(String, String)>[
                ('all', 'All cities'),
                for (final city in store.sortedCities)
                  (city.id, city.displayName),
              ],
              onChanged: (value) =>
                  store.update(() => store.ordinanceCityId = value),
            ),
          ],
          trailing: Text(
            '${list.length} ordinance record${list.length == 1 ? '' : 's'}',
            style: const TextStyle(fontSize: 11.7, color: AdminColors.muted),
          ),
        ),
        if (list.isEmpty)
          const AdminCard(
            child: AdminEmptyState(
              icon: AdminIcons.doc,
              title: 'No ordinances match',
              message: 'Try another city or search term.',
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1024 ? 2 : 1;
              if (columns == 1) {
                return Column(
                  children: <Widget>[
                    for (var i = 0; i < list.length; i += 1) ...<Widget>[
                      _OrdinanceCard(view: list[i]),
                      if (i != list.length - 1) const SizedBox(height: 14),
                    ],
                  ],
                );
              }
              final rows = <Widget>[];
              for (var i = 0; i < list.length; i += 2) {
                final hasSecond = i + 1 < list.length;
                rows.add(
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Expanded(child: _OrdinanceCard(view: list[i])),
                        const SizedBox(width: 14),
                        Expanded(
                          child: hasSecond
                              ? _OrdinanceCard(view: list[i + 1])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                );
                if (i + 2 < list.length) rows.add(const SizedBox(height: 14));
              }
              return Column(children: rows);
            },
          ),
      ],
    );
  }
}

class _OrdinanceCard extends StatelessWidget {
  const _OrdinanceCard({required this.view});

  final OrdinanceView view;

  @override
  Widget build(BuildContext context) {
    final ordinance = view.ordinance;
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      ordinance.title,
                      style: const TextStyle(
                        fontSize: 14.1,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                        letterSpacing: -0.15,
                        color: AdminColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${view.cityName} · ${ordinance.ordinanceNumber}',
                      style: const TextStyle(fontSize: 11.4, color: AdminColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              view.provisional
                  ? const AdminBadge('Provisional', tone: AdminTone.warn)
                  : const AdminBadge('Verified', tone: AdminTone.ok),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            ordinance.summary,
            style: const TextStyle(
              fontSize: 12.3,
              height: 1.55,
              color: AdminColors.inkSoft,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AdminColors.lineSoft)),
            ),
            child: Wrap(
              spacing: 18,
              runSpacing: 10,
              children: <Widget>[
                _Rate('Base fare', AdminFormat.peso(ordinance.baseFare, 2)),
                _Rate('Each km', AdminFormat.peso(ordinance.succeedingKmRate, 2)),
                _Rate(
                  'Enacted',
                  ordinance.dateEnacted.isEmpty ? 'Pending' : ordinance.dateEnacted,
                  small: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Applies to ${ordinance.vehicleApplicability.isEmpty ? '—' : ordinance.vehicleApplicability}',
            style: const TextStyle(fontSize: 11.4, color: AdminColors.muted),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: AdminBadge(
              ordinance.discountTerms.isEmpty ? 'No discount terms listed' : ordinance.discountTerms,
              plain: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _Rate extends StatelessWidget {
  const _Rate(this.label, this.value, {this.small = false});

  final String label;
  final String value;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 9.9,
            letterSpacing: 0.7,
            color: AdminColors.muted,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          style: TextStyle(
            fontSize: small ? 12.2 : 13.6,
            fontWeight: FontWeight.w600,
            color: AdminColors.ink,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
