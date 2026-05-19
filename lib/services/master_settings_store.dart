import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants/app_constants.dart';

class MasterSettings {
  final int serverPort;
  final String streamQualityLabel;
  final int streamMaxWidth;
  final int streamJpegQuality;
  final int streamIntervalMs;
  final String screenshotsDirectory;
  final bool autoStartServer;

  const MasterSettings({
    this.serverPort = AppConstants.defaultServerPort,
    this.streamQualityLabel = 'Balanced',
    this.streamMaxWidth = 800,
    this.streamJpegQuality = 45,
    this.streamIntervalMs = 500,
    this.screenshotsDirectory = '',
    this.autoStartServer = false,
  });

  MasterSettings copyWith({
    int? serverPort,
    String? streamQualityLabel,
    int? streamMaxWidth,
    int? streamJpegQuality,
    int? streamIntervalMs,
    String? screenshotsDirectory,
    bool? autoStartServer,
  }) {
    return MasterSettings(
      serverPort: serverPort ?? this.serverPort,
      streamQualityLabel: streamQualityLabel ?? this.streamQualityLabel,
      streamMaxWidth: streamMaxWidth ?? this.streamMaxWidth,
      streamJpegQuality: streamJpegQuality ?? this.streamJpegQuality,
      streamIntervalMs: streamIntervalMs ?? this.streamIntervalMs,
      screenshotsDirectory: screenshotsDirectory ?? this.screenshotsDirectory,
      autoStartServer: autoStartServer ?? this.autoStartServer,
    );
  }

  factory MasterSettings.fromJson(Map<String, dynamic> json) {
    return MasterSettings(
      serverPort: _readInt(
        json['serverPort'],
        fallback: AppConstants.defaultServerPort,
        min: 1024,
        max: 65535,
      ),
      streamQualityLabel: json['streamQualityLabel'] as String? ?? 'Balanced',
      streamMaxWidth: _readInt(
        json['streamMaxWidth'],
        fallback: 800,
        min: 320,
        max: 1920,
      ),
      streamJpegQuality: _readInt(
        json['streamJpegQuality'],
        fallback: 45,
        min: 10,
        max: 95,
      ),
      streamIntervalMs: _readInt(
        json['streamIntervalMs'],
        fallback: 500,
        min: 200,
        max: 5000,
      ),
      screenshotsDirectory: json['screenshotsDirectory'] as String? ?? '',
      autoStartServer: json['autoStartServer'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'serverPort': serverPort,
    'streamQualityLabel': streamQualityLabel,
    'streamMaxWidth': streamMaxWidth,
    'streamJpegQuality': streamJpegQuality,
    'streamIntervalMs': streamIntervalMs,
    'screenshotsDirectory': screenshotsDirectory,
    'autoStartServer': autoStartServer,
  };

  static int _readInt(
    Object? value, {
    required int fallback,
    required int min,
    required int max,
  }) {
    final parsed = value is num ? value.round() : fallback;
    return parsed.clamp(min, max);
  }
}

class MasterSettingsStore {
  const MasterSettingsStore();

  Future<MasterSettings> load() async {
    final file = await _settingsFile();
    if (!await file.exists()) return const MasterSettings();

    try {
      final json =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      return MasterSettings.fromJson(json);
    } catch (_) {
      return const MasterSettings();
    }
  }

  Future<void> save(MasterSettings settings) async {
    final file = await _settingsFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(settings.toJson()),
    );
  }

  Future<File> _settingsFile() async {
    Directory directory;
    try {
      directory = await getApplicationSupportDirectory();
    } catch (_) {
      directory = Directory(
        p.join(Directory.systemTemp.path, AppConstants.appName, 'settings'),
      );
    }
    return File(p.join(directory.path, 'master_settings.json'));
  }
}
