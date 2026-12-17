import 'dart:io';
import 'dart:typed_data';

import 'package:app/src/core/bridge/vault_gateway.dart';
import 'package:app/src/features/session/vault_repository.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:app/src/rust/frb_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/support/fakes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(RustLib.init);

  testWidgets('create, reopen by password and by key with the real core', (
    tester,
  ) async {
    const password = 'tabby-mortal-cradle-ostrich-unworn-salad';
    final dir = Directory.systemTemp.createTempSync('rvault-it');
    addTearDown(() => dir.deleteSync(recursive: true));
    final documents = FakeDocuments();
    final repository = VaultRepository(
      documents,
      BridgeVaultGateway(),
      FakeSettings(),
      FakeDirs(dir),
    );

    final created = (await repository.create(password))!;
    expect(created.problem, isNull);
    final key = await created.session.vaultKey();
    created.session.dispose();

    final byPassword = await repository.unlockWithPassword(password);
    expect(byPassword.problem, isNull);
    byPassword.session.dispose();

    final byKey = await repository.unlockWithKey(key);
    expect(byKey.problem, isNull);
    byKey.session.dispose();

    await expectLater(
      repository.unlockWithPassword('not the password'),
      throwsA(
        isA<BridgeError>().having(
          (e) => e.kind,
          'kind',
          ErrorKind.wrongPasswordOrCorrupted,
        ),
      ),
    );
  });

  testWidgets('an added entry survives save, upload and a second open', (
    tester,
  ) async {
    const password = 'tabby-mortal-cradle-ostrich-unworn-salad';
    final dir = Directory.systemTemp.createTempSync('rvault-it');
    addTearDown(() => dir.deleteSync(recursive: true));
    final documents = FakeDocuments();
    final repository = VaultRepository(
      documents,
      BridgeVaultGateway(),
      FakeSettings(),
      FakeDirs(dir),
    );
    final created = (await repository.create(password))!;

    final id = await created.session.addEntry(
      entry: const NewEntry(
        isSecureNote: false,
        title: 'Mail',
        username: 'alice',
        password: 's3cret',
        urls: [],
        tags: [],
        notes: '',
        totpUri: '',
        favorite: false,
        customFields: [],
      ),
    );
    expect(await repository.save(created.session), isNull);
    created.session.dispose();

    File('${dir.path}/vault.rvault').deleteSync();
    final reopened = await repository.unlockWithPassword(password);
    expect(await reopened.session.revealPassword(id: id), 's3cret');
    reopened.session.dispose();
  });

  testWidgets(
    'a vault whose first upload failed is pushed at the next unlock',
    (tester) async {
      const password = 'tabby-mortal-cradle-ostrich-unworn-salad';
      final dir = Directory.systemTemp.createTempSync('rvault-it');
      addTearDown(() => dir.deleteSync(recursive: true));
      final documents = FakeDocuments()..failWrites = true;
      final repository = VaultRepository(
        documents,
        BridgeVaultGateway(),
        FakeSettings(),
        FakeDirs(dir),
      );
      final created = (await repository.create(password))!;
      expect(created.problem, CloudProblem.uploadFailed);
      created.session.dispose();
      documents
        ..failWrites = false
        ..remote = Uint8List(0);

      final reopened = await repository.unlockWithPassword(password);

      expect(reopened.problem, isNull);
      expect(documents.remote, isNotEmpty);
      reopened.session.dispose();
      final check = await BridgeVaultGateway().openWithPassword(
        LocalPaths(
          vaultPath: '${dir.path}/vault.rvault',
          dataDir: dir.path,
          deviceId: 'check',
        ),
        password,
      );
      check.dispose();
    },
  );
}
