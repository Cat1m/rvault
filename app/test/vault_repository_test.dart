import 'dart:io';
import 'dart:typed_data';

import 'package:app/src/core/native/native_channel.dart';
import 'package:app/src/core/native/vault_documents.dart';
import 'package:app/src/features/session/vault_repository.dart';
import 'package:app/src/rust/api/types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  late Directory dir;
  late FakeDocuments documents;
  late FakeGateway gateway;
  late FakeSettings settings;
  late VaultRepository repository;

  File local() => File('${dir.path}/vault.rvault');
  Uint8List file(int password, [int rest = 0]) =>
      Uint8List.fromList([password, rest]);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('rvault');
    documents = FakeDocuments()..remote = file(1);
    gateway = FakeGateway();
    settings = FakeSettings()..doc = documents.chosen;
    repository = VaultRepository(documents, gateway, settings, FakeDirs(dir));
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('the first unlock copies the Drive file to the phone', () async {
    await repository.unlockWithPassword('old');

    expect(local().readAsBytesSync(), file(1));
    expect(settings.device, 'device-1');
  });

  test('with Drive unreachable the phone copy still opens', () async {
    local().writeAsBytesSync(file(1));
    documents.offline = true;

    final opened = await repository.unlockWithPassword('old');

    expect(opened.problem, CloudProblem.unreachable);
  });

  test('a first unlock without Drive has nothing to open', () async {
    documents.offline = true;

    expect(
      repository.unlockWithPassword('old'),
      throwsA(isA<CloudUnreachable>()),
    );
  });

  test('changes pulled from Drive are saved on the phone', () async {
    local().writeAsBytesSync(file(1));
    gateway.session = fakeSession(pulled: 2);

    await repository.unlockWithPassword('old');

    verify(gateway.session.save).called(1);
  });

  test('nothing new on Drive means no save and no extra backup', () async {
    local().writeAsBytesSync(file(1));

    await repository.unlockWithPassword('old');

    verifyNever(gateway.session.save);
  });

  test('a password changed on the PC opens with the Drive copy', () async {
    local().writeAsBytesSync(file(1));
    documents.remote = file(2);

    await repository.unlockWithPassword('new');

    expect(local().readAsBytesSync(), file(2));
  });

  test('a wrong password leaves the phone copy untouched', () async {
    local().writeAsBytesSync(file(1));
    documents.remote = file(2);

    await expectLater(
      repository.unlockWithPassword('typo'),
      throwsA(wrongPassword),
    );
    expect(local().readAsBytesSync(), file(1));
  });

  test('creating a vault uploads it and remembers the file', () async {
    settings.doc = null;

    final opened = await repository.create('old');

    expect(opened!.problem, isNull);
    expect(documents.remote, [7, 7]);
    expect(settings.doc?.uri, 'content://v');
  });

  test('a failed upload keeps the new vault on the phone', () async {
    documents.offline = true;

    final opened = await repository.create('old');

    expect(opened!.problem, CloudProblem.uploadFailed);
    expect(local().existsSync(), isTrue);
  });

  test('cancelling the file picker creates nothing', () async {
    documents.chosen = null;

    expect(await repository.create('old'), isNull);
    expect(local().existsSync(), isFalse);
  });

  test('picking another file drops the old phone copy', () async {
    local().writeAsBytesSync(file(1));
    settings.password = DateTime(2026);

    expect(await repository.pick(), isTrue);

    expect(local().existsSync(), isFalse);
    expect(settings.password, isNull);
  });

  group('save', () {
    test('merges Drive, saves on the phone and uploads', () async {
      final session = gateway.session;

      expect(await repository.save(session), isNull);

      verifyInOrder([
        () => session.pull(remote: file(1)),
        session.save,
        session.fileBytes,
      ]);
      expect(documents.remote, [7, 7]);
    });

    test('with Drive unreadable it saves locally and never uploads', () async {
      documents.offline = true;

      expect(await repository.save(gateway.session), CloudProblem.unreachable);

      verify(gateway.session.save).called(1);
      expect(documents.writes, 0);
    });

    test('a Drive file that cannot be merged is not overwritten', () async {
      when(() => gateway.session.pull(remote: any(named: 'remote'))).thenThrow(
        const BridgeError(kind: ErrorKind.invalidInput, message: 'format'),
      );

      expect(await repository.save(gateway.session), CloudProblem.incompatible);

      verify(gateway.session.save).called(1);
      expect(documents.writes, 0);
    });

    test('a failed upload keeps the edit on the phone', () async {
      documents.failWrites = true;

      expect(await repository.save(gateway.session), CloudProblem.uploadFailed);

      verify(gateway.session.save).called(1);
    });

    test('an upload that reads back wrong is reported', () async {
      when(
        () => gateway.session.verifyUpload(uploaded: any(named: 'uploaded')),
      ).thenThrow(const BridgeError(kind: ErrorKind.io, message: 'trailing'));

      expect(await repository.save(gateway.session), CloudProblem.uploadFailed);
    });
  });

  group('change password', () {
    test('is refused when Drive cannot be read', () async {
      documents.offline = true;

      await expectLater(
        repository.changePassword(gateway.session, 'new'),
        throwsA(isA<CloudUnreachable>()),
      );

      verifyNever(
        () => gateway.session.changePassword(
          newPassword: any(named: 'newPassword'),
        ),
      );
      expect(documents.writes, 0);
    });

    test('merges Drive first, then uploads without pulling again', () async {
      final session = gateway.session;

      expect(await repository.changePassword(session, 'new'), isNull);

      verifyInOrder([
        () => session.pull(remote: file(1)),
        () => session.changePassword(newPassword: 'new'),
        session.fileBytes,
      ]);
      verifyNever(() => session.pull(remote: any(named: 'remote')));
      expect(documents.remote, [7, 7]);
    });

    test('reports a failed upload after the change', () async {
      documents.failWrites = true;

      expect(
        await repository.changePassword(gateway.session, 'new'),
        CloudProblem.uploadFailed,
      );
    });
  });

  group('merge another copy', () {
    test('saves and uploads when the copy brought changes', () async {
      when(() => gateway.session.mergeCopy(copy: any(named: 'copy')))
          .thenAnswer((_) async => 3);

      final outcome = await repository.mergeCopy(gateway.session);

      expect(outcome?.changed, 3);
      expect(outcome?.problem, isNull);
      verify(gateway.session.save).called(1);
      expect(documents.remote, [7, 7]);
    });

    test('a copy with nothing new leaves Drive alone', () async {
      final outcome = await repository.mergeCopy(gateway.session);

      expect(outcome?.changed, 0);
      verifyNever(gateway.session.save);
      expect(documents.writes, 0);
    });

    test('cancelling the picker merges nothing', () async {
      documents.chosen = null;

      expect(await repository.mergeCopy(gateway.session), isNull);
      verifyNever(() => gateway.session.mergeCopy(copy: any(named: 'copy')));
    });
  });

  test('restoring a backup is followed by a normal save', () async {
    final session = gateway.session;

    expect(await repository.restoreBackup(session, '/b/1.rvault'), isNull);

    verifyInOrder([
      () => session.restoreBackup(path: '/b/1.rvault'),
      session.save,
    ]);
  });

  group('pending upload', () {
    test('a clean save leaves nothing pending', () async {
      await repository.save(gateway.session);

      expect(settings.hasPending, isFalse);
    });

    test('a save with Drive unreachable leaves the upload pending', () async {
      documents.offline = true;

      await repository.save(gateway.session);

      expect(settings.hasPending, isTrue);
    });

    test(
      'a failed upload stays pending and the next sync retries it',
      () async {
        documents.failWrites = true;
        await repository.save(gateway.session);
        expect(settings.hasPending, isTrue);
        documents.failWrites = false;

        final result = await repository.sync(gateway.session);

        expect(result.problem, isNull);
        expect(documents.remote, [7, 7]);
        expect(settings.hasPending, isFalse);
      },
    );

    test(
      'a sync with nothing new and nothing pending touches nothing',
      () async {
        final result = await repository.sync(gateway.session);

        expect((result.changed, result.problem), (0, null));
        verifyNever(gateway.session.save);
        expect(documents.writes, 0);
      },
    );

    test(
      'Drive changes found by a sync are saved but not uploaded back',
      () async {
        gateway.session = fakeSession(pulled: 2);

        final result = await repository.sync(gateway.session);

        expect(result.changed, 2);
        verify(gateway.session.save).called(1);
        expect(documents.writes, 0);
      },
    );

    test(
      'a sync with Drive unreachable keeps the flag and saves nothing',
      () async {
        settings.hasPending = true;
        documents.offline = true;

        final result = await repository.sync(gateway.session);

        expect(result.problem, CloudProblem.unreachable);
        expect(settings.hasPending, isTrue);
        verifyNever(gateway.session.save);
      },
    );

    test('an empty Drive file is filled from the phone copy', () async {
      settings.hasPending = true;
      documents.remote = Uint8List(0);

      final result = await repository.sync(gateway.session);

      expect(result.problem, isNull);
      verifyNever(() => gateway.session.pull(remote: any(named: 'remote')));
      expect(documents.remote, [7, 7]);
      expect(settings.hasPending, isFalse);
    });

    test(
      'edits restored from the mirror at unlock are pushed to Drive',
      () async {
        gateway.session = fakeSession(healed: 1);
        local().writeAsBytesSync(file(1));

        await repository.unlockWithPassword('old');

        expect(documents.remote, [7, 7]);
        expect(settings.hasPending, isFalse);
      },
    );
  });

  group('after a password change', () {
    test('a failed upload stays flagged as a header change', () async {
      documents.failWrites = true;
      await repository.changePassword(gateway.session, 'new');
      expect(settings.hasPendingHeader, isTrue);

      documents.failWrites = false;
      await repository.sync(gateway.session);
      expect(settings.hasPendingHeader, isFalse);
    });

    test('the retry takes Drive contents but keeps our header', () async {
      settings
        ..hasPending = true
        ..hasPendingHeader = true;
      final session = gateway.session;

      await repository.sync(session);

      verify(() => session.mergeCopy(copy: file(1))).called(1);
      verifyNever(() => session.pull(remote: any(named: 'remote')));
      expect(documents.remote, [7, 7]);
    });
  });

  group('Drive access', () {
    test('a lost permission is reported as such', () async {
      documents.offline = true;
      documents.readFailure = NativeErrorKind.permissionLost;

      final result = await repository.sync(gateway.session);

      expect(result.problem, CloudProblem.permissionLost);
    });

    test('a save reports a lost permission and keeps the edit', () async {
      documents.offline = true;
      documents.readFailure = NativeErrorKind.permissionLost;

      expect(
        await repository.save(gateway.session),
        CloudProblem.permissionLost,
      );
      verify(gateway.session.save).called(1);
    });

    test('picking the file again keeps the phone copy', () async {
      local().writeAsBytesSync(file(1));
      documents.chosen = const VaultDocument(uri: 'content://new', name: 'n');

      final result = await repository.relink(gateway.session);

      expect(result?.problem, isNull);
      expect(settings.doc?.uri, 'content://new');
      expect(local().existsSync(), isTrue);
    });

    test(
      'a file that is not this vault is refused and the old link stays',
      () async {
        documents.chosen = const VaultDocument(
          uri: 'content://other',
          name: 'o',
        );
        when(() => gateway.session.pull(remote: any(named: 'remote')))
            .thenThrow(
              const BridgeError(
                kind: ErrorKind.wrongPasswordOrCorrupted,
                message: 'x',
              ),
            );

        final result = await repository.relink(gateway.session);

        expect(result?.problem, CloudProblem.incompatible);
        expect(settings.doc?.uri, 'content://v');
      },
    );

    test('cancelling the picker changes nothing', () async {
      documents.chosen = null;

      expect(await repository.relink(gateway.session), isNull);
      expect(settings.doc?.uri, 'content://v');
    });
  });
}
