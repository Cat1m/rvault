import 'package:app/src/core/native/biometric_store.dart';
import 'package:app/src/core/native/device.dart';
import 'package:app/src/core/native/native_channel.dart';
import 'package:app/src/core/native/vault_documents.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  Object? reply;

  setUp(() {
    calls.clear();
    reply = null;
    messenger.setMockMethodCallHandler(nativeChannel, (call) async {
      calls.add(call);
      final value = reply;
      if (value is PlatformException) throw value;
      return value;
    });
  });

  Matcher nativeError(NativeErrorKind kind) =>
      throwsA(isA<NativeError>().having((e) => e.kind, 'kind', kind));

  test(
    'picking a document returns its uri and name, or null when cancelled',
    () async {
      reply = {'uri': 'content://drive/1', 'name': 'vault.rvault'};
      final doc = await SafVaultDocuments().pick();
      expect((doc!.uri, doc.name), ('content://drive/1', 'vault.rvault'));
      expect(calls.single.method, 'saf.pick');

      reply = null;
      expect(await SafVaultDocuments().create('vault.rvault'), isNull);
      expect(calls.last.arguments, {'name': 'vault.rvault'});
    },
  );

  test('bytes are read and written through the channel', () async {
    reply = Uint8List.fromList([1, 2, 3]);
    expect(await SafVaultDocuments().read('content://x'), [1, 2, 3]);
    reply = null;
    await SafVaultDocuments().write('content://x', Uint8List.fromList([9]));
    expect(calls.last.method, 'saf.write');
    expect((calls.last.arguments as Map)['bytes'], [9]);
  });

  test('platform error codes become typed errors', () async {
    reply = PlatformException(code: 'permissionLost', message: 'gone');
    await expectLater(
      SafVaultDocuments().read('content://x'),
      nativeError(NativeErrorKind.permissionLost),
    );
    reply = PlatformException(code: 'keyInvalidated');
    await expectLater(
      KeystoreBiometricStore().load(title: 't', cancel: 'c'),
      nativeError(NativeErrorKind.keyInvalidated),
    );
    reply = PlatformException(code: 'something new');
    await expectLater(
      KeystoreBiometricStore().clear(),
      nativeError(NativeErrorKind.unknown),
    );
  });

  test(
    'biometric status is parsed and anything unexpected means unavailable',
    () async {
      reply = 'noneEnrolled';
      expect(
        await KeystoreBiometricStore().status(),
        BiometricStatus.noneEnrolled,
      );
      reply = 'weird';
      expect(
        await KeystoreBiometricStore().status(),
        BiometricStatus.unavailable,
      );
    },
  );

  test('clipboard passes the clear delay in seconds', () async {
    await NativeClipboard().copy('pw', clearAfter: const Duration(seconds: 30));
    expect(calls.single.method, 'clip.copy');
    expect(calls.single.arguments, {'text': 'pw', 'clearAfterSeconds': 30});
  });
}
