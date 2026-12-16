import 'dart:io';
import 'dart:typed_data';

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
}
