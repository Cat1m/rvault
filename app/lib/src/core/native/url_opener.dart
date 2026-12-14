import 'package:url_launcher/url_launcher.dart';

abstract interface class UrlOpener {
  Future<bool> open(Uri url);
}

class ExternalUrlOpener implements UrlOpener {
  @override
  Future<bool> open(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);
}
