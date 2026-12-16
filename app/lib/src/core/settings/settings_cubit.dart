import 'package:flutter_bloc/flutter_bloc.dart';

import 'app_settings.dart';
import 'settings_store.dart';

class SettingsCubit extends Cubit<AppSettings> {
  SettingsCubit(this.store) : super(const AppSettings());

  final SettingsStore store;

  Future<void> load() async => emit(await store.settings());

  Future<void> update(AppSettings next) async {
    emit(next);
    await store.saveSettings(next);
  }
}
