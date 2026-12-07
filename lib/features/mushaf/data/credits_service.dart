import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../presentation/credits_registry.dart';

/// Where the up-to-date credits and their logos are served (our own
/// mirror; never a third-party host).
const creditsBaseUrl = 'https://tibyan.ahmedhelal.dev/mirror/credits/v1/';

/// Updates the credit lines from [creditsBaseUrl] without a release: at
/// most once a day, a plain GET (no identifiers, no user data) with a short
/// timeout. A file that fails the schema, or is older than the bundled one,
/// is ignored; any failure keeps the bundled or cached lines. The last good
/// file is cached in the app support folder, so the update holds offline.
class CreditsService {
  CreditsService({
    http.Client? client,
    Future<Directory> Function()? supportDir,
    DateTime Function()? now,
    this.timeout = const Duration(seconds: 8),
    this.interval = const Duration(hours: 24),
  }) : _client = client ?? http.Client(),
       _supportDir = supportDir ?? getApplicationSupportDirectory,
       _now = now ?? DateTime.now;

  final http.Client _client;
  final Future<Directory> Function() _supportDir;
  final DateTime Function() _now;
  final Duration timeout;
  final Duration interval;

  /// Logos are small; anything larger is refused.
  static const maxLogoBytes = 512 * 1024;

  Future<Directory> _dir() async {
    final dir = Directory('${(await _supportDir()).path}/credits');
    await dir.create(recursive: true);
    return dir;
  }

  /// The cached file, then (when due) the server's. Never throws.
  Future<void> start() async {
    await loadCached();
    await refresh();
  }

  /// Applies the cached file, if any and valid. Returns whether applied.
  Future<bool> loadCached() async {
    try {
      final file = File('${(await _dir()).path}/credits.json');
      if (!file.existsSync()) return false;
      return Credits.apply(CreditsFile.parse(await file.readAsString()));
    } on Object {
      return false;
    }
  }

  /// Fetches the server's file when the last try is older than [interval]
  /// (or [force]). Returns whether a new file was applied.
  Future<bool> refresh({bool force = false}) async {
    try {
      final dir = await _dir();
      final stamp = File('${dir.path}/checked_at');
      if (!force && stamp.existsSync()) {
        final last = DateTime.tryParse(await stamp.readAsString());
        if (last != null && _now().difference(last) < interval) return false;
      }
      // The attempt counts even when it fails: at most one a day.
      await stamp.writeAsString(_now().toUtc().toIso8601String());
      final response = await _client
          .get(Uri.parse('${creditsBaseUrl}credits.json'))
          .timeout(timeout);
      if (response.statusCode != 200) return false;
      final text = utf8.decode(response.bodyBytes);
      final file = CreditsFile.parse(text);
      if (file.version < Credits.bundled.version) return false;
      final tmp = File('${dir.path}/credits.json.tmp');
      await tmp.writeAsString(text, flush: true);
      await tmp.rename('${dir.path}/credits.json');
      return Credits.apply(file);
    } on Object {
      return false;
    }
  }

  /// The logo of [key] as a local file, downloaded once from our mirror;
  /// null when the source has none or it cannot be had (offline, missing).
  Future<File?> logo(String key) async {
    final logo = Credits.entry(key)?.logo;
    if (logo == null || !CreditsFile.isLogoPath(logo)) return null;
    try {
      final dir = await _dir();
      final file = File('${dir.path}/$logo');
      if (file.existsSync() && file.lengthSync() > 0) return file;
      final response = await _client
          .get(Uri.parse('$creditsBaseUrl$logo'))
          .timeout(timeout);
      final bytes = response.bodyBytes;
      if (response.statusCode != 200 ||
          bytes.isEmpty ||
          bytes.length > maxLogoBytes ||
          !isImage(bytes)) {
        return null;
      }
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      return await tmp.rename(file.path);
    } on Object {
      return null;
    }
  }

  /// Whether [b] starts like a PNG, JPEG or WebP file.
  static bool isImage(Uint8List b) =>
      (b.length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E) ||
      (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8) ||
      (b.length > 12 &&
          String.fromCharCodes(b.sublist(0, 4)) == 'RIFF' &&
          String.fromCharCodes(b.sublist(8, 12)) == 'WEBP');
}

final creditsServiceProvider = Provider<CreditsService>(
  (ref) => CreditsService(),
);

/// The local logo file of a source (null when none or unavailable).
final creditLogoProvider = FutureProvider.family<File?, String>(
  (ref, key) => ref.watch(creditsServiceProvider).logo(key),
);

/// A source's logo beside its credit, or null when the source has none, so
/// the layout is unchanged. While loading, offline or broken it shows
/// nothing; the text line is always shown by the caller.
Widget? creditLogo(String key, {double size = 32}) =>
    Credits.entry(key)?.logo == null
    ? null
    : CreditLogo(sourceKey: key, size: size);

class CreditLogo extends ConsumerWidget {
  const CreditLogo({super.key, required this.sourceKey, this.size = 32});

  final String sourceKey;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.watch(creditLogoProvider(sourceKey)).value;
    return SizedBox.square(
      dimension: size,
      child: file == null
          ? null
          : Image.file(
              file,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
    );
  }
}
