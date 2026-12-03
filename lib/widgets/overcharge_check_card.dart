import 'package:flutter/material.dart';

import '../models/fare_reference.dart';
import '../models/trip_record.dart';
import '../services/assessment_session.dart';
import '../services/fare_instrument_catalog.dart';
import '../services/fare_overcharge.dart';
import '../services/fare_reference_repository.dart';
import '../services/overcharge_check.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/haptics.dart';

/// "Did you pay more?" — the rider-side half of the overcharging study.
///
/// The field is optional and never blocks the receipt. When the rider types
/// what they handed over, the device rebuilds the ordinance amount from the
/// printed row and compares the two. The verdict is computed locally; only the
/// detailed wording is fetched from the model, through read-only tool calls.
class OverchargeCheckCard extends StatefulWidget {
  const OverchargeCheckCard({
    super.key,
    required this.trip,
    this.onPaidChanged,
    this.onResultChanged,
    this.agentOverride,
  });

  final TripRecord trip;

  /// Called with the amount the rider confirmed, so the receipt can persist it.
  final ValueChanged<double?>? onPaidChanged;

  /// Called with the computed verdict (null after a clear), so the receipt can
  /// offer the ride analysis exactly when a gap was found.
  final ValueChanged<OverchargeResult?>? onResultChanged;

  /// Test seam: replaces the provider call.
  final AssessmentNarrator? agentOverride;

  @override
  State<OverchargeCheckCard> createState() => _OverchargeCheckCardState();
}

class _OverchargeCheckCardState extends State<OverchargeCheckCard> {
  final TextEditingController _controller = TextEditingController();
  Future<FareReference?>? _reference;
  late final OverchargeEvidence _evidence;

  OverchargeResult? _result;
  OverchargeExplanation? _explanation;
  bool _checking = false;
  bool _explaining = false;
  String? _agentNote;
  String? _agentFooter;
  bool _discarded = false;

  @override
  void initState() {
    super.initState();
    _reference = FareReferenceRepository.instance.load();
    _evidence = overchargeEvidenceFor(widget.trip);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double? get _enteredPaid {
    final String raw = _controller.text
        .replaceAll(RegExp(r'[^0-9.]'), '')
        .trim();
    if (raw.isEmpty) return null;
    final double? value = double.tryParse(raw);
    if (value == null || value <= 0 || value > 100000) return null;
    return value;
  }

  Future<void> _check() async {
    final double? paid = _enteredPaid;
    if (paid == null || _checking) return;
    Haptics.selection();
    setState(() => _checking = true);

    final FareReference? reference = await _reference;
    if (!mounted) return;

    final AssessmentDraft draft = AssessmentSession.prepare(
      trip: widget.trip,
      paid: paid,
      reference: reference,
      narrator: widget.agentOverride,
    );

    setState(() {
      _checking = false;
      _result = draft.result;
      _explanation = draft.explanation;
      _agentNote = null;
      _agentFooter = null;
      _discarded = false;
      _explaining = draft.useAgent;
    });
    widget.onPaidChanged?.call(paid);
    widget.onResultChanged?.call(draft.result);

    if (!draft.useAgent) return;

    final AssessmentNarration narration = await AssessmentSession.narrate(
      trip: widget.trip,
      draft: draft,
      narrator: widget.agentOverride,
    );
    if (!mounted) return;
    setState(() {
      _explaining = false;
      _explanation = narration.explanation ?? _explanation;
      _agentNote = narration.note;
      _agentFooter = narration.footer;
      _discarded = narration.discarded;
    });
  }

  void _reset() {
    Haptics.selection();
    setState(() {
      _checking = false;
      _result = null;
      _explanation = null;
      _agentNote = null;
      _agentFooter = null;
      _discarded = false;
      _explaining = false;
    });
    widget.onPaidChanged?.call(null);
    widget.onResultChanged?.call(null);
  }

  @override
  Widget build(BuildContext context) {
    final TripRecord trip = widget.trip;
    if (trip.vehicle.id != 'tricycle') return const SizedBox.shrink();

    final _VerdictStyle style = _styleFor(_result?.status);
    final OverchargeResult? result = _result;
    final OverchargeExplanation? explanation = _explanation;
    final bool blocked =
        trip.isPakyaw || trip.fareRows.isEmpty || !_evidence.canJudge;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outlineVariant, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  size: 17,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Overcharge check', style: AppTypography.labelLg),
              ),
              if (result != null)
                TextButton(
                  onPressed: _reset,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 28),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Clear',
                    style: TextStyle(fontSize: 12, color: AppColors.outline),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Optional. Type what you actually handed the driver and we will '
            'compare it with the fare printed in '
            '${FareInstrumentCatalog.forTrip(trip).shortLabel}.',
            style: const TextStyle(
              fontSize: 12,
              height: 1.35,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),

          if (blocked)
            _Note(
              icon: Icons.info_outline,
              text: trip.isPakyaw
                  ? 'This trip was recorded as a direct hire (pakyaw). The '
                        'ordinance prices per passenger and sets no ceiling for '
                        'a whole-vehicle hire, so there is no printed amount to '
                        'compare against.'
                  : trip.fareRows.isEmpty
                  ? 'This receipt carries no printed row, so there is no '
                        'ordinance amount to compare a payment with.'
                  : _evidence.reason ??
                        'This receipt is not backed by a recorded ride, so no '
                            'overcharge verdict is shown.',
            )
          else ...<Widget>[
            TextField(
              controller: _controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _check(),
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'How much did you pay?',
                hintStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: AppColors.outline,
                ),
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 14, right: 6),
                  child: Text(
                    '\u20b1',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 34,
                  minHeight: 20,
                ),
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: AppColors.outlineVariant,
                    width: 0.9,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: AppColors.primary,
                    width: 1.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _enteredPaid == null || _checking || _explaining
                    ? null
                    : _check,
                style: FilledButton.styleFrom(
                  backgroundColor: style.accent,
                  disabledBackgroundColor: AppColors.surfaceContainerHigh,
                  foregroundColor: AppColors.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: Text(
                  _checking
                      ? 'Checking the printed row…'
                      : _explaining
                      ? 'Asking the model to explain…'
                      : 'Check this fare',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],

          if (_explaining)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Asking the model to explain the gap. This can take a '
                      'couple of minutes — the rule-based verdict above '
                      'already stands.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (result != null && explanation != null) ...<Widget>[
            const SizedBox(height: 14),
            _ResultBlock(
              result: result,
              explanation: explanation,
              style: style,
              discarded: _discarded,
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: AppColors.outlineVariant),
            const SizedBox(height: 8),
            _Footer(
              result: result,
              agentNote: _agentNote,
              agentFooter: _agentFooter,
              explaining: _explaining,
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _ResultBlock extends StatelessWidget {
  const _ResultBlock({
    required this.result,
    required this.explanation,
    required this.style,
    required this.discarded,
  });

  final OverchargeResult result;
  final OverchargeExplanation explanation;
  final _VerdictStyle style;
  final bool discarded;

  @override
  Widget build(BuildContext context) {
    final OverchargeExpected? expected = result.expected;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: style.border, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(style.icon, size: 16, color: style.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  result.status.label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: style.accent,
                  ),
                ),
              ),
              if (result.status == OverchargeStatus.overcharged)
                _Pill(
                  text: result.severity.code.toUpperCase(),
                  color: style.accent,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            explanation.headline,
            style: const TextStyle(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
          if (expected != null) ...<Widget>[
            const SizedBox(height: 9),
            _AmountRow(
              printed: expected.amount,
              paid: result.paid,
              delta: result.delta,
              accent: style.accent,
            ),
          ],
          const SizedBox(height: 9),
          Text(
            explanation.explanation,
            style: const TextStyle(
              fontSize: 12,
              height: 1.45,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          if (explanation.reasoning.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            for (final String line in explanation.reasoning)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 5.5),
                      child: Container(
                        width: 4.5,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: style.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        line,
                        style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (explanation.whatToCheck.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'What to check',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
                color: style.accent,
              ),
            ),
            for (final String line in explanation.whatToCheck)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '\u2022 $line',
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
          if (discarded) ...<Widget>[
            const SizedBox(height: 9),
            const Text(
              'A model explanation was rejected because it introduced a number '
              'that is not in the record. The rule-based reading above stands.',
              style: TextStyle(
                fontSize: 10.5,
                height: 1.35,
                fontStyle: FontStyle.italic,
                color: AppColors.outline,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.printed,
    required this.paid,
    required this.delta,
    required this.accent,
  });

  final double printed;
  final double paid;
  final double? delta;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final double? gap = delta;
    return Row(
      children: <Widget>[
        Expanded(
          child: _Amount(
            label: 'ORDINANCE',
            value: peso(printed),
            color: AppColors.onSurface,
          ),
        ),
        Container(
          width: 1,
          height: 26,
          color: AppColors.outlineVariant,
        ),
        Expanded(
          child: _Amount(
            label: 'YOU PAID',
            value: peso(paid),
            color: AppColors.onSurface,
          ),
        ),
        Container(
          width: 1,
          height: 26,
          color: AppColors.outlineVariant,
        ),
        Expanded(
          child: _Amount(
            label: gap == null
                ? 'GAP'
                : gap > 0
                ? 'ABOVE'
                : gap < 0
                ? 'BELOW'
                : 'GAP',
            value: gap == null
                ? '—'
                : gap == 0
                ? peso(0)
                : peso(gap.abs()),
            color: gap == null ? AppColors.outline : accent,
          ),
        ),
      ],
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: AppColors.outline,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.result,
    required this.agentNote,
    required this.agentFooter,
    required this.explaining,
  });

  final OverchargeResult result;
  final String? agentNote;
  final String? agentFooter;
  final bool explaining;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(Icons.menu_book_outlined, size: 12, color: AppColors.outline),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                instrumentLine(result),
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.3,
                  color: AppColors.outline,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              agentFooter == null ? Icons.offline_bolt : Icons.auto_awesome,
              size: 12,
              color: AppColors.outline,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                agentFooter ??
                    (explaining
                        ? 'Verdict computed on this device. The model is only '
                              'rewording it.'
                        : 'Verdict computed on this device from the printed '
                              'row.'),
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.3,
                  color: AppColors.outline,
                ),
              ),
            ),
          ],
        ),
        if (agentNote != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            agentNote!,
            style: const TextStyle(
              fontSize: 10,
              height: 1.35,
              fontStyle: FontStyle.italic,
              color: AppColors.outline,
            ),
          ),
        ],
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant, width: 0.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 15, color: AppColors.outline),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.32), width: 0.8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
          color: color,
        ),
      ),
    );
  }
}

class _VerdictStyle {
  const _VerdictStyle({
    required this.accent,
    required this.background,
    required this.border,
    required this.icon,
  });

  final Color accent;
  final Color background;
  final Color border;
  final IconData icon;
}

_VerdictStyle _styleFor(OverchargeStatus? status) => switch (status) {
  OverchargeStatus.overcharged => const _VerdictStyle(
    accent: AppColors.error,
    background: AppColors.errorContainer,
    border: Color(0xFFF3B6B0),
    icon: Icons.trending_up,
  ),
  OverchargeStatus.undercharged => const _VerdictStyle(
    accent: AppColors.onTertiaryFixedVariant,
    background: AppColors.tertiaryFixed,
    border: AppColors.tertiaryFixedDim,
    icon: Icons.trending_down,
  ),
  OverchargeStatus.compliant => const _VerdictStyle(
    accent: AppColors.primary,
    background: AppColors.activeCardBg,
    border: AppColors.primaryFixedDim,
    icon: Icons.verified_outlined,
  ),
  OverchargeStatus.notCovered || OverchargeStatus.contract => const _VerdictStyle(
    accent: AppColors.onSurfaceVariant,
    background: AppColors.surfaceContainerLowest,
    border: AppColors.outlineVariant,
    icon: Icons.help_outline,
  ),
  null => const _VerdictStyle(
    accent: AppColors.primary,
    background: AppColors.activeCardBg,
    border: AppColors.primaryFixedDim,
    icon: Icons.fact_check_outlined,
  ),
};
