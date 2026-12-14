import 'native_channel.dart';

abstract interface class SecureClipboard {
  Future<void> copy(String text, {required Duration clearAfter});
}

abstract interface class AppDirs {
  Future<String> dataDir();
}

class NativeClipboard implements SecureClipboard {
  @override
  Future<void> copy(String text, {required Duration clearAfter}) =>
      invokeNative<void>('clip.copy', {
        'text': text,
        'clearAfterSeconds': clearAfter.inSeconds,
      });
}

class NativeAppDirs implements AppDirs {
  @override
  Future<String> dataDir() async =>
      (await invokeNative<String>('app.dataDir'))!;
}
