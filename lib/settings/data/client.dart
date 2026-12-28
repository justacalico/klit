// SPDX-License-Identifier: AGPL-3.0

import 'dart:ffi';
import 'dart:io';

import 'package:deep_pick/deep_pick.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:kilt/logs/logs.dart';
import 'package:kilt/settings/settings.dart';
import 'package:kilt/shared/shared.dart';
import 'package:pub_semver/pub_semver.dart';

const String _gitlabReleasesUrl =
    'https://gitlab.com/api/v4/projects/Openlyst%2Fklit/releases';

class AppInfoClient {
  AppInfoClient({@visibleForTesting Dio? dio}) {
    _dio =
        dio ??
        Dio(
          BaseOptions(headers: {HttpHeaders.userAgentHeader: info.userAgent}),
        );
    _dio.interceptors.add(LoggingDioInterceptor());
    _dio.interceptors.add(
      ClientCacheInterceptor(options: ClientCacheConfig(store: cache)),
    );
  }

  final AppInfo info = AppInfo.instance;
  final CacheStore? cache = MemCacheStore();
  late final Dio _dio;

  Future<List<_GitLabRelease>> _getReleases({bool force = false}) async {
    final response = await _dio.get(
      _gitlabReleasesUrl,
      options: ClientCacheConfig(
        store: cache,
        policy: force ? CachePolicy.refresh : CachePolicy.request,
      ).toOptions(),
    );
    try {
      final releases = pick(response.data)
          .asListOrEmpty((release) {
            final tag = release('tag_name').asStringOrNull();
            if (tag == null || !RegExp(r'^v\d+\.\d+\.\d+$').hasMatch(tag)) {
              return null;
            }
            final version = Version.parse(tag.substring(1));
            final assets = release('assets')('links')
                .asListOrEmpty((link) {
                  final name = link('name').asStringOrNull();
                  final url =
                      link('direct_asset_url').asStringOrNull() ??
                      link('url').asStringOrNull();
                  if (name == null || url == null || url.isEmpty) {
                    return null;
                  }
                  return _GitLabAsset(name: name, url: url);
                })
                .whereType<_GitLabAsset>()
                .toList();
            final releasedAt = release('released_at').asStringOrNull();
            return _GitLabRelease(
              version: version,
              name: release('name').asStringOrNull(),
              description: release('description').asStringOrNull() ?? '',
              date: releasedAt != null ? DateTime.tryParse(releasedAt) : null,
              assets: assets,
            );
          })
          .whereType<_GitLabRelease>()
          .toList();
      if (releases.isEmpty) {
        throw PickException('No versioned GitLab releases found');
      }
      releases.sort((a, b) => b.version.compareTo(a.version));
      return releases;
    } on PickException catch (e) {
      throw AppUpdaterException(
        requestOptions: response.requestOptions,
        response: response,
        error: e,
      );
    }
  }

  Future<List<AppVersion>> getVersions({bool force = false}) async {
    final releases = await _getReleases(force: force);
    return releases
        .map(
          (release) => AppVersion(
            version: release.version,
            name: release.version.toString(),
            description: release.description,
            date: release.date,
            binaries: release.binaries.isEmpty ? null : release.binaries,
          ),
        )
        .toList();
  }

  /// Retrieves versions which are newer than the currently installed one.
  ///
  /// If the app was installed via a store,
  /// versions newer than 7 days will be ignored.
  Future<List<AppVersion>> getNewVersions({
    bool force = false,
    bool beta = false,
  }) async {
    final versions = await getVersions(force: force);
    // Build numbers are ignored by version comparisons anyway, and
    // platform builds can report empty or non-semver values that would
    // otherwise make this throw.
    final versionName = info.version.split('+').first;
    final current = AppVersion(
      version: Version.parse(versionName.isEmpty ? '0.0.0' : versionName),
    );

    versions.removeWhere(
      (e) =>
          e.version.compareTo(current.version) < 1 ||
          (!beta && Version.prioritize(e.version, current.version) < 1),
    );

    String? binary;
    if (Platform.isAndroid) {
      binary = 'apk';
    } else if (Platform.isIOS) {
      binary = 'ipa';
    }
    if (binary != null) {
      versions.removeWhere((e) => !(e.binaries?.contains(binary) ?? false));
    }

    if (info.source.isFromStore) {
      versions.removeWhere(
        (e) =>
            e.date?.isAfter(DateTime.now().subtract(const Duration(days: 7))) ??
            false,
      );
    }

    return versions;
  }

  /// Returns the download URL for the current platform, or null if not available.
  Future<String?> getDownloadUrl() async {
    try {
      final release = (await _getReleases()).first;
      String? asset(bool Function(String name) test) {
        for (final asset in release.assets) {
          if (test(asset.name.toLowerCase())) {
            return asset.url;
          }
        }
        return null;
      }

      if (Platform.isAndroid) {
        return asset((name) => name.endsWith('.apk'));
      }
      if (Platform.isIOS) {
        return asset((name) => name.endsWith('.ipa'));
      }
      if (Platform.isMacOS) {
        return asset((name) => name.contains('macos') && name.endsWith('.zip'));
      }
      if (Platform.isWindows) {
        return asset(
              (name) => name.contains('windows') && name.endsWith('.exe'),
            ) ??
            asset((name) => name.contains('windows') && name.endsWith('.zip'));
      }
      if (Platform.isLinux) {
        final arm64 = _arch == 'arm64';
        bool archMatch(String name) => arm64
            ? name.contains('aarch64') || name.contains('arm64')
            : name.contains('x86_64') ||
                  name.contains('x64') ||
                  name.contains('amd64');
        for (final extension in ['.appimage', '.deb', '.rpm', '.zip']) {
          final url = asset(
            (name) => archMatch(name) && name.endsWith(extension),
          );
          if (url != null) return url;
        }
      }
    } catch (_) {}
    return null;
  }

  /// The CPU architecture key used in release asset names.
  static String get _arch => switch (Abi.current()) {
    Abi.macosArm64 ||
    Abi.iosArm64 ||
    Abi.windowsArm64 ||
    Abi.linuxArm64 ||
    Abi.androidArm64 => 'arm64',
    _ => 'x86_64',
  };
}

class _GitLabRelease {
  _GitLabRelease({
    required this.version,
    required this.description,
    required this.assets,
    this.name,
    this.date,
  });

  final Version version;
  final String? name;
  final String description;
  final DateTime? date;
  final List<_GitLabAsset> assets;

  List<String> get binaries => [
    if (assets.any((asset) => asset.name.endsWith('.apk'))) 'apk',
    if (assets.any((asset) => asset.name.endsWith('.ipa'))) 'ipa',
  ];
}

class _GitLabAsset {
  _GitLabAsset({required this.name, required this.url});

  final String name;
  final String url;
}

class AppVersion {
  /// Represents an App version with name, description and version number.
  AppVersion({
    required this.version,
    this.name,
    this.description,
    this.date,
    this.binaries,
  });

  /// Name of this version.
  final String? name;

  /// Description of this version.
  final String? description;

  /// The version. Should follow pub.dev semver standards.
  final Version version;

  /// Date of the release.
  final DateTime? date;

  /// List of file extensions of available binaries.
  final List<String>? binaries;
}

typedef AppUpdaterException = DioException;
