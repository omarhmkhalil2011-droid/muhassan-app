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

  // ===== وضع التجربة: أي رقم + الرمز 1234 يدخلك ببيانات تجريبية =====
  static const demoCode = '1234';
  static const _demoToken = 'demo';

  static Future<bool> isDemo() async => (await token()) == _demoToken;

  static Future<void> requestOtp(String phone) async {
    try {
      await _send('POST', '/otp/request', body: {'phone': phone});
    } catch (_) {
      // لو الرسايل مش شغالة لسه، نكمّل عادي عشان رمز التجربة يشتغل
    }
  }

  static Future<void> verifyOtp(String phone, String code, String name) async {
    if (code == demoCode) {
      final p = await SharedPreferences.getInstance();
      await p.setString('demo_name', name);
      await p.setString('demo_phone', phone);
      await saveToken(_demoToken);
      return;
    }
    final j = await _send('POST', '/otp/verify', body: {'phone': phone, 'code': code, 'name': name});
    await saveToken(j['token'] as String);
  }

  static Future<Map<String, dynamic>> me() async {
    if (await isDemo()) return _demoData();
    return _send('GET', '/me');
  }

  static Future<Map<String, dynamic>> _demoData() async {
    final p = await SharedPreferences.getInstance();
    return {
      'customer': {
        'name': p.getString('demo_name') ?? 'عميل تجربة',
        'phone': p.getString('demo_phone') ?? '0500000000',
        'stamps': 3,
        'goal': 5,
        'left': 2,
        'visits': 3,
      },
      'shop': {
        'lat': 24.472931,
        'lng': 39.644340,
        'radius': 100,
        'gift': 'هدية بقيمة ١٠ ريال على طلبك السادس 🎁 (والزيادة تدفعها عادي)',
      },
      'offers': [
        {'icon': '🖨️', 'title': 'طباعة ملونة', 'desc': 'خصم ١٥٪ على الطباعة الملونة طول الأسبوع'},
        {'icon': '📚', 'title': 'تجليد المذكرات', 'desc': 'التجليد الحلزوني بـ ٥ ريال بس'},
        {'icon': '🎓', 'title': 'عرض الطلاب', 'desc': 'ورّي بطاقة الجامعة وخد خصم ١٠٪'},
      ],
    };
  }

  /// بتتنادي من الخلفية لما العميل يدخل دايرة المحل
  static Future<void> enteredZone() => _send('POST', '/enter');
}
