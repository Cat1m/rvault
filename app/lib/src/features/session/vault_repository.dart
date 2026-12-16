import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/bridge/vault_gateway.dart';
import '../../core/native/device.dart';
import '../../core/native/native_channel.dart';
import '../../core/native/vault_documents.dart';
import '../../core/settings/settings_store.dart';
import '../../rust/api/types.dart';
import '../../rust/api/vault.dart';

enum CloudProblem { unreachable, incompatible, uploadFailed }

class CloudUnreachable implements Exception {
  const CloudUnreachable();
}

class MergeOutcome {
  const MergeOutcome(this.changed, this.problem);

  final int changed;
  final CloudProblem? problem;
}

class Opened {
  const Opened(this.session, [this.problem]);

  final VaultSession session;
  final CloudProblem? problem;
}

class VaultRepository {
  VaultRepository(this.documents, this.gateway, this.settings, this.dirs);

  final VaultDocuments documents;
  final VaultGateway gateway;
  final SettingsStore settings;
  final AppDirs dirs;

  Future<VaultDocument?> document() => settings.document();

  Future<DateTime?> lastPassword() => settings.lastPassword();

  Future<void> markPassword(DateTime time) => settings.setLastPassword(time);

  /// Null when the user cancels the file picker.
  Future<Opened?> create(String password) async {
    final document = await documents.create('vault.rvault');
    if (document == null) return null;
    final paths = await _paths();
    await _dropLocal(paths);
    final session = await gateway.create(paths, password);
    await settings.setDocument(document);
    try {
      await documents.write(document.uri, await session.fileBytes());
      await session.verifyUpload(uploaded: await documents.read(document.uri));
    } on Exception {
      return Opened(session, CloudProblem.uploadFailed);
    }
    return Opened(session);
  }

  Future<bool> pick() async {
    final document = await documents.pick();
    if (document == null) return false;
    await forget();
    await settings.setDocument(document);
    return true;
  }

  Future<void> forget() async {
    await _dropLocal(await _paths());
    await settings.setDocument(null);
    await settings.setLastPassword(null);
  }

  Future<Opened> unlockWithPassword(String password) async {
    final paths = await _paths();
    final remote = await _readRemote();
    final local = File(paths.vaultPath);
    if (!await local.exists()) {
      if (remote == null) throw const CloudUnreachable();
      await _replace(local, remote);
    }
    VaultSession session;
    try {
      session = await gateway.openWithPassword(paths, password);
    } on BridgeError catch (e) {
      if (e.kind != ErrorKind.wrongPasswordOrCorrupted || remote == null) {
        rethrow;
      }
      // Another device may have changed the password, which only the Drive copy knows.
      final previous = await local.readAsBytes();
      if (listEquals(previous, remote)) rethrow;
      await _replace(local, remote);
      try {
        session = await gateway.openWithPassword(paths, password);
      } on BridgeError {
        await _replace(local, previous);
        rethrow;
      }
    }
    return _merge(session, remote);
  }

  Future<CloudProblem?> save(VaultSession session) async {
    final document = (await settings.document())!;
    final remote = await _readRemote();
    CloudProblem? problem;
    if (remote == null) {
      problem = CloudProblem.unreachable;
    } else {
      try {
        await session.pull(remote: remote);
      } on BridgeError {
        problem = CloudProblem.incompatible;
      }
    }
    await session.save();
    if (problem != null) return problem;
    return _upload(session, document);
  }

  Future<CloudProblem?> _upload(
    VaultSession session,
    VaultDocument document,
  ) async {
    try {
      await documents.write(document.uri, await session.fileBytes());
      await session.verifyUpload(uploaded: await documents.read(document.uri));
    } on NativeError {
      return CloudProblem.uploadFailed;
    } on BridgeError {
      return CloudProblem.uploadFailed;
    }
    return null;
  }

  Future<CloudProblem?> changePassword(
    VaultSession session,
    String newPassword,
  ) async {
    final document = (await settings.document())!;
    final remote = await _readRemote();
    if (remote == null) throw const CloudUnreachable();
    await session.pull(remote: remote);
    // No pull after the change: the Drive file still has the old header, and pulling it would undo the new password.
    await session.changePassword(newPassword: newPassword);
    return _upload(session, document);
  }

  /// Null when the user cancels the file picker.
  Future<MergeOutcome?> mergeCopy(VaultSession session) async {
    final picked = await documents.pick();
    if (picked == null) return null;
    final changed = await session.mergeCopy(
      copy: await documents.read(picked.uri),
    );
    if (changed == 0) return const MergeOutcome(0, null);
    return MergeOutcome(changed, await save(session));
  }

  Future<CloudProblem?> restoreBackup(VaultSession session, String path) async {
    await session.restoreBackup(path: path);
    return save(session);
  }

  Future<Opened> unlockWithKey(Uint8List key) async {
    final session = await gateway.openWithKey(await _paths(), key);
    return _merge(session, await _readRemote());
  }

  Future<Opened> _merge(VaultSession session, Uint8List? remote) async {
    if (remote == null) return Opened(session, CloudProblem.unreachable);
    try {
      final pulled = await session.pull(remote: remote);
      if (pulled > 0 || await session.healedFromMirror() > 0) {
        await session.save();
      }
    } on BridgeError {
      return Opened(session, CloudProblem.incompatible);
    }
    return Opened(session);
  }

  Future<Uint8List?> _readRemote() async {
    final document = (await settings.document())!;
    try {
      return await documents.read(document.uri);
    } on NativeError {
      return null;
    }
  }

  Future<LocalPaths> _paths() async {
    final dir = await dirs.dataDir();
    var device = await settings.deviceId();
    if (device == null) {
      device = await gateway.newDeviceId();
      await settings.setDeviceId(device);
    }
    return LocalPaths(
      vaultPath: '$dir/vault.rvault',
      dataDir: dir,
      deviceId: device,
    );
  }

  Future<void> _replace(File file, Uint8List bytes) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  }

  Future<void> _dropLocal(LocalPaths paths) async {
    final local = File(paths.vaultPath);
    if (await local.exists()) await local.delete();
  }
}
