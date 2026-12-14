import 'dart:typed_data';

import 'native_channel.dart';

enum BiometricStatus { available, noneEnrolled, unavailable }

abstract interface class BiometricStore {
  Future<BiometricStatus> status();
  Future<bool> hasKey();
  Future<void> save(Uint8List secret, {required String title});
  Future<Uint8List> load({required String title});
  Future<void> clear();
}

class KeystoreBiometricStore implements BiometricStore {
  @override
  Future<BiometricStatus> status() async {
    final name = await invokeNative<String>('bio.status');
    return BiometricStatus.values.asNameMap()[name] ??
        BiometricStatus.unavailable;
  }

  @override
  Future<bool> hasKey() async =>
      await invokeNative<bool>('bio.hasKey') ?? false;

  @override
  Future<void> save(Uint8List secret, {required String title}) =>
      invokeNative<void>('bio.save', {'secret': secret, 'title': title});

  @override
  Future<Uint8List> load({required String title}) async =>
      (await invokeNative<Uint8List>('bio.load', {'title': title}))!;

  @override
  Future<void> clear() => invokeNative<void>('bio.clear');
}
