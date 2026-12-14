import 'dart:io';

import 'package:app/src/core/native/biometric_store.dart';
import 'package:app/src/core/native/device.dart';
import 'package:app/src/core/native/native_channel.dart';
import 'package:app/src/core/native/vault_documents.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('writing a shorter file leaves no old tail', (_) async {
    final dir = await NativeAppDirs().dataDir();
    final file = File('$dir/saf_probe.bin');
    addTearDown(() => file.deleteSync());
    final documents = SafVaultDocuments();
    final uri = file.uri.toString();

    await documents.write(uri, Uint8List.fromList(List.filled(4096, 7)));
    await documents.write(uri, Uint8List.fromList([1, 2, 3]));
    expect(await documents.read(uri), [1, 2, 3]);
    await expectLater(
      documents.read('file://$dir/missing.bin'),
      throwsA(
        isA<NativeError>().having(
          (e) => e.kind,
          'kind',
          NativeErrorKind.notFound,
        ),
      ),
    );
  });

  testWidgets('clipboard is cleared later only if it still holds our text', (
    _,
  ) async {
    Future<String> current() async =>
        (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    const wait = Duration(milliseconds: 2500);
    final clipboard = NativeClipboard();

    await clipboard.copy(
      'rvault-secret',
      clearAfter: const Duration(seconds: 1),
    );
    expect(await current(), 'rvault-secret');
    await Future<void>.delayed(wait);
    expect(await current(), '');

    await clipboard.copy(
      'rvault-secret',
      clearAfter: const Duration(seconds: 1),
    );
    await Clipboard.setData(const ClipboardData(text: 'copied by the user'));
    await Future<void>.delayed(wait);
    expect(await current(), 'copied by the user');
  });

  testWidgets('biometric support is reported', (_) async {
    expect(
      await KeystoreBiometricStore().status(),
      isNot(BiometricStatus.unavailable),
    );
  });
}
