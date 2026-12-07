import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ukweli/data/services/fact_check_service.dart';
import 'package:ukweli/domain/models/fact_check_models.dart';

class _StreamingFakeClient extends http.BaseClient {
  _StreamingFakeClient(this.handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request) handler;
  final List<http.BaseRequest> capturedRequests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    capturedRequests.add(request);
    return handler(request);
  }
}

void main() {
  test('defaults to https://ukwelibot.pollicy.org when no dart-define base URL is set', () {
    final service = FactCheckService(apiKeyOverride: 'test-secret-key-123');
    expect(service.defaultBaseUrl, 'https://ukwelibot.pollicy.org');
    expect(service.hasConfiguredApiKey, isTrue);
  });

  test('streams split-chunk UTF-8 NDJSON events, ignores status:done as terminal, and returns final result', () async {
    final fullNdjson = [
      jsonEncode({'type': 'status', 'stage': 'guardrail', 'message': 'Checking'}),
      jsonEncode({'type': 'queries', 'iteration': 1, 'queries': ['Uganda PF3 free']}),
      jsonEncode({'type': 'found', 'iteration': 1, 'count': 2, 'total': 2}),
      jsonEncode({'type': 'status', 'stage': 'done', 'message': 'Done'}),
      jsonEncode({
        'type': 'result',
        'result': {
          'claim': 'PF3 is free in Uganda — vérifié',
          'answerType': 'verification',
          'verdict': 'true',
          'confidence': 'high',
          'headline': 'Police Form 3 is officially free in Uganda.',
          'explanation': 'Uganda Police and Ministry of Health guidelines confirm PF3 is free.',
          'evidence': [
            {
              'point': 'PF3 issuance is officially free.',
              'stance': 'supports',
              'source': 'Ministry of Health Uganda',
            },
          ],
          'sources': [
            {
              'title': 'SGBV Guidelines',
              'url': 'https://health.go.ug/sgbv',
              'description': 'National guidelines',
              'source': 'MoH Uganda',
              'credibilityScore': 95,
              'credibilityTier': 'official',
              'favicon': '',
            },
          ],
          'timestamp': '2026-12-07T12:00:00.000Z',
          'searchIterations': 1,
          'totalSources': 1,
        },
      }),
    ].join('\n');

    final rawBytes = utf8.encode('$fullNdjson\n');
    // Slice into awkward 11-byte chunks to split both lines AND multibyte UTF-8!
    final chunks = <List<int>>[];
    for (var i = 0; i < rawBytes.length; i += 11) {
      chunks.add(rawBytes.sublist(i, (i + 11).clamp(0, rawBytes.length)));
    }

    late _StreamingFakeClient fakeClient;
    final service = FactCheckService(
      apiKeyOverride: 'test-key-xyz',
      clientFactory: () {
        fakeClient = _StreamingFakeClient((req) async {
          expect(req.url.toString(), 'https://ukwelibot.pollicy.org/api/v1/mobile/verify');
          expect(req.headers['Authorization'], 'Bearer test-key-xyz');
          expect(req.headers['Accept'], 'application/x-ndjson');
          return http.StreamedResponse(
            Stream.fromIterable(chunks),
            200,
            headers: {
              'content-type': 'application/x-ndjson; charset=utf-8',
              'set-cookie': 'ukweli_anon=abc123; Path=/; HttpOnly',
            },
          );
        });
        return fakeClient;
      },
    );

    final events = await service
        .verifyClaim(
          baseUrl: 'https://ukwelibot.pollicy.org/',
          claim: 'PF3 is free in Uganda',
          language: FactCheckLanguage.english,
        )
        .toList();

    expect(events.length, 5);
    expect(events[0], isA<FactCheckStatusEvent>());
    expect(events[1], isA<FactCheckQueriesEvent>());
    expect(events[2], isA<FactCheckFoundEvent>());
    expect(events[3], isA<FactCheckStatusEvent>());
    expect(events[4], isA<FactCheckResultEvent>());

    final res = (events[4] as FactCheckResultEvent).result;
    expect(res.verdict, FactCheckVerdict.trueVerdict);
    expect(res.claim, contains('vérifié'));
    expect(res.sources.single.url, 'https://health.go.ug/sgbv');
  });

  test('streams refusal outcome and preserves rate-limit cookies + follow-up context across requests', () async {
    String? secondCookieHeader;
    Map<String, dynamic>? secondBody;

    var callCount = 0;
    final service = FactCheckService(
      apiKeyOverride: 'test-key-xyz',
      clientFactory: () => _StreamingFakeClient((req) async {
        callCount++;
        final bodyText = (req as http.Request).body;
        if (callCount == 1) {
          final ndjson =
              '${jsonEncode({'type': 'refusal', 'message': 'Only factual claims can be verified.'})}\n';
          return http.StreamedResponse(
            Stream.value(utf8.encode(ndjson)),
            200,
            headers: {'set-cookie': 'ukweli_id=tok99; Path=/'},
          );
        }
        secondCookieHeader = req.headers['Cookie'];
        secondBody = jsonDecode(bodyText) as Map<String, dynamic>;
        final ndjson =
            '${jsonEncode({'type': 'error', 'message': 'Upstream timeout'})}\n';
        return http.StreamedResponse(Stream.value(utf8.encode(ndjson)), 200);
      }),
    );

    final firstEvents = await service
        .verifyClaim(
          baseUrl: 'https://ukwelibot.pollicy.org',
          claim: 'write me a poem',
        )
        .toList();
    expect(firstEvents.single, isA<FactCheckRefusalEvent>());

    final followUp = FactCheckFollowUpContext(
      priorClaim: 'Previous claim',
      priorAnswer: 'Previous headline and explanation',
      priorSources: [
        FactCheckSource.fromJson({
          'title': 'Source 1',
          'url': 'https://example.org/1',
          'description': 'Desc',
          'source': 'Example',
          'credibilityScore': 90,
          'credibilityTier': 'high',
          'favicon': '',
        }),
      ],
    );

    final secondEvents = await service
        .verifyClaim(
          baseUrl: 'https://ukwelibot.pollicy.org',
          claim: 'Is there newer evidence?',
          language: FactCheckLanguage.kiswahili,
          context: followUp,
        )
        .toList();

    expect(secondEvents.single, isA<FactCheckErrorEvent>());
    expect(secondCookieHeader, 'ukweli_id=tok99');
    expect(secondBody?['language'], 'sw');
    expect(
      ((secondBody?['context'] as Map<String, dynamic>)['priorSources'] as List).length,
      1,
    );
  });

  test('throws structured FactCheckException on HTTP 429 with resetAt and on incomplete streams', () async {
    final resetMs = DateTime.utc(2026, 12, 8, 0, 0).millisecondsSinceEpoch;

    final rateLimitedService = FactCheckService(
      apiKeyOverride: 'test-key-xyz',
      clientFactory: () => _StreamingFakeClient((_) async {
        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              jsonEncode({'error': 'Daily limit reached', 'resetAt': resetMs}),
            ),
          ),
          429,
          headers: {'retry-after': '3600'},
        );
      }),
    );

    await expectLater(
      rateLimitedService
          .verifyClaim(
            baseUrl: 'https://ukwelibot.pollicy.org',
            claim: 'Test claim',
          )
          .toList(),
      throwsA(
        isA<FactCheckException>()
            .having((e) => e.statusCode, 'statusCode', 429)
            .having((e) => e.retryAfterSeconds, 'retryAfter', 3600)
            .having((e) => e.resetAt, 'resetAt', isNotNull),
      ),
    );

    final incompleteService = FactCheckService(
      apiKeyOverride: 'test-key-xyz',
      clientFactory: () => _StreamingFakeClient((_) async {
        final onlyDone =
            '${jsonEncode({'type': 'status', 'stage': 'done', 'message': 'Done'})}\n';
        return http.StreamedResponse(Stream.value(utf8.encode(onlyDone)), 200);
      }),
    );

    await expectLater(
      incompleteService
          .verifyClaim(
            baseUrl: 'https://ukwelibot.pollicy.org',
            claim: 'Test claim',
          )
          .toList(),
      throwsA(
        isA<FactCheckException>().having(
          (e) => e.message,
          'message',
          contains('before a verdict or final outcome'),
        ),
      ),
    );
  });
}
