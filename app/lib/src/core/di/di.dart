import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../bridge/core_info.dart';
import '../native/biometric_store.dart';
import '../native/device.dart';
import '../native/vault_documents.dart';

void setupDependencies(GetIt di) {
  di.registerLazySingleton<CoreInfo>(BridgeCoreInfo.new);
  di.registerLazySingleton<VaultDocuments>(SafVaultDocuments.new);
  di.registerLazySingleton<BiometricStore>(KeystoreBiometricStore.new);
  di.registerLazySingleton<SecureClipboard>(NativeClipboard.new);
  di.registerLazySingleton<AppDirs>(NativeAppDirs.new);
  di.registerLazySingleton<GoRouter>(() => createRouter(di));
}
