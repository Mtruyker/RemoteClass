import 'dart:async';
import 'dart:io';

import 'package:system_tray/system_tray.dart';

enum TrayState {
  idle,
  connecting,
  connected,
  locked,
}

typedef TrayCallback = void Function();

class SystemTrayServiceCallbacks {
  const SystemTrayServiceCallbacks({
    required TrayCallback onOpenWindow,
    required TrayCallback onRequestHelp,
    required TrayCallback onDisconnect,
    required TrayCallback onExit,
  });

  final TrayCallback onOpenWindow;
  final TrayCallback onRequestHelp;
  final TrayCallback onDisconnect;
  final TrayCallback onExit;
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
    // Use a built-in Windows icon path - system tray requires an actual .ico file.
    // For production, place RemoteClass.ico in assets/icons/ and use that path.
    // We use an empty path which lets system_tray use a default icon.
    _iconPath = '';
    return _iconPath!;
  }

  Future<void> init() async {
    if (!Platform.isWindows) return;
    if (_isInitialized) return;

    final icon = await _iconPath;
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

    final menu = Menu();

    await menu.buildFrom([
      MenuItemLabel(
        label: 'Открыть интерфейс',
        onClicked: (item) => _onOpenWindow(),
      ),
      MenuSeparator(),
      MenuItemLabel(
        label: 'Запросить помощь',
        enabled: state == TrayState.connected || state == TrayState.locked,
        onClicked: (item) => _onRequestHelp(),
      ),
      MenuItemLabel(
        label: 'Отключиться',
        enabled: state == TrayState.connected ||
            state == TrayState.connecting ||
            state == TrayState.locked,
        onClicked: (item) => _onDisconnect(),
      ),
      MenuSeparator(),
      MenuItemLabel(
        label: 'Выход',
        onClicked: (item) => _onExit(),
      ),
    ]);

    await _tray.setContextMenu(menu);
  }

  void dispose() {
    if (!_isInitialized) return;
    _tray.destroy();
    _isInitialized = false;
  }
}