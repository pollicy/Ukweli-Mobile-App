import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../../domain/models/kb_sync_models.dart';

/// Pull-only GitHub public-repository sync client for Ukweli's knowledge base.
///
/// Privacy guarantees:
/// - Zero user accounts, zero tracking headers, zero device identifiers sent.
/// - Accepts either a direct raw `manifest.json` URL or a GitHub repo URL
///   (`https://github.com/owner/repo`), resolving it to `raw.githubusercontent.com`.
/// - Verifies SHA-256 integrity of downloaded packs when provided in manifest.
class GitHubKbSyncService {
  GitHubKbSyncService({http.Client? client})
      : _client = client ?? http.Client();

  /// Single public GitHub repository or raw `manifest.json` URL used to pull
  /// periodic community updates once published by Pollicy.
  static const String defaultCommunityManifestUrl = '';

  final http.Client _client;

  static const Duration _timeout = Duration(seconds: 15);

  /// Normalizes a user-supplied GitHub repository URL or raw manifest URL into
  /// a fetchable raw HTTPS URI pointing to `manifest.json`.
  Uri normalizeManifestUri(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Please enter a public GitHub URL.');
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || (uri.scheme != 'https' && uri.scheme != 'http')) {
      throw const FormatException(
        'Enter a valid https:// GitHub repository or raw manifest URL.',
      );
    }

    if (uri.host == 'github.com') {
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segments.length >= 2) {
        final owner = segments[0];
        final repo = segments[1].replaceAll(RegExp(r'\.git$'), '');
        if (segments.length >= 5 && segments[2] == 'blob') {
          final branch = segments[3];
          final filePath = segments.sublist(4).join('/');
          return Uri.https(
            'raw.githubusercontent.com',
            '/$owner/$repo/$branch/$filePath',
          );
        }
        return Uri.https(
          'raw.githubusercontent.com',
          '/$owner/$repo/main/manifest.json',
        );
      }
    }

    return uri;
  }

  /// Fetches the lightweight (~1 KB) `manifest.json` from the public GitHub URL.
  Future<KbManifest> fetchManifest(String githubOrManifestUrl) async {
    final uri = normalizeManifestUri(githubOrManifestUrl);
    final response = await _client.get(
      uri,
      headers: const {'Accept': 'application/json'},
    ).timeout(_timeout);

    if (response.statusCode != 200) {
      throw http.ClientException(
        'Could not reach knowledge manifest (HTTP ${response.statusCode}).',
        uri,
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Manifest JSON must be an object.');
    }
    final manifest = KbManifest.fromJson(decoded);
    if (manifest.packUrl.isEmpty) {
      throw const FormatException('Manifest is missing pack_url.');
    }
    return manifest;
  }

  /// Downloads and integrity-checks a versioned [KnowledgePack] from GitHub.
  Future<KnowledgePack> downloadAndVerifyPack(
    KbManifest manifest, {
    required Uri manifestUri,
  }) async {
    final packUri = manifest.packUrl.startsWith('http')
        ? Uri.parse(manifest.packUrl)
        : manifestUri.resolve(manifest.packUrl);

    final response = await _client.get(
      packUri,
      headers: const {'Accept': 'application/json'},
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw http.ClientException(
        'Could not download knowledge pack (HTTP ${response.statusCode}).',
        packUri,
      );
    }

    if (manifest.sha256.isNotEmpty) {
      final actualHash = sha256.convert(response.bodyBytes).toString();
      if (actualHash.toLowerCase() != manifest.sha256.toLowerCase()) {
        throw const FormatException(
          'Knowledge pack checksum verification failed. Update was aborted for safety.',
        );
      }
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Knowledge pack JSON must be an object.');
    }
    return KnowledgePack.fromJson(decoded);
  }
}
