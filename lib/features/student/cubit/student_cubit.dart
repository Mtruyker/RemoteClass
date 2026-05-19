import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/models/message.dart';
import '../../../core/models/session.dart';
import '../../../services/autostart_service.dart';
import '../../../services/class_key_store.dart';
import '../../../services/discovery_service.dart';
import '../../../services/file_transfer_service.dart';
import '../../../services/input_control_service.dart';
import '../../../services/key_auth_service.dart';
import '../../../services/network_service.dart';
import '../../../services/pin_store.dart';
import '../../../services/student_webrtc_service.dart';
import '../../../services/system_tray_service.dart';

part 'student_state.dart';

class StudentCubit extends Cubit<StudentState> {
  static const _heartbeatInterval = Duration(seconds: 5);
  static const _teacherTimeout = Duration(seconds: 15);
  static const _reconnectInterval = Duration(seconds: 5);
  static const _autoDiscoveryInterval = Duration(seconds: 10);

  StudentCubit({
    NetworkService? networkService,
    DiscoveryService? discoveryService,
    InputControlService? inputControlService,
    AutostartService? autostartService,
    ClassKeyStore? classKeyStore,
    PinStore? pinStore,
    KeyAuthService? keyAuthService,
    FileTransferService? fileTransferService,
    SystemTrayService Function(SystemTrayServiceCallbacks)?
    systemTrayServiceFactory,
    void Function()? onShowWindow,
    void Function()? onExitRequested,
  }) : _networkService = networkService ?? NetworkService(),
       _discoveryService = discoveryService ?? DiscoveryService(),
       _inputControlService = inputControlService ?? InputControlService(),
       _autostartService = autostartService ?? AutostartService(),
       _classKeyStore = classKeyStore ?? const ClassKeyStore(role: 'student'),
       _pinStore = pinStore ?? const PinStore(role: 'student'),
       _keyAuthService =
           keyAuthService ?? const KeyAuthService(role: 'student'),
       _fileTransferService =
           fileTransferService ??
           FileTransferService(
             onProgress: null,
             onComplete: null,
             onError: null,
           ),
       _studentId = const Uuid().v4(),
       _onShowWindow = onShowWindow,
       _onExitRequested = onExitRequested,
       _systemTrayServiceFactory = systemTrayServiceFactory,
       super(const StudentState()) {
    refreshAutostartStatus();
    _loadClassKey();
    _startAutoDiscovery();
    _initSystemTray();
  }

  final NetworkService _networkService;
  final DiscoveryService _discoveryService;
  final InputControlService _inputControlService;
  final AutostartService _autostartService;
  final ClassKeyStore _classKeyStore;
  final PinStore _pinStore;
  final KeyAuthService _keyAuthService;
  final FileTransferService _fileTransferService;
  final String _studentId;
  SystemTrayService? _systemTrayService;
  final SystemTrayService Function(SystemTrayServiceCallbacks)?
  _systemTrayServiceFactory;
  final void Function()? _onShowWindow;
  final void Function()? _onExitRequested;
  StreamSubscription<NetworkMessage>? _messageSubscription;
  StreamSubscription<String>? _disconnectSubscription;
  StudentWebRTCService? _webRTCService;
  Timer? _heartbeatTimer;
  Timer? _teacherTimeoutTimer;
  Timer? _reconnectTimer;
  Timer? _autoDiscoveryTimer;
  Timer? _appRestrictionTimer;
  DateTime? _lastTeacherSeen;
  DateTime? _lastLocalInputWarningAt;
  _TeacherConnection? _lastConnection;
  List<String> _restrictedApps = const [];
  bool _shouldReconnect = false;
  bool _disconnectExpected = false;
  bool _remoteInputEnabled = true;
  bool _isAutoDiscoveryRunning = false;

  bool get shouldMinimizeToTray => Platform.isWindows;

  Future<void> refreshAutostartStatus() async {
    final supported = _autostartService.isSupported;
    final enabled = supported ? await _autostartService.isEnabled() : false;
    if (isClosed) return;
    emit(
      state.copyWith(
        isAutostartSupported: supported,
        isAutostartEnabled: enabled,
      ),
    );
  }

  Future<void> setAutostartEnabled(bool enabled) async {
    try {
      await _autostartService.setEnabled(enabled);
      if (isClosed) return;
      emit(
        state.copyWith(
          isAutostartEnabled: enabled,
          statusMessage: enabled
              ? 'Автозапуск Student Service включен'
              : 'Автозапуск Student Service выключен',
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(statusMessage: 'Не удалось изменить автозапуск: $error'),
      );
    }
  }

  Future<void> updateClassKey(String value) async {
    final classKey = value.trim();
    try {
      await _classKeyStore.save(classKey);
      if (isClosed) return;
      emit(
        state.copyWith(
          classKey: classKey,
          statusMessage: classKey.isEmpty
              ? 'Ключ класса очищен'
              : 'Ключ класса сохранен',
        ),
      );
      unawaited(_runAutoDiscovery());
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          statusMessage: 'Не удалось сохранить ключ класса: $error',
        ),
      );
    }
  }

  Future<void> discoverTeachers() async {
    emit(state.copyWith(isScanning: true, statusMessage: 'Поиск занятий...'));

    try {
      final teachers = await _discoveryService.discoverTeachers();
      emit(
        state.copyWith(
          isScanning: false,
          discoveredTeachers: teachers,
          statusMessage: teachers.isEmpty
              ? 'Занятия не найдены. Проверьте, что сервер учителя запущен.'
              : 'Найдено занятий: ${teachers.length}',
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          isScanning: false,
          statusMessage: 'Не удалось выполнить поиск: $error',
        ),
      );
    }
  }

  Future<void> connectToTeacher(
    String teacherId,
    String ip,
    int port, {
    required String pin,
    required String classKey,
  }) async {
    final normalizedClassKey = classKey.trim();
    if (normalizedClassKey.isEmpty) {
      emit(state.copyWith(statusMessage: 'Введите ключ класса'));
      return;
    }

    if (normalizedClassKey != state.classKey) {
      await updateClassKey(normalizedClassKey);
    }

    final authChallenge = await _keyAuthService.createChallenge();
    final trustedKey = await _keyAuthService.loadTrustedTeacherKey(
      teacherId: teacherId,
      ip: ip,
    );
    _remoteInputEnabled = !await _isLocalAddress(ip);
    _lastConnection = _TeacherConnection(
      teacherId: teacherId,
      ip: ip,
      port: port,
      pin: pin,
      classKey: normalizedClassKey,
      authChallenge: authChallenge,
      trustedPublicKey: trustedKey?.publicKey,
    );
    _shouldReconnect = true;
    _disconnectExpected = false;
    _stopReconnectTimer();

    emit(
      state.copyWith(
        isScanning: false,
        isConnecting: true,
        isReconnecting: false,
        statusMessage: 'Подключение к занятию...',
      ),
    );

    try {
      _messageSubscription?.cancel();
      _disconnectSubscription?.cancel();
      await _networkService.connectToTeacher(ip, port);
      _messageSubscription = _networkService.messageStream.listen(
        _onTeacherMessage,
      );
      _disconnectSubscription = _networkService.disconnectStream.listen(
        _onTeacherDisconnected,
      );
      _networkService.sendToTeacher(
        _createMessage(
          MessageType.handshake,
          targetId: teacherId,
          payload: {
            'name': Platform.localHostname,
            'port': AppConstants.defaultServerPort,
            if (pin.trim().isNotEmpty) 'pin': pin.trim(),
            'classKey': normalizedClassKey,
            'authChallenge': authChallenge,
            if (trustedKey != null) 'trustedKeyId': trustedKey.keyId,
          },
        ),
      );
    } catch (error) {
      _scheduleReconnect('Нет связи с Master. Повторное подключение...');
    }
  }

  Future<bool> connectToDiscoveredTeacher(DiscoveryInfo teacher) async {
    final classKey = state.classKey.trim();
    if (classKey.isEmpty) {
      emit(state.copyWith(statusMessage: 'Введите ключ класса'));
      return false;
    }

    final trustedKey = await _keyAuthService.loadTrustedTeacherKey(
      teacherId: teacher.id,
      ip: teacher.ip,
    );
    final savedPin = trustedKey == null
        ? await _pinStore.loadTeacherPin(teacherId: teacher.id, ip: teacher.ip)
        : '';
    if (trustedKey == null && (savedPin == null || savedPin.isEmpty)) {
      emit(
        state.copyWith(statusMessage: 'Введите PIN для первого подключения'),
      );
      return false;
    }

    await connectToTeacher(
      teacher.id,
      teacher.ip,
      teacher.port,
      pin: savedPin ?? '',
      classKey: classKey,
    );
    return true;
  }

  void onConnected(Session session) {
    _lastTeacherSeen = DateTime.now();
    _stopReconnectTimer();
    emit(
      state.copyWith(
        isConnecting: false,
        isReconnecting: false,
        isConnected: true,
        currentSession: session,
        statusMessage: 'Подключено к занятию',
      ),
    );
    _startHeartbeat();
    _startTeacherTimeoutWatch();
    unawaited(_startWebRTCStreaming(session.teacherId));
    updateTrayState();
  }

  void onDisconnected() {
    _stopConnectionWatchers();
    _inputControlService.unblockLocalInput();
    emit(_disconnectedState());
    updateTrayState();
  }

  void onDemonstrationStarted() {
    emit(state.copyWith(isDemonstrationActive: true));
  }

  void onDemonstrationStopped() {
    emit(state.copyWith(isDemonstrationActive: false));
  }

  void onScreenLocked() {
    final inputBlocked = _inputControlService.blockLocalInput();
    emit(
      state.copyWith(
        isScreenLocked: true,
        statusMessage: inputBlocked
            ? 'Р­РєСЂР°РЅ Рё Р»РѕРєР°Р»СЊРЅС‹Р№ РІРІРѕРґ Р·Р°Р±Р»РѕРєРёСЂРѕРІР°РЅС‹'
            : 'Р­РєСЂР°РЅ Р·Р°Р±Р»РѕРєРёСЂРѕРІР°РЅ. Р—Р°РїСѓСЃС‚РёС‚Рµ Student РѕС‚ РёРјРµРЅРё Р°РґРјРёРЅРёСЃС‚СЂР°С‚РѕСЂР°, С‡С‚РѕР±С‹ Р±Р»РѕРєРёСЂРѕРІР°С‚СЊ РІРІРѕРґ.',
      ),
    );
    updateTrayState();
  }

  void onScreenUnlocked() {
    _inputControlService.unblockLocalInput();
    emit(state.copyWith(isScreenLocked: false));
    updateTrayState();
  }

  void requestHelp() {
    if (!state.isConnected) return;
    _networkService.sendToTeacher(_createMessage(MessageType.requestHelp));
    emit(state.copyWith(statusMessage: 'Запрос помощи отправлен'));
  }

  void disconnect() {
    _shouldReconnect = false;
    _disconnectExpected = true;
    _remoteInputEnabled = true;
    _lastConnection = null;
    _restrictedApps = const [];
    _appRestrictionTimer?.cancel();
    _appRestrictionTimer = null;
    _inputControlService.unblockLocalInput();
    _stopReconnectTimer();
    _stopConnectionWatchers();
    _messageSubscription?.cancel();
    _disconnectSubscription?.cancel();
    _messageSubscription = null;
    _disconnectSubscription = null;
    unawaited(_stopWebRTC());
    _networkService.disconnect();
    emit(_disconnectedState());
  }

  void updateTrayState() {
    if (!state.isConnected &&
        !state.isConnecting &&
        !state.isReconnecting &&
        !state.isScreenLocked) {
      _systemTrayService?.updateState(TrayState.idle);
    } else if (state.isScreenLocked) {
      _systemTrayService?.updateState(TrayState.locked);
    } else if (state.isConnecting || state.isReconnecting) {
      _systemTrayService?.updateState(TrayState.connecting);
    } else if (state.isConnected) {
      _systemTrayService?.updateState(TrayState.connected);
    }
  }

  void _initSystemTray() {
    final factory = _systemTrayServiceFactory;
    final callbacks = SystemTrayServiceCallbacks(
      onOpenWindow: () => _onShowWindow?.call(),
      onRequestHelp: () {
        if (state.isConnected) requestHelp();
      },
      onDisconnect: disconnect,
      onExit: () {
        _shouldReconnect = false;
        _onExitRequested?.call();
      },
    );
    _systemTrayService = factory != null
        ? factory(callbacks)
        : SystemTrayService(callbacks);
    _systemTrayService!.init();
    updateTrayState();
  }

  Future<void> _loadClassKey() async {
    try {
      final classKey = await _classKeyStore.load();
      if (isClosed) return;
      emit(state.copyWith(classKey: classKey));
      unawaited(_runAutoDiscovery());
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          statusMessage: 'Не удалось загрузить ключ класса: $error',
        ),
      );
    }
  }

  StudentState _disconnectedState() {
    return StudentState(
      discoveredTeachers: state.discoveredTeachers,
      classKey: state.classKey,
      isAutostartSupported: state.isAutostartSupported,
      isAutostartEnabled: state.isAutostartEnabled,
    );
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      if (!state.isConnected) return;
      _networkService.sendToTeacher(_createMessage(MessageType.heartbeat));
    });
  }

  void _startTeacherTimeoutWatch() {
    _teacherTimeoutTimer?.cancel();
    _teacherTimeoutTimer = Timer.periodic(_heartbeatInterval, (_) {
      final lastSeen = _lastTeacherSeen;
      if (!state.isConnected || lastSeen == null) return;
      if (DateTime.now().difference(lastSeen) <= _teacherTimeout) return;
      _scheduleReconnect('Нет связи с Master. Повторное подключение...');
    });
  }

  void _stopConnectionWatchers() {
    _heartbeatTimer?.cancel();
    _teacherTimeoutTimer?.cancel();
    _heartbeatTimer = null;
    _teacherTimeoutTimer = null;
    _lastTeacherSeen = null;
  }

  void _stopReconnectTimer() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  void _startAutoDiscovery() {
    _autoDiscoveryTimer?.cancel();
    _autoDiscoveryTimer = Timer.periodic(
      _autoDiscoveryInterval,
      (_) => unawaited(_runAutoDiscovery()),
    );
    unawaited(_runAutoDiscovery());
  }

  Future<void> _runAutoDiscovery() async {
    if (_isAutoDiscoveryRunning ||
        isClosed ||
        state.isConnected ||
        state.isConnecting ||
        state.isReconnecting ||
        state.isScanning ||
        state.classKey.trim().isEmpty) {
      return;
    }

    _isAutoDiscoveryRunning = true;
    try {
      final teachers = await _discoveryService.discoverTeachers();
      if (isClosed) return;

      if (teachers.isNotEmpty) {
        emit(state.copyWith(discoveredTeachers: teachers));
      }

      for (final teacher in teachers) {
        if (state.isConnected || state.isConnecting || state.isReconnecting) {
          break;
        }

        final trustedKey = await _keyAuthService.loadTrustedTeacherKey(
          teacherId: teacher.id,
          ip: teacher.ip,
        );
        final savedPin = trustedKey == null
            ? await _pinStore.loadTeacherPin(
                teacherId: teacher.id,
                ip: teacher.ip,
              )
            : '';
        if (trustedKey == null && (savedPin == null || savedPin.isEmpty)) {
          continue;
        }

        emit(
          state.copyWith(statusMessage: 'Автоподключение к ${teacher.name}...'),
        );
        await connectToTeacher(
          teacher.id,
          teacher.ip,
          teacher.port,
          pin: savedPin ?? '',
          classKey: state.classKey,
        );
        break;
      }
    } catch (_) {
      // Background discovery is best-effort; manual discovery reports errors.
    } finally {
      _isAutoDiscoveryRunning = false;
    }
  }

  void _markTeacherSeen() {
    _lastTeacherSeen = DateTime.now();
  }

  void _onTeacherDisconnected(String connectionId) {
    if (connectionId != 'teacher' || _disconnectExpected) return;
    _scheduleReconnect('Нет связи с Master. Повторное подключение...');
  }

  void _scheduleReconnect(String statusMessage) {
    _stopConnectionWatchers();
    unawaited(_stopWebRTC());
    _networkService.disconnect();

    if (!_shouldReconnect || _lastConnection == null) {
      emit(
        state.copyWith(
          isConnecting: false,
          isConnected: false,
          isReconnecting: false,
          statusMessage: statusMessage,
        ),
      );
      updateTrayState();
      return;
    }

    emit(
      state.copyWith(
        isConnecting: false,
        isConnected: false,
        isReconnecting: true,
        statusMessage: statusMessage,
      ),
    );
    updateTrayState();

    if (_reconnectTimer != null) return;
    _reconnectTimer = Timer.periodic(_reconnectInterval, (_) {
      _attemptReconnect();
    });
    _attemptReconnect();
  }

  Future<void> _attemptReconnect() async {
    final connection = _lastConnection;
    if (!_shouldReconnect ||
        connection == null ||
        state.isConnected ||
        state.isConnecting) {
      return;
    }

    try {
      final authChallenge = await _keyAuthService.createChallenge();
      final trustedKey = await _keyAuthService.loadTrustedTeacherKey(
        teacherId: connection.teacherId,
        ip: connection.ip,
      );
      final nextConnection = connection.copyWith(
        authChallenge: authChallenge,
        trustedPublicKey: trustedKey?.publicKey,
      );
      _lastConnection = nextConnection;
      _messageSubscription?.cancel();
      _disconnectSubscription?.cancel();
      _disconnectExpected = false;
      await _networkService.connectToTeacher(
        nextConnection.ip,
        nextConnection.port,
      );
      _messageSubscription = _networkService.messageStream.listen(
        _onTeacherMessage,
      );
      _disconnectSubscription = _networkService.disconnectStream.listen(
        _onTeacherDisconnected,
      );
      _networkService.sendToTeacher(
        _createMessage(
          MessageType.handshake,
          targetId: connection.teacherId,
          payload: {
            'name': Platform.localHostname,
            'port': AppConstants.defaultServerPort,
            if (nextConnection.pin.trim().isNotEmpty)
              'pin': nextConnection.pin.trim(),
            'classKey': nextConnection.classKey,
            'authChallenge': authChallenge,
            if (trustedKey != null) 'trustedKeyId': trustedKey.keyId,
          },
        ),
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            isConnecting: true,
            isReconnecting: true,
            statusMessage: 'Связь найдена. Восстанавливаю подключение...',
          ),
        );
      }
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isConnecting: false,
            isReconnecting: true,
            statusMessage: 'Нет связи с Master. Повторное подключение...',
          ),
        );
      }
    }
  }

  Future<void> _startWebRTCStreaming(String teacherId) async {
    await _stopWebRTC();
    if (!state.isConnected) return;

    final service = StudentWebRTCService(
      studentId: _studentId,
      teacherId: teacherId,
      onSignalingMessage: _networkService.sendToTeacher,
      onStatus: (message) {
        if (!isClosed) emit(state.copyWith(statusMessage: message));
      },
    );
    _webRTCService = service;
    await service.startScreenSharing();
  }

  Future<void> _stopWebRTC() async {
    final service = _webRTCService;
    _webRTCService = null;
    await service?.dispose();
  }

  void _onTeacherMessage(NetworkMessage event) {
    _markTeacherSeen();
    final message = event.message;
    switch (message.type) {
      case MessageType.commandResult:
        if (message.payload['event'] == 'handshakeAccepted') {
          unawaited(_handleHandshakeAccepted(message));
        } else if (message.payload['event'] == 'handshakeRejected') {
          final reason =
              message.payload['reason'] as String? ?? 'Подключение отклонено';
          final connection = _lastConnection;
          if (connection != null && reason.toLowerCase().contains('pin')) {
            unawaited(
              _pinStore.removeTeacherPin(
                teacherId: connection.teacherId,
                ip: connection.ip,
              ),
            );
          }
          _shouldReconnect = false;
          _disconnectExpected = true;
          _stopReconnectTimer();
          _stopConnectionWatchers();
          _messageSubscription?.cancel();
          _disconnectSubscription?.cancel();
          _messageSubscription = null;
          _disconnectSubscription = null;
          _networkService.disconnect();
          emit(
            state.copyWith(
              isConnecting: false,
              isConnected: false,
              isReconnecting: false,
              statusMessage: reason,
            ),
          );
        }
      case MessageType.heartbeat:
        break;
      case MessageType.startDemonstration:
        onDemonstrationStarted();
      case MessageType.stopDemonstration:
        onDemonstrationStopped();
      case MessageType.lockScreen:
        onScreenLocked();
      case MessageType.unlockScreen:
        onScreenUnlocked();
      case MessageType.textMessage:
        emit(
          state.copyWith(
            lastMessage: message.payload['text'] as String? ?? '',
            lastMessageSequence: state.lastMessageSequence + 1,
          ),
        );
      case MessageType.mouseEvent:
        _handleMouseEvent(message);
      case MessageType.keyboardEvent:
        _handleKeyboardEvent(message);
      case MessageType.shortcut:
        _handleShortcut(message);
      case MessageType.runProgram:
        unawaited(_handleRunProgram(message));
      case MessageType.fileTransfer:
        _handleFileTransferStart(message);
      case MessageType.fileTransferData:
        _handleFileTransferData(message);
      case MessageType.restrictApps:
        _handleRestrictApps(message);
      case MessageType.powerControl:
        unawaited(_handlePowerControl(message));
      case MessageType.streamSettings:
        _handleStreamSettings(message);
      case MessageType.webrtcSignaling:
        unawaited(_webRTCService?.handleSignalingMessage(message.payload));
      default:
        break;
    }
  }

  Future<void> _handleHandshakeAccepted(RemoteMessage message) async {
    final connection = _lastConnection;
    if (connection == null) return;

    final auth = message.payload['auth'];
    if (auth is! Map<String, dynamic>) {
      _rejectAcceptedHandshake('Master не подтвердил ключ доступа');
      return;
    }

    final publicKey = auth['publicKey'] as String?;
    final signature = auth['signature'] as String?;
    final challenge = auth['challenge'] as String?;
    if (publicKey == null ||
        signature == null ||
        challenge != connection.authChallenge) {
      _rejectAcceptedHandshake('Некорректный ответ ключевой проверки Master');
      return;
    }

    final trustedPublicKey = connection.trustedPublicKey;
    if (trustedPublicKey != null && trustedPublicKey != publicKey) {
      await _keyAuthService.removeTrustedTeacherKey(
        teacherId: connection.teacherId,
        ip: connection.ip,
      );
      _rejectAcceptedHandshake(
        'Ключ Master изменился. Требуется ручная проверка.',
      );
      return;
    }

    final verified = await _keyAuthService.verifyChallenge(
      publicKey: publicKey,
      challenge: challenge!,
      signature: signature,
    );
    if (!verified) {
      _rejectAcceptedHandshake('Подпись Master не прошла проверку');
      return;
    }

    await _keyAuthService.saveTrustedTeacherKey(
      teacherId: connection.teacherId,
      ip: connection.ip,
      publicKey: publicKey,
    );

    if (connection.pin.trim().isNotEmpty) {
      unawaited(
        _pinStore.saveTeacherPin(
          teacherId: connection.teacherId,
          ip: connection.ip,
          pin: connection.pin,
        ),
      );
    }

    if (isClosed) return;
    onConnected(
      Session(
        sessionId: message.payload['sessionId'] as String? ?? message.senderId,
        teacherId: message.payload['teacherId'] as String? ?? message.senderId,
        teacherName: message.payload['teacherName'] as String?,
        startedAt: DateTime.now(),
      ),
    );
  }

  void _rejectAcceptedHandshake(String reason) {
    _shouldReconnect = false;
    _disconnectExpected = true;
    _stopReconnectTimer();
    _stopConnectionWatchers();
    _messageSubscription?.cancel();
    _disconnectSubscription?.cancel();
    _messageSubscription = null;
    _disconnectSubscription = null;
    _networkService.disconnect();
    emit(
      state.copyWith(
        isConnecting: false,
        isConnected: false,
        isReconnecting: false,
        statusMessage: reason,
      ),
    );
  }

  void _handleStreamSettings(RemoteMessage message) {
    final label = message.payload['label'] as String? ?? state.streamQuality;
    final maxWidth = _readInt(
      message.payload['maxWidth'],
      fallback: state.streamMaxWidth,
      min: 320,
      max: 1920,
    );
    final jpegQuality = _readInt(
      message.payload['jpegQuality'],
      fallback: state.streamJpegQuality,
      min: 10,
      max: 95,
    );
    final intervalMs = _readInt(
      message.payload['intervalMs'],
      fallback: state.streamIntervalMs,
      min: 200,
      max: 5000,
    );

    emit(
      state.copyWith(
        streamQuality: label,
        streamMaxWidth: maxWidth,
        streamJpegQuality: jpegQuality,
        streamIntervalMs: intervalMs,
        statusMessage: 'Качество трансляции: $label',
      ),
    );

    if (state.isConnected) {
      _networkService.sendToTeacher(_createMessage(MessageType.heartbeat));
    }
  }

  int _readInt(
    Object? value, {
    required int fallback,
    required int min,
    required int max,
  }) {
    final parsed = value is num ? value.round() : fallback;
    return parsed.clamp(min, max);
  }

  void _handleMouseEvent(RemoteMessage message) {
    if (!_remoteInputEnabled) {
      _emitLocalInputIgnored('мыши');
      return;
    }

    _inputControlService.handleMouseEvent(message.payload);
    final action = message.payload['action'] as String? ?? 'unknown';
    final x = message.payload['x'];
    final y = message.payload['y'];
    emit(
      state.copyWith(
        lastRemoteInput: 'Mouse $action at $x, $y',
        statusMessage: 'Получено событие мыши: $action',
      ),
    );
  }

  void _handleKeyboardEvent(RemoteMessage message) {
    if (!_remoteInputEnabled) {
      _emitLocalInputIgnored('клавиатуры');
      return;
    }

    _inputControlService.handleKeyboardEvent(message.payload);
    final action = message.payload['action'] as String? ?? 'unknown';
    final text = message.payload['text'] as String? ?? '';
    emit(
      state.copyWith(
        lastRemoteInput: action == 'text'
            ? 'Keyboard text: $text'
            : 'Keyboard $action',
        statusMessage: 'Получено событие клавиатуры',
      ),
    );
  }

  void _handleShortcut(RemoteMessage message) {
    if (!_remoteInputEnabled) {
      _emitLocalInputIgnored('горячих клавиш');
      return;
    }

    final shortcut = message.payload['shortcut'] as String? ?? '';
    _inputControlService.handleShortcut(shortcut);
    emit(
      state.copyWith(
        lastRemoteInput: 'Shortcut: $shortcut',
        statusMessage: 'Получена горячая клавиша: $shortcut',
      ),
    );
  }

  Future<void> _handleRunProgram(RemoteMessage message) async {
    final path = (message.payload['path'] as String?)?.trim() ?? '';
    if (path.isEmpty) return;

    try {
      if (Platform.isWindows) {
        await Process.start('cmd', ['/c', 'start', '', path]);
      } else if (Platform.isMacOS) {
        await Process.start('open', [path]);
      } else {
        await Process.start('xdg-open', [path]);
      }

      if (isClosed) return;
      emit(state.copyWith(statusMessage: 'Команда запуска выполнена: $path'));
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(statusMessage: 'Не удалось запустить "$path": $error'),
      );
    }
  }

  void _handleFileTransferStart(RemoteMessage message) {
    _fileTransferService.handleFileTransferStart(message);
    final fileName = message.payload['fileName'] as String? ?? 'file';
    final totalBytes = message.payload['totalBytes'];
    emit(
      state.copyWith(
        statusMessage:
            'Получение файла "$fileName"'
            '${totalBytes is int ? ' ($totalBytes байт)' : ''}...',
      ),
    );
  }

  void _handleFileTransferData(RemoteMessage message) {
    _fileTransferService.handleFileTransferData(message);

    final fileName = message.payload['fileName'] as String? ?? 'file';
    final chunkIndex = message.payload['chunkIndex'] as int? ?? 0;
    final totalChunks = message.payload['totalChunks'] as int? ?? 1;
    final receivedChunks = chunkIndex + 1;

    if (receivedChunks >= totalChunks) {
      _fileTransferService.handleFileTransferComplete();
      emit(state.copyWith(statusMessage: 'Файл "$fileName" получен'));
      return;
    }

    emit(
      state.copyWith(
        statusMessage: 'Получение "$fileName": $receivedChunks/$totalChunks',
      ),
    );
  }

  void _handleRestrictApps(RemoteMessage message) {
    final apps = message.payload['apps'];
    final normalized = apps is List
        ? apps
              .whereType<String>()
              .map((app) => app.trim())
              .where((app) => app.isNotEmpty)
              .toSet()
              .toList()
        : <String>[];

    _restrictedApps = normalized;
    _appRestrictionTimer?.cancel();

    if (_restrictedApps.isEmpty) {
      emit(state.copyWith(statusMessage: 'Ограничения приложений сняты'));
      return;
    }

    unawaited(_enforceAppRestrictions());
    _appRestrictionTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_enforceAppRestrictions()),
    );
    emit(
      state.copyWith(
        statusMessage: 'Ограничены приложения: ${_restrictedApps.join(', ')}',
      ),
    );
  }

  Future<void> _enforceAppRestrictions() async {
    final apps = List<String>.from(_restrictedApps);
    if (apps.isEmpty) return;

    for (final app in apps) {
      try {
        if (Platform.isWindows) {
          final executable = app.toLowerCase().endsWith('.exe')
              ? app
              : '$app.exe';
          await Process.run('taskkill', ['/IM', executable, '/F']);
        } else {
          await Process.run('pkill', ['-f', app]);
        }
      } catch (_) {
        // The process may not be running; keep enforcing the rest.
      }
    }
  }

  Future<void> _handlePowerControl(RemoteMessage message) async {
    final action = (message.payload['action'] as String?)?.trim() ?? '';
    if (action.isEmpty) return;

    try {
      switch (action) {
        case 'shutdown':
          await _runPowerCommand(
            windows: ['shutdown', '/s', '/t', '0'],
            unix: ['systemctl', 'poweroff'],
          );
        case 'restart':
          await _runPowerCommand(
            windows: ['shutdown', '/r', '/t', '0'],
            unix: ['systemctl', 'reboot'],
          );
        case 'logoff':
          if (Platform.isWindows) {
            await Process.start('shutdown', ['/l']);
          } else {
            final user = Platform.environment['USER'];
            if (user != null && user.isNotEmpty) {
              await Process.start('loginctl', ['terminate-user', user]);
            }
          }
        case 'lock':
          if (Platform.isWindows) {
            await Process.start('rundll32.exe', ['user32.dll,LockWorkStation']);
          }
        default:
          return;
      }

      if (isClosed) return;
      emit(state.copyWith(statusMessage: 'Команда питания выполнена: $action'));
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          statusMessage:
              'Не удалось выполнить команду питания "$action": $error',
        ),
      );
    }
  }

  Future<void> _runPowerCommand({
    required List<String> windows,
    required List<String> unix,
  }) async {
    final command = Platform.isWindows ? windows : unix;
    await Process.start(command.first, command.skip(1).toList());
  }

  RemoteMessage _createMessage(
    MessageType type, {
    String? targetId,
    Map<String, dynamic> payload = const {},
  }) {
    return RemoteMessage(
      id: const Uuid().v4(),
      type: type,
      senderId: _studentId,
      targetId: targetId,
      payload: payload,
      timestamp: DateTime.now(),
    );
  }

  Future<bool> _isLocalAddress(String ip) async {
    final value = ip.trim().toLowerCase();
    if (value == 'localhost' || value == '127.0.0.1' || value == '::1') {
      return true;
    }

    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: true,
        type: InternetAddressType.any,
      );
      for (final interface in interfaces) {
        for (final address in interface.addresses) {
          if (address.address.toLowerCase() == value) {
            return true;
          }
        }
      }
    } catch (_) {
      return false;
    }

    return false;
  }

  void _emitLocalInputIgnored(String inputKind) {
    final now = DateTime.now();
    final lastWarning = _lastLocalInputWarningAt;
    if (lastWarning != null &&
        now.difference(lastWarning) < const Duration(seconds: 2)) {
      return;
    }
    _lastLocalInputWarningAt = now;

    emit(
      state.copyWith(
        lastRemoteInput: 'Локальный тест: ввод $inputKind не выполняется',
        statusMessage:
            'Удаленный ввод отключен: Master и Student запущены на этом же компьютере.',
      ),
    );
  }

  @override
  Future<void> close() {
    _inputControlService.unblockLocalInput();
    disconnect();
    _autoDiscoveryTimer?.cancel();
    _autoDiscoveryTimer = null;
    _appRestrictionTimer?.cancel();
    _appRestrictionTimer = null;
    _systemTrayService?.dispose();
    _systemTrayService = null;
    _networkService.dispose();
    _discoveryService.dispose();
    return super.close();
  }
}

class _TeacherConnection {
  final String teacherId;
  final String ip;
  final int port;
  final String pin;
  final String classKey;
  final String authChallenge;
  final String? trustedPublicKey;

  const _TeacherConnection({
    required this.teacherId,
    required this.ip,
    required this.port,
    required this.pin,
    required this.classKey,
    required this.authChallenge,
    this.trustedPublicKey,
  });

  _TeacherConnection copyWith({
    String? authChallenge,
    String? trustedPublicKey,
  }) {
    return _TeacherConnection(
      teacherId: teacherId,
      ip: ip,
      port: port,
      pin: pin,
      classKey: classKey,
      authChallenge: authChallenge ?? this.authChallenge,
      trustedPublicKey: trustedPublicKey ?? this.trustedPublicKey,
    );
  }
}
