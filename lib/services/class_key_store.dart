import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants/app_constants.dart';

class ClassKeyStore {
  final String role;

  const ClassKeyStore({required this.role});

  Future<String> load() async {
    final file = await _keyFile();
    if (!await file.exists()) return '';
    return (await file.readAsString()).trim();
  }

  Future<String> loadOrCreate() async {
    final existing = await load();
    if (existing.isNotEmpty) return existing;

    final generated = generateClassKey();
    await save(generated);
    return generated;
  }

  Future<void> save(String key) async {
    final file = await _keyFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(key.trim());
  }

  String generateClassKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(18, (_) => random.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  Future<File> _keyFile() async {
    final directory = await _storageDirectory();
    return File(p.join(directory.path, '${role}_class_key.txt'));
  }

  Future<Directory> _storageDirectory() async {
    try {
      final supportDirectory = await getApplicationSupportDirectory();
      return Directory(p.join(supportDirectory.path, 'keys'));
    } catch (_) {
      return Directory(
        p.join(Directory.systemTemp.path, AppConstants.appName, 'keys'),
      );
    }
  }
}
