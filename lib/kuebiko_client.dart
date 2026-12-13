library kuebiko_client;

import 'dart:async';

import 'src/caches/cache_controller.dart';
import 'src/interfaces/cache_controller.dart';
import 'src/interfaces/user.dart';
import 'src/kuebiko_config.dart';
import 'src/kuebiko_http_client.dart';
import 'src/models/mysql_config.dart';
import 'src/models/redis_config.dart';
import 'src/models/server_settings.dart';
import 'src/models/settings.dart';
import 'src/models/smtp_config.dart';
import 'src/models/user.dart';
export 'src/models/user.dart' show KuebikoUser;
export 'src/models/book.dart' show KuebikoBook;
export 'src/kuebiko_config.dart' show KuebikoConfig;
export 'src/models/library.dart' show KuebikoLibrary;
export 'src/models/series.dart' show KuebikoSeries;
export 'src/models/settings.dart' show Settings, ServerStatus, DocumentationLinks;
export 'src/models/server_settings.dart';
export 'src/models/smtp_config.dart';
export 'src/models/progress.dart' show Progress;
export 'src/models/task.dart';
export 'src/models/review.dart';
export 'src/models/conversion.dart';
export 'src/models/book_meta.dart' show BookMeta;
export 'src/models/book_hints.dart' show BookHints;
export 'src/models/mysql_config.dart' show MysqlConfig;
export 'src/models/redis_config.dart' show RedisConfig;
export 'src/models/device.dart' show Device;
export 'src/models/download.dart';
export 'src/models/client.dart';
export 'src/models/upload.dart';
export 'src/interfaces/book.dart';
export 'src/interfaces/cache_controller.dart';
export 'src/interfaces/library.dart';
export 'src/interfaces/library_cache.dart';
export 'src/interfaces/series_cache.dart';
export 'src/interfaces/user.dart';
export 'src/interfaces/client.dart';
export 'src/interfaces/series.dart';
export 'src/exception/client_upgrade_needed_exception.dart';
export 'src/exception/conflict_exception.dart';
export 'src/exception/file_not_found_exception.dart';
export 'src/exception/format_not_allowed_exception.dart';
export 'src/exception/job_failed_exception.dart';
export 'src/exception/no_smtp_password_exception.dart';
export 'src/exception/invalid_key_exception.dart';
export 'src/exception/missing_key_exception.dart';
export 'src/exception/no_parameter_exception.dart';
export 'src/exception/server_maintenance_exception.dart';
export 'src/exception/server_upgrade_needed_exception.dart';
export 'src/exception/validation_exception.dart';

/// First setup of a server. Needs the token printed by `php artisan init` (or SETUP_TOKEN) as
/// [setupToken] or as API key of [config]. Creates the first administrator and stores the
/// settings. [mysqlConfig] and [redisConfig] are needed unless the server was started with these
/// connections (see `ServerStatus.connections`). Returns the id of the administrator.
Future<int> setup({
  required KuebikoConfig config,
  SmtpConfig? smtpConfig,
  MysqlConfig? mysqlConfig,
  RedisConfig? redisConfig,
  int? scanInterval,
  required Uri url,
  String? anilistToken,
  required String adminUsername,
  required String adminEmail,
  required String adminPassword,
  String? adminAnilistName,
  String? adminAnilistToken,
  String? setupToken,
  ServerSettings? settings
}) async {
  KuebikoHttpClient httpClient = KuebikoHttpClient(config);
  CacheController cacheController = KuebikoCacheController(httpClient);
  KuebikoUser adminUser = KuebikoUser(
      0,
      adminUsername,
      adminEmail,
      [User.roleAdmin],
      httpClient,
      cacheController
  );
  try {
    return await Settings.setup(
        httpClient: httpClient,
        smtpConfig: smtpConfig,
        mysqlConfig: mysqlConfig,
        redisConfig: redisConfig,
        scanInterval: scanInterval,
        url: url,
        anilistToken: anilistToken,
        adminUser: adminUser,
        adminPassword: adminPassword,
        adminAnilistName: adminAnilistName,
        adminAnilistToken: adminAnilistToken,
        setupToken: setupToken,
        settings: settings
    );
  } finally {
    httpClient.close();
  }
}
