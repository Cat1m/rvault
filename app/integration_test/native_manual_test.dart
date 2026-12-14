import 'package:app/src/core/native/biometric_store.dart';
import 'package:app/src/core/native/vault_documents.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

// Needs a person: touch the sensor twice, then save a file to Google Drive in the picker.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a secret stored behind biometrics comes back', (_) async {
    final store = KeystoreBiometricStore();
    addTearDown(store.clear);
    final secret = Uint8List.fromList(List.generate(32, (i) => i));

    await store.save(
      Uint8List.fromList(secret),
      title: 'rvault test 1/2: save',
      cancel: 'Cancel',
    );
    expect(await store.hasKey(), isTrue);
    expect(
      await store.load(title: 'rvault test 2/2: load', cancel: 'Cancel'),
      secret,
    );
  });

  testWidgets('a Drive document can be created, overwritten and read back', (
    _,
  ) async {
    final documents = SafVaultDocuments();
    final doc = await documents.create('rvault-probe.bin');
    expect(doc, isNotNull, reason: 'the picker was cancelled');

    await documents.write(doc!.uri, Uint8List.fromList(List.filled(4096, 7)));
    await documents.write(doc.uri, Uint8List.fromList([1, 2, 3]));
    expect(await documents.read(doc.uri), [1, 2, 3]);
    debugPrint('SAF wrote and read back ${doc.name} at ${doc.uri}');
  });
}
