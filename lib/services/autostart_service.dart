import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

class AutostartService {
  static const _runKeyPath = r'Software\Microsoft\Windows\CurrentVersion\Run';
  static const _valueName = 'RemoteClassStudentService';

  bool get isSupported => Platform.isWindows;

  Future<bool> isEnabled() async {
    if (!isSupported) return false;

    final key = calloc<IntPtr>();
    final keyPath = _runKeyPath.toNativeUtf16();
    final valueName = _valueName.toNativeUtf16();
    final type = calloc<Uint32>();
    final size = calloc<Uint32>();

    try {
      final openResult = RegOpenKeyEx(
        HKEY_CURRENT_USER,
        keyPath,
        0,
        KEY_READ,
        key,
      );
      if (openResult != ERROR_SUCCESS) return false;

      final queryResult = RegQueryValueEx(
        key.value,
        valueName,
        nullptr,
        type,
        nullptr,
        size,
      );
      return queryResult == ERROR_SUCCESS && type.value == REG_SZ;
    } finally {
      if (key.value != 0) {
        RegCloseKey(key.value);
      }
      calloc.free(key);
      calloc.free(keyPath);
      calloc.free(valueName);
      calloc.free(type);
      calloc.free(size);
    }
  }

  Future<void> setEnabled(bool enabled) async {
    if (!isSupported) {
      throw UnsupportedError('Автозапуск поддерживается только на Windows.');
    }

    if (enabled) {
      _enable();
    } else {
      _disable();
    }
  }

  void _enable() {
    final key = calloc<IntPtr>();
    final keyPath = _runKeyPath.toNativeUtf16();
    final valueName = _valueName.toNativeUtf16();
    final command = _buildStartupCommand(hidden: true).toNativeUtf16();

    try {
      final openResult = RegOpenKeyEx(
        HKEY_CURRENT_USER,
        keyPath,
        0,
        KEY_SET_VALUE,
        key,
      );
      if (openResult != ERROR_SUCCESS) {
        throw StateError('Не удалось открыть ключ автозапуска: $openResult');
      }

      final byteLength =
          (_buildStartupCommand(hidden: true).length + 1) * sizeOf<Uint16>();
      final setResult = RegSetValueEx(
        key.value,
        valueName,
        0,
        REG_SZ,
        command.cast<Uint8>(),
        byteLength,
      );
      if (setResult != ERROR_SUCCESS) {
        throw StateError('Не удалось записать автозапуск: $setResult');
      }
    } finally {
      if (key.value != 0) {
        RegCloseKey(key.value);
      }
      calloc.free(key);
      calloc.free(keyPath);
      calloc.free(valueName);
      calloc.free(command);
    }
  }

  void _disable() {
    final key = calloc<IntPtr>();
    final keyPath = _runKeyPath.toNativeUtf16();
    final valueName = _valueName.toNativeUtf16();

    try {
      final openResult = RegOpenKeyEx(
        HKEY_CURRENT_USER,
        keyPath,
        0,
        KEY_SET_VALUE,
        key,
      );
      if (openResult != ERROR_SUCCESS) return;

      RegDeleteValue(key.value, valueName);
    } finally {
      if (key.value != 0) {
        RegCloseKey(key.value);
      }
      calloc.free(key);
      calloc.free(keyPath);
      calloc.free(valueName);
    }
  }

  String _buildStartupCommand({bool hidden = true}) {
    final exe = Platform.resolvedExecutable;
    if (hidden) {
      return '"$exe" --hidden';
    }
    return '"$exe"';
  }
}
