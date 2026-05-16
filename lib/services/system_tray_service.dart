import 'dart:async';
import 'dart:io';

import 'package:system_tray/system_tray.dart';

enum TrayState { idle, connecting, connected, locked }

typedef TrayCallback = void Function();

class SystemTrayServiceCallbacks {
  final TrayCallback onOpenWindow;
  final TrayCallback onRequestHelp;
  final TrayCallback onDisconnect;
  final TrayCallback onExit;

  const SystemTrayServiceCallbacks({
    required this.onOpenWindow,
    required this.onRequestHelp,
    required this.onDisconnect,
    required this.onExit,
  });
}

class SystemTrayService {
  SystemTrayService(SystemTrayServiceCallbacks callbacks)
    : _onOpenWindow = callbacks.onOpenWindow,
      _onRequestHelp = callbacks.onRequestHelp,
      _onDisconnect = callbacks.onDisconnect,
      _onExit = callbacks.onExit {
    _tray = SystemTray();
  }

  final TrayCallback _onOpenWindow;
  final TrayCallback _onRequestHelp;
  final TrayCallback _onDisconnect;
  final TrayCallback _onExit;

  late final SystemTray _tray;
  bool _isInitialized = false;

  static String? _iconPath;

  static Future<String> get iconPath async {
    if (_iconPath != null) return _iconPath!;
    if (!Platform.isWindows) {
      _iconPath = '';
      return _iconPath!;
    }
    _iconPath = '';
    return _iconPath!;
  }

  Future<void> init() async {
    if (!Platform.isWindows) return;
    if (_isInitialized) return;

    final icon = await iconPath;
    await _tray.initSystemTray(
      title: 'RemoteClass Student',
      iconPath: icon,
      toolTip: 'RemoteClass Student Service',
    );

    _tray.registerSystemTrayEventHandler((eventName) {
      if (eventName == 'leftMouseDown') {
        _onOpenWindow();
      } else if (eventName == 'rightMouseDown') {
        _tray.popUpContextMenu();
      }
    });

    await _updateMenu(TrayState.idle);
    _isInitialized = true;
  }

  void updateState(TrayState state) {
    if (!_isInitialized) return;
    _updateMenu(state);
  }

  Future<void> _updateMenu(TrayState state) async {
    final tooltip = switch (state) {
      TrayState.idle => 'RemoteClass Student — ожидание',
      TrayState.connecting => 'RemoteClass Student — подключение...',
      TrayState.connected => 'RemoteClass Student — подключено',
      TrayState.locked => 'RemoteClass Student — экран заблокирован',
    };

    _tray.setToolTip(tooltip);

    await _tray.setContextMenu([
      MenuItem(label: 'Открыть интерфейс', onClicked: _onOpenWindow),
      MenuSeparator(),
      MenuItem(
        label: 'Запросить помощь',
        enabled: state == TrayState.connected || state == TrayState.locked,
        onClicked: _onRequestHelp,
      ),
      MenuItem(
        label: 'Отключиться',
        enabled:
            state == TrayState.connected ||
            state == TrayState.connecting ||
            state == TrayState.locked,
        onClicked: _onDisconnect,
      ),
      MenuSeparator(),
      MenuItem(label: 'Выход', onClicked: _onExit),
    ]);
  }

  void dispose() {
    if (!_isInitialized) return;
    _isInitialized = false;
  }
}
