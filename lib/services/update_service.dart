import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

class UpdateInfo {
  final String version;
  final int buildNumber;
  final String apkUrl;
  final bool forceUpdate;
  final String releaseNotes;

  UpdateInfo({
    required this.version,
    required this.buildNumber,
    required this.apkUrl,
    required this.forceUpdate,
    required this.releaseNotes,
  });
}

class UpdateService {
  // Raw file URL — public repo, no auth needed
  static const String _versionUrl =
      'https://raw.githubusercontent.com/techorawebdev/molla-dms-releases/main/version.json';

  /// Returns UpdateInfo if a newer build is available, otherwise null.
  /// Fails silently (returns null) on any network/parsing error so a
  /// flaky connection never blocks the app from opening.
  /// Skipped entirely in debug mode so local dev builds (which are
  /// always behind the CI-published build number) don't get prompted.
  static Future<UpdateInfo?> checkForUpdate() async {
    if (kDebugMode) {
      debugPrint('[UpdateService] Skipping update check in debug mode.');
      return null;
    }

    try {
      debugPrint('[UpdateService] Checking for update...');
      final response = await http
          .get(Uri.parse(_versionUrl))
          .timeout(const Duration(seconds: 8));

      debugPrint('[UpdateService] Response status: ${response.statusCode}');
      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final remoteBuild = data['build_number'] as int;

      final packageInfo = await PackageInfo.fromPlatform();
      final currentBuild = int.tryParse(packageInfo.buildNumber) ?? 0;

      debugPrint(
        '[UpdateService] Current build: $currentBuild, Remote build: $remoteBuild',
      );

      if (remoteBuild > currentBuild) {
        debugPrint('[UpdateService] Update available!');
        return UpdateInfo(
          version: data['version'] as String,
          buildNumber: remoteBuild,
          apkUrl: data['apk_url'] as String,
          forceUpdate: data['force_update'] as bool? ?? false,
          releaseNotes: data['release_notes'] as String? ?? '',
        );
      }
      debugPrint('[UpdateService] Already up to date.');
      return null;
    } catch (e, stack) {
      debugPrint('[UpdateService] ERROR: $e');
      debugPrint('[UpdateService] STACK: $stack');
      return null;
    }
  }
}
