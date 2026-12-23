import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

class ApiService {
  static const _tokenKey = 'auth_token';

  /// Simpan token ke SharedPreferences
  static Future<void> _saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  /// Ambil token dari SharedPreferences
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  /// Hapus token (logout lokal)
  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  /// Login -> /api/login
  static Future<bool> login(String email, String password) async {
    final uri = Uri.parse('${Config.baseUrl}/api/login');
    final res = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(
          {'email': email, 'password': password, 'device_name': 'mobile'}),
    );

    if (res.statusCode == 200) {
      final body = jsonDecode(res.body);
      // final token = body['token'];
      final token = body['data']?['token'];
      if (token is String && token.isNotEmpty) {
        await _saveToken(token);
        return true;
      }
    }
    return false;
  }

  /// Logout ke server (jika token ada) lalu bersihkan lokal
  static Future<void> logout() async {
    final token = await getToken();
    if (token != null) {
      final uri = Uri.parse('${Config.baseUrl}/api/logout');
      await http.post(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      );
    }
    await clearToken();
  }

  /// Validasi token via /api/me (200 = valid)
  static Future<bool> validateToken() async {
    final token = await getToken();
    if (token == null) return false;

    final uri = Uri.parse('${Config.baseUrl}/api/me');
    final res = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode == 200) {
      return true;
    } else {
      await clearToken();
      return false;
    }
  }

  /// GET ber-auth. path boleh pakai '/api/xxx'
  static Future<http.Response> authorizedGet(
    String path, {
    Map<String, String>? params,
  }) async {
    final token = await getToken();
    final uri =
        Uri.parse('${Config.baseUrl}$path').replace(queryParameters: params);
    return http.get(
      uri,
      headers: {
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );
  }

  /// POST ber-auth.
  static Future<http.Response> authorizedPost(
    String path, {
    Map<String, String>? params,
    Map<String, dynamic>? body,
  }) async {
    final token = await getToken();
    final uri =
        Uri.parse('${Config.baseUrl}$path').replace(queryParameters: params);
    return http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body ?? {}),
    );
  }

  /// DELETE ber-auth.
  static Future<http.Response> authorizedDelete(
    String path, {
    Map<String, String>? params,
  }) async {
    final token = await getToken();
    final uri =
        Uri.parse('${Config.baseUrl}$path').replace(queryParameters: params);

    return http.delete(
      uri,
      headers: {
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );
  }
}
