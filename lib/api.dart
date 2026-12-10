import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';

class ApiError implements Exception {
  final String message;
  final int status;
  ApiError(this.message, this.status);
  @override
  String toString() => message;
}

class Api {
  static const _tokenKey = 'mohsen_token';

  static Future<String?> token() async =>
      (await SharedPreferences.getInstance()).getString(_tokenKey);

  static Future<void> saveToken(String t) async =>
      (await SharedPreferences.getInstance()).setString(_tokenKey, t);

  static Future<void> logout() async =>
      (await SharedPreferences.getInstance()).remove(_tokenKey);

  static Future<Map<String, dynamic>> _send(String method, String path,
      {Map<String, dynamic>? body}) async {
    final t = await token();
    final headers = {
      'Content-Type': 'application/json',
      if (t != null) 'Authorization': 'Bearer $t',
    };
    final uri = Uri.parse('$apiBase$path');
    final res = method == 'GET'
        ? await http.get(uri, headers: headers).timeout(const Duration(seconds: 20))
        : await http
            .post(uri, headers: headers, body: jsonEncode(body ?? {}))
            .timeout(const Duration(seconds: 20));
    Map<String, dynamic> j = {};
    try {
      j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}
    if (res.statusCode >= 400) {
      throw ApiError((j['error'] ?? 'حصلت مشكلة، جرّب تاني').toString(), res.statusCode);
    }
    return j;
  }

  /// تسجيل بالاسم والرقم بس (من غير رمز تحقق)
  static Future<void> register(String phone, String name) async {
    final j = await _send('POST', '/register', body: {'phone': phone, 'name': name});
    await saveToken(j['token'] as String);
  }

  static Future<void> requestOtp(String phone) =>
      _send('POST', '/otp/request', body: {'phone': phone});

  static Future<void> verifyOtp(String phone, String code, String name) async {
    final j = await _send('POST', '/otp/verify', body: {'phone': phone, 'code': code, 'name': name});
    await saveToken(j['token'] as String);
  }

  static Future<Map<String, dynamic>> me() => _send('GET', '/me');

  /// بتتنادي من الخلفية لما العميل يدخل دايرة المحل
  static Future<Map<String, dynamic>> enteredZone() => _send('POST', '/enter');
}
