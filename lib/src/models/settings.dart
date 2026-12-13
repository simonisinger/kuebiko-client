import 'package:dio/dio.dart';

import '../exception/no_parameter_exception.dart';
import '../json.dart';
import '../kuebiko_http_client.dart';
import '../interfaces/user.dart';
import 'book_hints.dart';
import 'mysql_config.dart';
import 'redis_config.dart';
import 'review.dart';
import 'server_settings.dart';
import 'smtp_config.dart';
import 'task.dart';

/// Links to the manual (German / English) and the API documentation (Swagger UI) of a server.
class DocumentationLinks {
  final Uri de;
  final Uri en;
  final Uri api;

  DocumentationLinks({required this.de, required this.en, required this.api});

  factory DocumentationLinks.fromJson(Map json) => DocumentationLinks(
      de: Uri.parse(json['de'].toString()),
      en: Uri.parse(json['en'].toString()),
      api: Uri.parse(json['api'].toString())
  );
}

/// `GET /v1/status`
class ServerStatus {
  /// `Setup`, `Running` or `Maintenance`
  final String state;

  /// Whether the first setup (`POST /v1/setup`) is done.
  final bool? setup;
  final String? version;
  final DocumentationLinks? docs;

  /// Where `mysql` and `redis` are set: `environment`, `api` or null if they are still missing.
  final Map<String, String?> connections;

  ServerStatus({required this.state, this.setup, this.version, this.docs, this.connections = const {}});

  factory ServerStatus.fromJson(Map json) => ServerStatus(
      state: json['state'].toString(),
      setup: json['setup'] is bool ? json['setup'] : null,
      version: json['version']?.toString(),
      docs: json['docs'] is Map ? DocumentationLinks.fromJson(json['docs']) : null,
      connections: json['connections'] is Map
          ? (json['connections'] as Map).map((key, value) => MapEntry(key.toString(), value?.toString()))
          : const {}
  );
}

class Settings {
  final KuebikoHttpClient _httpClient;

  Settings(this._httpClient);

  /// Returns the state of the server (`Setup`, `Running` or `Maintenance`).
  static Future<String> status(KuebikoHttpClient httpClient) async =>
      (await serverStatus(httpClient)).state;

  static Future<ServerStatus> serverStatus(KuebikoHttpClient httpClient) async {
    Uri uri = httpClient.config.generateApiUri('/status');
    Response res = await httpClient.get(uri);
    return ServerStatus.fromJson(jsonBody(res));
  }

  /// Returns the URL of the API documentation (Swagger UI), see [documentationLinks].
  static Future<Uri> docs(KuebikoHttpClient httpClient) async =>
      (await documentationLinks(httpClient)).api;

  /// Returns the links to the manual and the API documentation.
  static Future<DocumentationLinks> documentationLinks(KuebikoHttpClient httpClient) async {
    ServerStatus status = await serverStatus(httpClient);
    if (status.docs != null) {
      return status.docs!;
    }
    Uri uri = httpClient.config.generateApiUri('/docs');
    Response res = await httpClient.get(uri);
    return DocumentationLinks.fromJson(jsonBody(res)['manual']);
  }

  /// Returns the OpenAPI definition of the server.
  static Future<Map<String, dynamic>> apiSpecification(KuebikoHttpClient httpClient) async {
    Uri uri = httpClient.config.generateApiUri('/docs');
    Response res = await httpClient.get(uri);
    return (jsonBody(res)['doc'] as Map).cast<String, dynamic>();
  }

  /// Admin: returns the server settings as sent by the server (secrets masked);
  /// `smtp` is converted to a [SmtpConfig]. See [getServerSettings].
  Future<Map<String, dynamic>> get() async {
    Uri uri = _httpClient.config.generateApiUri('/settings');
    Response res = await _httpClient.get(uri);
    Map<String, dynamic> settings = Map.of((jsonBody(res)['settings'] as Map? ?? {}).cast<String, dynamic>());
    if (settings['smtp'] is Map) {
      settings['smtp'] = SmtpConfig.fromJson(settings['smtp']);
    }
    return settings;
  }

  /// Admin: returns the server settings (secrets masked).
  Future<ServerSettings> getServerSettings() async {
    Uri uri = _httpClient.config.generateApiUri('/settings');
    Response res = await _httpClient.get(uri);
    return ServerSettings.fromJson(jsonBody(res)['settings'] ?? {});
  }

  /// Admin: changes the given settings only and returns the new settings.
  Future<ServerSettings> update({
    Uri? url,
    SmtpConfig? smtpConfig,
    int? scanInterval,
    String? anilistToken,
    String? googleBooksKey,
    List<MetadataProvider>? providerOrder,
    double? matchThreshold,
    bool? metadataReview,
    bool? keepOriginal,
    int? conversionTtl,
    MysqlConfig? mysqlConfig,
    RedisConfig? redisConfig
  }) async {
    Map<String, dynamic> settings = ServerSettings(
        url: url,
        smtp: smtpConfig,
        scanInterval: scanInterval,
        anilistToken: anilistToken,
        googleBooksKey: googleBooksKey,
        providerOrder: providerOrder,
        matchThreshold: matchThreshold,
        metadataReview: metadataReview,
        keepOriginal: keepOriginal,
        conversionTtl: conversionTtl
    ).toJson();
    if (mysqlConfig != null) {
      settings['mysql'] = mysqlConfig.toJson();
    }
    if (redisConfig != null) {
      settings['redis'] = redisConfig.toJson();
    }
    if (settings.isEmpty) {
      throw NoParameterException();
    }

    Uri uri = _httpClient.config.generateApiUri('/settings');
    Response res = await _httpClient.post(uri, data: settings);
    return ServerSettings.fromJson(jsonBody(res)['settings'] ?? {});
  }

  /// First setup: creates the first admin ([adminUser] with [adminPassword]) and stores the settings.
  /// Needs the token printed by `php artisan init` as [setupToken] (or as API key of the config).
  /// The server needs [mysqlConfig] and [redisConfig] unless it was started with these connections.
  /// `connections` of [serverStatus] tells: `environment` means they must not be sent.
  /// Returns the id of the admin.
  static Future<int> setup({
    required KuebikoHttpClient httpClient,
    SmtpConfig? smtpConfig,
    MysqlConfig? mysqlConfig,
    RedisConfig? redisConfig,
    int? scanInterval,
    required Uri url,
    String? anilistToken,
    required User adminUser,
    required String adminPassword,
    String? adminAnilistName,
    String? adminAnilistToken,
    String? setupToken,
    ServerSettings? settings
  }) async {
    Uri uri = httpClient.config.generateApiUri('/setup');

    Map<String, dynamic> anilist = withoutNulls({'name': adminAnilistName, 'token': adminAnilistToken});
    Map<String, dynamic> admin = {
      'email': adminUser.email,
      'name': adminUser.name,
      'password': adminPassword,
      if (anilist.isNotEmpty) 'anilist': anilist
    };

    Response res = await httpClient.post(
        uri,
        headers: setupToken == null ? null : {'X-API-Key': setupToken},
        data: {
          ...?settings?.toJson(),
          ...ServerSettings(smtp: smtpConfig, scanInterval: scanInterval, anilistToken: anilistToken).toJson(),
          if (mysqlConfig != null) 'mysql': mysqlConfig.toJson(),
          if (redisConfig != null) 'redis': redisConfig.toJson(),
          'url': url.toString(),
          'admin': admin
        }
    );
    return toInt(jsonBody(res)['user']) ?? 0;
  }

  /// Processing jobs; admins see all jobs, users their own.
  Future<List<Task>> tasks({TaskState state = TaskState.active, JobType? type, int? limit}) async {
    Uri uri = _httpClient.config.generateApiUri(
        '/tasks',
        queryParameters: {
          'state': state.name,
          'type': type?.value,
          'limit': limit
        }
    );
    Response res = await _httpClient.get(uri);
    List tasksRaw = jsonBody(res)['tasks'] ?? [];
    return tasksRaw.map((e) => Task.fromJson(e)).toList();
  }

  /// A single job, e.g. the import job of an upload.
  Future<Task> task(String id) async {
    Response res = await _httpClient.get(_httpClient.config.generateApiUri('/tasks/' + id));
    return Task.fromJson(jsonBody(res)['task']);
  }

  /// Runs a failed job again (owner or admin).
  Future<Task> retryTask(String id) async {
    Response res = await _httpClient.post(_httpClient.config.generateApiUri('/tasks/' + id + '/retry'));
    return Task.fromJson(jsonBody(res)['task']);
  }

  /// Admin: jobs waiting for a decision, oldest first.
  Future<List<Review>> reviews({JobType? type}) async {
    Uri uri = _httpClient.config.generateApiUri('/review', queryParameters: {'type': type?.value});
    Response res = await _httpClient.get(uri);
    List reviewsRaw = jsonBody(res)['reviews'] ?? [];
    return reviewsRaw.map((e) => Review.fromJson(e)).toList();
  }

  /// Admin: decides a review. [ReviewAction.retry] puts the job back into the queue with the
  /// decision and corrected metadata ([meta]); [ReviewAction.reject] fails it and deletes the upload.
  Future<Task> decideReview(
      String id,
      ReviewAction action,
      {PdfMode? pdfMode, int? candidate, String? comment, BookHints? meta}
  ) async {
    Uri uri = _httpClient.config.generateApiUri('/review/' + id);
    Response res = await _httpClient.post(
        uri,
        data: withoutNulls({
          'action': action.name,
          'pdf_mode': pdfMode?.name,
          'candidate': candidate,
          'comment': comment,
          ...?meta?.toMap()
        })
    );
    return Task.fromJson(jsonBody(res)['task']);
  }
}
