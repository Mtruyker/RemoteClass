import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants/app_constants.dart';

class KeyAuthService {
  final String role;

  const KeyAuthService({required this.role});

  static const algorithmName = 'ed25519';

  Future<MasterKeyIdentity> loadOrCreateMasterIdentity() async {
    final file = await _masterIdentityFile();
    if (await file.exists()) {
      try {
        final json =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        final privateKey = json['privateKey'] as String;
        final publicKey = json['publicKey'] as String;
        return MasterKeyIdentity(
          privateKey: privateKey,
          publicKey: publicKey,
          keyId: _keyId(publicKey),
        );
      } catch (_) {
        // Regenerate corrupted key material.
      }
    }

    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    final privateBytes = await keyPair.extractPrivateKeyBytes();
    final publicKey = await keyPair.extractPublicKey();

    final identity = MasterKeyIdentity(
      privateKey: base64Encode(privateBytes),
      publicKey: base64Encode(publicKey.bytes),
      keyId: _keyId(base64Encode(publicKey.bytes)),
    );

    await file.parent.create(recursive: true);
    await file.writeAsString(
      jsonEncode({
        'algorithm': algorithmName,
        'privateKey': identity.privateKey,
        'publicKey': identity.publicKey,
      }),
    );
    return identity;
  }

  Future<SignedChallenge> signChallenge(String challenge) async {
    final identity = await loadOrCreateMasterIdentity();
    final algorithm = Ed25519();
    final keyPair = SimpleKeyPairData(
      base64Decode(identity.privateKey),
      publicKey: SimplePublicKey(
        base64Decode(identity.publicKey),
        type: KeyPairType.ed25519,
      ),
      type: KeyPairType.ed25519,
    );

    final signature = await algorithm.sign(
      utf8.encode(challenge),
      keyPair: keyPair,
    );
    return SignedChallenge(
      challenge: challenge,
      publicKey: identity.publicKey,
      keyId: identity.keyId,
      signature: base64Encode(signature.bytes),
    );
  }

  Future<bool> verifyChallenge({
    required String publicKey,
    required String challenge,
    required String signature,
  }) async {
    final algorithm = Ed25519();
    return algorithm.verify(
      utf8.encode(challenge),
      signature: Signature(
        base64Decode(signature),
        publicKey: SimplePublicKey(
          base64Decode(publicKey),
          type: KeyPairType.ed25519,
        ),
      ),
    );
  }

  Future<String> createChallenge() async {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  Future<TrustedTeacherKey?> loadTrustedTeacherKey({
    required String teacherId,
    required String ip,
  }) async {
    final keys = await _loadTrustedTeacherKeys();
    return keys[_teacherIdKey(teacherId)] ?? keys[_teacherIpKey(ip)];
  }

  Future<void> saveTrustedTeacherKey({
    required String teacherId,
    required String ip,
    required String publicKey,
  }) async {
    final normalized = publicKey.trim();
    if (normalized.isEmpty) return;

    final trusted = TrustedTeacherKey(
      publicKey: normalized,
      keyId: _keyId(normalized),
    );
    final keys = await _loadTrustedTeacherKeys();
    keys[_teacherIdKey(teacherId)] = trusted;
    keys[_teacherIpKey(ip)] = trusted;

    final file = await _trustedTeacherKeysFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(
      jsonEncode(
        keys.map(
          (key, value) => MapEntry(key, {
            'algorithm': algorithmName,
            'publicKey': value.publicKey,
            'keyId': value.keyId,
          }),
        ),
      ),
    );
  }

  Future<void> removeTrustedTeacherKey({
    required String teacherId,
    required String ip,
  }) async {
    final keys = await _loadTrustedTeacherKeys();
    keys.remove(_teacherIdKey(teacherId));
    keys.remove(_teacherIpKey(ip));

    final file = await _trustedTeacherKeysFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(
      jsonEncode(
        keys.map(
          (key, value) => MapEntry(key, {
            'algorithm': algorithmName,
            'publicKey': value.publicKey,
            'keyId': value.keyId,
          }),
        ),
      ),
    );
  }

  Future<Map<String, TrustedTeacherKey>> _loadTrustedTeacherKeys() async {
    final file = await _trustedTeacherKeysFile();
    if (!await file.exists()) return {};

    try {
      final json =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final result = <String, TrustedTeacherKey>{};
      for (final entry in json.entries) {
        final value = entry.value;
        if (value is! Map<String, dynamic>) continue;
        final publicKey = value['publicKey'] as String?;
        if (publicKey == null || publicKey.isEmpty) continue;
        result[entry.key] = TrustedTeacherKey(
          publicKey: publicKey,
          keyId: value['keyId'] as String? ?? _keyId(publicKey),
        );
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  String _keyId(String publicKey) {
    final digest = sha256.convert(utf8.encode(publicKey));
    return digest.toString().substring(0, 16);
  }

  String _teacherIdKey(String teacherId) => 'id:$teacherId';

  String _teacherIpKey(String ip) => 'ip:$ip';

  Future<File> _masterIdentityFile() async {
    final directory = await _storageDirectory();
    return File(p.join(directory.path, '${role}_master_identity.json'));
  }

  Future<File> _trustedTeacherKeysFile() async {
    final directory = await _storageDirectory();
    return File(p.join(directory.path, '${role}_trusted_teacher_keys.json'));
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

class MasterKeyIdentity {
  final String privateKey;
  final String publicKey;
  final String keyId;

  const MasterKeyIdentity({
    required this.privateKey,
    required this.publicKey,
    required this.keyId,
  });
}

class SignedChallenge {
  final String challenge;
  final String publicKey;
  final String keyId;
  final String signature;

  const SignedChallenge({
    required this.challenge,
    required this.publicKey,
    required this.keyId,
    required this.signature,
  });

  Map<String, dynamic> toPayload() {
    return {
      'algorithm': KeyAuthService.algorithmName,
      'challenge': challenge,
      'publicKey': publicKey,
      'keyId': keyId,
      'signature': signature,
    };
  }
}

class TrustedTeacherKey {
  final String publicKey;
  final String keyId;

  const TrustedTeacherKey({required this.publicKey, required this.keyId});
}
