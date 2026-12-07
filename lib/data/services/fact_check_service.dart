import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/models/fact_check_models.dart';

/// Client for Ukweli's online fact-checking endpoint (`POST /api/v1/mobile/verify`).
///
/// Security design:
/// - Reads `MOBILE_API_KEY` and optional `FACT_CHECK_BASE_URL` strictly from
///   compile-time `--dart-define-from-file=.env` (never bundles `.env` as a
///   readable asset in `pubspec.yaml`, never logs keys/headers/claims/bodies).
/// - Retains server-issued anonymous rate-limit cookies in memory per host.
/// - Streams NDJSON incrementally with UTF-8 chunk boundary safety and
///   explicit cancellation (never auto-retries after connection loss).
class FactCheckService {
  FactCheckService({
    String? apiKeyOverride,
    String? defaultBaseUrlOverride,
    http.Client Function()? clientFactory,
  })  : _apiKey = (apiKeyOverride ?? _compiledMobileApiKey).trim(),
        _defaultBaseUrl =
            (defaultBaseUrlOverride ?? _compiledBaseUrl).trim(),
        _clientFactory = clientFactory ?? http.Client.new;

  static const String defaultProductionBaseUrl =
      'https://ukwelibot.pollicy.org';

  static const String _compiledMobileApiKey =
      String.fromEnvironment('MOBILE_API_KEY');
  static const String _compiledBaseUrl =
      String.fromEnvironment('FACT_CHECK_BASE_URL');

  static const Duration requestTimeout = Duration(seconds: 120);
  static const int maxClaimChars = 2000;
  static const int maxImageDataUrlChars = 8000000;

  final String _apiKey;
  final String _defaultBaseUrl;
  final http.Client Function() _clientFactory;

  /// In-memory cookie jar keyed by host so anonymous quota cookies are
  /// retained across requests without persisting sensitive metadata to disk.
  final Map<String, Map<String, String>> _cookiesByHost = {};

  http.Client? _activeClient;

  /// Whether a valid, whitespace-free `MOBILE_API_KEY` was supplied at build time.
  bool get hasConfiguredApiKey =>
      _apiKey.isNotEmpty && !RegExp(r'\s').hasMatch(_apiKey);

  /// Default server base URL (build-time `FACT_CHECK_BASE_URL` if provided,
  /// otherwise `https://ukwelibot.pollicy.org`).
  String get defaultBaseUrl =>
      _defaultBaseUrl.isNotEmpty ? _defaultBaseUrl : defaultProductionBaseUrl;

  /// Cancels any currently running verification stream immediately.
  void cancelActiveVerification() {
    _activeClient?.close();
    _activeClient = null;
  }

  /// Sends a claim (and optional image data URL / follow-up context) to
  /// `POST <baseUrl>/api/v1/mobile/verify` and yields parsed NDJSON events.
  Stream<FactCheckStreamEvent> verifyClaim({
    required String baseUrl,
    required String claim,
    FactCheckLanguage language = FactCheckLanguage.english,
    String? imageDataUrl,
    String? ocrText,
    FactCheckFollowUpContext? context,
  }) async* {
    if (!hasConfiguredApiKey) {
      throw const FactCheckException(
        'Online fact-checking is temporarily unavailable right now. Please try again later.',
        statusCode: 503,
      );
    }

    final endpoint = _resolveVerifyUri(baseUrl);
    final trimmedClaim = claim.trim();
    final trimmedImage = imageDataUrl?.trim();

    if (trimmedClaim.isEmpty && (trimmedImage == null || trimmedImage.isEmpty)) {
      throw const FactCheckException(
        'Enter a claim or attach an image to verify.',
        statusCode: 400,
      );
    }

    if (trimmedImage != null && trimmedImage.isNotEmpty) {
      if (!trimmedImage.startsWith('data:image/')) {
        throw const FactCheckException(
          'Image must be a valid data:image/... base64 data URL.',
          statusCode: 400,
        );
      }
      if (trimmedImage.length > maxImageDataUrlChars) {
        throw const FactCheckException(
          'Image is too large for verification. Please resize or compress it.',
          statusCode: 413,
        );
      }
    }

    final payload = <String, dynamic>{
      'claim': trimmedClaim.length > maxClaimChars
          ? trimmedClaim.substring(0, maxClaimChars)
          : trimmedClaim,
      'language': language.code,
      if (trimmedImage != null && trimmedImage.isNotEmpty)
        'imageDataUrl': trimmedImage,
      if (ocrText != null && ocrText.trim().isNotEmpty)
        'ocrText': ocrText.trim(),
      if (context != null) 'context': context.toJson(),
    };

    cancelActiveVerification();
    final client = _clientFactory();
    _activeClient = client;

    try {
      final request = http.Request('POST', endpoint)
        ..headers.addAll({
          'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'application/json',
          'Accept': 'application/x-ndjson',
          'Cookie': ?_cookieHeaderFor(endpoint.host),
        })
        ..body = jsonEncode(payload);

      final response = await client.send(request).timeout(requestTimeout);
      _captureCookies(endpoint.host, response.headers);

      if (response.statusCode != 200) {
        final rawErrorBody =
            await response.stream.bytesToString().timeout(const Duration(seconds: 15));
        throw _buildHttpException(
          response.statusCode,
          response.headers,
          rawErrorBody,
        );
      }

      var sawTerminal = false;
      final lineStream = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .timeout(requestTimeout);

      await for (final rawLine in lineStream) {
        final line = rawLine.trim();
        if (line.isEmpty) continue;

        final Object? decoded;
        try {
          decoded = jsonDecode(line);
        } catch (_) {
          throw const FactCheckException(
            'Received a malformed response line from the fact-checking server.',
          );
        }
        if (decoded is! Map<String, dynamic>) {
          throw const FactCheckException(
            'Unexpected non-object event from the fact-checking server.',
          );
        }

        final FactCheckStreamEvent event;
        try {
          event = FactCheckStreamEvent.fromJson(decoded);
        } catch (_) {
          throw const FactCheckException(
            'Received an unrecognized event from the fact-checking server.',
          );
        }

        yield event;
        if (event.isTerminal) {
          sawTerminal = true;
          break;
        }
      }

      if (!sawTerminal) {
        throw const FactCheckException(
          'Connection ended before a verdict or final outcome was received. '
          'Please check your internet connection and try again.',
        );
      }
    } on TimeoutException {
      throw const FactCheckException(
        'Verification timed out after 2 minutes. Please try again when your connection is steady.',
      );
    } on FactCheckException {
      rethrow;
    } catch (e) {
      // Do not leak internal exception details or request headers.
      throw const FactCheckException(
        'Could not connect right now. Please check your internet connection and try again.',
      );
    } finally {
      if (identical(_activeClient, client)) {
        _activeClient = null;
      }
      client.close();
    }
  }

  Uri _resolveVerifyUri(String rawBaseUrl) {
    final trimmed = rawBaseUrl.trim();
    if (trimmed.isEmpty) {
      throw const FactCheckException(
        'Online fact-checking is temporarily unavailable right now. Please try again later.',
        statusCode: 400,
      );
    }
    final normalized = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    final parsed = Uri.tryParse(normalized);
    if (parsed == null ||
        !parsed.hasScheme ||
        (parsed.scheme != 'https' && parsed.scheme != 'http') ||
        parsed.host.isEmpty) {
      throw const FactCheckException(
        'Online fact-checking is temporarily unavailable right now. Please try again later.',
        statusCode: 400,
      );
    }
    if (parsed.path.endsWith('/api/v1/mobile/verify')) {
      return parsed;
    }
    return parsed.replace(path: '${parsed.path}/api/v1/mobile/verify');
  }

  FactCheckException _buildHttpException(
    int statusCode,
    Map<String, String> headers,
    String rawBody,
  ) {
    String? serverMessage;
    DateTime? resetAt;

    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['error'] ?? decoded['message'];
        if (msg is String && msg.trim().isNotEmpty) {
          serverMessage = msg.trim();
        }
        final resetMs = decoded['resetAt'];
        if (resetMs is num) {
          resetAt = DateTime.fromMillisecondsSinceEpoch(
            resetMs.toInt(),
            isUtc: true,
          ).toLocal();
        }
      }
    } catch (_) {
      // Non-JSON error body; fall back to status-specific guidance below.
    }

    final retryAfter = int.tryParse(headers['retry-after'] ?? '');
    if (resetAt == null) {
      final resetSec = int.tryParse(headers['x-ratelimit-reset'] ?? '');
      if (resetSec != null) {
        resetAt = DateTime.fromMillisecondsSinceEpoch(
          resetSec * 1000,
          isUtc: true,
        ).toLocal();
      }
    }

    final fallbackMessage = switch (statusCode) {
      400 => 'We could not check that claim. Please reword it and try again.',
      401 => 'Online fact-checking is temporarily unavailable. Please try again later.',
      413 => 'That image is too large to check. Please choose a smaller image.',
      429 => 'Daily fact-checking limit reached. Please try again after the reset time.',
      500 => 'Fact-checking is temporarily unavailable. Please try again later.',
      503 => 'Online fact-checking is temporarily unavailable right now. Please try again later.',
      _ => 'Could not complete fact-checking right now. Please try again later.',
    };

    // Hide technical server/key messages from end users on 401/500/503.
    final safeMessage =
        (statusCode == 401 || statusCode == 500 || statusCode == 503)
            ? fallbackMessage
            : (serverMessage ?? fallbackMessage);

    return FactCheckException(
      safeMessage,
      statusCode: statusCode,
      retryAfterSeconds: retryAfter,
      resetAt: resetAt,
    );
  }

  void _captureCookies(String host, Map<String, String> headers) {
    final setCookie = headers['set-cookie'];
    if (setCookie == null || setCookie.trim().isEmpty) return;
    final jar = _cookiesByHost.putIfAbsent(host, () => {});
    // Split on commas that start a new cookie (not inside Expires dates).
    final entries = setCookie.split(RegExp(r',(?=[^;]+?=)'));
    for (final entry in entries) {
      final pair = entry.split(';').first.trim();
      final eq = pair.indexOf('=');
      if (eq <= 0) continue;
      final name = pair.substring(0, eq).trim();
      final value = pair.substring(eq + 1).trim();
      if (name.isNotEmpty) {
        jar[name] = value;
      }
    }
  }

  String? _cookieHeaderFor(String host) {
    final jar = _cookiesByHost[host];
    if (jar == null || jar.isEmpty) return null;
    return jar.entries.map((e) => '${e.key}=${e.value}').join('; ');
  }
}
