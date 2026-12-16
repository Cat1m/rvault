import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/bridge/vault_gateway.dart';
import '../../core/native/device.dart';
import '../../core/native/native_channel.dart';
import '../../core/native/vault_documents.dart';
import '../../core/settings/settings_store.dart';
import '../../rust/api/types.dart';
import '../../rust/api/vault.dart';

enum CloudProblem { unreachable, permissionLost, incompatible, uploadFailed }

class CloudUnreachable implements Exception {
  const CloudUnreachable();
}

class MergeOutcome {
  const MergeOutcome(this.changed, this.problem);

  final int changed;
  final CloudProblem? problem;
}

class SyncResult {
  const SyncResult(this.changed, this.problem);

  final int changed;
  final CloudProblem? problem;
}

typedef _Remote = ({Uint8List? bytes, CloudProblem? problem});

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
    await settings.setPendingUpload(true);
    return Opened(session, await _upload(session, document));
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
    await settings.setPendingUpload(false);
    await settings.setPendingHeader(false);
  }

  Future<Opened> unlockWithPassword(String password) async {
    final paths = await _paths();
    final read = await _readRemote();
    final remote = read.bytes;
    final local = File(paths.vaultPath);
    if (!await local.exists()) {
      if (remote == null || remote.isEmpty) throw const CloudUnreachable();
      await _replace(local, remote);
    }
    VaultSession session;
    try {
      session = await gateway.openWithPassword(paths, password);
    } on BridgeError catch (e) {
      if (e.kind != ErrorKind.wrongPasswordOrCorrupted ||
          remote == null ||
          remote.isEmpty) {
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
      await settings.setPendingHeader(false);
    }
    return _merge(session, read);
  }

  Future<Opened> unlockWithKey(Uint8List key) async {
    final session = await gateway.openWithKey(await _paths(), key);
    return _merge(session, await _readRemote());
  }

  Future<SyncResult> sync(VaultSession session) async =>
      _reconcile(session, await _readRemote());

  /// Null when the user cancels the file picker.
  Future<SyncResult?> relink(VaultSession session) async {
    final picked = await documents.pick();
    if (picked == null) return null;
    final previous = await settings.document();
    await settings.setDocument(picked);
    final result = await sync(session);
    if (result.problem == CloudProblem.incompatible) {
      await settings.setDocument(previous);
    }
    return result;
  }

  Future<CloudProblem?> save(VaultSession session) async {
    final document = (await settings.document())!;
    await settings.setPendingUpload(true);
    final read = await _readRemote();
    var problem = read.problem;
    final remote = read.bytes;
    if (remote != null && remote.isNotEmpty) {
      try {
        await _absorb(session, remote);
      } on BridgeError {
        problem = CloudProblem.incompatible;
      }
    }
    await session.save();
    if (problem != null) return problem;
    return _upload(session, document);
  }

  Future<CloudProblem?> changePassword(
    VaultSession session,
    String newPassword,
  ) async {
    final document = (await settings.document())!;
    final remote = (await _readRemote()).bytes;
    if (remote == null) throw const CloudUnreachable();
    if (remote.isNotEmpty) await session.pull(remote: remote);
    await settings.setPendingUpload(true);
    await settings.setPendingHeader(true);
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

  Future<Opened> _merge(VaultSession session, _Remote read) async {
    if (await session.healedFromMirror() > 0) {
      await settings.setPendingUpload(true);
    }
    final result = await _reconcile(session, read);
    return Opened(session, result.problem);
  }

  Future<SyncResult> _reconcile(VaultSession session, _Remote read) async {
    if (read.problem != null) return SyncResult(0, read.problem);
    final remote = read.bytes!;
    var changed = 0;
    if (remote.isNotEmpty) {
      try {
        changed = await _absorb(session, remote);
      } on BridgeError {
        return const SyncResult(0, CloudProblem.incompatible);
      }
    }
    final pending = await settings.pendingUpload();
    if (changed > 0 || pending) await session.save();
    if (!pending) return SyncResult(changed, null);
    final document = (await settings.document())!;
    return SyncResult(changed, await _upload(session, document));
  }

  // After a password change that is not on Drive yet, only the contents of the Drive file may be taken.
  Future<int> _absorb(VaultSession session, Uint8List remote) async =>
      await settings.pendingHeader()
      ? session.mergeCopy(copy: remote)
      : session.pull(remote: remote);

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
    await settings.setPendingUpload(false);
    await settings.setPendingHeader(false);
    return null;
  }

  Future<_Remote> _readRemote() async {
    final document = (await settings.document())!;
    try {
      return (bytes: await documents.read(document.uri), problem: null);
    } on NativeError catch (e) {
      final lost = e.kind == NativeErrorKind.permissionLost;
      return (
        bytes: null,
        problem: lost ? CloudProblem.permissionLost : CloudProblem.unreachable,
      );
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
