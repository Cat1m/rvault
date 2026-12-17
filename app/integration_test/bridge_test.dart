import 'dart:io';

import 'package:app/src/rust/api/tools.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:app/src/rust/api/vault.dart';
import 'package:app/src/rust/frb_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => await RustLib.init());

  testWidgets(
    'create, save, reopen and reject a wrong password on the device',
    (_) async {
      final dir = Directory.systemTemp.createTempSync('rvault_it');
      addTearDown(() => dir.deleteSync(recursive: true));
      final paths = LocalPaths(
        vaultPath: '${dir.path}/vault.rvault',
        dataDir: '${dir.path}/data',
        deviceId: await newDeviceId(),
      );
      const password = 'tabby-mortal-cradle-ostrich-unworn-salad';

      final watch = Stopwatch()..start();
      final session = await createVault(paths: paths, password: password);
      final createMs = watch.elapsedMilliseconds;
      await session.addEntry(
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
      await session.save();

      final id = (await session.list(favoritesOnly: false)).single.id;
      const same = EntryEdit(
        title: 'Mail',
        username: 'alice',
        urls: [],
        tags: [],
        favorite: false,
        customFields: [],
      );
      expect(await session.updateEntry(id: id, edit: same), isFalse);

      watch.reset();
      final reopened = await openWithPassword(paths: paths, password: password);
      final openMs = watch.elapsedMilliseconds;
      final entries = await reopened.list(favoritesOnly: false);
      expect(entries.single.title, 'Mail');
      expect(await reopened.revealPassword(id: entries.single.id), 's3cret');

      await expectLater(
        openWithPassword(paths: paths, password: 'wrong'),
        throwsA(
          isA<BridgeError>().having(
            (e) => e.kind,
            'kind',
            ErrorKind.wrongPasswordOrCorrupted,
          ),
        ),
      );
      // ignore: avoid_print
      print('ARGON2 create=${createMs}ms open=${openMs}ms');
    },
  );
}
