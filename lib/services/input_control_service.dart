import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

class InputControlService {
  bool get isSupported => Platform.isWindows;
  bool _isLocalInputBlocked = false;

  bool get isLocalInputBlocked => _isLocalInputBlocked;

  bool blockLocalInput() {
    if (!isSupported) return false;
    if (_isLocalInputBlocked) return true;

    final result = BlockInput(TRUE);
    _isLocalInputBlocked = result != FALSE;
    return _isLocalInputBlocked;
  }

  void unblockLocalInput() {
    if (!isSupported || !_isLocalInputBlocked) return;
    BlockInput(FALSE);
    _isLocalInputBlocked = false;
  }

  void handleMouseEvent(Map<String, dynamic> payload) {
    if (!isSupported) return;

    final action = payload['action'] as String? ?? 'move';
    final x = _readUnitDouble(payload['x']);
    final y = _readUnitDouble(payload['y']);
    final button = payload['button'] as String? ?? 'left';

    final position = _toScreenPosition(x, y);
    SetCursorPos(position.$1, position.$2);

    switch (action) {
      case 'click':
        _click(button);
      case 'down':
        _sendMouseInput(_buttonDownFlag(button));
      case 'up':
        _sendMouseInput(_buttonUpFlag(button));
      case 'move':
        break;
    }
  }

  void handleKeyboardEvent(Map<String, dynamic> payload) {
    if (!isSupported) return;

    final action = payload['action'] as String? ?? 'text';
    if (action != 'text') return;

    final text = payload['text'] as String? ?? '';
    if (text.isEmpty) return;

    for (final codeUnit in text.codeUnits) {
      _sendUnicodeCodeUnit(codeUnit);
    }
  }

  void handleShortcut(String shortcut) {
    if (!isSupported) return;
    if (shortcut.isEmpty) return;

    switch (shortcut) {
      case 'ctrl_alt_del':
        _sendCtrlAltDel();
      case 'ctrl_c':
        _sendCtrlChar(0x43); // C
      case 'ctrl_v':
        _sendCtrlChar(0x56); // V
      case 'ctrl_z':
        _sendCtrlChar(0x5A); // Z
      case 'ctrl_a':
        _sendCtrlChar(0x41); // A
      case 'ctrl_s':
        _sendCtrlChar(0x53); // S
      case 'alt_tab':
        _sendAltTab();
      case 'print_screen':
        _sendKey(0x2C, 0x45); // PrintScreen scan code
      default:
        break;
    }
  }

  double _readUnitDouble(Object? value) {
    if (value is num) return value.toDouble().clamp(0.0, 1.0);
    return 0;
  }

  (int, int) _toScreenPosition(double x, double y) {
    final left = GetSystemMetrics(SM_XVIRTUALSCREEN);
    final top = GetSystemMetrics(SM_YVIRTUALSCREEN);
    final width = GetSystemMetrics(SM_CXVIRTUALSCREEN);
    final height = GetSystemMetrics(SM_CYVIRTUALSCREEN);
    final screenX = left + (x * (width - 1)).round().clamp(0, width - 1);
    final screenY = top + (y * (height - 1)).round().clamp(0, height - 1);
    return (screenX, screenY);
  }

  void _click(String button) {
    _sendMouseInput(_buttonDownFlag(button));
    _sendMouseInput(_buttonUpFlag(button));
  }

  int _buttonDownFlag(String button) {
    return switch (button) {
      'right' => MOUSEEVENTF_RIGHTDOWN,
      'middle' => MOUSEEVENTF_MIDDLEDOWN,
      _ => MOUSEEVENTF_LEFTDOWN,
    };
  }

  int _buttonUpFlag(String button) {
    return switch (button) {
      'right' => MOUSEEVENTF_RIGHTUP,
      'middle' => MOUSEEVENTF_MIDDLEUP,
      _ => MOUSEEVENTF_LEFTUP,
    };
  }

  void _sendMouseInput(int flags) {
    final input = calloc<INPUT>();
    try {
      input.ref
        ..type = INPUT_MOUSE
        ..mi.dwFlags = flags;
      SendInput(1, input, sizeOf<INPUT>());
    } finally {
      calloc.free(input);
    }
  }

  void _sendUnicodeCodeUnit(int codeUnit) {
    _sendKeyboardInput(codeUnit, KEYEVENTF_UNICODE);
    _sendKeyboardInput(codeUnit, KEYEVENTF_UNICODE | KEYEVENTF_KEYUP);
  }

  void _sendKeyboardInput(int scanCode, int flags) {
    final input = calloc<INPUT>();
    try {
      input.ref
        ..type = INPUT_KEYBOARD
        ..ki.wVk = 0
        ..ki.wScan = scanCode
        ..ki.dwFlags = flags;
      SendInput(1, input, sizeOf<INPUT>());
    } finally {
      calloc.free(input);
    }
  }

  void _sendKey(int vkCode, int scanCode) {
    _sendKeyboardInput2(vkCode, scanCode, 0);
    _sendKeyboardInput2(vkCode, scanCode, KEYEVENTF_KEYUP);
  }

  void _sendKeyboardInput2(int vkCode, int scanCode, int flags) {
    final input = calloc<INPUT>();
    try {
      input.ref
        ..type = INPUT_KEYBOARD
        ..ki.wVk = vkCode
        ..ki.wScan = scanCode
        ..ki.dwFlags = flags;
      SendInput(1, input, sizeOf<INPUT>());
    } finally {
      calloc.free(input);
    }
  }

  void _sendCtrlChar(int vkChar) {
    _sendKeyboardInput2(VK_CONTROL, 0, 0);
    _sendKeyboardInput2(vkChar, 0, 0);
    _sendKeyboardInput2(VK_CONTROL, 0, KEYEVENTF_KEYUP);
    _sendKeyboardInput2(vkChar, 0, KEYEVENTF_KEYUP);
  }

  void _sendAltTab() {
    _sendKeyboardInput2(VK_MENU, 0, 0);
    _sendKeyboardInput2(VK_TAB, 0, 0);
    _sendKeyboardInput2(VK_TAB, 0, KEYEVENTF_KEYUP);
    _sendKeyboardInput2(VK_MENU, 0, KEYEVENTF_KEYUP);
  }

  void _sendCtrlAltDel() {
    _sendKeyboardInput2(VK_CONTROL, 0, 0);
    _sendKeyboardInput2(VK_MENU, 0, 0);
    _sendKeyboardInput2(VK_DELETE, 0, 0);
    _sendKeyboardInput2(VK_DELETE, 0, KEYEVENTF_KEYUP);
    _sendKeyboardInput2(VK_MENU, 0, KEYEVENTF_KEYUP);
    _sendKeyboardInput2(VK_CONTROL, 0, KEYEVENTF_KEYUP);
  }
}
