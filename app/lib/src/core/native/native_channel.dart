import 'package:flutter/services.dart';

const nativeChannel = MethodChannel('rvault/native');

enum NativeErrorKind {
  permissionLost,
  notFound,
  io,
  cancelled,
  lockout,
  keyInvalidated,
  noKey,
  busy,
  unknown,
}

class NativeError implements Exception {
  const NativeError(this.kind, [this.message = '']);

  final NativeErrorKind kind;
  final String message;

  @override
  String toString() => 'NativeError(${kind.name}): $message';
}

Future<T?> invokeNative<T>(String method, [Map<String, Object?>? args]) async {
  try {
    return await nativeChannel.invokeMethod<T>(method, args);
  } on PlatformException catch (e) {
    final kind =
        NativeErrorKind.values.asNameMap()[e.code] ?? NativeErrorKind.unknown;
    throw NativeError(kind, e.message ?? e.code);
  }
}
