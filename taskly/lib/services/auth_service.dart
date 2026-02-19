import 'dart:convert';
import 'dart:async';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

class AuthService {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = "token";

  static Future<String?> getToken() => _storage.read(key: _tokenKey);

  static Future<void> logout() => _storage.delete(key: _tokenKey);

  static const _jsonHeaders = <String, String>{
    "Content-Type": "application/json",
    "Accept": "application/json",
  };

  static Future<Map<String, dynamic>> register({
    required String email,
    required String password,
  }) async {
    final res = await http
        .post(
          AppConfig.uri('/auth/register'),
          headers: _jsonHeaders,
          body: jsonEncode({
            "email": email.trim().toLowerCase(),
            "password": password,
          }),
        )
        .timeout(const Duration(seconds: 12));

    final data = _safeJson(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return data;

    throw Exception(data["error"] ?? "Error registrando.");
  }

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final res = await http
        .post(
          AppConfig.uri('/auth/login'),
          headers: _jsonHeaders,
          body: jsonEncode({
            "email": email.trim().toLowerCase(),
            "password": password,
          }),
        )
        .timeout(const Duration(seconds: 12));

    final data = _safeJson(res.body);

    if (res.statusCode >= 200 && res.statusCode < 300) {
      final token = data["token"];
      if (token is String && token.isNotEmpty) {
        await _storage.write(key: _tokenKey, value: token);
      }
      return data;
    }

    throw Exception(data["error"] ?? "Credenciales inválidas.");
  }

  static Future<Map<String, dynamic>> me() async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw Exception("No hay token guardado.");
    }

    final res = await http
        .get(
          AppConfig.uri('/auth/me'),
          headers: {
            "Authorization": "Bearer $token",
            "Accept": "application/json",
          },
        )
        .timeout(const Duration(seconds: 12));

    final data = _safeJson(res.body);

    if (res.statusCode >= 200 && res.statusCode < 300) return data;
    throw Exception(data["error"] ?? "Token inválido.");
  }

  static Map<String, dynamic> _safeJson(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {"data": decoded};
    } catch (_) {
      return {"raw": body};
    }
  }
}
