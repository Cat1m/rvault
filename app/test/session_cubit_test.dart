import 'dart:io';
import 'dart:typed_data';

import 'package:app/src/core/native/biometric_store.dart';
import 'package:app/src/core/native/native_channel.dart';
import 'package:app/src/core/settings/settings_cubit.dart';
import 'package:app/src/features/session/session_cubit.dart';
import 'package:app/src/features/session/session_state.dart';
import 'package:app/src/features/session/vault_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  late Directory dir;
  late FakeDocuments documents;
  late FakeGateway gateway;
  late FakeSettings settings;
  late FakeBiometrics biometrics;
  late SessionCubit cubit;
  final today = DateTime(2026, 6, 1);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('rvault');
    documents = FakeDocuments()..remote = Uint8List.fromList([1]);
    gateway = FakeGateway();
    settings = FakeSettings()..doc = documents.chosen;
    biometrics = FakeBiometrics();
    cubit = SessionCubit(
      VaultRepository(documents, gateway, settings, FakeDirs(dir)),
      biometrics,
      SettingsCubit(settings),
      now: () => today,
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  SessionLocked locked() => cubit.state as SessionLocked;
  SessionUnlocked unlocked() => cubit.state as SessionUnlocked;

  test('a phone with no vault starts at onboarding', () async {
    settings.doc = null;

    await cubit.start();

    expect(cubit.state, const SessionState.noVault());
  });

  test('a wrong password stays locked and says so', () async {
    await cubit.start();

    await cubit.unlock('typo');

    expect(locked().error, SessionError.wrongPassword);
  });

  test('the right password unlocks and offers fingerprints', () async {
    await cubit.unlock('old');

    expect(unlocked().offerBiometrics, isTrue);
    expect(settings.password, today);
  });

  test('no fingerprint offer on a phone without one', () async {
    biometrics.available = BiometricStatus.noneEnrolled;

    await cubit.unlock('old');

    expect(unlocked().offerBiometrics, isFalse);
  });

  test('enabling stores the vault key', () async {
    await cubit.unlock('old');

    await cubit.enableBiometrics(title: 't', cancel: 'c');

    expect(biometrics.stored, [1, 2, 3]);
    expect(unlocked().offerBiometrics, isFalse);
  });

  test('a fingerprint unlocks within 14 days of the password', () async {
    biometrics.stored = Uint8List.fromList([1, 2, 3]);
    settings.password = today.subtract(const Duration(days: 3));
    File('${dir.path}/vault.rvault').writeAsBytesSync([1]);
    await cubit.start();
    expect(locked().biometrics, isTrue);

    await cubit.unlockWithBiometrics(title: 't', cancel: 'c');

    expect(cubit.state, isA<SessionUnlocked>());
    expect(settings.password, today.subtract(const Duration(days: 3)));
  });

  test('after 14 days the fingerprint button is gone', () async {
    biometrics.stored = Uint8List.fromList([1, 2, 3]);
    settings.password = today.subtract(const Duration(days: 14));

    await cubit.start();

    expect(locked().biometrics, isFalse);
  });

  test('a new fingerprint on the phone asks for the password', () async {
    biometrics.stored = Uint8List.fromList([1, 2, 3]);
    biometrics.failure = NativeErrorKind.keyInvalidated;

    await cubit.unlockWithBiometrics(title: 't', cancel: 'c');

    expect(locked().error, SessionError.biometricsChanged);
  });

  test('cancelling the fingerprint prompt is not an error', () async {
    biometrics.stored = Uint8List.fromList([1, 2, 3]);
    biometrics.failure = NativeErrorKind.cancelled;

    await cubit.unlockWithBiometrics(title: 't', cancel: 'c');

    expect(locked().error, isNull);
  });

  test('locking frees the Rust handle', () async {
    await cubit.unlock('old');

    await cubit.lock();

    expect(cubit.state, isA<SessionLocked>());
    verify(gateway.session.dispose).called(1);
  });

  test('choosing another vault forgets the fingerprint key', () async {
    biometrics.stored = Uint8List.fromList([1, 2, 3]);

    await cubit.forget();

    expect(cubit.state, const SessionState.noVault());
    expect(biometrics.stored, isNull);
  });

  test('a failed upload after an edit shows in the state', () async {
    await cubit.unlock('old');
    documents.failWrites = true;

    await cubit.persist();

    expect(unlocked().problem, CloudProblem.uploadFailed);
  });

  test('a clean save clears an earlier Drive problem', () async {
    documents.offline = true;
    File('${dir.path}/vault.rvault').writeAsBytesSync([1]);
    await cubit.unlock('old');
    expect(unlocked().problem, CloudProblem.unreachable);
    documents.offline = false;

    await cubit.persist();

    expect(unlocked().problem, isNull);
  });

  test('a new master password restarts the 14 day clock', () async {
    await cubit.unlock('old');
    settings.password = today.subtract(const Duration(days: 13));

    await cubit.changePassword('new');

    expect(settings.password, today);
  });

  test(
    'a failed upload after changing the password shows in the state',
    () async {
      await cubit.unlock('old');
      documents.failWrites = true;

      await cubit.changePassword('new');

      expect(unlocked().problem, CloudProblem.uploadFailed);
    },
  );

  test('checkPassword asks the open vault', () async {
    await cubit.unlock('old');
    when(() => gateway.session.checkPassword(password: 'old'))
        .thenAnswer((_) async => true);
    when(() => gateway.session.checkPassword(password: 'nope'))
        .thenAnswer((_) async => false);

    expect(await cubit.checkPassword('old'), isTrue);
    expect(await cubit.checkPassword('nope'), isFalse);
  });

  test('checkPassword is false while locked', () async {
    expect(await cubit.checkPassword('old'), isFalse);
  });

  test('merging another copy reports how many changes it brought', () async {
    await cubit.unlock('old');
    when(() => gateway.session.mergeCopy(copy: any(named: 'copy')))
        .thenAnswer((_) async => 2);

    expect(await cubit.mergeAnother(), 2);
  });

  test('cancelling the picker is not a merge', () async {
    await cubit.unlock('old');
    documents.chosen = null;

    expect(await cubit.mergeAnother(), isNull);
  });

  group('refresh', () {
    test('Drive changes bump the revision and say how many', () async {
      gateway.session = fakeSession(pulled: 2);
      await cubit.unlock('old');
      expect(unlocked().revision, 0);

      await cubit.refresh();

      expect((unlocked().revision, unlocked().merged), (1, 2));
    });

    test('nothing new keeps the revision and shows no notice', () async {
      await cubit.unlock('old');

      await cubit.refresh();

      expect((unlocked().revision, unlocked().merged), (0, 0));
    });

    test('the notice can be dismissed', () async {
      gateway.session = fakeSession(pulled: 2);
      await cubit.unlock('old');
      await cubit.refresh();

      cubit.dismissMerged();

      expect(unlocked().merged, 0);
    });

    test('a refresh while locked does nothing', () async {
      await cubit.start();

      await cubit.refresh();

      expect(cubit.state, isA<SessionLocked>());
    });

    test('a lost permission is shown, and picking again clears it', () async {
      await cubit.unlock('old');
      documents
        ..offline = true
        ..readFailure = NativeErrorKind.permissionLost;
      await cubit.refresh();
      expect(unlocked().problem, CloudProblem.permissionLost);
      documents.offline = false;

      await cubit.relink();

      expect(unlocked().problem, isNull);
    });
  });
}
