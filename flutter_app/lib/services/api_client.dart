import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../core/constants/app_constants.dart';

class ApiException implements Exception {
  final int statusCode;
  final String code;
  final String service;
  final String message;

  ApiException({
    required this.statusCode,
    required this.code,
    this.service = '',
    required this.message,
  });

  bool get isConfigurationRequired => code == 'configuration_required';

  @override
  String toString() => message;
}

class ApiClient {
  String? accessToken;
  final http.Client _client;

  ApiClient({http.Client? client, this.accessToken}) : _client = client ?? http.Client();

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = AppConstants.apiBaseUrl.replaceAll(RegExp(r'/$'), '');
    final full = '$base$path';
    return Uri.parse(full).replace(queryParameters: query);
  }

  Map<String, String> _headers({bool jsonBody = true}) {
    final map = <String, String>{};
    if (jsonBody) map['Content-Type'] = 'application/json';
    if (accessToken != null && accessToken!.isNotEmpty) {
      map['Authorization'] = 'Bearer $accessToken';
    }
    return map;
  }

  Future<dynamic> get(String path, {Map<String, String>? query, Duration timeout = const Duration(seconds: 20)}) async {
    try {
      final resp = await _client.get(_uri(path, query), headers: _headers()).timeout(timeout);
      return _handleResponse(resp);
    } on TimeoutException {
      throw ApiException(statusCode: 408, code: 'timeout', message: 'Request timed out. Please try again.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        statusCode: 0,
        code: 'network_error',
        message: 'Could not reach Kisan Sarthi server at ${AppConstants.apiBaseUrl}.',
      );
    }
  }

  Future<dynamic> post(String path, {Object? body, Duration timeout = const Duration(seconds: 35)}) async {
    try {
      final resp = await _client
          .post(
            _uri(path),
            headers: _headers(),
            body: body == null ? null : jsonEncode(body),
          )
          .timeout(timeout);
      return _handleResponse(resp);
    } on TimeoutException {
      throw ApiException(statusCode: 408, code: 'timeout', message: 'Request timed out. Please try again.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        statusCode: 0,
        code: 'network_error',
        message: 'Could not reach Kisan Sarthi server at ${AppConstants.apiBaseUrl}.',
      );
    }
  }

  Future<dynamic> patch(String path, {Object? body}) async {
    try {
      final resp = await _client
          .patch(_uri(path), headers: _headers(), body: body == null ? null : jsonEncode(body))
          .timeout(const Duration(seconds: 20));
      return _handleResponse(resp);
    } on TimeoutException {
      throw ApiException(statusCode: 408, code: 'timeout', message: 'Request timed out.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(statusCode: 0, code: 'network_error', message: 'Network error while updating data.');
    }
  }

  Future<void> delete(String path) async {
    try {
      final resp = await _client.delete(_uri(path), headers: _headers()).timeout(const Duration(seconds: 20));
      _handleResponse(resp);
    } on TimeoutException {
      throw ApiException(statusCode: 408, code: 'timeout', message: 'Request timed out.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(statusCode: 0, code: 'network_error', message: 'Network error while deleting data.');
    }
  }

  Future<dynamic> postMultipart(
    String path, {
    required Map<String, String> fields,
    required Uint8List fileBytes,
    required String filename,
    String fileField = 'image',
    String mimeType = 'image/jpeg',
    Duration timeout = const Duration(seconds: 45),
  }) async {
    try {
      final req = http.MultipartRequest('POST', _uri(path));
      if (accessToken != null && accessToken!.isNotEmpty) {
        req.headers['Authorization'] = 'Bearer $accessToken';
      }
      req.fields.addAll(fields);
      final parts = mimeType.split('/');
      req.files.add(
        http.MultipartFile.fromBytes(
          fileField,
          fileBytes,
          filename: filename,
          contentType: parts.length == 2 ? MediaType(parts[0], parts[1]) : null,
        ),
      );
      final streamed = await req.send().timeout(timeout);
      final resp = await http.Response.fromStream(streamed);
      return _handleResponse(resp);
    } on TimeoutException {
      throw ApiException(statusCode: 408, code: 'timeout', message: 'Image upload/analysis timed out.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        statusCode: 0,
        code: 'network_error',
        message: 'Could not reach Kisan Sarthi server for image upload.',
      );
    }
  }

  dynamic _handleResponse(http.Response resp) {
    if (resp.statusCode >= 200 && resp.statusCode < 300 && resp.statusCode != 202) {
      if (resp.body.isEmpty) return {};
      return jsonDecode(resp.body);
    }

    String code = 'api_error';
    String service = '';
    String message = 'Request failed (${resp.statusCode}).';
    try {
      final parsed = jsonDecode(resp.body);
      if (parsed is Map<String, dynamic>) {
        final detail = parsed['detail'];
        if (detail is Map<String, dynamic>) {
          code = (detail['code'] ?? code).toString();
          service = (detail['service'] ?? '').toString();
          message = (detail['message'] ?? message).toString();
        } else if (detail != null) {
          message = detail.toString();
        } else if (parsed['message'] != null) {
          message = parsed['message'].toString();
        }
      }
    } catch (_) {}

    throw ApiException(
      statusCode: resp.statusCode,
      code: code,
      service: service,
      message: message,
    );
  }
}
