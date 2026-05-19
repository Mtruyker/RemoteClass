import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' hide MessageType;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/models/device.dart';
import '../../../core/models/device_group.dart';
import '../../../core/models/message.dart';
import '../../../services/class_key_store.dart';
import '../../../services/discovery_service.dart';
import '../../../services/file_transfer_service.dart';
import '../../../services/key_auth_service.dart';
import '../../../services/master_settings_store.dart';
import '../../../services/network_service.dart';
import '../../../services/pin_store.dart';
import '../../../services/teacher_webrtc_service.dart';

part 'teacher_state.dart';

class TeacherCubit extends Cubit<TeacherState> {
  static const _heartbeatInterval = Duration(seconds: 5);
  static const _deviceTimeout = Duration(seconds: 15);

  TeacherCubit({
    NetworkService? networkService,
    DiscoveryService? discoveryService,
    ClassKeyStore? classKeyStore,
    PinStore? pinStore,
    KeyAuthService? keyAuthService,
    MasterSettingsStore? settingsStore,
  }) : _networkService = networkService ?? NetworkService(),
       _discoveryService = discoveryService ?? DiscoveryService(),
       _classKeyStore = classKeyStore ?? const ClassKeyStore(role: 'master'),
       _pinStore = pinStore ?? const PinStore(role: 'master'),
       _keyAuthService = keyAuthService ?? const KeyAuthService(role: 'master'),
       _settingsStore = settingsStore ?? const MasterSettingsStore(),
       _teacherId = const Uuid().v4(),
       super(const TeacherState()) {
    _fileTransferService = FileTransferService(
      onComplete: _onFileTransferComplete,
      onError: (error) {
        if (!isClosed) {
          emit(state.copyWith(statusMessage: 'File transfer error: $error'));
        }
      },
    );
    _webRTCService = TeacherWebRTCService(
      teacherId: _teacherId,
      onSignalingMessage: (message) {
        final targetId = message.targetId;
        if (targetId == null) return;
        _sendToDevice(targetId, message);
      },
    );
    unawaited(_loadSettings());
    _loadClassKey();
  }

  final NetworkService _networkService;
  final DiscoveryService _discoveryService;
  final ClassKeyStore _classKeyStore;
  final PinStore _pinStore;
  final KeyAuthService _keyAuthService;
  final MasterSettingsStore _settingsStore;
  late final FileTransferService _fileTransferService;
  final String _teacherId;
  late final TeacherWebRTCService _webRTCService;
  final Map<String, String> _deviceConnections = {};
  StreamSubscription<NetworkMessage>? _messageSubscription;
  StreamSubscription<String>? _disconnectSubscription;
  Timer? _heartbeatTimer;
  Timer? _deviceTimeoutTimer;

  Future<void> startServer() async {
    if (state.isServerRunning) return;
    emit(state.copyWith(statusMessage: 'Запуск сервера...'));

    try {
      final classKey = await _ensureClassKey();
      final sessionPin = await _pinStore.loadMasterPinOrCreate();
      await _networkService.startServer(state.serverPort);
      await _discoveryService.startTeacherResponder(
        teacherId: _teacherId,
        teacherName: Platform.localHostname,
        serverPort: state.serverPort,
      );
      _messageSubscription = _networkService.messageStream.listen(_onMessage);
      _disconnectSubscription = _networkService.disconnectStream.listen(
        _onClientDisconnected,
      );
      _startHeartbeat();
      _startDeviceTimeoutWatch();
      emit(
        state.copyWith(
          isServerRunning: true,
          sessionPin: sessionPin,
          classKey: classKey,
          statusMessage: 'Сервер запущен. PIN занятия: $sessionPin',
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(statusMessage: 'Не удалось запустить сервер: $error'),
      );
    }
  }

  Future<void> _loadSettings() async {
    final settings = await _settingsStore.load();
    if (isClosed) return;
    emit(
      state.copyWith(
        serverPort: settings.serverPort,
        streamQuality: settings.streamQualityLabel,
        streamMaxWidth: settings.streamMaxWidth,
        streamJpegQuality: settings.streamJpegQuality,
        streamIntervalMs: settings.streamIntervalMs,
        screenshotsDirectory: settings.screenshotsDirectory,
        autoStartServer: settings.autoStartServer,
        isSettingsLoaded: true,
      ),
    );

    if (settings.autoStartServer) {
      unawaited(startServer());
    }
  }

  Future<void> updateSettings(MasterSettings settings) async {
    final sanitized = MasterSettings(
      serverPort: settings.serverPort.clamp(1024, 65535),
      streamQualityLabel: settings.streamQualityLabel.trim().isEmpty
          ? 'Custom'
          : settings.streamQualityLabel.trim(),
      streamMaxWidth: settings.streamMaxWidth.clamp(320, 1920),
      streamJpegQuality: settings.streamJpegQuality.clamp(10, 95),
      streamIntervalMs: settings.streamIntervalMs.clamp(200, 5000),
      screenshotsDirectory: settings.screenshotsDirectory.trim(),
      autoStartServer: settings.autoStartServer,
    );

    await _settingsStore.save(sanitized);
    if (isClosed) return;
    emit(
      state.copyWith(
        serverPort: sanitized.serverPort,
        streamQuality: sanitized.streamQualityLabel,
        streamMaxWidth: sanitized.streamMaxWidth,
        streamJpegQuality: sanitized.streamJpegQuality,
        streamIntervalMs: sanitized.streamIntervalMs,
        screenshotsDirectory: sanitized.screenshotsDirectory,
        autoStartServer: sanitized.autoStartServer,
        statusMessage: state.isServerRunning
            ? 'Настройки сохранены. Новый порт применится после перезапуска сервера.'
            : 'Настройки сохранены',
      ),
    );

    _networkService.broadcast(
      _createMessage(
        MessageType.streamSettings,
        payload: {
          'label': sanitized.streamQualityLabel,
          'maxWidth': sanitized.streamMaxWidth,
          'jpegQuality': sanitized.streamJpegQuality,
          'intervalMs': sanitized.streamIntervalMs,
        },
      ),
    );
  }

  Future<void> updateClassKey(String value) async {
    final classKey = value.trim();
    if (classKey.isEmpty) {
      emit(state.copyWith(statusMessage: 'Ключ класса не может быть пустым'));
      return;
    }

    try {
      await _classKeyStore.save(classKey);
      emit(
        state.copyWith(
          classKey: classKey,
          statusMessage: 'Ключ класса обновлен',
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          statusMessage: 'Не удалось сохранить ключ класса: $error',
        ),
      );
    }
  }

  Future<void> regenerateClassKey() async {
    await updateClassKey(_classKeyStore.generateClassKey());
  }

  void stopServer() {
    _messageSubscription?.cancel();
    _disconnectSubscription?.cancel();
    _heartbeatTimer?.cancel();
    _deviceTimeoutTimer?.cancel();
    _messageSubscription = null;
    _disconnectSubscription = null;
    _heartbeatTimer = null;
    _deviceTimeoutTimer = null;
    _deviceConnections.clear();
    unawaited(_webRTCService.dispose());
    _networkService.stopServer();
    _discoveryService.stop();
    emit(
      state.copyWith(
        isServerRunning: false,
        devices: [],
        selectedDeviceId: '',
        isDemonstrationActive: false,
        screenFrames: {},
        sessionPin: '',
        screenshots: [],
        statusMessage: 'Сервер остановлен',
      ),
    );
  }

  void addDevice(Device device) {
    if (state.devices.any((d) => d.id == device.id)) return;
    emit(state.copyWith(devices: [...state.devices, device]));
    _assignNewDeviceToDefaultGroup(device);
  }

  void removeDevice(String deviceId) {
    emit(
      state.copyWith(
        devices: state.devices.where((d) => d.id != deviceId).toList(),
      ),
    );
  }

  void updateDevice(Device device) {
    emit(
      state.copyWith(
        devices: state.devices
            .map((d) => d.id == device.id ? device : d)
            .toList(),
      ),
    );
  }

  void selectDevice(String? deviceId) {
    emit(state.copyWith(selectedDeviceId: deviceId));
  }

  void setView(TeacherView view) {
    emit(state.copyWith(currentView: view));
  }

  void toggleLeftPanel() {
    emit(state.copyWith(isLeftPanelVisible: !state.isLeftPanelVisible));
  }

  void toggleRightPanel() {
    emit(state.copyWith(isRightPanelVisible: !state.isRightPanelVisible));
  }

  void selectGroup(String? groupId) {
    emit(state.copyWith(selectedGroupId: groupId));
  }

  void addGroup(String name) {
    final id = const Uuid().v4();
    final group = DeviceGroup(id: id, name: name);
    emit(state.copyWith(groups: [...state.groups, group]));
  }

  void removeGroup(String groupId) {
    final updatedGroups = state.groups.where((g) => g.id != groupId).toList();
    final updatedSelectedGroupId = state.selectedGroupId == groupId
        ? null
        : state.selectedGroupId;
    emit(
      state.copyWith(
        groups: updatedGroups,
        selectedGroupId: updatedSelectedGroupId,
      ),
    );
  }

  void renameGroup(String groupId, String newName) {
    emit(
      state.copyWith(
        groups: state.groups
            .map((g) => g.id == groupId ? g.copyWith(name: newName) : g)
            .toList(),
      ),
    );
  }

  void toggleGroupExpanded(String groupId) {
    emit(
      state.copyWith(
        groups: state.groups
            .map(
              (g) =>
                  g.id == groupId ? g.copyWith(isExpanded: !g.isExpanded) : g,
            )
            .toList(),
      ),
    );
  }

  void addDeviceToGroup(String deviceId, String groupId) {
    emit(
      state.copyWith(
        groups: state.groups.map((g) {
          if (g.id != groupId) return g;
          if (g.deviceIds.contains(deviceId)) return g;
          return g.copyWith(deviceIds: [...g.deviceIds, deviceId]);
        }).toList(),
      ),
    );
  }

  void removeDeviceFromGroup(String deviceId, String groupId) {
    emit(
      state.copyWith(
        groups: state.groups.map((g) {
          if (g.id != groupId) return g;
          return g.copyWith(
            deviceIds: g.deviceIds.where((id) => id != deviceId).toList(),
          );
        }).toList(),
      ),
    );
  }

  void takeScreenshot() {
    final selected = state.selectedDevice;
    if (selected == null) return;
    final frame = state.screenFrames[selected.id];
    if (frame == null) return;

    final entry = ScreenshotEntry(
      deviceId: selected.id,
      deviceName: selected.name,
      imageBytes: frame,
      timestamp: DateTime.now(),
    );

    final updated = [entry, ...state.screenshots].take(10).toList();
    emit(state.copyWith(screenshots: updated));
    unawaited(_saveScreenshotToDisk(entry));
    emit(
      state.copyWith(statusMessage: 'Снимок экрана сохранён: ${selected.name}'),
    );
  }

  void clearScreenshots() {
    emit(state.copyWith(screenshots: []));
  }

  Future<void> _saveScreenshotToDisk(ScreenshotEntry entry) async {
    final directoryPath = state.screenshotsDirectory.trim();
    if (directoryPath.isEmpty) return;

    try {
      final directory = Directory(directoryPath);
      await directory.create(recursive: true);
      final timestamp = entry.timestamp
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');
      final safeName = entry.deviceName.replaceAll(
        RegExp(r'[\\/:*?"<>|]'),
        '_',
      );
      final file = File(p.join(directory.path, '${safeName}_$timestamp.jpg'));
      await file.writeAsBytes(entry.imageBytes);
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            statusMessage: 'Не удалось сохранить скриншот на диск: $error',
          ),
        );
      }
    }
  }

  void _assignNewDeviceToDefaultGroup(Device device) {
    if (state.groups.isEmpty) return;
    final defaultGroup = state.groups.first;
    emit(
      state.copyWith(
        groups: state.groups.map((g) {
          if (g.id != defaultGroup.id) return g;
          return g.copyWith(deviceIds: [...g.deviceIds, device.id]);
        }).toList(),
      ),
    );
  }

  Future<RTCVideoRenderer> getRenderer(String deviceId) {
    return _webRTCService.getOrCreateRenderer(deviceId);
  }

  void startDemonstration() {
    emit(state.copyWith(isDemonstrationActive: true));
    _networkService.broadcast(_createMessage(MessageType.startDemonstration));
  }

  void stopDemonstration() {
    emit(state.copyWith(isDemonstrationActive: false));
    _networkService.broadcast(_createMessage(MessageType.stopDemonstration));
  }

  void lockDevice(String deviceId) {
    _sendToDevice(deviceId, _createMessage(MessageType.lockScreen));
    _updateDeviceField(deviceId, isLocked: true);
  }

  void unlockDevice(String deviceId) {
    _sendToDevice(deviceId, _createMessage(MessageType.unlockScreen));
    _updateDeviceField(deviceId, isLocked: false);
  }

  void lockAllDevices() {
    _networkService.broadcast(_createMessage(MessageType.lockScreen));
    emit(
      state.copyWith(
        devices: state.devices
            .map((device) => device.copyWith(isLocked: true))
            .toList(),
        statusMessage: 'Все подключенные компьютеры заблокированы',
      ),
    );
  }

  void unlockAllDevices() {
    _networkService.broadcast(_createMessage(MessageType.unlockScreen));
    emit(
      state.copyWith(
        devices: state.devices
            .map((device) => device.copyWith(isLocked: false))
            .toList(),
        statusMessage: 'Все подключенные компьютеры разблокированы',
      ),
    );
  }

  void sendMessageToAll(String text) {
    _networkService.broadcast(
      _createMessage(MessageType.textMessage, payload: {'text': text}),
    );
    emit(state.copyWith(statusMessage: 'Сообщение отправлено всем ученикам'));
  }

  void sendMessageToDevice(String deviceId, String text) {
    _sendToDevice(
      deviceId,
      _createMessage(
        MessageType.textMessage,
        targetId: deviceId,
        payload: {'text': text},
      ),
    );
    emit(state.copyWith(statusMessage: 'Сообщение отправлено'));
  }

  void sendMouseEvent(
    String deviceId, {
    required String action,
    required double x,
    required double y,
    String button = 'left',
  }) {
    _sendToDevice(
      deviceId,
      _createMessage(
        MessageType.mouseEvent,
        targetId: deviceId,
        payload: {
          'action': action,
          'x': x.clamp(0, 1),
          'y': y.clamp(0, 1),
          'button': button,
        },
      ),
    );
  }

  void sendKeyboardText(String deviceId, String text) {
    if (text.isEmpty) return;
    _sendToDevice(
      deviceId,
      _createMessage(
        MessageType.keyboardEvent,
        targetId: deviceId,
        payload: {'action': 'text', 'text': text},
      ),
    );
  }

  void sendShortcut(String deviceId, String shortcut) {
    _sendToDevice(
      deviceId,
      _createMessage(
        MessageType.shortcut,
        targetId: deviceId,
        payload: {'shortcut': shortcut},
      ),
    );
    emit(
      state.copyWith(statusMessage: 'Горячая клавиша отправлена: $shortcut'),
    );
  }

  void runProgram(String programPath) {
    if (programPath.isEmpty) return;
    _networkService.broadcast(
      _createMessage(MessageType.runProgram, payload: {'path': programPath}),
    );
    emit(
      state.copyWith(statusMessage: 'Команда запуска отправлена: $programPath'),
    );
  }

  void sendFile(String filePath) {
    _fileTransferService.sendFile(filePath, (message) {
      _networkService.broadcast(message);
    });
  }

  void sendPowerControl(String action) {
    if (action.isEmpty) return;
    _networkService.broadcast(
      _createMessage(MessageType.powerControl, payload: {'action': action}),
    );
    emit(state.copyWith(statusMessage: 'Команда питания отправлена: $action'));
  }

  void _onFileTransferComplete(String fileName, String savedPath) {
    emit(
      state.copyWith(
        statusMessage: 'Файл "$fileName" сохранён на учениках:\n$savedPath',
      ),
    );
  }

  void setStreamQuality(StreamQualityPreset preset) {
    _networkService.broadcast(
      _createMessage(MessageType.streamSettings, payload: preset.toPayload()),
    );
    emit(
      state.copyWith(
        streamQuality: preset.label,
        streamMaxWidth: preset.maxWidth,
        streamJpegQuality: preset.jpegQuality,
        streamIntervalMs: preset.intervalMs,
        statusMessage:
            'Качество трансляции: ${preset.label} (${preset.maxWidth}px, JPEG ${preset.jpegQuality})',
      ),
    );
    unawaited(
      _settingsStore.save(
        MasterSettings(
          serverPort: state.serverPort,
          streamQualityLabel: preset.label,
          streamMaxWidth: preset.maxWidth,
          streamJpegQuality: preset.jpegQuality,
          streamIntervalMs: preset.intervalMs,
          screenshotsDirectory: state.screenshotsDirectory,
          autoStartServer: state.autoStartServer,
        ),
      ),
    );
  }

  void _handleFileTransfer(RemoteMessage message) {
    // Teacher-side: show status when receiving file transfer data back
    final fileName = message.payload['fileName'] as String? ?? '';
    final chunkIndex = message.payload['chunkIndex'] as int?;
    final totalChunks = message.payload['totalChunks'] as int?;
    if (chunkIndex != null && totalChunks != null) {
      emit(
        state.copyWith(
          statusMessage: 'Передача "$fileName": ${chunkIndex + 1}/$totalChunks',
        ),
      );
    }
  }

  void restrictApps(String deviceId, List<String> apps) {
    _sendToDevice(
      deviceId,
      _createMessage(
        MessageType.restrictApps,
        targetId: deviceId,
        payload: {'apps': apps},
      ),
    );
  }

  void _onMessage(NetworkMessage event) {
    final message = event.message;
    switch (message.type) {
      case MessageType.handshake:
        unawaited(_handleHandshake(event));
      case MessageType.heartbeat:
        _updateLastSeen(message.senderId);
      case MessageType.screenFrame:
        _handleScreenFrame(message);
      case MessageType.webrtcSignaling:
        unawaited(
          _webRTCService.handleSignalingMessage(
            message.senderId,
            message.payload,
          ),
        );
        _updateLastSeen(message.senderId);
      case MessageType.requestHelp:
        final index = state.devices.indexWhere(
          (item) => item.id == message.senderId,
        );
        final device = index == -1 ? null : state.devices[index];
        emit(
          state.copyWith(
            statusMessage: '${device?.name ?? 'Ученик'} просит помощи',
          ),
        );
      case MessageType.fileTransfer:
      case MessageType.fileTransferData:
        _handleFileTransfer(message);
      default:
        break;
    }
  }

  void _handleScreenFrame(RemoteMessage message) {
    final frameBase64 = message.payload['bytes'] as String?;
    if (frameBase64 == null || frameBase64.isEmpty) return;

    late final Uint8List frame;
    try {
      frame = base64Decode(frameBase64);
    } catch (_) {
      return;
    }

    emit(
      state.copyWith(
        screenFrames: {...state.screenFrames, message.senderId: frame},
      ),
    );
    _updateLastSeen(message.senderId);
  }

  Future<void> _handleHandshake(NetworkMessage event) async {
    final message = event.message;
    final providedPin = (message.payload['pin'] as String?)?.trim();
    final providedClassKey = (message.payload['classKey'] as String?)?.trim();
    final challenge = (message.payload['authChallenge'] as String?)?.trim();
    final trustedKeyId = (message.payload['trustedKeyId'] as String?)?.trim();
    final isTrustedKeyAttempt =
        trustedKeyId != null && trustedKeyId.isNotEmpty && challenge != null;
    final hasValidPin =
        providedPin != null &&
        providedPin.isNotEmpty &&
        providedPin == state.sessionPin;
    if (!hasValidPin && !isTrustedKeyAttempt) {
      _networkService.sendTo(
        event.connectionId,
        _createMessage(
          MessageType.commandResult,
          targetId: message.senderId,
          payload: {
            'event': 'handshakeRejected',
            'reason': 'Неверный PIN занятия',
          },
        ),
      );
      emit(
        state.copyWith(statusMessage: 'Отклонено подключение: неверный PIN'),
      );
      return;
    }

    if (providedClassKey != state.classKey) {
      _networkService.sendTo(
        event.connectionId,
        _createMessage(
          MessageType.commandResult,
          targetId: message.senderId,
          payload: {
            'event': 'handshakeRejected',
            'reason': 'Неверный ключ класса',
          },
        ),
      );
      emit(
        state.copyWith(
          statusMessage: 'Отклонено подключение: неверный ключ класса',
        ),
      );
      return;
    }

    final signedChallenge = challenge == null
        ? null
        : await _keyAuthService.signChallenge(challenge);

    final deviceName =
        message.payload['name'] as String? ??
        'Ученик ${state.devices.length + 1}';
    final device = Device(
      id: message.senderId,
      name: deviceName,
      ipAddress: event.ipAddress,
      port: event.port,
      lastSeen: DateTime.now(),
    );

    _deviceConnections[device.id] = event.connectionId;
    if (state.devices.any((item) => item.id == device.id)) {
      updateDevice(device);
    } else {
      addDevice(device);
    }

    _networkService.sendTo(
      event.connectionId,
      _createMessage(
        MessageType.commandResult,
        targetId: device.id,
        payload: {
          'event': 'handshakeAccepted',
          'teacherId': _teacherId,
          'teacherName': Platform.localHostname,
          'sessionId': _teacherId,
          if (signedChallenge != null) 'auth': signedChallenge.toPayload(),
          'authMode': hasValidPin ? 'pinBootstrap' : 'trustedKey',
        },
      ),
    );
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      _networkService.broadcast(_createMessage(MessageType.heartbeat));
    });
  }

  void _startDeviceTimeoutWatch() {
    _deviceTimeoutTimer?.cancel();
    _deviceTimeoutTimer = Timer.periodic(_heartbeatInterval, (_) {
      final now = DateTime.now();
      final updated = state.devices.map((device) {
        final isOnline = now.difference(device.lastSeen) <= _deviceTimeout;
        return device.isOnline == isOnline
            ? device
            : device.copyWith(isOnline: isOnline);
      }).toList();
      emit(state.copyWith(devices: updated));
    });
  }

  Future<void> _loadClassKey() async {
    try {
      final classKey = await _classKeyStore.loadOrCreate();
      if (isClosed) return;
      emit(state.copyWith(classKey: classKey));
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          statusMessage: 'Не удалось загрузить ключ класса: $error',
        ),
      );
    }
  }

  Future<String> _ensureClassKey() async {
    if (state.classKey.trim().isNotEmpty) return state.classKey.trim();

    final classKey = await _classKeyStore.loadOrCreate();
    if (!isClosed) {
      emit(state.copyWith(classKey: classKey));
    }
    return classKey;
  }

  void _updateLastSeen(String deviceId) {
    final updated = state.devices.map((device) {
      if (device.id != deviceId) return device;
      return device.copyWith(lastSeen: DateTime.now(), isOnline: true);
    }).toList();
    emit(state.copyWith(devices: updated));
  }

  void _onClientDisconnected(String connectionId) {
    final disconnectedDeviceIds = _deviceConnections.entries
        .where((entry) => entry.value == connectionId)
        .map((entry) => entry.key)
        .toList();
    for (final deviceId in disconnectedDeviceIds) {
      _deviceConnections.remove(deviceId);
      unawaited(_webRTCService.removeDevice(deviceId));
    }
    final updated = state.devices.map((device) {
      if (!disconnectedDeviceIds.contains(device.id)) return device;
      return device.copyWith(isOnline: false);
    }).toList();
    emit(state.copyWith(devices: updated));
  }

  void _sendToDevice(String deviceId, RemoteMessage message) {
    final connectionId = _deviceConnections[deviceId];
    if (connectionId == null) {
      emit(state.copyWith(statusMessage: 'Устройство не подключено'));
      return;
    }
    _networkService.sendTo(connectionId, message);
  }

  RemoteMessage _createMessage(
    MessageType type, {
    String? targetId,
    Map<String, dynamic> payload = const {},
  }) {
    return RemoteMessage(
      id: const Uuid().v4(),
      type: type,
      senderId: _teacherId,
      targetId: targetId,
      payload: payload,
      timestamp: DateTime.now(),
    );
  }

  void _updateDeviceField(String deviceId, {required bool isLocked}) {
    final updated = state.devices.map((d) {
      if (d.id == deviceId) return d.copyWith(isLocked: isLocked);
      return d;
    }).toList();
    emit(state.copyWith(devices: updated));
  }

  @override
  Future<void> close() {
    stopServer();
    _networkService.dispose();
    _discoveryService.dispose();
    unawaited(_webRTCService.dispose());
    return super.close();
  }
}

class StreamQualityPreset {
  final String label;
  final int maxWidth;
  final int jpegQuality;
  final int intervalMs;

  const StreamQualityPreset({
    required this.label,
    required this.maxWidth,
    required this.jpegQuality,
    required this.intervalMs,
  });

  Map<String, dynamic> toPayload() {
    return {
      'label': label,
      'maxWidth': maxWidth,
      'jpegQuality': jpegQuality,
      'intervalMs': intervalMs,
    };
  }

  static const low = StreamQualityPreset(
    label: 'Low',
    maxWidth: 640,
    jpegQuality: 40,
    intervalMs: 800,
  );

  static const balanced = StreamQualityPreset(
    label: 'Balanced',
    maxWidth: 800,
    jpegQuality: 45,
    intervalMs: 500,
  );

  static const high = StreamQualityPreset(
    label: 'High',
    maxWidth: 960,
    jpegQuality: 55,
    intervalMs: 300,
  );
}
