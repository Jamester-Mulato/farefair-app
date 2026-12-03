/// The AI explanation layer for the overcharge check.
///
/// The verdict is already decided before this file runs: [checkRecordedTrip]
/// compares the payment with the printed row and returns a status, a delta and
/// a ranked set of hypotheses. This layer only asks a language model to explain
/// that result in detail, and it does so through **tool calls** so the model
/// fetches its evidence from the app instead of inventing it.
///
/// The model is handed five read-only tools:
///
/// * [toolListRows] — every printed row of the Cabadbaran tricycle table
/// * [toolFindRows] — the rows that print a given amount
/// * [toolAssessment] — the computed verdict, amounts and tolerance
/// * [toolHypotheses] — the ranked, evidenced explanations
/// * [toolInstrument] — which ordinance the amounts come from
///
/// Everything a tool returns is deterministic. The model can ask for more
/// evidence, but it cannot change a fare, add a row, or overturn a status:
/// [validateExplanation] discards any narrative that writes a number the
/// packet does not contain.
///
/// The key is a build-time define, never a source constant:
///
/// ```text
/// flutter build apk --release \
///   --dart-define=FAREFAIR_NVIDIA_KEY=nvapi-...
/// ```
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/trip_record.dart';
import 'fare_instrument_catalog.dart';
import 'fare_overcharge.dart';
import 'overcharge_check.dart';
import 'trip_evidence.dart';

/// Tool names as the model sees them.
const String toolListRows = 'list_published_rows';
const String toolFindRows = 'find_rows_with_fare';
const String toolAssessment = 'get_trip_assessment';
const String toolHypotheses = 'get_ranked_hypotheses';
const String toolInstrument = 'get_instrument_provenance';
const String toolRoute = 'get_route_evidence';
const String toolTime = 'get_time_context';

const String _defaultBaseUrl = 'https://integrate.api.nvidia.com/v1';
const String _defaultModel = 'nvidia/nemotron-3-ultra-550b-a55b';
const int _maxToolRounds = 6;
const int _maxToolCalls = 12;

/// The reasoning models NVIDIA serves are slow: the 550B Nemotron Ultra writes
/// the explanation at roughly two tokens per second, so a finished answer takes
/// 90–180 s even with the reasoning trace turned off. The ceiling is set above
/// that; the tool round that fetches evidence is fast (5–15 s).
const Duration _timeout = Duration(seconds: 240);

/// The outcome of one explanation request.
class OverchargeAgentResult {
  const OverchargeAgentResult({
    required this.explanation,
    required this.model,
    required this.latencyMs,
    required this.toolTrace,
    required this.fromModel,
    this.note,
    this.rejected,
  });

  final OverchargeExplanation explanation;
  final String model;
  final int latencyMs;

  /// Tool names the model actually called, in order.
  final List<String> toolTrace;

  /// True when the prose came from the model and passed validation.
  final bool fromModel;

  /// Why the rule-based reading was kept, when the model was not used.
  final String? note;

  /// The validation problem that discarded the model's answer.
  final String? rejected;
}

/// A failure the caller can show to the rider.
class OverchargeAgentError implements Exception {
  const OverchargeAgentError(this.message, {this.retryable = true});

  final String message;
  final bool retryable;

  @override
  String toString() => message;
}

/// Talks to an OpenAI-compatible provider. NVIDIA NIM by default.
class OverchargeAgent {
  const OverchargeAgent._();

  // Generic provider defines win; the NVIDIA names remain as fallbacks so an
  // older build command keeps working.
  static const String _aiKey = String.fromEnvironment('FAREFAIR_AI_KEY');
  static const String _nvidiaKey = String.fromEnvironment('FAREFAIR_NVIDIA_KEY');
  static String get _apiKey => _aiKey.isNotEmpty ? _aiKey : _nvidiaKey;

  static const String _aiBase = String.fromEnvironment('FAREFAIR_AI_BASE_URL');
  static const String _nvidiaBase = String.fromEnvironment(
    'FAREFAIR_NVIDIA_BASE_URL',
    defaultValue: _defaultBaseUrl,
  );
  static String get _baseUrl => _aiBase.isNotEmpty ? _aiBase : _nvidiaBase;

  static const String _aiModel = String.fromEnvironment('FAREFAIR_AI_MODEL');
  static const String _nvidiaModel = String.fromEnvironment(
    'FAREFAIR_NVIDIA_MODEL',
    defaultValue: _defaultModel,
  );
  static String get _model => _aiModel.isNotEmpty ? _aiModel : _nvidiaModel;

  /// low, high or max for providers that expose reasoning effort.
  static const String _reasoningEffort =
      String.fromEnvironment('FAREFAIR_AI_REASONING');

  static const String _aiLabel = String.fromEnvironment('FAREFAIR_AI_LABEL');

  /// Human-readable provider label for the card.
  static String get providerLabel =>
      _aiLabel.isNotEmpty ? _aiLabel : 'NVIDIA NIM';

  /// OpenCode Go needs a stable session header per conversation.
  static bool get _isOpenCode => _baseUrl.contains('opencode.ai');
  static final String _sessionId =
      'farefair-';

  /// True when the build carries a key. Without one the card never shows the
  /// AI action, so the app stays fully offline.
  static bool get isConfigured => _apiKey.isNotEmpty;

  static String get modelName => _model;

  /// Ask the model to explain an already-computed verdict.
  ///
  /// Throws [OverchargeAgentError] when the provider cannot be reached. A
  /// rejected narrative is **not** an error: the rule-based reading is returned
  /// with [OverchargeAgentResult.note] explaining why.
  static Future<OverchargeAgentResult> explain({
    required TripRecord trip,
    required OverchargeResult result,
    required List<OverchargeRow> rows,
    TripEvidence? evidence,
    bool driverMode = false,
    HttpClient? client,
  }) async {
    if (!isConfigured) {
      return OverchargeAgentResult(
        explanation: withTripEvidence(baselineExplanation(result), evidence),
        model: '',
        latencyMs: 0,
        toolTrace: const <String>[],
        fromModel: false,
        note: 'No provider key was built into this app; showing the '
            'rule-based reading.',
      );
    }

    final Stopwatch clock = Stopwatch()..start();
    final List<Map<String, Object?>> messages = <Map<String, Object?>>[
      <String, Object?>{'role': 'system', 'content': _systemPrompt},
      <String, Object?>{
        'role': 'user',
        'content': _openingMessage(trip, result, evidence, driverMode),
      },
    ];

    final List<String> trace = <String>[];
    int calls = 0;

    try {
      return await _loop(
        trip: trip,
        result: result,
        rows: rows,
        evidence: evidence,
        driverMode: driverMode,
        messages: messages,
        trace: trace,
        client: client,
        clock: clock,
        budget: () => calls,
        spend: () => calls++,
      ).timeout(_timeout);
    } on TimeoutException {
      throw const OverchargeAgentError(
        'The fare explanation service took too long to answer.',
      );
    } on SocketException {
      throw const OverchargeAgentError(
        'No internet connection, so the detailed explanation is unavailable.',
      );
    } on HandshakeException {
      throw const OverchargeAgentError(
        'Could not open a secure connection to the fare explanation service.',
      );
    } on HttpException catch (error) {
      throw OverchargeAgentError(
        error.message.isEmpty
            ? 'The fare explanation service is unavailable.'
            : error.message,
      );
    }
  }

  // -------------------------------------------------------------------------
  // the tool loop
  // -------------------------------------------------------------------------

  static Future<OverchargeAgentResult> _loop({
    required TripRecord trip,
    required OverchargeResult result,
    required List<OverchargeRow> rows,
    required TripEvidence? evidence,
    required bool driverMode,
    required List<Map<String, Object?>> messages,
    required List<String> trace,
    required HttpClient? client,
    required Stopwatch clock,
    required int Function() budget,
    required void Function() spend,
  }) async {
    for (int round = 0; round <= _maxToolRounds; round++) {
      final Map<String, Object?> body = <String, Object?>{
        'model': _model,
        'temperature': 0.2,
        'top_p': 0.9,
        'max_tokens': 1200,
        'messages': messages,
        'tools': _tools,
        // No explicit `tool_choice`: the provider defaults to "auto", and
        // sending it explicitly makes NVIDIA's gateway answer 503 for the
        // nemotron models as soon as the model decides to call a tool.
        //
        // `thinking: false` turns off the reasoning trace for this request.
        // With it on, one round costs 30–65 s on the 550B model; with it off
        // the same round answers in ~6 s. The verdict and every number are
        // already computed, so the model has nothing to reason out — only to
        // put into words.
        if (!_isOpenCode)
          'chat_template_kwargs': <String, Object?>{'thinking': false},
        if (_reasoningEffort.isNotEmpty)
          'reasoning_effort': _reasoningEffort,
      };

      final Map<String, Object?> reply = await _post(body, client);
      final Map<String, Object?>? message = _firstMessage(reply);
      if (message == null) {
        return _fallback(
          result,
          clock,
          trace,
          'The service returned no answer.',
          evidence,
        );
      }

      final List<Object?> calls = (message['tool_calls'] as List<Object?>?) ??
          const <Object?>[];

      if (calls.isEmpty) {
        final String content = (message['content'] ?? '').toString();
        final Map<String, Object?>? parsed = _extractJson(content);
        if (parsed == null) {
          return _fallback(
            result,
            clock,
            trace,
            'The service returned an answer that was not JSON.',
            evidence,
          );
        }
        final ({OverchargeExplanation? value, String? reason}) verdict =
            validateExplanation(
              parsed,
              result,
              extraNumbers: <double>{
      ...?evidence?.numbers,
      // The tools expose the whole table, so any published row number is
      // evidence the model may cite. Amounts are still restricted to the
      // packet.
      for (final OverchargeRow row in rows) row.rowNumber.toDouble(),
    },
            );
        if (verdict.value == null) {
          return OverchargeAgentResult(
            explanation: withTripEvidence(baselineExplanation(result), evidence),
            model: _model,
            latencyMs: clock.elapsedMilliseconds,
            toolTrace: List<String>.unmodifiable(trace),
            fromModel: false,
            note: 'The detailed explanation was discarded and the rule-based '
                'reading is shown instead.',
            rejected: verdict.reason,
          );
        }
        return OverchargeAgentResult(
          explanation: verdict.value!,
          model: _model,
          latencyMs: clock.elapsedMilliseconds,
          toolTrace: List<String>.unmodifiable(trace),
          fromModel: true,
        );
      }

      // Echo the assistant turn verbatim, then answer every call. A pending
      // tool_call must always get a tool message, even when the budget is gone,
      // or the provider rejects the next request.
      messages.add(<String, Object?>{
        'role': 'assistant',
        'content': message['content'] ?? '',
        'tool_calls': calls,
      });

      final bool exhausted = budget() >= _maxToolCalls;
      for (final Object? raw in calls) {
        if (raw is! Map) continue;
        final String id = (raw['id'] ?? '').toString();
        final Map<String, Object?> function =
            (raw['function'] as Map?)?.cast<String, Object?>() ??
            const <String, Object?>{};
        final String name = (function['name'] ?? '').toString();

        if (exhausted) {
          messages.add(<String, Object?>{
            'role': 'tool',
            'tool_call_id': id,
            'name': name,
            'content': jsonEncode(<String, Object?>{
              'error': 'Tool budget exhausted.',
              'instruction':
                  'Reply now with the final JSON object, using only the '
                  'evidence already returned.',
            }),
          });
          continue;
        }

        final Map<String, Object?> args = _decodeArgs(function['arguments']);
        trace.add(name);
        spend();
        messages.add(<String, Object?>{
          'role': 'tool',
          'tool_call_id': id,
          'name': name,
          'content': jsonEncode(
            _runTool(
              name: name,
              args: args,
              trip: trip,
              result: result,
              rows: rows,
              evidence: evidence,
              driverMode: driverMode,
            ),
          ),
        });
      }
    }

    return _fallback(
      result,
      clock,
      trace,
      'The model kept asking for tools without answering.',
      evidence,
    );
  }

  static OverchargeAgentResult _fallback(
    OverchargeResult result,
    Stopwatch clock,
    List<String> trace,
    String note,
    TripEvidence? evidence,
  ) {
    return OverchargeAgentResult(
      explanation: withTripEvidence(baselineExplanation(result), evidence),
      model: _model,
      latencyMs: clock.elapsedMilliseconds,
      toolTrace: List<String>.unmodifiable(trace),
      fromModel: false,
      note: note,
    );
  }

  // -------------------------------------------------------------------------
  // tools — every answer is deterministic and read-only
  // -------------------------------------------------------------------------

  /// Dispatches one tool call. Unknown names return an error the model can read
  /// and correct, rather than throwing and losing the turn.
  static Map<String, Object?> _runTool({
    required String name,
    required Map<String, Object?> args,
    required TripRecord trip,
    required OverchargeResult result,
    required List<OverchargeRow> rows,
    required TripEvidence? evidence,
    required bool driverMode,
  }) {
    switch (name) {
      case toolListRows:
        final String needle = (args['contains'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        final List<OverchargeRow> filtered = needle.isEmpty
            ? rows
            : rows
                  .where(
                    (OverchargeRow row) =>
                        row.origin.toLowerCase().contains(needle) ||
                        row.destination.toLowerCase().contains(needle),
                  )
                  .toList();
        return <String, Object?>{
          'rows': <Map<String, Object?>>[
            for (final OverchargeRow row in filtered.take(80))
              <String, Object?>{
                'row': row.rowNumber,
                'from': row.origin,
                'to': row.destination,
                'regular': row.regular,
                'discounted': row.discounted,
                if (row.via.isNotEmpty) 'via': row.via,
              },
          ],
          'totalRows': filtered.length,
          'note': 'Every row is printed in both directions.',
        };

      case toolFindRows:
        final double amount = _toDouble(args['amount']);
        final List<OverchargeRow> hits = rows
            .where(
              (OverchargeRow row) =>
                  (row.regular - amount).abs() < 0.011 ||
                  (row.discounted - amount).abs() < 0.011,
            )
            .toList();
        return <String, Object?>{
          'amount': amount,
          'matches': <Map<String, Object?>>[
            for (final OverchargeRow row in hits.take(20))
              <String, Object?>{
                'row': row.rowNumber,
                'from': row.origin,
                'to': row.destination,
                'fare': (row.regular - amount).abs() < 0.011
                    ? row.regular
                    : row.discounted,
                'isDiscount': (row.regular - amount).abs() >= 0.011,
              },
          ],
          'count': hits.length,
        };

      case toolAssessment:
        return <String, Object?>{
          'trip': <String, Object?>{
            'reference': trip.id,
            'vehicle': trip.vehicle.name,
            'origin': trip.origin,
            'destination': trip.destination,
            'passengers': trip.passengerCount,
            'directHire': trip.isPakyaw,
            'discountSelected': trip.isDiscounted,
            'distanceKm': trip.distanceKm,
            'durationMinutes': trip.durationSeconds ~/ 60,
          },
          'assessment': result.toJson(),
          'printedRowIds': result.expected?.rowNumbers ?? const <int>[],
        };

      case toolHypotheses:
        return <String, Object?>{
          'hypotheses': <Map<String, Object?>>[
            for (final OverchargeHypothesis row in result.hypotheses)
              row.toJson(),
          ],
          'rowsPrintingThePaidAmount': <Map<String, Object?>>[
            for (final OverchargeMatch row in result.matches) row.toJson(),
          ],
        };

      case toolInstrument:
        final FareInstrumentProfile info =
            FareInstrumentCatalog.forMode(driverMode: driverMode);
        return <String, Object?>{
          'audience': driverMode ? 'commuter' : 'lgu_personnel',
          'instrument': info.shortLabel,
          'id': info.id,
          'effectiveFrom': info.effectiveFrom,
          'provisionalPosting': info.provisional,
          'minimumRegularFare': info.minimumRegular,
          'minimumDiscountedFare': info.minimumDiscounted,
          'perKmBeyondPoblacion': info.perKmBeyondPoblacion,
          'excluded': driverMode
              ? <String>[
                  '${FareInstrumentCatalog.lgu.title} (superseded for the '
                      'commuter audience; its '
                      'P${FareInstrumentCatalog.lgu.minimumRegular.toStringAsFixed(2)} '
                      'minimum does not apply here)',
                  'City Ordinance No. 2026-011 as law (voided by SP Resolution '
                      '432-2026; only its board matrix is reproduced)',
                ]
              : <String>[
                  'C.O. 2026-011 (voided by SP Resolution 432-2026)',
                  '${FareInstrumentCatalog.commuter.title} (never posted)',
                ],
          'scope': 'Tricycle fares inside Cabadbaran City only.',
          'note': 'The columns are per-passenger fares. The table prints both '
              'directions for every row. The expected amount already reflects '
              'the matrix for this audience; never substitute the other '
              'matrix\'s minimum.',
        };

      case toolRoute:
        final Object? route = evidence?.packet['route'];
        return <String, Object?>{
          if (route is Map) ...route.cast<String, Object?>(),
          if (route == null)
            'note': 'No road route was compared for this ride.',
        };

      case toolTime:
        final Object? time = evidence?.packet['time'];
        final Object? places = evidence?.packet['places'];
        return <String, Object?>{
          if (time is Map) ...time.cast<String, Object?>(),
          if (places is Map) 'places': places,
          if (time == null)
            'note': 'No recorded time was supplied for this ride.',
        };

      default:
        return <String, Object?>{
          'error': 'Unknown tool "$name".',
          'available': <String>[
            toolListRows,
            toolFindRows,
            toolAssessment,
            toolHypotheses,
            toolInstrument,
            toolRoute,
            toolTime,
          ],
        };
    }
  }

  // -------------------------------------------------------------------------
  // transport
  // -------------------------------------------------------------------------

  static Future<Map<String, Object?>> _post(
    Map<String, Object?> body,
    HttpClient? injected,
  ) async {
    final HttpClient client =
        injected ??
        (HttpClient()
          ..connectionTimeout = const Duration(seconds: 20)
          ..badCertificateCallback = (X509Certificate _, String _, int _) => false);

    final Uri uri = Uri.parse('${_baseUrl.replaceAll(RegExp(r'/+$'), '')}/chat/completions');
    try {
      final HttpClientRequest request = await client.postUrl(uri);
      request.headers.contentType = ContentType.json;
      request.headers.set('Authorization', 'Bearer $_apiKey');
      request.headers.set('Accept', 'application/json');
      if (_isOpenCode) {
        request.headers.set('x-opencode-session', _sessionId);
      }
      request.add(utf8.encode(jsonEncode(body)));

      final HttpClientResponse response = await request.close();
      final String text = await response.transform(utf8.decoder).join();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw OverchargeAgentError(
          _providerMessage(response.statusCode, text),
          retryable: response.statusCode >= 500 || response.statusCode == 429,
        );
      }

      final Object? decoded = jsonDecode(text);
      if (decoded is! Map) {
        throw const OverchargeAgentError(
          'The fare explanation service returned an unexpected response.',
        );
      }
      return decoded.cast<String, Object?>();
    } finally {
      if (injected == null) client.close(force: true);
    }
  }

  static String _providerMessage(int status, String body) {
    String detail = body.trim();
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded is Map) {
        final Object? error = decoded['error'];
        if (error is Map && error['message'] != null) {
          detail = error['message'].toString();
        } else if (decoded['detail'] != null) {
          detail = decoded['detail'].toString();
        }
      }
    } on FormatException {
      // keep the raw body
    }
    if (detail.length > 160) detail = '${detail.substring(0, 159)}\u2026';
    if (status == 401 || status == 403) {
      return 'The fare explanation key was rejected (HTTP $status).';
    }
    if (status == 429) {
      return 'The fare explanation service is busy. Try again in a moment.';
    }
    return 'The fare explanation service returned HTTP $status'
        '${detail.isEmpty ? '.' : ': $detail'}';
  }

  static Map<String, Object?>? _firstMessage(Map<String, Object?> reply) {
    final Object? choices = reply['choices'];
    if (choices is! List || choices.isEmpty) return null;
    final Object? first = choices.first;
    if (first is! Map) return null;
    final Object? message = first['message'];
    if (message is! Map) return null;
    return message.cast<String, Object?>();
  }

  static Map<String, Object?>? _extractJson(String content) {
    final String text = content
        .replaceAll(RegExp(r'```(?:json)?'), '')
        .replaceAll('```', '')
        .trim();
    final Object? direct = _tryDecode(text);
    if (direct is Map) return direct.cast<String, Object?>();

    final int start = text.indexOf('{');
    final int end = text.lastIndexOf('}');
    if (start >= 0 && end > start) {
      final Object? slice = _tryDecode(text.substring(start, end + 1));
      if (slice is Map) return slice.cast<String, Object?>();
    }
    return null;
  }

  static Object? _tryDecode(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  static Map<String, Object?> _decodeArgs(Object? raw) {
    if (raw is Map) return raw.cast<String, Object?>();
    if (raw == null) return const <String, Object?>{};
    final Object? decoded = _tryDecode(raw.toString());
    return decoded is Map ? decoded.cast<String, Object?>() : const <String, Object?>{};
  }

  static double _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  // -------------------------------------------------------------------------
  // prompts and tool schemas
  // -------------------------------------------------------------------------

  static const String _systemPrompt = '''
You are a fare-compliance analyst for FareFair, a Philippine public-transport fare reference.

You receive one recorded tricycle trip, the fare the published matrix requires, the amount the passenger actually paid, and a set of read-only tools that answer questions about that matrix.

Hard rules:
- The tools and the opening packet are the only source of truth. Never add fares, laws, places, operators or people.
- The packet names the audience and the governing matrix. That matrix is the only tariff for this ride: never quote or assume the other audience's minimum.
- Never re-price the trip. The expected amount is already computed from the printed row; do not recalculate it.
- Never state a number that is not already present in the tool results or the opening packet.
- Explain only the hypotheses you are given. You may rank and combine them; you may not invent a new cause.
- Do not decide whether a driver broke a law, and do not speculate about intent.
- If the status is "not_covered" or "contract", say plainly that no printed row applies and that the amount cannot be judged from the matrix.
- Call a tool when you need evidence you do not already have. Do not call the same tool twice with the same arguments.
- Write for a Filipino commuter: short sentences, no jargon, no legalese.
- Write a thorough analysis, not a summary. Answer these four questions in order:
  1. Fare: what the printed row requires, what was paid, and the exact gap.
  2. Route: what the shortest driving route between the recorded pickup and drop-off points is, how the recorded trail compares with it (longer or shorter, how far it strays, where it strays the most, how much of it stays on the road), and whether that pattern looks like a detour, a one-way system, an ordinary stop, or an incomplete trail.
  3. Time: what the local hour, the weekday and the part of the day mean for this ride, including traffic and visibility. Never invent a night, weekend or peak surcharge: say plainly when the matrix prints none.
  4. Pickup place: what the recorded pickup label and coordinates say, whether the first fix sits on the road route, and whether the drop-off lines up with the end of that route.
  Then say which of the four facts, if any, actually explains the gap, and say when a fact does not change the reading.
- Reply with a single JSON object and nothing else.''';

  static String _openingMessage(
    TripRecord trip,
    OverchargeResult result,
    TripEvidence? evidence,
    bool driverMode,
  ) {
    final FareInstrumentProfile instrument =
        FareInstrumentCatalog.forMode(driverMode: driverMode);
    final Map<String, Object?> packet = <String, Object?>{
      'audience': driverMode ? 'commuter' : 'lgu_personnel',
      'governingMatrix': <String, Object?>{
        'name': instrument.title,
        'instrumentId': instrument.id,
        'minimumRegularFare': instrument.minimumRegular,
        'minimumDiscountedFare': instrument.minimumDiscounted,
        'perKmBeyondPoblacion': instrument.perKmBeyondPoblacion,
        'note': driverMode
            ? 'Commuter audience. The board that issued this matrix was '
                  'created by C.O. 2026-011, which the province voided; the '
                  'matrix is still the one commuters are shown.'
            : 'LGU personnel audience. Closed per-route table, in force.',
      },
      'trip': <String, Object?>{
        'origin': trip.origin,
        'destination': trip.destination,
        'passengers': trip.passengerCount,
        'directHire': trip.isPakyaw,
        'discountSelected': trip.isDiscounted,
        'distanceKm': trip.distanceKm,
        'durationMinutes': trip.durationSeconds ~/ 60,
        'recordedAt': trip.timestamp.toIso8601String(),
      },
      'status': result.status.code,
      'paidAmount': result.paid,
      'expectedAmount': result.expected?.amount,
      'printedRows': result.expected?.rowNumbers ?? const <int>[],
      'difference': result.delta,
      'tolerance': result.tolerance,
      if (evidence != null) ...evidence.packet,
    };

    return <String>[
      'Explain this fare in detail, the way an analyst would.',
      '',
      'Packet:',
      const JsonEncoder.withIndent('  ').convert(packet),
      '',
      'Work through the four questions: the fare gap, the recorded trail against '
          'the shortest road route between the recorded pickup and drop-off, the '
          'time of day, and the pickup place. Say which fact actually explains '
          'the gap and which one does not. Use the tools for the fare table, the '
          'ranked hypotheses and the route evidence.',
      '',
      'Reply with exactly this shape:',
      const JsonEncoder.withIndent('  ').convert(<String, Object?>{
        'headline': 'one sentence, at most 180 characters',
        'explanation':
            'six to ten sentences naming the most plausible causes and how each one shows up in the fare table, the route, the time and the pickup place',
        'routeReading':
            'two to four sentences on the recorded trail against the shortest road route between the recorded ends. Never empty when the packet has route facts.',
        'timeReading':
            'one to three sentences on what the hour, the weekday and the part of the day mean for this ride. Never empty when the packet has time facts.',
        'mostLikely': 'one of the hypothesis codes you were given, or "none"',
        'reasoning': <String>['up to five short bullets, each citing one fact'],
        'whatToCheck': <String>['up to four verifiable steps'],
      }),
    ].join('\n');
  }

  /// OpenAI-style tool schemas. All seven are read-only lookups.
  static const List<Map<String, Object?>> _tools = <Map<String, Object?>>[
    <String, Object?>{
      'type': 'function',
      'function': <String, Object?>{
        'name': toolListRows,
        'description':
            'List the printed fare rows of the Cabadbaran tricycle table. Use it to check how many places a fare is printed for, or to read the whole table.',
        'parameters': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'contains': <String, Object?>{
              'type': 'string',
              'description':
                  'Optional text filter on the origin or destination label, for example "Bay-ang".',
            },
          },
          'required': <String>[],
        },
      },
    },
    <String, Object?>{
      'type': 'function',
      'function': <String, Object?>{
        'name': toolFindRows,
        'description':
            'Return every printed row whose regular or discounted column equals an amount. Use it to test whether the amount paid is another place\u2019s fare.',
        'parameters': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'amount': <String, Object?>{
              'type': 'number',
              'description': 'The peso amount to look for.',
            },
          },
          'required': <String>['amount'],
        },
      },
    },
    <String, Object?>{
      'type': 'function',
      'function': <String, Object?>{
        'name': toolAssessment,
        'description':
            'The computed verdict for this trip: status, expected amount, amount paid, difference, tolerance and the printed rows behind it.',
        'parameters': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{},
          'required': <String>[],
        },
      },
    },
    <String, Object?>{
      'type': 'function',
      'function': <String, Object?>{
        'name': toolHypotheses,
        'description':
            'The ranked explanations computed from the table, with the evidence behind each one, plus every printed row that matches the amount paid.',
        'parameters': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{},
          'required': <String>[],
        },
      },
    },
    <String, Object?>{
      'type': 'function',
      'function': <String, Object?>{
        'name': toolInstrument,
        'description':
            'Which ordinance the amounts come from, when it took effect, and which instruments are excluded.',
        'parameters': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{},
          'required': <String>[],
        },
      },
    },
    <String, Object?>{
      'type': 'function',
      'function': <String, Object?>{
        'name': toolRoute,
        'description':
            'The recorded trail measured against the ordinary driving route: recorded km, road-route km, the difference in km and percent, the straight line, the mean deviation from the road, average speed and the route reading.',
        'parameters': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{},
          'required': <String>[],
        },
      },
    },
    <String, Object?>{
      'type': 'function',
      'function': <String, Object?>{
        'name': toolTime,
        'description':
            'When the ride happened (local hour, minute, day of week, morning/afternoon/evening/night) and the pickup and drop-off labels with their coordinates.',
        'parameters': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{},
          'required': <String>[],
        },
      },
    },
  ];
}
