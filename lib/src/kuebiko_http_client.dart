import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:kuebiko_client/src/exception/client_upgrade_needed_exception.dart';
import 'package:kuebiko_client/src/exception/conflict_exception.dart';
import 'package:kuebiko_client/src/exception/file_not_found_exception.dart';
import 'package:kuebiko_client/src/exception/invalid_key_exception.dart';
import 'package:kuebiko_client/src/exception/missing_key_exception.dart';
import 'package:kuebiko_client/src/exception/server_maintenance_exception.dart';
import 'package:kuebiko_client/src/exception/server_upgrade_needed_exception.dart';
import 'package:kuebiko_client/src/exception/validation_exception.dart';
import 'package:kuebiko_client/src/kuebiko_config.dart';
import 'package:kuebiko_client/src/models/download.dart';
import 'package:version/version.dart';

class KuebikoHttpClient {
  /// Browsers refuse to set the User-Agent.
  static const bool _isWeb = bool.fromEnvironment('dart.library.js_interop');

  final KuebikoConfig config;
  late final Dio _dio;

  KuebikoHttpClient(this.config) {
    _dio = Dio();

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (!_isWeb) {
            options.headers['User-Agent'] = config.userAgent;
          }
          options.headers['Accept'] ??= 'application/json';
          if (config.apiKey != null && !options.headers.containsKey('X-API-Key')) {
            options.headers['X-API-Key'] = config.apiKey!;
          }
          handler.next(options);
        },
      ),
    );
  }

  Map _errorBody(DioException error) {
    dynamic data = error.response?.data;
    try {
      if (data is Map) {
        return data;
      }
      if (data is List<int>) {
        data = utf8.decode(data);
      }
      if (data is String && data.isNotEmpty) {
        dynamic decoded = jsonDecode(data);
        if (decoded is Map) {
          return decoded;
        }
      }
    } catch (_) {
      // no JSON body (e.g. streamed or binary responses)
    }
    return {};
  }

  void _errorCheck(DioException error) {
    final statusCode = error.response?.statusCode;
    if (statusCode == null) {
      return;
    }
    final Map body = _errorBody(error);
    final String? message = body['message']?.toString();
    switch (statusCode) {
      case 401:
        throw MissingKeyException();
      case 403:
        throw InvalidKeyException();
      case 404:
        throw FileNotFoundException();
      case 409:
        throw ConflictException(message);
      case 422:
        throw ValidationException(message);
      case 426:
        // The body only carries the server (app) version; a higher one means the client is outdated.
        try {
          Version own = Version.parse(config.apiVersion);
          Version server = Version.parse(body['version'].toString().replaceAll('v', ''));
          if (own > server) {
            throw ServerUpgradeNeededException();
          }
        } on ServerUpgradeNeededException {
          rethrow;
        } catch (_) {
          // unknown version format
        }
        throw ClientUpgradeNeededException();
      case 503:
        throw ServerMaintenanceModeException();
    }
  }

  Future<Response> get(Uri url, {Map<String, String>? headers}) async {
    try {
      return await _dio.get(
        url.toString(),
        options: Options(headers: headers),
      );
    } on DioException catch (e) {
      _errorCheck(e);
      rethrow;
    }
  }

  Future<Uint8List> getBytes(Uri url, {Map<String, String>? headers}) async {
    try {
      final response = await _dio.get<List<int>>(
        url.toString(),
        options: Options(headers: headers, responseType: ResponseType.bytes),
      );
      final data = response.data ?? [];
      return data is Uint8List ? data : Uint8List.fromList(data);
    } on DioException catch (e) {
      _errorCheck(e);
      rethrow;
    }
  }

  Future<KuebikoDownload> getFile(Uri url, {Map<String, String>? headers}) async {
    try {
      final response = await _dio.get<ResponseBody>(
        url.toString(),
        options: Options(
          headers: headers,
          responseType: ResponseType.stream,
        ),
      );
      return KuebikoDownload(
        stream: response.data!.stream,
        length: int.tryParse(response.headers.value('content-length') ?? '') ?? 0,
        filename: _filename(response.headers.value('content-disposition')),
      );
    } on DioException catch (e) {
      _errorCheck(e);
      rethrow;
    }
  }

  static String? _filename(String? contentDisposition) {
    if (contentDisposition == null) {
      return null;
    }
    RegExpMatch? encoded = RegExp(r"filename\*=(?:UTF-8'')?([^;]+)", caseSensitive: false).firstMatch(contentDisposition);
    if (encoded != null) {
      return Uri.decodeComponent(encoded.group(1)!.trim().replaceAll('"', ''));
    }
    RegExpMatch? plain = RegExp(r'filename="?([^";]+)"?', caseSensitive: false).firstMatch(contentDisposition);
    return plain?.group(1)?.trim();
  }

  Future<Response> post(Uri url,
      {Map<String, String>? headers, dynamic data}) async {
    try {
      return await _dio.post(
        url.toString(),
        data: data,
        options: Options(headers: headers),
      );
    } on DioException catch (e) {
      _errorCheck(e);
      rethrow;
    }
  }

  Future<Response> put(Uri url,
      {Map<String, String>? headers, dynamic data}) async {
    try {
      return await _dio.put(
        url.toString(),
        data: data,
        options: Options(headers: headers),
      );
    } on DioException catch (e) {
      _errorCheck(e);
      rethrow;
    }
  }

  Future<Response> patch(Uri url,
      {Map<String, String>? headers, dynamic data}) async {
    try {
      return await _dio.patch(
        url.toString(),
        data: data,
        options: Options(headers: headers),
      );
    } on DioException catch (e) {
      _errorCheck(e);
      rethrow;
    }
  }

  Future<Response> delete(Uri url,
      {Map<String, String>? headers, dynamic data}) async {
    try {
      return await _dio.delete(
        url.toString(),
        data: data,
        options: Options(headers: headers),
      );
    } on DioException catch (e) {
      _errorCheck(e);
      rethrow;
    }
  }

  Future<Response> uploadWithProgress(
    String url,
    FormData formData, {
    Map<String, String>? headers,
    required void Function(int sent, int total) onSendProgress,
  }) async {
    try {
      return await _dio.post(
        url,
        data: formData,
        options: Options(headers: headers),
        onSendProgress: onSendProgress,
      );
    } on DioException catch (e) {
      _errorCheck(e);
      rethrow;
    }
  }

  void close() {
    _dio.close();
  }
}
