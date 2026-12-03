import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/fare_reference.dart';
import '../models/trip_record.dart';
import '../services/assessment_session.dart';
import '../services/fare_overcharge.dart';
import '../services/fare_reference_repository.dart';
import '../services/overcharge_agent.dart';
import '../services/overcharge_check.dart';
import '../services/trip_analysis.dart';
import '../services/trip_evidence.dart';
import '../services/trip_route_reference.dart';
import '../utils/haptics.dart';
import '../widgets/route_map_pair.dart';

/// Palette of the analysis sheet. The screen is a document, not a dashboard:
/// warm paper, one navy ink, one alarm red, one amber for the road baseline.
class _Ink {
  static const Color paper = Color(0xFFF5F3ED);
  static const Color card = Color(0xFFFFFFFF);
  static const Color line = Color(0xFFE1DDD1);
  static const Color wash = Color(0xFFEEEBE1);
  static const Color text = Color(0xFF15211D);
  static const Color quiet = Color(0xFF5B6660);
  static const Color navy = Color(0xFF17304D);
  static const Color navyWash = Color(0xFFE4ECF5);
  static const Color alarm = Color(0xFFB42F17);
  static const Color alarmWash = Color(0xFFFBE4DE);
  static const Color alarmEdge = Color(0xFFE8B7AB);
  static const Color alarmPaper = Color(0xFFFFFBF9);
  static const Color road = Color(0xFFD9822B);
  static const Color roadWash = Color(0xFFFBEBD3);
  static const Color roadInk = Color(0xFF7A4308);
  static const Color good = Color(0xFF14573A);
  static const Color goodWash = Color(0xFFE3F1E9);
}

const String _monoFamily = 'monospace';

/// The detailed read-back of a recorded ride.
///
/// The rider types only what they paid. That single input starts the whole
/// sequence: the verdict is computed on the device, the shortest road route is
/// fetched, and the model writes the reading. Nothing else is required, and no
/// other control changes the result.
///
/// The reading is the model's. The app never writes an analysis in the model's
/// place: if the call fails, or the narrative is discarded, the screen says so
/// and offers another attempt.
class TripAnalysisScreen extends StatefulWidget {
  const TripAnalysisScreen({
    super.key,
    required this.tripRecord,
    this.paid,
    this.referenceOverride,
    this.agentOverride,
  });

  final TripRecord tripRecord;

  /// What the rider said they handed over, if they answered on the receipt.
  final double? paid;

  /// Test seam: the road route to compare against, instead of a network call.
  final RouteReference? referenceOverride;

  /// Test seam: replaces the provider call.
  final AssessmentNarrator? agentOverride;

  @override
  State<TripAnalysisScreen> createState() => _TripAnalysisScreenState();
}

class _TripAnalysisScreenState extends State<TripAnalysisScreen> {
  // Route measurement.
  RouteReference? _reference;
  bool _loadingRoute = false;
  String? _routeNote;

  // Fare pack.
  FareReference? _fareReference;

  // The single input.
  late final TextEditingController _paid;
  final FocusNode _paidFocus = FocusNode();
  Timer? _debounce;

  // The computed verdict and the model's reading.
  OverchargeResult? _result;
  OverchargeExplanation? _explanation;
  TripEvidence? _evidence;
  OverchargeEvidence? _gate;
  bool _analyzing = false;
  String? _agentNote;
  List<String> _toolTrace = const <String>[];
  int _latencyMs = 0;

  /// How far the page has unfolded. Each card is revealed in order.
  int _stage = 0;
  static const int _sVerdict = 1;
  static const int _sChain = 2;
  static const int _sReading = 3;
  static const int _sRoute = 4;
  static const int _sTime = 5;
  static const int _sTrail = 6;
  static const int _sCause = 7;
  static const int _sChecks = 8;

  double? _lastAnalyzed;
  int _runToken = 0;

  @override
  void initState() {
    super.initState();
    _gate = overchargeEvidenceFor(widget.tripRecord);
    _paid = TextEditingController(
      text: widget.paid == null ? '' : _trim(widget.paid!),
    );
    _paid.addListener(_onPaidChanged);
    _loadFareReference();
    if (widget.referenceOverride != null) {
      _reference = widget.referenceOverride;
    } else {
      _fetchReference();
    }
    if (_enteredPaid != null) {
      // The receipt already carries an amount: read it back without a tap.
      Future<void>.delayed(const Duration(milliseconds: 420), () {
        if (mounted) _runAnalysis();
      });
    } else {
      Future<void>.delayed(const Duration(milliseconds: 650), () {
        if (mounted) _paidFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _paid.removeListener(_onPaidChanged);
    _paid.dispose();
    _paidFocus.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // input
  // ---------------------------------------------------------------------------

  void _onPaidChanged() {
    if (!mounted) return;
    setState(() {});
    _debounce?.cancel();
    if (_enteredPaid == null) return;
    _debounce = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      if (_enteredPaid == _lastAnalyzed) return;
      _runAnalysis();
    });
  }

  double? get _enteredPaid {
    final String raw = _paid.text.replaceAll(RegExp(r'[^0-9.]'), '').trim();
    if (raw.isEmpty) return null;
    final double? value = double.tryParse(raw);
    if (value == null || value <= 0 || value > 100000) return null;
    return value;
  }

  // ---------------------------------------------------------------------------
  // data
  // ---------------------------------------------------------------------------

  Future<void> _loadFareReference() async {
    final FareReference? loaded = await FareReferenceRepository.instance.load();
    if (!mounted) return;
    setState(() => _fareReference = loaded);
  }

  Future<void> _fetchReference() async {
    final List<RoutePoint> trail = widget.tripRecord.routePoints;
    if (trail.length < 2) {
      if (!mounted) return;
      setState(
        () => _routeNote =
            'No trail was recorded, so there is nothing to compare with the '
            'road.',
      );
      return;
    }

    setState(() {
      _loadingRoute = true;
      _routeNote = null;
    });

    final RouteReference? route = await referenceRouteBetween(
      trail.first,
      trail.last,
    );
    if (!mounted) return;
    setState(() {
      _reference = route;
      _loadingRoute = false;
      _routeNote = route == null
          ? 'The road route could not be fetched. The recorded distance is '
                'shown on its own; connect to the internet and try again.'
          : null;
    });
  }

  Future<void> _runAnalysis() async {
    final double? paid = _enteredPaid;
    if (paid == null) return;
    if (!(_gate?.canJudge ?? true)) return;
    final int token = ++_runToken;
    Haptics.selection();

    FareReference? fare = _fareReference;
    if (fare == null) {
      fare = await FareReferenceRepository.instance.load();
      if (!mounted || token != _runToken) return;
      setState(() => _fareReference = fare);
    }

    if (_reference == null && !_loadingRoute) {
      await _fetchReference();
      if (!mounted || token != _runToken) return;
    }

    final AssessmentDraft draft = AssessmentSession.prepare(
      trip: widget.tripRecord,
      paid: paid,
      reference: fare,
      narrator: widget.agentOverride,
    );
    final TripEvidence evidence = buildTripEvidence(
      trip: widget.tripRecord,
      comparison: compareRoute(
        trip: widget.tripRecord,
        reference: _reference,
      ),
    );

    _lastAnalyzed = paid;
    setState(() {
      _result = draft.result;
      _evidence = evidence;
      _explanation = null;
      _agentNote = null;
      _analyzing = false;
      _toolTrace = const <String>[];
      _latencyMs = 0;
      _stage = 0;
    });

    _unfold(); // verdict, chain, reading shell, route, time, trail
    await _askModel(token, draft, evidence);
  }

  /// The staged reveal. Each card arrives on its own beat so the page reads
  /// like a document being written rather than a screen appearing at once.
  Future<void> _unfold() async {
    Future<void> beat(int stage, int ms) async {
      await Future<void>.delayed(Duration(milliseconds: ms));
      if (!mounted) return;
      if (_stage >= stage) return;
      setState(() => _stage = stage);
    }

    await beat(_sVerdict, 90);
    await beat(_sChain, 420);
    await beat(_sReading, 820);
    await beat(_sRoute, 1120);
    await beat(_sTime, 1320);
    await beat(_sTrail, 1500);
  }

  Future<void> _askModel(
    int token,
    AssessmentDraft draft,
    TripEvidence evidence,
  ) async {
    if (!draft.useAgent) {
      if (!mounted || token != _runToken) return;
      setState(
        () => _agentNote =
            'This build carries no provider key, so the model cannot read the '
            'ride. Rebuild with the key to get the analysis.',
      );
      return;
    }

    setState(() => _analyzing = true);

    final AssessmentNarration narration = await AssessmentSession.narrate(
      trip: widget.tripRecord,
      draft: draft,
      narrator: widget.agentOverride,
      evidence: evidence,
    );
    if (!mounted || token != _runToken) return;

    setState(() {
      _analyzing = false;
      if (narration.fromModel) {
        // Only the model's own words reach the reading card.
        _explanation = narration.explanation;
        _toolTrace = narration.toolTrace;
        _latencyMs = narration.latencyMs;
        _agentNote = null;
      } else {
        _explanation = null;
        _agentNote = narration.rejected ?? narration.note ??
            'The model did not return a usable reading.';
      }
    });
    if (!narration.fromModel) return;

    // The model has spoken: the cause and the checklist follow the reading.
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted || token != _runToken) return;
    setState(() => _stage = math.max(_stage, _sCause));
    await Future<void>.delayed(const Duration(milliseconds: 240));
    if (!mounted || token != _runToken) return;
    final OverchargeExplanation? reading = narration.explanation;
    if (reading == null || reading.whatToCheck.isEmpty) return;
    setState(() => _stage = math.max(_stage, _sChecks));
  }

  Future<void> _retry() async {
    _lastAnalyzed = null;
    await _runAnalysis();
  }

  // ---------------------------------------------------------------------------
  // build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final TripRecord trip = widget.tripRecord;
    final RouteComparison comparison = compareRoute(
      trip: trip,
      reference: _reference,
    );
    final bool gateOk = _gate?.canJudge ?? true;

    return Scaffold(
      backgroundColor: _Ink.paper,
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _header(),
                const SizedBox(height: 2),
                _title(trip),
                const SizedBox(height: 16),
                _mapCard(comparison),
                const SizedBox(height: 16),
                _paymentCard(gateOk),
                if (!gateOk) ...<Widget>[
                  const SizedBox(height: 16),
                  _gateCard(),
                ],
                if (_result != null) ...<Widget>[
                  const SizedBox(height: 16),
                  _Reveal(
                    show: _stage >= _sChain,
                    child: _chainCard(_result!),
                  ),
                  const SizedBox(height: 16),
                  _Reveal(
                    show: _stage >= _sCause,
                    child: _causeCard(_result!),
                  ),
                  const SizedBox(height: 16),
                  _Reveal(
                    show: _stage >= _sReading,
                    child: _readingCard(comparison),
                  ),
                  const SizedBox(height: 16),
                  _Reveal(
                    show: _stage >= _sRoute,
                    child: _routeCard(comparison),
                  ),
                  const SizedBox(height: 16),
                  _Reveal(show: _stage >= _sTime, child: _timeCard()),
                  const SizedBox(height: 16),
                  _Reveal(show: _stage >= _sTrail, child: _trailCard()),
                  if (_explanation != null &&
                      _explanation!.whatToCheck.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    _Reveal(
                      show: _stage >= _sChecks,
                      child: _checksCard(_explanation!),
                    ),
                  ],
                ],
                const SizedBox(height: 20),
                _footer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // header + hero
  // ---------------------------------------------------------------------------

  Widget _header() {
    return SizedBox(
      height: 64,
      child: Row(
        children: <Widget>[
          Material(
            color: _Ink.card,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _Ink.line),
                ),
                child: const Icon(
                  Icons.chevron_left,
                  size: 22,
                  color: _Ink.text,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Analyze this ride',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _Ink.text,
              ),
            ),
          ),
          _chip('On-device', _Ink.navyWash, _Ink.navy),
        ],
      ),
    );
  }

  Widget _title(TripRecord trip) {
    final String subtitle =
        '${trip.vehicle.name} \u00b7 ${_stamp(trip.timestamp)} \u00b7 '
        '${trip.passengerCount} '
        '${trip.passengerCount == 1 ? 'passenger' : 'passengers'} \u00b7 '
        '${math.max(1, trip.durationSeconds ~/ 60)} min';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '${trip.origin} \u2192 ${trip.destination}',
          style: const TextStyle(
            fontSize: 22,
            height: 1.2,
            fontWeight: FontWeight.w700,
            color: _Ink.text,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 14, color: _Ink.quiet),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // map
  // ---------------------------------------------------------------------------

  Widget _mapCard(RouteComparison comparison) {
    final List<RoutePoint> trail = widget.tripRecord.routePoints;
    final RoutePoint? pickup = trail.isEmpty ? null : trail.first;
    final RoutePoint? dropoff = trail.isEmpty ? null : trail.last;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _Ink.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Ink.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          RouteMapPair(
            actual: trail,
            reference: comparison.reference?.points,
            actualKm: comparison.actualKm,
            referenceKm: comparison.reference?.distanceKm,
            height: 190,
            backdrop: const Color(0xFFEDEBE2),
            gridColor: const Color(0xFFF6F4EC),
            trailColor: _Ink.navy,
            referenceColor: _Ink.road,
            startColor: _Ink.navy,
            endColor: _Ink.alarm,
            textColor: _Ink.text,
            quietColor: _Ink.quiet,
            lineColor: _Ink.line,
          ),
          const SizedBox(height: 8),
          const Text(
            'Left: the breadcrumbs your phone recorded. Right: the shortest '
            'road route between the same two ends. Both share one frame, so '
            'the same ground sits at the same place in each map.',
            style: TextStyle(fontSize: 11.5, height: 1.45, color: _Ink.quiet),
          ),
          if (pickup != null && dropoff != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.only(top: 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: _Ink.wash)),
              ),
              child: Column(
                children: <Widget>[
                  _endRow('A', 'First breadcrumb', widget.tripRecord.origin,
                      pickup),
                  const SizedBox(height: 8),
                  _endRow('B', 'Last breadcrumb', widget.tripRecord.destination,
                      dropoff),
                ],
              ),
            ),
          ],
          if (_routeNote != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _routeNote!,
              style: const TextStyle(
                fontSize: 12,
                height: 1.5,
                color: _Ink.roadInk,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _endRow(String letter, String label, String place, RoutePoint point) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 16,
          child: Text(
            letter,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _Ink.text,
            ),
          ),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: '$label \u00b7 $place \u00b7 '),
                TextSpan(
                  text: _coords(point),
                  style: const TextStyle(fontFamily: _monoFamily),
                ),
              ],
            ),
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: _Ink.text,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // payment — the only input
  // ---------------------------------------------------------------------------

  Widget _paymentCard(bool gateOk) {
    final OverchargeResult? result = _result;
    final bool hasGap = result?.status == OverchargeStatus.overcharged;
    final Color border = hasGap ? _Ink.alarmEdge : _Ink.line;
    final Color fill = hasGap ? _Ink.alarmPaper : _Ink.card;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOut,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (result != null)
            _Reveal(
              show: _stage >= _sVerdict,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      _chip(
                        result.status.label,
                        hasGap ? _Ink.alarmWash : _Ink.wash,
                        hasGap ? _Ink.alarm : _Ink.text,
                      ),
                      if (hasGap) ...<Widget>[
                        const SizedBox(width: 8),
                        _chip(
                          _severityLabel(result.severity),
                          _Ink.wash,
                          _Ink.text,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _verdictHeadline(result),
                    style: TextStyle(
                      fontSize: 28,
                      height: 1.12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: hasGap ? _Ink.alarm : _Ink.text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: _figure(
                          'Printed',
                          result.expected == null
                              ? '\u2014'
                              : _money(result.expected!.amount),
                          null,
                          sub: result.expected == null
                              ? 'No row'
                              : '${result.rowLabel} \u00d7 '
                                    '${result.passengers}',
                        ),
                      ),
                      Expanded(
                        child: _figure(
                          'You paid',
                          _money(result.paid),
                          null,
                          sub: 'Self-reported',
                        ),
                      ),
                      Expanded(
                        child: _figure(
                          'Gap',
                          result.delta == null
                              ? '\u2014'
                              : _signedMoney(result.delta!),
                          hasGap ? _Ink.alarm : null,
                          sub: result.ratio == null
                              ? null
                              : _pct(result.ratio!),
                        ),
                      ),
                    ],
                  ),
                  if (result.expected != null && result.delta != null) ...<Widget>[
                    const SizedBox(height: 14),
                    _GapMeter(
                      printed: result.expected!.amount,
                      paid: result.paid,
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(height: 1, color: _Ink.wash),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          Row(
            children: <Widget>[
              const Text(
                'How much did you pay?',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _Ink.text,
                ),
              ),
              const Spacer(),
              if (result == null)
                _chip('Type it in', _Ink.navyWash, _Ink.navy),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _paid,
            focusNode: _paidFocus,
            enabled: gateOk,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            style: const TextStyle(
              fontFamily: _monoFamily,
              fontSize: 20,
              fontWeight: FontWeight.w500,
              color: _Ink.text,
            ),
            decoration: InputDecoration(
              prefixText: '\u20b1 ',
              prefixStyle: const TextStyle(
                fontFamily: _monoFamily,
                fontSize: 18,
                color: _Ink.text,
              ),
              hintText: '0',
              hintStyle: TextStyle(
                fontFamily: _monoFamily,
                fontSize: 20,
                color: _Ink.quiet.withValues(alpha: 0.5),
              ),
              filled: true,
              fillColor: _Ink.card,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _Ink.navy, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _Ink.navy, width: 1.8),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _Ink.line, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            gateOk
                ? (result == null
                      ? 'The reading starts by itself. You do not need to press '
                            'anything else.'
                      : 'Rebuilt from printed ${result.rowLabel}, not from the '
                            "app's own estimate. Edit the amount and the "
                            'verdict recomputes.')
                : 'No verdict is possible for this receipt until the trail '
                      'below passes the evidence gate.',
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: _Ink.quiet,
            ),
          ),
        ],
      ),
    );
  }

  Widget _gateCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _Ink.alarmPaper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Ink.alarmEdge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Not enough evidence',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _Ink.alarm,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _gate?.reason ??
                'The recorded trail does not support a verdict for this ride.',
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: _Ink.text,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // verdict
  // ---------------------------------------------------------------------------

  String _verdictHeadline(OverchargeResult result) {
    switch (result.status) {
      case OverchargeStatus.overcharged:
        return '${_money(result.delta!.abs())} above the printed fare';
      case OverchargeStatus.undercharged:
        return '${_money(result.delta!.abs())} below the printed fare';
      case OverchargeStatus.compliant:
        return 'Matches the printed fare';
      case OverchargeStatus.notCovered:
        return 'No printed row for this pair';
      case OverchargeStatus.contract:
        return 'Direct hire, priced by agreement';
    }
  }

  // ---------------------------------------------------------------------------
  // chain of evidence
  // ---------------------------------------------------------------------------
  // ---------------------------------------------------------------------------
  // chain of evidence
  // ---------------------------------------------------------------------------

  Widget _chainCard(OverchargeResult result) {
    final OverchargeExpected? expected = result.expected;
    final TripAnalysisFacts facts = analyzeTripRecord(widget.tripRecord).facts;
    final double coverage = widget.tripRecord.distanceKm <= 0
        ? 0
        : (facts.pathKm / widget.tripRecord.distanceKm) * 100;
    final String printed = expected == null
        ? 'No printed row covers this pair.'
        : '${expected.from} \u2192 ${expected.to} \u00b7 '
              '${_money(expected.amount)} \u00b7 '
              '${result.instrumentTitle ?? 'S.C.O. 2020-012'}';

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _Label('Chain of evidence'),
          const SizedBox(height: 12),
          _step(
            1,
            'Printed row',
            printed,
            filled: true,
            delayMs: 0,
          ),
          const SizedBox(height: 12),
          _step(
            2,
            'Trail passed the gate',
            '${facts.points} breadcrumbs, '
                '${(facts.pathKm * 1000).round()} m moved, '
                '${coverage.clamp(0, 999).round()} % of the priced route '
                'covered',
            filled: true,
            delayMs: 90,
          ),
          const SizedBox(height: 12),
          _step(
            3,
            'Verdict computed on your phone',
            'Plain arithmetic. No network, no model.',
            filled: true,
            delayMs: 180,
          ),
          const SizedBox(height: 12),
          _step(
            4,
            'Plain-language reading',
            'Written by the model, then checked. It can re-word the verdict, '
                'never change it.',
            filled: false,
            delayMs: 270,
          ),
        ],
      ),
    );
  }

  Widget _step(
    int number,
    String title,
    String detail, {
    required bool filled,
    required int delayMs,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? _Ink.navy : _Ink.navyWash,
            shape: BoxShape.circle,
            border: filled ? null : Border.all(color: _Ink.navy, width: 1.5),
          ),
          child: Text(
            '$number',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: filled ? Colors.white : _Ink.navy,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _Ink.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: _Ink.quiet,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // the reading — the model's own words
  // ---------------------------------------------------------------------------

  Widget _readingCard(RouteComparison comparison) {
    final OverchargeExplanation? reading = _explanation;
    final bool writing = _analyzing || (reading == null && _agentNote == null);
    final bool failed = reading == null && _agentNote != null;
    final bool checked = reading?.fromModel ?? false;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const _Label('The reading'),
              const Spacer(),
              if (writing)
                _chip(
                  'Writing',
                  _Ink.navyWash,
                  _Ink.navy,
                  icon: const _Spinner(),
                )
              else if (failed)
                _chip('No reading', _Ink.alarmWash, _Ink.alarm)
              else if (checked)
                _chip('Numbers checked', _Ink.goodWash, _Ink.good)
              else
                _chip('Unchecked', _Ink.wash, _Ink.text),
            ],
          ),
          const SizedBox(height: 14),
          if (writing) ..._skeleton(),
          if (failed) ...<Widget>[
            Text(
              _agentNote!,
              style: const TextStyle(
                fontSize: 14,
                height: 1.55,
                color: _Ink.text,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _analyzing ? null : _retry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Ask the model again'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _Ink.navy,
                side: const BorderSide(color: _Ink.navy, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ],
          if (reading != null) ...<Widget>[
            _Typewriter(
              text: reading.headline,
              style: const TextStyle(
                fontSize: 19,
                height: 1.3,
                fontWeight: FontWeight.w700,
                color: _Ink.text,
              ),
            ),
            const SizedBox(height: 12),
            for (final String paragraph in _paragraphs(reading.explanation)) ...[
              _FadeIn(
                child: Container(
                  padding: const EdgeInsets.only(left: 10),
                  decoration: const BoxDecoration(
                    border: Border(
                      left: BorderSide(color: _Ink.wash, width: 2),
                    ),
                  ),
                  child: Text(
                    paragraph,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.55,
                      color: Color(0xFF26332E),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (reading.reasoning.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              for (final String point in reading.reasoning)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        margin: const EdgeInsets.only(top: 7, right: 8),
                        width: 5,
                        height: 5,
                        decoration: const BoxDecoration(
                          color: _Ink.navy,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          point,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: _Ink.quiet,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (reading.fromModel) ...<Widget>[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.only(top: 12),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: _Ink.wash)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      Icons.verified_user_outlined,
                      size: 14,
                      color: _Ink.quiet,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tools used: ${_toolTrace.isEmpty ? 'none' : _toolTrace.join(', ')}'
                        '\n${OverchargeAgent.providerLabel} \u00b7 '
                        '${(_latencyMs / 1000).toStringAsFixed(1)} s',
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: _Ink.quiet,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  List<Widget> _skeleton() {
    const Color tone = Color(0xFFE9E6DB);
    Widget bar(double widthFactor, {double height = 12}) {
      return FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: widthFactor,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: tone,
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
      );
    }

    return <Widget>[
      bar(0.92, height: 18),
      const SizedBox(height: 10),
      bar(0.70, height: 18),
      const SizedBox(height: 16),
      bar(1),
      const SizedBox(height: 10),
      bar(0.96),
      const SizedBox(height: 10),
      bar(0.88),
      const SizedBox(height: 10),
      bar(0.60),
      const SizedBox(height: 16),
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: const LinearProgressIndicator(
          minHeight: 6,
          backgroundColor: _Ink.wash,
          valueColor: AlwaysStoppedAnimation<Color>(_Ink.navy),
        ),
      ),
      const SizedBox(height: 10),
      const Text(
        'The model is reading the ride. This can take a minute. The route and '
        'time below are already measured.',
        style: TextStyle(fontSize: 13, height: 1.5, color: _Ink.quiet),
      ),
    ];
  }

  // ---------------------------------------------------------------------------
  // cause
  // ---------------------------------------------------------------------------

  Widget _causeCard(OverchargeResult result) {
    final OverchargeExplanation? explanation = _explanation;
    if (explanation == null) return const SizedBox.shrink();
    final OverchargeHypothesis? top = _topHypothesis(result, explanation);
    if (top == null) return const SizedBox.shrink();

    final List<OverchargeMatch> matching = result.matches
        .where((OverchargeMatch match) =>
            (match.fare - result.paid).abs() < 0.01)
        .toList(growable: false);

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _Label('Most likely cause'),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  top.label,
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: _Ink.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  top.code,
                  style: const TextStyle(
                    fontFamily: _monoFamily,
                    fontSize: 11,
                    color: _Ink.quiet,
                  ),
                ),
              ),
            ],
          ),
          if (matching.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            for (final OverchargeMatch match in matching.take(3))
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: _Ink.wash)),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        match.place,
                        style: const TextStyle(
                          fontSize: 14,
                          color: _Ink.text,
                        ),
                      ),
                    ),
                    Text(
                      'Row ${match.rowNumber} \u00b7 ${_money(match.fare)}',
                      style: const TextStyle(
                        fontFamily: _monoFamily,
                        fontSize: 13,
                        color: _Ink.text,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 8),
          Text(
            top.detail,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: _Ink.quiet,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              const _Label('How strongly the table supports this'),
              const Spacer(),
              Text(
                _pct(top.confidence),
                style: const TextStyle(
                  fontFamily: _monoFamily,
                  fontSize: 12,
                  color: _Ink.quiet,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _Bar(
            fraction: top.confidence.clamp(0.0, 1.0),
            color: _Ink.navy,
          ),
        ],
      ),
    );
  }

  OverchargeHypothesis? _topHypothesis(
    OverchargeResult result,
    OverchargeExplanation reading,
  ) {
    if (result.hypotheses.isEmpty) return null;
    for (final OverchargeHypothesis row in result.hypotheses) {
      if (row.code == reading.mostLikely) return row;
    }
    return result.hypotheses.first;
  }

  // ---------------------------------------------------------------------------
  // route
  // ---------------------------------------------------------------------------

  Widget _routeCard(RouteComparison comparison) {
    final RouteReference? reference = comparison.reference;
    final String? modelText = _explanation?.routeReading;
    final String body = (modelText == null || modelText.trim().isEmpty)
        ? comparison.reading
        : modelText;
    final bool fromModel =
        modelText != null && modelText.trim().isNotEmpty;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const _Label('The route'),
              const Spacer(),
              _chip(
                _routeChipLabel(comparison),
                comparison.match == RouteMatch.shorter
                    ? _Ink.roadWash
                    : _Ink.wash,
                comparison.match == RouteMatch.shorter
                    ? _Ink.roadInk
                    : _Ink.text,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              fontSize: 15,
              height: 1.55,
              color: Color(0xFF26332E),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            fromModel ? 'Written by the model' : 'Measured by the app',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
              color: _Ink.quiet,
            ),
          ),
          if (reference != null) ...<Widget>[
            const SizedBox(height: 14),
            const _Label('Where the farthest point falls'),
            const SizedBox(height: 8),
            _Bar(
              fraction: comparison.deviationAtFraction.clamp(0.0, 1.0),
              color: _Ink.alarm,
              marker: true,
            ),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                const Text(
                  'Pickup',
                  style: TextStyle(fontSize: 12, color: _Ink.quiet),
                ),
                const Spacer(),
                Text(
                  _pct(comparison.deviationAtFraction),
                  style: const TextStyle(
                    fontFamily: _monoFamily,
                    fontSize: 12,
                    color: _Ink.quiet,
                  ),
                ),
                const Spacer(),
                const Text(
                  'Drop-off',
                  style: TextStyle(fontSize: 12, color: _Ink.quiet),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const _Label('Trail within 150 m of the road'),
            const SizedBox(height: 8),
            _Bar(
              fraction: comparison.onRouteShare.clamp(0.0, 1.0),
              color: _Ink.navy,
            ),
            const SizedBox(height: 4),
            Text(
              _pct(comparison.onRouteShare),
              style: const TextStyle(
                fontFamily: _monoFamily,
                fontSize: 12,
                color: _Ink.quiet,
              ),
            ),
            const SizedBox(height: 12),
            _statsGrid(comparison),
          ],
          const SizedBox(height: 10),
          const Text(
            'The road route is a baseline for the trail. It never changes a '
            'fare, and a longer way round can be perfectly legitimate.',
            style: TextStyle(fontSize: 13, height: 1.5, color: _Ink.quiet),
          ),
        ],
      ),
    );
  }

  /// The percentage is what a rider reads first, so the chip says "28 %
  /// shorter" rather than leaving them to divide 4.90 by 6.85 themselves.
  String _routeChipLabel(RouteComparison comparison) {
    final RouteReference? road = comparison.reference;
    if (road == null || road.distanceKm <= 0) return 'No road route';
    final double ratio = comparison.actualKm / road.distanceKm;
    final int percent = ((ratio - 1).abs() * 100).round();
    if (ratio < 0.75) return 'Trail $percent % shorter';
    if (ratio <= 1.10) return 'Within $percent % of the road';
    return 'Trail $percent % longer';
  }

  Widget _statsGrid(RouteComparison comparison) {
    final RouteReference? reference = comparison.reference;
    final double? difference = reference == null
        ? null
        : comparison.actualKm - reference.distanceKm;
    final List<MapEntry<String, String>> stats = <MapEntry<String, String>>[
      MapEntry<String, String>('Recorded', _km(comparison.actualKm)),
      if (reference != null)
        MapEntry<String, String>('Road route', _km(reference.distanceKm)),
      MapEntry<String, String>('Straight line', _km(comparison.straightKm)),
      if (difference != null)
        MapEntry<String, String>(
          'Difference',
          '${difference < 0 ? '\u2212' : '+'}${_km(difference.abs())}',
        ),
      MapEntry<String, String>('Mean deviation', _meters(comparison.deviationKm)),
      MapEntry<String, String>(
        'Farthest',
        _meters(comparison.maxDeviationKm),
      ),
      MapEntry<String, String>('Pickup gap', _meters(comparison.startGapKm)),
      MapEntry<String, String>('Drop-off gap', _meters(comparison.endGapKm)),
      MapEntry<String, String>(
        'Recorded time',
        '${comparison.trailMinutes.round()} min',
      ),
      if (reference != null)
        MapEntry<String, String>(
          'Router time',
          '${reference.durationMinutes.round()} min',
        ),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = (constraints.maxWidth - 16) / 2;
        return Wrap(
          spacing: 16,
          runSpacing: 0,
          children: <Widget>[
            for (final MapEntry<String, String> stat in stats)
              SizedBox(
                width: width,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: _Ink.wash)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        stat.key.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.8,
                          color: _Ink.quiet,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        stat.value,
                        style: const TextStyle(
                          fontFamily: _monoFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: _Ink.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // time
  // ---------------------------------------------------------------------------

  Widget _timeCard() {
    final DateTime at = widget.tripRecord.timestamp;
    final String? modelText = _explanation?.timeReading;
    final TripEvidence? evidence = _evidence;
    final String body = (modelText != null && modelText.trim().isNotEmpty)
        ? modelText
        : (evidence?.timeReading ??
            'The ride began at ${_clock(at)} on a ${_weekday(at.weekday)}.');

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _Label('The time'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _chip(
                '${_weekday(at.weekday)} \u00b7 ${_clock(at)}',
                _Ink.wash,
                _Ink.text,
              ),
              _chip(_dayPart(at.hour), _Ink.wash, _Ink.text),
              _chip('No surcharge printed', _Ink.goodWash, _Ink.good),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              fontSize: 15,
              height: 1.55,
              color: Color(0xFF26332E),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // trail check
  // ---------------------------------------------------------------------------

  Widget _trailCard() {
    final TripAnalysis analysis = analyzeTripRecord(widget.tripRecord);
    final List<TripFinding> findings = analysis.findings
        .where((TripFinding f) => f.code != 'no_breadcrumbs')
        .toList(growable: false);
    final RouteComparison comparison = compareRoute(
      trip: widget.tripRecord,
      reference: _reference,
    );

    final List<Widget> rows = <Widget>[];
    for (final TripFinding finding in findings.take(4)) {
      if (rows.isNotEmpty) {
        rows.add(const Divider(height: 1, color: _Ink.wash));
      }
      final bool good = finding.severity == TripSeverity.low;
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                good ? Icons.check : Icons.priority_high_rounded,
                size: 18,
                color: good ? _Ink.good : _Ink.roadInk,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  finding.detail,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: _Ink.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (rows.isEmpty) {
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: <Widget>[
              const Icon(Icons.check, size: 18, color: _Ink.good),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${_km(comparison.actualKm)} of trail over '
                  '${_seconds(widget.tripRecord.durationSeconds)}.',
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: _Ink.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _Label('Trail check'),
          const SizedBox(height: 4),
          ...rows,
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // what to check
  // ---------------------------------------------------------------------------

  IconData _checkIcon(int index) => switch (index % 4) {
        0 => Icons.receipt_long_outlined,
        1 => Icons.alt_route,
        2 => Icons.badge_outlined,
        _ => Icons.payments_outlined,
      };

  Widget _checksCard(OverchargeExplanation reading) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _Label('What you can check'),
          const SizedBox(height: 4),
          for (int i = 0; i < reading.whatToCheck.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 4 : 0),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: i == 0
                    ? null
                    : const BoxDecoration(
                        border: Border(top: BorderSide(color: _Ink.wash)),
                      ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: _Ink.wash,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _checkIcon(i),
                        size: 13,
                        color: _Ink.text,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        reading.whatToCheck[i],
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: _Ink.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // footer
  // ---------------------------------------------------------------------------

  Widget _footer() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Every number in the reading is checked against the evidence. A '
            'wrong figure would have replaced it before it reached this page.',
            style: TextStyle(fontSize: 12, height: 1.55, color: _Ink.quiet),
          ),
          SizedBox(height: 8),
          Text(
            'Your pickup and drop-off coordinates were sent to Mapbox and '
            'NVIDIA to produce this. Your full trail was not.',
            style: TextStyle(fontSize: 12, height: 1.55, color: _Ink.quiet),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // small pieces
  // ---------------------------------------------------------------------------

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _Ink.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Ink.line),
      ),
      child: child,
    );
  }

  Widget _chip(String text, Color background, Color foreground,
      {Widget? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[icon, const SizedBox(width: 6)],
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.2,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }

  Widget _figure(String label, String value, Color? color, {String? sub}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
            color: _Ink.quiet,
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontFamily: _monoFamily,
              fontSize: 24,
              fontWeight: FontWeight.w500,
              color: color ?? _Ink.text,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          sub ?? '',
          style: const TextStyle(fontSize: 12, color: _Ink.quiet),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// animations
// -----------------------------------------------------------------------------

/// Reveals its child with a short rise and fade the first time [show] turns
/// true. While hidden it takes no space, so the page grows as it is written.
class _Reveal extends StatefulWidget {
  const _Reveal({required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.show ? 1 : 0,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  @override
  void didUpdateWidget(covariant _Reveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.show && !oldWidget.show) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.show) return const SizedBox.shrink();
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(_curve),
        child: widget.child,
      ),
    );
  }
}

/// Reveals a paragraph the first time it is built.
class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOut,
      builder: (BuildContext context, double value, Widget? built) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 6),
            child: built,
          ),
        );
      },
      child: child,
    );
  }
}

/// Types the headline out over a short beat, without blocking the page.
class _Typewriter extends StatelessWidget {
  const _Typewriter({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey<String>(text),
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      builder: (BuildContext context, double value, Widget? _) {
        final int total = text.runes.length;
        final int count = (total * value).round();
        return Text(
          String.fromCharCodes(text.runes.take(count)),
          style: style,
        );
      },
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 12,
      height: 12,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation<Color>(_Ink.navy),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.9,
        color: _Ink.quiet,
      ),
    );
  }
}

class _GapMeter extends StatelessWidget {
  const _GapMeter({required this.printed, required this.paid});

  final double printed;
  final double paid;

  @override
  Widget build(BuildContext context) {
    final bool over = paid > printed;
    final double total = math.max(printed, paid);
    final double printedShare = total <= 0 ? 0 : printed / total;
    final double extraShare = total <= 0 ? 0 : (paid - printed).abs() / total;
    final Color accent = over ? _Ink.alarm : _Ink.good;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: SizedBox(
            height: 14,
            child: Row(
              children: <Widget>[
                Expanded(
                  flex: math.max(1, (printedShare * 1000).round()),
                  child: const ColoredBox(color: _Ink.navy),
                ),
                if (extraShare > 0)
                  Expanded(
                    flex: math.max(1, (extraShare * 1000).round()),
                    child: ColoredBox(color: accent),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: _Ink.navy,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Printed ${_money(printed)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _Ink.text,
              ),
            ),
            const Spacer(),
            Text(
              over
                  ? '${_money(paid - printed)} over'
                  : '${_money(printed - paid)} short',
              style: TextStyle(
                fontFamily: _monoFamily,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.fraction,
    required this.color,
    this.marker = false,
  });

  final double fraction;
  final Color color;
  final bool marker;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        return SizedBox(
          height: marker ? 18 : 10,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned.fill(
                top: marker ? 4 : 0,
                bottom: marker ? 4 : 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: _Ink.wash,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
              if (marker)
                Positioned(
                  left: (width * fraction - 2).clamp(0.0, width - 4),
                  top: 0,
                  child: Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                )
              else
                SizedBox(
                  width: width * fraction,
                  height: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// formatting
// -----------------------------------------------------------------------------

String _trim(double value) {
  if (value == value.roundToDouble()) return value.toStringAsFixed(0);
  return value.toStringAsFixed(2);
}

String _money(double value) => '\u20b1${_trim(value)}';

String _signedMoney(double value) =>
    '${value < 0 ? '\u2212' : '+'}\u20b1${_trim(value.abs())}';

String _km(double value) => '${value.toStringAsFixed(2)} km';

String _meters(double km) {
  final double meters = km * 1000;
  if (meters >= 1000) return '${(meters / 1000).toStringAsFixed(2)} km';
  return '${meters.round()} m';
}

String _pct(double ratio) => '${(ratio * 100).round()} %';

String _clock(DateTime at) =>
    '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';

String _coords(RoutePoint point) =>
    '${point.lat.toStringAsFixed(5)}, ${point.lng.toStringAsFixed(5)}';

String _seconds(int seconds) {
  final int minutes = seconds ~/ 60;
  final int rest = seconds % 60;
  if (minutes == 0) return '${rest}s';
  return '${minutes}m ${rest.toString().padLeft(2, '0')}s';
}

const List<String> _weekdays = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const List<String> _weekdaysLong = <String>[
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const List<String> _months = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _weekday(int weekday) => _weekdaysLong[(weekday - 1).clamp(0, 6)];

String _stamp(DateTime at) =>
    '${_weekdays[(at.weekday - 1).clamp(0, 6)]} ${at.day} '
    '${_months[(at.month - 1).clamp(0, 11)]}, ${_clock(at)}';

String _dayPart(int hour) {
  if (hour < 5) return 'Night';
  if (hour < 12) return 'Morning';
  if (hour < 17) return 'Afternoon';
  if (hour < 21) return 'Evening';
  return 'Night';
}

String _severityLabel(OverchargeSeverity severity) => switch (severity) {
      OverchargeSeverity.minor => 'Minor',
      OverchargeSeverity.moderate => 'Moderate',
      OverchargeSeverity.serious => 'Serious',
      OverchargeSeverity.none => 'None',
    };

List<String> _paragraphs(String text) => text
    .split(RegExp(r'\n\s*\n|\n'))
    .map((String part) => part.trim())
    .where((String part) => part.isNotEmpty)
    .toList(growable: false);
