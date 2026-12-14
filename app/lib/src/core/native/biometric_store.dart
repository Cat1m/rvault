import 'dart:typed_data';

import 'native_channel.dart';

enum BiometricStatus { available, noneEnrolled, unavailable }

abstract interface class BiometricStore {
  Future<BiometricStatus> status();
  Future<bool> hasKey();
  Future<void> save(
    Uint8List secret, {
    required String title,
    required String cancel,
  });
  Future<Uint8List> load({required String title, required String cancel});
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
  Future<void> save(
    Uint8List secret, {
    required String title,
    required String cancel,
  }) => invokeNative<void>('bio.save', {
    'secret': secret,
    'title': title,
    'cancel': cancel,
  });

  @override
  Future<Uint8List> load({
    required String title,
    required String cancel,
  }) async => (await invokeNative<Uint8List>('bio.load', {
    'title': title,
    'cancel': cancel,
  }))!;

  @override
  Future<void> clear() => invokeNative<void>('bio.clear');
}
