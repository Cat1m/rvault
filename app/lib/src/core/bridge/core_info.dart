import '../../rust/api/tools.dart';

abstract interface class CoreInfo {
  Future<String> version();
}

class BridgeCoreInfo implements CoreInfo {
  @override
  Future<String> version() => bridgeVersion();
}
