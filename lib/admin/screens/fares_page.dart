import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../admin_scope.dart';
import '../auth/admin_credentials.dart';
import '../data/admin_data_source.dart';
import '../data/admin_models.dart';
import '../data/admin_store.dart';
import '../theme/admin_theme.dart';
import '../widgets/admin_ui.dart';

class FaresPage extends StatefulWidget {
  const FaresPage({super.key});

  @override
  State<FaresPage> createState() => _FaresPageState();
}

class _FaresPageState extends State<FaresPage> {
  final GlobalKey _editorKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    final data = store.data;
    if (data == null) return const AdminLoading();

    store.ensureDraft();
    final city = store.city(store.fareCityId);
    if (city == null) {
      return const AdminCard(
        child: AdminEmptyState(
          icon: AdminIcons.city,
          title: 'No city datasets',
          message: 'Add a city dataset to begin editing fares.',
        ),
      );
    }

    final canEdit = store.can(AdminAction.fareEdit, cityId: city.id);
    final draft = store.fareDraft;
    final tariff = store.vehicle(city.id, store.fareVehicleId);
    final provisional = city.provenance.provisional;
    final outsideScope = store.user?.role == AdminRole.cityAdmin && !store.inScope(city.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AdminPageHead(
          title: 'Fare matrix editor',
          subtitle:
              'Tune the tariff behind in-app estimates. Changes are stored as local overrides.',
          actions: <Widget>[
            canEdit
                ? const AdminPill('Editing enabled', kind: AdminPillKind.live, dot: true)
                : const AdminPill('Read-only'),
          ],
        ),
        AdminToolbar(
          filters: <Widget>[
            AdminSelect(
              label: 'City dataset',
              value: store.fareCityId,
              width: 320,
              ariaLabel: 'City dataset',
              items: <(String, String)>[
                for (final item in store.sortedCities)
                  (item.id, item.displayName),
              ],
              onChanged: store.selectFareCity,
            ),
          ],
          trailing: Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.end,
            children: <Widget>[
              canEdit
                  ? const AdminBadge('Editing enabled', tone: AdminTone.ok)
                  : const AdminBadge('Read-only'),
              if (outsideScope)
                const AdminBadge('Outside scope', tone: AdminTone.warn),
              if (provisional) const AdminBadge('Provisional', tone: AdminTone.warn),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final vehicle in city.vehicles)
                AdminChip(
                  label: vehicle.displayName,
                  // A per-km-only class (UV Express, aircon bus) has no base
                  // fare; showing "P0" would read as free, so show the rate.
                  count: vehicle.baseFare > 0
                      ? AdminFormat.peso(vehicle.baseFare)
                      : '${AdminFormat.peso(vehicle.perKmRate)}/km',
                  selected: vehicle.vehicleId == store.fareVehicleId,
                  patched: store.hasOverride(city.id, vehicle.vehicleId),
                  onTap: () => store.selectFareVehicle(vehicle.vehicleId),
                ),
            ],
          ),
        ),
        if (draft == null || tariff == null)
          const AdminCard(
            child: AdminEmptyState(
              icon: AdminIcons.fare,
              title: 'No vehicle tariffs',
              message: 'This dataset does not list any vehicles yet.',
            ),
          )
        else
          AdminTwoColumn(
            even: true,
            first: KeyedSubtree(
              key: _editorKey,
              child: _FareEditorCard(
                key: ValueKey<String>(
                  '${city.id}::${store.fareVehicleId}::${store.fareRevision}',
                ),
                store: store,
                city: city,
                tariff: tariff,
                draft: draft,
                canEdit: canEdit,
              ),
            ),
            second: _FarePreviewCard(city: city, draft: draft),
          ),
        const SizedBox(height: 16),
        _FareTableCard(
          city: city,
          canEdit: canEdit,
          onEdit: (vehicleId) {
            store.selectFareVehicle(vehicleId);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final target = _editorKey.currentContext;
              if (target != null) {
                Scrollable.ensureVisible(
                  target,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  alignment: 0.05,
                );
              }
            });
          },
        ),
      ],
    );
  }
}

class _FareEditorCard extends StatefulWidget {
  const _FareEditorCard({
    super.key,
    required this.store,
    required this.city,
    required this.tariff,
    required this.draft,
    required this.canEdit,
  });

  final AdminStore store;
  final CityDataset city;
  final VehicleTariff tariff;
  final FareDraft draft;
  final bool canEdit;

  @override
  State<_FareEditorCard> createState() => _FareEditorCardState();
}

class _FareEditorCardState extends State<_FareEditorCard> {
  late final TextEditingController _baseFare;
  late final TextEditingController _covered;
  late final TextEditingController _rate;
  late final TextEditingController _min;
  late final TextEditingController _cap;
  late final TextEditingController _seats;

  @override
  void initState() {
    super.initState();
    _baseFare = TextEditingController(text: widget.draft.baseFare);
    _covered = TextEditingController(text: widget.draft.baseDistanceKm);
    _rate = TextEditingController(text: widget.draft.perKmRate);
    _min = TextEditingController(text: widget.draft.minFare);
    _cap = TextEditingController(text: widget.draft.maxCustomary);
    _seats = TextEditingController(text: widget.draft.typicalCapacity);
  }

  @override
  void didUpdateWidget(_FareEditorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.draft, widget.draft)) {
      _baseFare.text = widget.draft.baseFare;
      _covered.text = widget.draft.baseDistanceKm;
      _rate.text = widget.draft.perKmRate;
      _min.text = widget.draft.minFare;
      _cap.text = widget.draft.maxCustomary;
      _seats.text = widget.draft.typicalCapacity;
    }
  }

  @override
  void dispose() {
    _baseFare.dispose();
    _covered.dispose();
    _rate.dispose();
    _min.dispose();
    _cap.dispose();
    _seats.dispose();
    super.dispose();
  }

  void _sync() => widget.store.updateDraft(widget.draft);

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final city = widget.city;
    final tariff = widget.tariff;
    final draft = widget.draft;
    final patched = store.hasOverride(city.id, tariff.vehicleId);
    final readOnly = _visibleNotice(store, city);
    final dirty = store.draftDirty;
    final hasOverride = store.hasOverride(city.id, tariff.vehicleId);

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AdminCardHead(
            title: '${tariff.displayName} tariff',
            subtitle: city.displayName,
            trailing: patched
                ? const AdminBadge('Local override', tone: AdminTone.info)
                : const AdminBadge('Dataset value'),
          ),
          Padding(
            padding: const EdgeInsets.all(20).copyWith(top: 18, bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (readOnly != null) ...<Widget>[
                  readOnly,
                  const SizedBox(height: 14),
                ],
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 600
                        ? 3
                        : constraints.maxWidth >= 400
                            ? 2
                            : 1;
                    final width =
                        (constraints.maxWidth - 14 * (columns - 1)) / columns;
                    final fields = <Widget>[
                      _FareField(
                        label: 'Base fare',
                        controller: _baseFare,
                        hint: '₱',
                        enabled: widget.canEdit,
                        onChanged: (value) {
                          draft.baseFare = value;
                          _sync();
                        },
                      ),
                      _FareField(
                        label: 'Covered distance',
                        controller: _covered,
                        hint: 'km included in base fare',
                        enabled: widget.canEdit,
                        onChanged: (value) {
                          draft.baseDistanceKm = value;
                          _sync();
                        },
                      ),
                      _FareField(
                        label: 'Per-kilometre rate',
                        controller: _rate,
                        hint: '₱ per km after coverage',
                        enabled: widget.canEdit,
                        onChanged: (value) {
                          draft.perKmRate = value;
                          _sync();
                        },
                      ),
                      _FareField(
                        label: 'Minimum fare',
                        controller: _min,
                        hint: '₱ floor for any trip',
                        enabled: widget.canEdit,
                        onChanged: (value) {
                          draft.minFare = value;
                          _sync();
                        },
                      ),
                      _FareField(
                        label: 'Customary cap',
                        controller: _cap,
                        hint: '₱ upper benchmark',
                        enabled: widget.canEdit,
                        onChanged: (value) {
                          draft.maxCustomary = value;
                          _sync();
                        },
                      ),
                      _FareField(
                        label: 'Passenger capacity',
                        controller: _seats,
                        hint: 'seats per vehicle',
                        enabled: widget.canEdit,
                        onChanged: (value) {
                          draft.typicalCapacity = value;
                          _sync();
                        },
                      ),
                    ];
                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: <Widget>[
                        for (final field in fields)
                          SizedBox(width: math.max(0, width), child: field),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                Text(
                  tariff.regulationMatrix.isEmpty
                      ? 'No regulation note in this dataset.'
                      : tariff.regulationMatrix,
                  style: const TextStyle(fontSize: 10.7, color: AdminColors.muted2),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: AdminToggle(
                    value: draft.active,
                    enabled: widget.canEdit,
                    label: 'Available in fare estimates',
                    onChanged: widget.canEdit
                        ? (value) {
                            draft.active = value;
                            _sync();
                          }
                        : null,
                  ),
                ),
                if (store.fareError != null) ...<Widget>[
                  const SizedBox(height: 14),
                  _FormError(store.fareError!),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    OutlinedButton(
                      onPressed: widget.canEdit && (dirty || hasOverride)
                          ? store.resetSelectedFare
                          : null,
                      child: const Text('Reset'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: widget.canEdit && dirty ? store.saveFareDraft : null,
                      child: const Text('Save changes'),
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

class _FareField extends StatelessWidget {
  const _FareField({
    required this.label,
    required this.controller,
    required this.hint,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.4,
            fontWeight: FontWeight.w600,
            color: AdminColors.inkSoft,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          enabled: enabled,
          onChanged: onChanged,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: const TextStyle(
            fontSize: 13.3,
            color: AdminColors.ink,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: enabled ? AdminColors.surface2 : const Color(0xFFF3F5F8),
            contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: AdminColors.line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: AdminColors.line),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: AdminColors.line),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          hint,
          style: const TextStyle(fontSize: 10.7, color: AdminColors.muted2),
        ),
      ],
    );
  }
}

class _FormError extends StatelessWidget {
  const _FormError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AdminColors.dangerBg,
        border: Border.all(color: AdminColors.dangerLine),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 17,
            height: 17,
            margin: const EdgeInsets.only(top: 1),
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AdminColors.danger,
              shape: BoxShape.circle,
            ),
            child: const Text(
              '!',
              style: TextStyle(
                fontSize: 10.9,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.6,
                height: 1.45,
                color: Color(0xFF7D1712),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget? _visibleNotice(AdminStore store, CityDataset city) {
  final user = store.user;
  if (user == null) return null;
  if (user.role == AdminRole.analyst) {
    return const AdminNotice(
      tone: AdminTone.info,
      text: 'Read-only access: analyst accounts can review fares but not edit them.',
    );
  }
  if (!store.inScope(city.id)) {
    return const AdminNotice(
      tone: AdminTone.warn,
      text: 'This city is outside your assigned scope. You can review the matrix but not edit it.',
    );
  }
  if (city.provenance.provisional) {
    return const AdminNotice(
      tone: AdminTone.warn,
      text:
          'Provisional matrix pending an LGU ordinance. Saves are stored as local overrides for this prototype.',
    );
  }
  return null;
}

class _FarePreviewCard extends StatelessWidget {
  const _FarePreviewCard({required this.city, required this.draft});

  final CityDataset city;
  final FareDraft draft;

  @override
  Widget build(BuildContext context) {
    final base = double.tryParse(draft.baseFare.trim());
    final covered = double.tryParse(draft.baseDistanceKm.trim());
    final perKm = double.tryParse(draft.perKmRate.trim());
    final minimum = double.tryParse(draft.minFare.trim());
    final cap = double.tryParse(draft.maxCustomary.trim());

    final validFare = base != null && covered != null && perKm != null && minimum != null;
    final fare = validFare
        ? math.max(minimum, base + math.max(0, 3 - covered) * perKm)
        : null;

    final policy = city.farePolicy;

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const AdminCardHead(
            title: 'Live estimate preview',
            subtitle: '3.0 km · 1 passenger · no discount',
          ),
          Padding(
            padding: const EdgeInsets.all(20).copyWith(top: 18, bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  fare == null ? '₱—' : AdminFormat.peso(fare, 2),
                  style: const TextStyle(
                    fontSize: 30.4,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -1.05,
                    color: AdminColors.ink,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Base fare plus the per-kilometre rate after the covered distance.',
                  style: TextStyle(fontSize: 11.7, color: AdminColors.muted),
                ),
                const AdminDivider(),
                AdminDetailGrid(
                  items: <AdminDetailItem>[
                    AdminDetailItem(
                      'Covered distance',
                      Text(covered == null ? '—' : AdminFormat.km(covered)),
                    ),
                    AdminDetailItem(
                      'Per-km rate',
                      Text(perKm == null ? '—' : '${AdminFormat.peso(perKm, 2)}/km'),
                    ),
                    AdminDetailItem(
                      'Minimum fare',
                      Text(minimum == null ? '—' : AdminFormat.peso(minimum, 2)),
                    ),
                    AdminDetailItem(
                      'Customary cap',
                      Text(cap == null ? '—' : AdminFormat.peso(cap, 2)),
                    ),
                  ],
                ),
                const AdminDivider(),
                city.provenance.provisional
                    ? const AdminNotice(
                        tone: AdminTone.warn,
                        text: 'Provisional matrix pending LGU ordinance.',
                      )
                    : const AdminNotice(
                        tone: AdminTone.ok,
                        text: 'Derived from the bundled city dataset.',
                      ),
                const SizedBox(height: 10),
                Text(
                  'Statutory discount ${AdminFormat.percent(policy.discountRate)} · '
                  'customary band ${AdminFormat.percent(policy.customaryLeewayMin)}–'
                  '${AdminFormat.percent(policy.customaryLeewayMax)}.',
                  style: const TextStyle(fontSize: 10.7, color: AdminColors.muted2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FareTableCard extends StatelessWidget {
  const _FareTableCard({
    required this.city,
    required this.canEdit,
    required this.onEdit,
  });

  final CityDataset city;
  final bool canEdit;
  final ValueChanged<String> onEdit;

  @override
  Widget build(BuildContext context) {
    final store = AdminScope.of(context);
    final patchedCount = city.vehicles
        .where((vehicle) => store.hasOverride(city.id, vehicle.vehicleId))
        .length;

    return AdminCard(
      clip: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AdminCardHead(
            title: 'All vehicle tariffs',
            subtitle:
                '${city.vehicles.length} vehicles · $patchedCount local override${patchedCount == 1 ? '' : 's'}',
            trailing: AdminBadge(city.shortName, plain: true),
          ),
          AdminDataTable(
            minWidth: 1010,
            columns: const <AdminColumn>[
              AdminColumn('Vehicle', flex: 3, width: 214),
              AdminColumn('Base', width: 82, numeric: true),
              AdminColumn('Covered', width: 90, numeric: true),
              AdminColumn('Per km', width: 80, numeric: true),
              AdminColumn('Minimum', width: 84, numeric: true),
              AdminColumn('Cap', width: 78, numeric: true),
              AdminColumn('Seats', width: 58, numeric: true),
              AdminColumn('Status', width: 88),
              AdminColumn('', width: 136),
            ],
            rows: <List<Widget?>>[
              for (final vehicle in city.vehicles)
                <Widget?>[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              vehicle.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AdminColors.ink,
                              ),
                            ),
                          ),
                          if (store.hasOverride(city.id, vehicle.vehicleId)) ...<Widget>[
                            const SizedBox(width: 5),
                            const AdminBadge('Override', tone: AdminTone.info),
                          ],
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        vehicle.vehicleId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AdminText.mono.copyWith(fontSize: 11.3),
                      ),
                    ],
                  ),
                  Text(AdminFormat.peso(vehicle.baseFare, 2)),
                  Text(AdminFormat.km(vehicle.baseDistanceKm)),
                  Text(AdminFormat.peso(vehicle.perKmRate, 2)),
                  Text(AdminFormat.peso(vehicle.minFare, 2)),
                  Text(AdminFormat.peso(vehicle.maxCustomary, 2)),
                  Text('${vehicle.typicalCapacity}'),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: vehicle.active
                        ? const AdminBadge('Active', tone: AdminTone.ok)
                        : const AdminBadge('Inactive'),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        OutlinedButton(
                          onPressed: () => onEdit(vehicle.vehicleId),
                          style: adminSmallButtonStyle,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                canEdit ? AdminIcons.edit : AdminIcons.eye,
                                size: 14,
                              ),
                              const SizedBox(width: 5),
                              Text(canEdit ? 'Edit' : 'Inspect'),
                            ],
                          ),
                        ),
                        if (canEdit &&
                            store.hasOverride(city.id, vehicle.vehicleId)) ...<Widget>[
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: () =>
                                store.clearVehicleOverride(city.id, vehicle.vehicleId),
                            tooltip: 'Revert to dataset value',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(AdminIcons.refresh, size: 16),
                          ),
                        ],
                      ],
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
