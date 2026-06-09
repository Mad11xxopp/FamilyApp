import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Lightweight HTTP wrapper for the Family Hub REST API.
///
/// Handles JSON encoding/decoding and JWT token attachment.
/// All methods throw [ApiException] on non-2xx responses so callers
/// can distinguish network failures from server errors.
class ApiClient {
  final String baseUrl;
  final Duration requestTimeout;
  String? _token;

  ApiClient({
    required this.baseUrl,
    this.requestTimeout = const Duration(seconds: 8),
  });

  /// Set the JWT token (obtained from /auth/login or /auth/signup).
  void setToken(String token) => _token = token;

  /// Clear the stored token (on logout).
  void clearToken() => _token = null;

  bool get hasToken => _token != null && _token!.isNotEmpty;

  Map<String, String> get _headers => {
    'content-type': 'application/json',
    if (_token != null) 'authorization': 'Bearer $_token',
  };

  // ── Generic HTTP verbs ───────────────────────────────────────

  Future<dynamic> get(String path) async {
    final uri = Uri.parse('$baseUrl$path');
    final response = await http
        .get(uri, headers: _headers)
        .timeout(requestTimeout);
    return _handleResponse(response);
  }

  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('$baseUrl$path');
    final response = await http
        .post(uri, headers: _headers, body: jsonEncode(body))
        .timeout(requestTimeout);
    return _handleResponse(response);
  }

  Future<dynamic> put(String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('$baseUrl$path');
    final response = await http
        .put(uri, headers: _headers, body: jsonEncode(body))
        .timeout(requestTimeout);
    return _handleResponse(response);
  }

  Future<dynamic> patch(String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('$baseUrl$path');
    final response = await http
        .patch(uri, headers: _headers, body: jsonEncode(body))
        .timeout(requestTimeout);
    return _handleResponse(response);
  }

  Future<dynamic> delete(String path) async {
    final uri = Uri.parse('$baseUrl$path');
    final response = await http
        .delete(uri, headers: _headers)
        .timeout(requestTimeout);
    return _handleResponse(response);
  }

  // ── Response handling ────────────────────────────────────────

  dynamic _handleResponse(http.Response response) {
    final body =
        response.body.isNotEmpty
            ? jsonDecode(response.body)
            : <String, dynamic>{};

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }

    final message =
        body is Map ? (body['error'] ?? 'Unknown error') : 'Unknown error';
    throw ApiException(response.statusCode, message.toString());
  }
}

/// Thrown when the backend returns a non-2xx status code.
class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}
