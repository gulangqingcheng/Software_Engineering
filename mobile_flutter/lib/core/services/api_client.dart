import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../constants/app_constants.dart';
import 'local_storage_service.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiRawResponse {
  const ApiRawResponse({required this.statusCode, required this.body});

  final int statusCode;
  final Map<String, dynamic> body;
}

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  final http.Client _client = http.Client();
  final LocalStorageService _storage = LocalStorageService.instance;

  String get _baseUrl => AppConstants.apiBaseUrl;

  Future<ApiRawResponse> getRaw(
    String path, {
    bool authenticated = true,
  }) async {
    final response = await _client.get(
      Uri.parse(_resolveUrl(path)),
      headers: _headers(authenticated: authenticated),
    );
    return ApiRawResponse(
      statusCode: response.statusCode,
      body: _decodeBody(response.bodyBytes),
    );
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    bool authenticated = true,
  }) async {
    final raw = await getRaw(path, authenticated: authenticated);
    if (authenticated && raw.statusCode == 401 && await _refreshAccessToken()) {
      final retryRaw = await getRaw(path, authenticated: authenticated);
      return _ensureSuccess(retryRaw);
    }
    return _ensureSuccess(raw);
  }

  Future<Uint8List> getBytes(String path, {bool authenticated = true}) async {
    final headers = _headers(authenticated: authenticated, isJson: false)
      ..['Accept'] = '*/*';
    final response = await _client.get(
      Uri.parse(_resolveUrl(path)),
      headers: headers,
    );
    if (authenticated &&
        response.statusCode == 401 &&
        await _refreshAccessToken()) {
      final retryHeaders = _headers(authenticated: authenticated, isJson: false)
        ..['Accept'] = '*/*';
      final retryResponse = await _client.get(
        Uri.parse(_resolveUrl(path)),
        headers: retryHeaders,
      );
      return _ensureBytesSuccess(retryResponse);
    }
    return _ensureBytesSuccess(response);
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final response = await _client.post(
      Uri.parse(_resolveUrl(path)),
      headers: _headers(authenticated: authenticated),
      body: jsonEncode(body ?? <String, dynamic>{}),
    );
    final raw = ApiRawResponse(
      statusCode: response.statusCode,
      body: _decodeBody(response.bodyBytes),
    );
    if (authenticated && raw.statusCode == 401 && await _refreshAccessToken()) {
      final retryResponse = await _client.post(
        Uri.parse(_resolveUrl(path)),
        headers: _headers(authenticated: authenticated),
        body: jsonEncode(body ?? <String, dynamic>{}),
      );
      return _ensureSuccess(
        ApiRawResponse(
          statusCode: retryResponse.statusCode,
          body: _decodeBody(retryResponse.bodyBytes),
        ),
      );
    }
    return _ensureSuccess(raw);
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    final response = await _client.put(
      Uri.parse(_resolveUrl(path)),
      headers: _headers(authenticated: authenticated),
      body: jsonEncode(body ?? <String, dynamic>{}),
    );
    final raw = ApiRawResponse(
      statusCode: response.statusCode,
      body: _decodeBody(response.bodyBytes),
    );
    if (authenticated && raw.statusCode == 401 && await _refreshAccessToken()) {
      final retryResponse = await _client.put(
        Uri.parse(_resolveUrl(path)),
        headers: _headers(authenticated: authenticated),
        body: jsonEncode(body ?? <String, dynamic>{}),
      );
      return _ensureSuccess(
        ApiRawResponse(
          statusCode: retryResponse.statusCode,
          body: _decodeBody(retryResponse.bodyBytes),
        ),
      );
    }
    return _ensureSuccess(raw);
  }

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    bool authenticated = true,
  }) async {
    final response = await _client.delete(
      Uri.parse(_resolveUrl(path)),
      headers: _headers(authenticated: authenticated),
    );
    final raw = ApiRawResponse(
      statusCode: response.statusCode,
      body: _decodeBody(response.bodyBytes),
    );
    if (authenticated && raw.statusCode == 401 && await _refreshAccessToken()) {
      final retryResponse = await _client.delete(
        Uri.parse(_resolveUrl(path)),
        headers: _headers(authenticated: authenticated),
      );
      return _ensureSuccess(
        ApiRawResponse(
          statusCode: retryResponse.statusCode,
          body: _decodeBody(retryResponse.bodyBytes),
        ),
      );
    }
    return _ensureSuccess(raw);
  }

  Future<Map<String, dynamic>> postMultipartJson(
    String path, {
    required String filePath,
    required String fieldName,
    required MediaType contentType,
    Map<String, String>? fields,
  }) async {
    final request = http.MultipartRequest('POST', Uri.parse(_resolveUrl(path)))
      ..headers.addAll(_headers(authenticated: true, isJson: false))
      ..fields.addAll(fields ?? <String, String>{})
      ..files.add(
        await http.MultipartFile.fromPath(
          fieldName,
          filePath,
          contentType: contentType,
        ),
      );
    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    return _ensureSuccess(
      ApiRawResponse(
        statusCode: response.statusCode,
        body: _decodeBody(response.bodyBytes),
      ),
    );
  }

  Map<String, String> _headers({
    required bool authenticated,
    bool isJson = true,
  }) {
    final headers = <String, String>{'Accept': 'application/json'};
    if (isJson) {
      headers['Content-Type'] = 'application/json';
    }
    if (authenticated) {
      final token = _storage.getString(AppConstants.accessTokenKey);
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Map<String, dynamic> _ensureSuccess(ApiRawResponse response) {
    final data = response.body;
    final message = _extractMessage(data);

    if (response.statusCode >= 400) {
      throw ApiException(message, statusCode: response.statusCode);
    }

    if (data.containsKey('code') && data['code'] != 200 && data['code'] != 0) {
      throw ApiException(message, statusCode: response.statusCode);
    }

    return data;
  }

  Uint8List _ensureBytesSuccess(http.Response response) {
    if (response.statusCode < 400) {
      return response.bodyBytes;
    }
    try {
      final body = _decodeBody(response.bodyBytes);
      throw ApiException(
        _extractMessage(body),
        statusCode: response.statusCode,
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('文件下载失败，请稍后重试', statusCode: response.statusCode);
    }
  }

  Map<String, dynamic> _decodeBody(List<int> bytes) {
    if (bytes.isEmpty) {
      return <String, dynamic>{};
    }
    final decoded = utf8.decode(bytes);
    if (decoded.isEmpty) {
      return <String, dynamic>{};
    }
    final jsonBody = jsonDecode(decoded);
    if (jsonBody is Map<String, dynamic>) {
      return jsonBody;
    }
    return <String, dynamic>{'data': jsonBody};
  }

  String _extractMessage(Map<String, dynamic> body) {
    final message = body['message'];
    final detail = body['detail'];
    if (message is String && message.isNotEmpty) {
      return message;
    }
    if (detail is String && detail.isNotEmpty) {
      return detail;
    }
    if (detail is List && detail.isNotEmpty) {
      return detail.first.toString();
    }
    if (detail is Map && detail.isNotEmpty) {
      return detail.values.first.toString();
    }
    return '请求失败，请稍后重试';
  }

  Future<bool> _refreshAccessToken() async {
    final refreshToken = _storage.getString(AppConstants.refreshTokenKey);
    if (refreshToken == null || refreshToken.isEmpty) {
      return false;
    }

    try {
      final response = await _client.post(
        Uri.parse(_resolveUrl('/api/v1/auth/refresh')),
        headers: _headers(authenticated: false),
        body: jsonEncode(<String, dynamic>{'refresh_token': refreshToken}),
      );
      final raw = ApiRawResponse(
        statusCode: response.statusCode,
        body: _decodeBody(response.bodyBytes),
      );
      if (raw.statusCode >= 400) {
        return false;
      }
      final data = raw.body['data'];
      if (data is! Map<String, dynamic>) {
        return false;
      }
      final accessToken = data['access_token'] as String? ?? '';
      final newRefreshToken = data['refresh_token'] as String? ?? refreshToken;
      if (accessToken.isEmpty) {
        return false;
      }
      await _storage.setString(AppConstants.accessTokenKey, accessToken);
      await _storage.setString(AppConstants.refreshTokenKey, newRefreshToken);
      return true;
    } catch (_) {
      return false;
    }
  }

  String _resolveUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    if (path.startsWith('/')) {
      return '$_baseUrl$path';
    }
    return '$_baseUrl/$path';
  }
}
