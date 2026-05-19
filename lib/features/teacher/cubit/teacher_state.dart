part of 'teacher_cubit.dart';

enum TeacherView { monitoring, remoteView, remoteControl }

class TeacherState extends Equatable {
  final bool isServerRunning;
  final List<Device> devices;
  final String? selectedDeviceId;
  final bool isDemonstrationActive;
  final String? statusMessage;
  final Map<String, Uint8List> screenFrames;
  final String streamQuality;
  final int streamMaxWidth;
  final int streamJpegQuality;
  final int streamIntervalMs;
  final int serverPort;
  final String screenshotsDirectory;
  final bool autoStartServer;
  final bool isSettingsLoaded;
  final String? sessionPin;
  final String classKey;
  final List<DeviceGroup> groups;
  final String? selectedGroupId;
  final TeacherView currentView;
  final bool isLeftPanelVisible;
  final bool isRightPanelVisible;
  final List<ScreenshotEntry> screenshots;

  const TeacherState({
    this.isServerRunning = false,
    this.devices = const [],
    this.selectedDeviceId,
    this.isDemonstrationActive = false,
    this.statusMessage,
    this.screenFrames = const {},
    this.streamQuality = 'Balanced',
    this.streamMaxWidth = 800,
    this.streamJpegQuality = 45,
    this.streamIntervalMs = 500,
    this.serverPort = AppConstants.defaultServerPort,
    this.screenshotsDirectory = '',
    this.autoStartServer = false,
    this.isSettingsLoaded = false,
    this.sessionPin,
    this.classKey = '',
    this.groups = const [],
    this.selectedGroupId,
    this.currentView = TeacherView.monitoring,
    this.isLeftPanelVisible = true,
    this.isRightPanelVisible = true,
    this.screenshots = const [],
  });

  TeacherState copyWith({
    bool? isServerRunning,
    List<Device>? devices,
    String? selectedDeviceId,
    bool? isDemonstrationActive,
    String? statusMessage,
    Map<String, Uint8List>? screenFrames,
    String? streamQuality,
    int? streamMaxWidth,
    int? streamJpegQuality,
    int? streamIntervalMs,
    int? serverPort,
    String? screenshotsDirectory,
    bool? autoStartServer,
    bool? isSettingsLoaded,
    String? sessionPin,
    String? classKey,
    List<DeviceGroup>? groups,
    String? selectedGroupId,
    TeacherView? currentView,
    bool? isLeftPanelVisible,
    bool? isRightPanelVisible,
    List<ScreenshotEntry>? screenshots,
  }) {
    return TeacherState(
      isServerRunning: isServerRunning ?? this.isServerRunning,
      devices: devices ?? this.devices,
      selectedDeviceId: selectedDeviceId ?? this.selectedDeviceId,
      isDemonstrationActive:
          isDemonstrationActive ?? this.isDemonstrationActive,
      statusMessage: statusMessage ?? this.statusMessage,
      screenFrames: screenFrames ?? this.screenFrames,
      streamQuality: streamQuality ?? this.streamQuality,
      streamMaxWidth: streamMaxWidth ?? this.streamMaxWidth,
      streamJpegQuality: streamJpegQuality ?? this.streamJpegQuality,
      streamIntervalMs: streamIntervalMs ?? this.streamIntervalMs,
      serverPort: serverPort ?? this.serverPort,
      screenshotsDirectory: screenshotsDirectory ?? this.screenshotsDirectory,
      autoStartServer: autoStartServer ?? this.autoStartServer,
      isSettingsLoaded: isSettingsLoaded ?? this.isSettingsLoaded,
      sessionPin: sessionPin ?? this.sessionPin,
      classKey: classKey ?? this.classKey,
      groups: groups ?? this.groups,
      selectedGroupId: selectedGroupId ?? this.selectedGroupId,
      currentView: currentView ?? this.currentView,
      isLeftPanelVisible: isLeftPanelVisible ?? this.isLeftPanelVisible,
      isRightPanelVisible: isRightPanelVisible ?? this.isRightPanelVisible,
      screenshots: screenshots ?? this.screenshots,
    );
  }

  List<Device> get filteredDevices {
    if (selectedGroupId == null) return devices;
    final group = groups
        .where((g) => g.id == selectedGroupId)
        .cast<DeviceGroup?>()
        .firstWhere((g) => g != null, orElse: () => null);
    if (group == null) return devices;
    return devices.where((d) => group.deviceIds.contains(d.id)).toList();
  }

  int get onlineCount => devices.where((d) => d.isOnline).length;
  int get lockedCount => devices.where((d) => d.isLocked).length;

  Device? get selectedDevice {
    if (selectedDeviceId == null) return null;
    try {
      return devices.firstWhere((d) => d.id == selectedDeviceId);
    } catch (_) {
      return null;
    }
  }

  @override
  List<Object?> get props => [
    isServerRunning,
    devices,
    selectedDeviceId,
    isDemonstrationActive,
    statusMessage,
    screenFrames,
    streamQuality,
    streamMaxWidth,
    streamJpegQuality,
    streamIntervalMs,
    serverPort,
    screenshotsDirectory,
    autoStartServer,
    isSettingsLoaded,
    sessionPin,
    classKey,
    groups,
    selectedGroupId,
    currentView,
    isLeftPanelVisible,
    isRightPanelVisible,
    screenshots,
  ];
}

class ScreenshotEntry extends Equatable {
  final String deviceId;
  final String deviceName;
  final Uint8List imageBytes;
  final DateTime timestamp;

  const ScreenshotEntry({
    required this.deviceId,
    required this.deviceName,
    required this.imageBytes,
    required this.timestamp,
  });

  @override
  List<Object?> get props => [deviceId, deviceName, timestamp];
}
