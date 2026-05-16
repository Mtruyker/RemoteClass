import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants/app_constants.dart';

class PinStore {
  final String role;

  const PinStore({required this.role});

  Future<String> loadMasterPinOrCreate() async {
    final file = await _masterPinFile();
    if (await file.exists()) {
      final pin = (await file.readAsString()).trim();
      if (pin.isNotEmpty) return pin;
    }

    final pin = _generatePin();
    await file.parent.create(recursive: true);
    await file.writeAsString(pin);
    return pin;
  }

  Future<String?> loadTeacherPin({
    required String teacherId,
    required String ip,
  }) async {
    final pins = await _loadTrustedPins();
    return pins[_teacherIdKey(teacherId)] ?? pins[_teacherIpKey(ip)];
  }

  Future<void> saveTeacherPin({
    required String teacherId,
    required String ip,
    required String pin,
  }) async {
    final normalizedPin = pin.trim();
    if (normalizedPin.isEmpty) return;

    final pins = await _loadTrustedPins();
    pins[_teacherIdKey(teacherId)] = normalizedPin;
    pins[_teacherIpKey(ip)] = normalizedPin;

    final file = await _trustedPinsFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(pins));
  }

  Future<void> removeTeacherPin({
    required String teacherId,
    required String ip,
  }) async {
    final pins = await _loadTrustedPins();
    pins.remove(_teacherIdKey(teacherId));
    pins.remove(_teacherIpKey(ip));

    final file = await _trustedPinsFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(pins));
  }

  Future<Map<String, String>> _loadTrustedPins() async {
    final file = await _trustedPinsFile();
    if (!await file.exists()) return {};

    try {
      final json = jsonDecode(await file.readAsString());
      if (json is! Map<String, dynamic>) return {};
      return json.map(
        (key, value) => MapEntry(key, value is String ? value : '$value'),
      );
    } catch (_) {
      return {};
    }
  }

  String _generatePin() {
    final value = Random.secure().nextInt(900000) + 100000;
    return value.toString();
  }

  String _teacherIdKey(String teacherId) => 'id:$teacherId';

  String _teacherIpKey(String ip) => 'ip:$ip';

  Future<File> _masterPinFile() async {
    final directory = await _storageDirectory();
    return File(p.join(directory.path, '${role}_pin.txt'));
  }

  Future<File> _trustedPinsFile() async {
    final directory = await _storageDirectory();
    return File(p.join(directory.path, '${role}_trusted_pins.json'));
  }

  Future<Directory> _storageDirectory() async {
    try {
      final supportDirectory = await getApplicationSupportDirectory();
      return Directory(p.join(supportDirectory.path, 'pins'));
    } catch (_) {
      return Directory(
        p.join(Directory.systemTemp.path, AppConstants.appName, 'pins'),
      );
    }
  }
}
