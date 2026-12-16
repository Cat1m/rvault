import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../features/session/session_cubit.dart';
import '../../features/session/vault_repository.dart';
import '../bridge/core_info.dart';
import '../bridge/vault_gateway.dart';
import '../native/biometric_store.dart';
import '../native/device.dart';
import '../native/url_opener.dart';
import '../native/vault_documents.dart';
import '../settings/settings_cubit.dart';
import '../settings/settings_store.dart';

void setupDependencies(GetIt di) {
  di.registerLazySingleton<CoreInfo>(BridgeCoreInfo.new);
  di.registerLazySingleton<VaultGateway>(BridgeVaultGateway.new);
  di.registerLazySingleton<VaultDocuments>(SafVaultDocuments.new);
  di.registerLazySingleton<BiometricStore>(KeystoreBiometricStore.new);
  di.registerLazySingleton<SecureClipboard>(NativeClipboard.new);
  di.registerLazySingleton<AppDirs>(NativeAppDirs.new);
  di.registerLazySingleton<UrlOpener>(ExternalUrlOpener.new);
  di.registerLazySingleton<SettingsStore>(PrefsSettingsStore.new);
  di.registerLazySingleton(() => VaultRepository(di(), di(), di(), di()));
  di.registerLazySingleton(() => SettingsCubit(di()));
  di.registerLazySingleton(() => SessionCubit(di(), di(), di()));
  di.registerLazySingleton<GoRouter>(() => createRouter(di));
}
