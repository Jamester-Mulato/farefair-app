import '../services/survey_mode.dart';

import 'dart:async' show unawaited;

import 'package:flutter/material.dart';

import '../models/fare_reference.dart';
import '../services/fare_instrument_catalog.dart';
import '../services/fare_reference_repository.dart';
import '../state/trip_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';
import '../widgets/entrance_animation.dart';
import '../widgets/farefair_app_bar.dart';
import '../widgets/liquid_glass.dart';

/// The legal reference tab for Cabadbaran's tricycle tariff.
///
/// Three read-only, offline views over one generated pack:
///   * Laws       — Cabadbaran's instrument chain (2020 ordinance, or the
///                  24 September 2026 board matrix for the Commuter audience)
///   * Cabadbaran — the printed tricycle rows (66 for LGU, 68 for Commuter)
///   * Places     — every bundled barangay, all inside the province
///
/// Nothing here computes a fare. Every amount is a printed row.
class FareMatrixScreen extends StatefulWidget {
  final TripState tripState;

  const FareMatrixScreen({super.key, required this.tripState});

  @override
  State<FareMatrixScreen> createState() => _FareMatrixScreenState();
}

enum _ReferenceView { framework, cabadbaran }

class _FareMatrixScreenState extends State<FareMatrixScreen> {
  _ReferenceView _view = _ReferenceView.framework;
  final TextEditingController _routeSearch = TextEditingController();
  String _routeQuery = '';

  FareReference? _reference;

  @override
  void initState() {
    super.initState();
    _view = SurveyModeStore.mode.value.isDriver
        ? _ReferenceView.cabadbaran
        : _ReferenceView.framework;
    SurveyModeStore.mode.addListener(_onModeChanged);
    FareReferenceRepository.instance.revision.addListener(_onReferenceChanged);
    _reference = FareReferenceRepository.instance.cached;
    unawaited(_loadReference());
  }

  void _onReferenceChanged() {
    if (!mounted) return;
    final FareReference? reference = FareReferenceRepository.instance.cached;
    if (reference != null) setState(() => _reference = reference);
  }

  void _onModeChanged() {
    if (!mounted) return;
    setState(() {
      // The commuter interface is the matrix, not the legal instrument card.
      _view = SurveyModeStore.mode.value.isDriver
          ? _ReferenceView.cabadbaran
          : _ReferenceView.framework;
    });
  }

  Future<void> _loadReference() async {
    final FareReference? reference = await FareReferenceRepository.instance
        .load();
    if (!mounted || reference == null) return;
    setState(() => _reference = reference);
  }

  @override
  void dispose() {
    SurveyModeStore.mode.removeListener(_onModeChanged);
    FareReferenceRepository.instance.revision.removeListener(
      _onReferenceChanged,
    );
    _routeSearch.dispose();
    super.dispose();
  }

  bool get _ready => _reference != null;

  List<FareInstrument> get _instruments {
    if (_ready) return _reference!.instruments;
    return <FareInstrument>[
      for (final ordinance in widget.tripState.cityProfile.ordinances)
        FareInstrument.fromOrdinance(ordinance),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final FareReference? reference = _reference;

    return Scaffold(
      backgroundColor: AppColors.surface,
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: FareFairAppBar(
        title: 'Fare Reference',
        tripState: widget.tripState,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _headerCard(reference),
              const SizedBox(height: 14),
              _viewSelector(),
              const SizedBox(height: 18),
              ...switch (_view) {
                _ReferenceView.framework => _frameworkView(reference),
                _ReferenceView.cabadbaran => _cabadbaranView(reference),
              },
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────

  Widget _headerCard(FareReference? reference) {
    final String subtitle = reference != null
        ? 'Cabadbaran City · tricycle · retrieved ${reference.retrieved}'
        : '${widget.tripState.cityProfile.province} · city ordinance list';

    return EntranceAnimation(
      delay: const Duration(milliseconds: 40),
      child: LiquidGlassContainer(
        tint: AppColors.surfaceContainerLow,
        tintOpacity: 0.85,
        borderRadius: BorderRadius.circular(18),
        padding: const EdgeInsets.all(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: AppColors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.gavel_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Legal Fare Framework',
                    style: AppTypography.labelLg,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMd,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── View selector ─────────────────────────────────────────────────────

  Widget _viewSelector() {
    // The commuter interface is the matrix only; the legal-instrument card is
    // an LGU surface.
    if (SurveyModeStore.mode.value.isDriver) {
      return const SizedBox.shrink();
    }
    const List<(String, _ReferenceView)> tabs = <(String, _ReferenceView)>[
      ('Laws', _ReferenceView.framework),
      ('Cabadbaran', _ReferenceView.cabadbaran),
    ];
    return EntranceAnimation(
      delay: const Duration(milliseconds: 80),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainer,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          children: [
            for (final (String label, _ReferenceView view) in tabs)
              Expanded(child: _selectorTab(label, view)),
          ],
        ),
      ),
    );
  }

  Widget _selectorTab(String label, _ReferenceView view) {
    final bool selected = _view == view;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_view == view) return;
        Haptics.selection();
        setState(() => _view = view);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? Colors.white : AppColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  // ── Legal framework view ──────────────────────────────────────────────

  List<Widget> _frameworkView(FareReference? reference) {
    final List<FareInstrument> instruments = _lawsInstruments;
    return <Widget>[
      _ordinanceCountHeader(instruments.length),
      const SizedBox(height: 10),
      for (int index = 0; index < instruments.length; index++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: EntranceAnimation(
            delayFraction: (index * 0.08).clamp(0.0, 0.7),
            child: _instrumentCard(instruments[index]),
          ),
        ),
      if (instruments.isEmpty)
        _emptyCard(
          'No instrument bundled for this city yet.',
          'The active dataset ships no ordinance text, so there is nothing to display.',
        ),
    ];
  }

  /// The Laws window shows the city's own ordinance only. The other seeded
  /// instruments (the 2009-17 matrix, the 2026-011 board ordinance, the
  /// never-posted board matrix and the 17 July 2026 posting) stay in the pack
  /// so the fare rows remain traceable, but they are not ordinances the rider
  /// needs to read as law.
  List<FareInstrument> get _lawsInstruments {
    // Survey modes: LGU personnel read the valid 2020 ordinance; drivers read
    // the September 2026 board matrix, which is the invalidated document.
    final String cityOrdinanceId = SurveyModeStore.mode.value.isDriver
        ? FareInstrumentCatalog.commuter.id
        : FareInstrumentCatalog.lgu.id;
    final List<FareInstrument> all = _instruments;
    final List<FareInstrument> city = all
        .where((FareInstrument instrument) => instrument.id == cityOrdinanceId)
        .toList(growable: false);
    return city.isNotEmpty ? city : all;
  }

  Widget _ordinanceCountHeader(int count) {
    return EntranceAnimation(
      delay: const Duration(milliseconds: 120),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$count OFFICIAL ORDINANCE${count == 1 ? '' : 'S'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.verified_outlined,
            size: 16,
            color: AppColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _instrumentCard(FareInstrument instrument) {
    final _StatusStyle style = _statusStyle(instrument.status);
    return _InstrumentCard(
      instrument: instrument,
      style: style,
      initiallyOpen: instrument.status == 'valid',
    );
  }

  // ── Cabadbaran matrix view ────────────────────────────────────────────

  List<Widget> _cabadbaranView(FareReference? reference) {
    if (reference == null) {
      return <Widget>[
        _emptyCard(
          'No route table bundled yet.',
          'The Cabadbaran posting is the only per-route tariff in the '
              'current dataset. Other LGUs publish an ordinance title without '
              'a fare table.',
        ),
      ];
    }

    final bool driver = SurveyModeStore.mode.value.isDriver;
    final List<FareRoute> routes = reference.search(
      _routeQuery,
      driver: driver,
    );
    final FareMatrixSummary matrix = reference.matrixFor(driver: driver);
    final FareInstrumentProfile commuter = FareInstrumentCatalog.commuter;
    final String bannerTitle = driver
        ? '${commuter.shortLabel} · '
              '${reference.routesFor(driver: true).length} routes'
        : 'Posted ${matrix.effectiveFrom} · '
              '${reference.routesFor(driver: false).length} routes · flat per route';
    final String bannerNote = driver
        ? 'Regular from ₱${matrix.minimumRegularFare.toStringAsFixed(2)}, '
              '₱${matrix.minimumDiscountedFare.toStringAsFixed(2)} discounted'
              '${(matrix.perKmBeyondPoblacion ?? commuter.perKmBeyondPoblacion) != null ? '; add ₱${(matrix.perKmBeyondPoblacion ?? commuter.perKmBeyondPoblacion)!.toStringAsFixed(2)} for every kilometre or fraction beyond Poblacion' : ''}. '
              '${commuter.regulationMatrix}.'
        : 'Regular from ₱${matrix.minimumRegularFare.toStringAsFixed(2)}; '
              'the ${(matrix.discountRate * 100).round()}% statutory discount '
              'yields ₱${matrix.minimumDiscountedFare.toStringAsFixed(2)} on the '
              'minimum. Fares apply both ways.';

    return <Widget>[
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
        decoration: BoxDecoration(
          color: AppColors.activeCardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primaryFixedDim),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(bannerTitle, style: AppTypography.labelMd),
            const SizedBox(height: 4),
            Text(
              bannerNote,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _searchField(
        controller: _routeSearch,
        hint: 'Search a Cabadbaran destination or barangay',
        onChanged: (value) => setState(() => _routeQuery = value),
        onClear: () {
          _routeSearch.clear();
          setState(() => _routeQuery = '');
        },
      ),
      const SizedBox(height: 14),
      _resultCount('${routes.length} ROUTE${routes.length == 1 ? '' : 'S'}'),
      const SizedBox(height: 10),
      if (routes.isEmpty)
        _emptyCard(
          'No route matches "$_routeQuery".',
          'Try a barangay name such as Luna, Bayabas or Tag-abaca.',
        )
      else
        for (final FareRoute route in routes) _routeRow(route),
    ];
  }

  Widget _routeRow(FareRoute route) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(90)),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainer,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${route.row}',
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${route.from} → ${route.to}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                    color: AppColors.onSurface,
                  ),
                ),
                if (route.via.isNotEmpty || route.remark.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      <String>[
                        if (route.via.isNotEmpty) 'via ${route.via}',
                        if (route.remark.isNotEmpty) route.remark,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.outline,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '₱${route.regular.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              Text(
                '₱${route.discounted.toStringAsFixed(2)} · '
                '${route.regular > 0 ? ((1 - route.discounted / route.regular) * 100).round() : 0}% off',
                style: const TextStyle(fontSize: 10, color: AppColors.outline),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Province inventory view ───────────────────────────────────────────

  // ── Intercity view ────────────────────────────────────────────────────

  // ── Places view ───────────────────────────────────────────────────────

  // ── Small shared pieces ───────────────────────────────────────────────

  Widget _searchField({
    required TextEditingController controller,
    required String hint,
    required ValueChanged<String> onChanged,
    required VoidCallback onClear,
  }) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 13.5),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13),
        prefixIcon: const Icon(Icons.search, size: 19),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close, size: 17),
                onPressed: onClear,
              ),
        filled: true,
        fillColor: AppColors.surfaceContainerLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _resultCount(String label) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ),
        const Icon(Icons.verified_outlined, size: 16, color: AppColors.primary),
      ],
    );
  }

  Widget _emptyCard(String title, String body) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant.withAlpha(100)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.labelLg),
          const SizedBox(height: 4),
          Text(body, style: AppTypography.bodyMd),
        ],
      ),
    );
  }
}

/// The ordinance card from the reference design: a white card that lifts on
/// press, always keeps the base-fare strip visible, and unfolds the
/// applicability / discount panel with a rotating chevron.
class _InstrumentCard extends StatefulWidget {
  const _InstrumentCard({
    required this.instrument,
    required this.style,
    this.initiallyOpen = false,
  });

  final FareInstrument instrument;
  final _StatusStyle style;
  final bool initiallyOpen;

  @override
  State<_InstrumentCard> createState() => _InstrumentCardState();
}

class _InstrumentCardState extends State<_InstrumentCard> {
  late bool _open = widget.initiallyOpen;
  bool _pressed = false;

  void _toggle() {
    Haptics.tap();
    setState(() => _open = !_open);
  }

  String get _typeLabel => switch (widget.instrument.type) {
    // "City ordinance" does not fit next to the status pill and the date on a
    // 360dp phone, so the chip says "Ordinance" and the number line still
    // spells out "Special City Ordinance No. 2020-012".
    'special_city_ordinance' => 'Ordinance',
    'ordinance' => 'Ordinance',
    'posting' => 'Posting',
    'board_matrix' => 'Board matrix',
    _ => 'Instrument',
  };

  @override
  Widget build(BuildContext context) {
    final FareInstrument instrument = widget.instrument;
    final _StatusStyle style = widget.style;
    final bool hasPerKm =
        instrument.succeedingKmRate != null && instrument.succeedingKmRate! > 0;

    return Semantics(
      button: true,
      expanded: _open,
      label: '${instrument.number}, ${instrument.title}',
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: _toggle,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _open
                    ? AppColors.primary.withValues(alpha: 0.35)
                    : Colors.transparent,
                width: 1.2,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Color(_open ? 0x14000000 : 0x0A000000),
                  blurRadius: _open ? 14 : 8,
                  offset: Offset(0, _open ? 6 : 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: _pill(
                        _typeLabel,
                        background: AppColors.secondaryContainer,
                        foreground: AppColors.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: _pill(
                        instrument.statusLabel.toUpperCase(),
                        background: style.background,
                        foreground: style.foreground,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        instrument.statusDate,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: AppTypography.labelSm,
                      ),
                    ),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      child: const Icon(
                        Icons.keyboard_arrow_down,
                        size: 20,
                        color: AppColors.outline,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(instrument.title, style: AppTypography.labelLg),
                const SizedBox(height: 2),
                Text(
                  instrument.number,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tertiaryContainer,
                  ),
                ),
                const SizedBox(height: 8),
                Text(instrument.summary, style: AppTypography.bodyMd),
                if (instrument.hasAmounts) ...<Widget>[
                  const SizedBox(height: 12),
                  _rateStrip(
                    base: instrument.baseFare,
                    perKm: hasPerKm ? instrument.succeedingKmRate : null,
                  ),
                ],
                AnimatedCrossFade(
                  firstChild: const SizedBox(width: double.infinity),
                  secondChild: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryFixed.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Icon(
                            Icons.verified,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _detailText(instrument),
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.45,
                                color: AppColors.onSecondaryFixedVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  crossFadeState: _open
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 240),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _detailText(FareInstrument instrument) {
    final StringBuffer buffer = StringBuffer();
    if (instrument.vehicleApplicability.isNotEmpty) {
      buffer
        ..write('Applicability: ')
        ..write(instrument.vehicleApplicability);
    }
    if (instrument.discountTerms.isNotEmpty) {
      if (buffer.isNotEmpty) buffer.write('\n');
      buffer
        ..write('Discounts: ')
        ..write(instrument.discountTerms);
    }
    if (instrument.statusNote.isNotEmpty) {
      if (buffer.isNotEmpty) buffer.write('\n');
      buffer.write(instrument.statusNote);
    }
    return buffer.toString();
  }

  Widget _pill(
    String text, {
    required Color background,
    required Color foreground,
  }) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: foreground,
          ),
        ),
      ),
    );
  }

  /// Base-fare strip from the reference design. The second column carries the
  /// per-km rate when the instrument has one; a closed per-route table has no
  /// per-km mechanism, so it says so instead of printing a misleading ₱0.00.
  Widget _rateStrip({required double? base, required double? perKm}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _rateMetric(
              'Base / minimum',
              base == null ? '—' : '₱${base.toStringAsFixed(2)}',
            ),
          ),
          Container(width: 1, height: 28, color: AppColors.outlineVariant),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: _rateMetric(
                perKm == null ? 'Beyond the minimum' : 'Per succeeding km',
                perKm == null ? 'Closed table' : '₱${perKm.toStringAsFixed(2)}',
                valueSize: perKm == null ? 13.5 : 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rateMetric(String label, String value, {double valueSize = 16}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: valueSize,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }
}

class _StatusStyle {
  const _StatusStyle({
    required this.foreground,
    required this.background,
    required this.border,
  });

  final Color foreground;
  final Color background;
  final Color border;
}

_StatusStyle _statusStyle(String status) => switch (status) {
  'valid' => const _StatusStyle(
    foreground: AppColors.onPrimaryFixed,
    background: AppColors.primaryFixed,
    border: AppColors.primaryFixedDim,
  ),
  'posted' => const _StatusStyle(
    foreground: AppColors.onSecondaryFixed,
    background: AppColors.secondaryFixed,
    border: AppColors.secondaryFixedDim,
  ),
  'suspended' => const _StatusStyle(
    foreground: AppColors.onTertiaryFixedVariant,
    background: AppColors.tertiaryFixed,
    border: AppColors.tertiaryFixedDim,
  ),
  'void' => const _StatusStyle(
    foreground: AppColors.onErrorContainer,
    background: AppColors.errorContainer,
    border: Color(0xFFF3B6B0),
  ),
  'not_posted' => const _StatusStyle(
    foreground: AppColors.onSurfaceVariant,
    background: AppColors.surfaceContainerHigh,
    border: AppColors.outlineVariant,
  ),
  _ => const _StatusStyle(
    foreground: AppColors.onSurfaceVariant,
    background: AppColors.surfaceContainerLow,
    border: AppColors.outlineVariant,
  ),
};
