import 'package:version/version.dart';

class KuebikoConfig {
  final String appName;
  final Version appVersion;
  final Uri baseUrl;
  final String? apiKey;
  final String deviceName;
  final String? _userAgent;
  final Version libraryVersion = Version(0, 2, 0);

  /// Prefix of every endpoint path (`/v1/...`).
  final String apiPathVersion = 'v1';

  /// API version sent as `?version=...`; the server answers 426 if it does not match.
  final String apiVersion;

  KuebikoConfig({
    required this.appName,
    required this.appVersion,
    required this.baseUrl,
    required this.deviceName,
    this.apiKey,
    this.apiVersion = '0.1',
    String? userAgent
  }) : _userAgent = userAgent;

  KuebikoConfig copyWith({String? apiKey}) => KuebikoConfig(
      appName: appName,
      appVersion: appVersion,
      baseUrl: baseUrl,
      deviceName: deviceName,
      apiKey: apiKey ?? this.apiKey,
      apiVersion: apiVersion,
      userAgent: _userAgent
  );

  /// The User-Agent sent with every request. API keys are bound to it by the server
  /// (`/v1/devices` lists it as `client`).
  ///
  /// Browsers do not let a page set it. There, pass the User-Agent of the browser as
  /// `userAgent`, so that this device is found again when logging out.
  String get userAgent => _userAgent ?? _ascii(appName + '/' + appVersion.toString() +
      '(KuebikoDartClient/' + libraryVersion.toString() + ') / ' + deviceName);

  /// HTTP headers only take ASCII, names of devices may have more.
  static String _ascii(String text) {
    const Map<String, String> umlauts = {'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'Ä': 'Ae', 'Ö': 'Oe', 'Ü': 'Ue', 'ß': 'ss'};
    umlauts.forEach((from, to) => text = text.replaceAll(from, to));
    return text.replaceAll(RegExp(r'[^\x20-\x7E]'), '?').trim();
  }

  Uri generateApiUri(String endpoint, {Map<String, dynamic>? queryParameters}){
    Map<String, dynamic> query = {};
    queryParameters?.forEach((key, value) {
      if (value != null) {
        query[key] = value is Iterable ? value.map((e) => e.toString()).toList() : value.toString();
      }
    });
    query['version'] = apiVersion;

    String scheme;
    if (this.baseUrl.scheme == 'http' || this.baseUrl.scheme == 'https') {
      scheme = this.baseUrl.scheme;
    } else {
      scheme = 'https';
    }

    List<String> basePath = this.baseUrl.pathSegments.where((segment) => segment.isNotEmpty).toList();

    return Uri(
        scheme: scheme,
        host: this.baseUrl.host,
        path: '/' + [...basePath, apiPathVersion].join('/') + endpoint,
        port: this.baseUrl.hasPort ? this.baseUrl.port : null,
        queryParameters: query
    );
  }
}
