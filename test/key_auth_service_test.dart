import 'package:flutter_test/flutter_test.dart';
import 'package:remote_class/services/key_auth_service.dart';

void main() {
  test('signs and verifies a trusted teacher challenge', () async {
    final role = 'test_${DateTime.now().microsecondsSinceEpoch}';
    final service = KeyAuthService(role: role);

    final challenge = await service.createChallenge();
    final signed = await service.signChallenge(challenge);

    expect(
      await service.verifyChallenge(
        publicKey: signed.publicKey,
        challenge: signed.challenge,
        signature: signed.signature,
      ),
      isTrue,
    );

    await service.saveTrustedTeacherKey(
      teacherId: 'teacher-1',
      ip: '127.0.0.1',
      publicKey: signed.publicKey,
    );

    final trusted = await service.loadTrustedTeacherKey(
      teacherId: 'teacher-1',
      ip: '127.0.0.1',
    );
    expect(trusted?.publicKey, signed.publicKey);
    expect(trusted?.keyId, signed.keyId);
  });
}
