import 'dart:typed_data';

import 'native_channel.dart';

class VaultDocument {
  const VaultDocument({required this.uri, required this.name});

  final String uri;
  final String name;
}

abstract interface class VaultDocuments {
  Future<VaultDocument?> pick();
  Future<VaultDocument?> create(String suggestedName);
  Future<Uint8List> read(String uri);
  Future<void> write(String uri, Uint8List bytes);
}

class SafVaultDocuments implements VaultDocuments {
  @override
  Future<VaultDocument?> pick() => _document('saf.pick');

  @override
  Future<VaultDocument?> create(String suggestedName) =>
      _document('saf.create', {'name': suggestedName});

  @override
  Future<Uint8List> read(String uri) async =>
      (await invokeNative<Uint8List>('saf.read', {'uri': uri}))!;

  @override
  Future<void> write(String uri, Uint8List bytes) =>
      invokeNative<void>('saf.write', {'uri': uri, 'bytes': bytes});

  Future<VaultDocument?> _document(
    String method, [
    Map<String, Object?>? args,
  ]) async {
    final map = await invokeNative<Map<Object?, Object?>>(method, args);
    if (map == null) return null;
    return VaultDocument(
      uri: map['uri']! as String,
      name: map['name']! as String,
    );
  }
}
