import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:native_geofence/native_geofence.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';

/// الدالة دي بتشتغل لوحدها في الخلفية — حتى لو التطبيق مقفول —
/// أول ما الجوال يدخل دايرة المحل. بتجيب نص الرسالة من السيرفر وتطلّعها إشعار على الموبايل (ببلاش، من غير SMS).
@pragma('vm:entry-point')
Future<void> onShopZone(GeofenceCallbackParams params) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  if (params.event != GeofenceEvent.enter) return;
  final prefs = await SharedPreferences.getInstance();
  final last = prefs.getInt('last_notify') ?? 0;
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  if (nowMs - last < const Duration(hours: 20).inMilliseconds) return; // إشعار واحد في اليوم بالكتير
  String? body;
  try {
    final r = await Api.enteredZone();
    if (r['notify'] is String) body = r['notify'] as String;
    if (r['sent'] == false) return; // برّه مواعيد المحل أو اتبعت قريب
  } catch (_) {
    body = 'أنت جنب بيت الخبير دلوقتي 👀 تعال خد ختمك وقرّب من هديتك 🎁';
  }
  if (body == null) return;
  await prefs.setInt('last_notify', nowMs);
  await showShopNotification(body);
}

Future<void> showShopNotification(String body) async {
  final n = FlutterLocalNotificationsPlugin();
  await n.initialize(const InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    iOS: DarwinInitializationSettings(),
  ));
  await n.show(
    7,
    'بيت الخبير 🎁',
    body,
    const NotificationDetails(
      android: AndroidNotificationDetails('near_shop', 'لما تقرب من المحل',
          importance: Importance.high, priority: Priority.high),
      iOS: DarwinNotificationDetails(),
    ),
  );
}

class Geo {
  static const _id = 'baitkhabeer_shop';

  /// بتطلب إذن الموقع: الأول «أثناء الاستخدام» وبعدين «دايمًا»
  static Future<bool> askPermissions() async {
    await Permission.notification.request();
    final whenInUse = await Permission.location.request();
    if (!whenInUse.isGranted) return false;
    final always = await Permission.locationAlways.request();
    return always.isGranted;
  }

  static Future<bool> hasAlways() async => Permission.locationAlways.isGranted;

  /// بتسجّل (أو بتحدّث) دايرة المحل في الجوال
  static Future<void> register(double lat, double lng, double radius) async {
    if (!await Permission.location.isGranted) return;
    final prefs = await SharedPreferences.getInstance();
    final sig = '$lat,$lng,$radius';
    await NativeGeofenceManager.instance.initialize();
    final active = await NativeGeofenceManager.instance.getRegisteredGeofenceIds();
    if (active.contains(_id) && prefs.getString('geo_sig') == sig) return;
    if (active.contains(_id)) {
      await NativeGeofenceManager.instance.removeGeofenceById(_id);
    }
    final zone = Geofence(
      id: _id,
      location: Location(latitude: lat, longitude: lng),
      radiusMeters: radius,
      triggers: {GeofenceEvent.enter},
      iosSettings: const IosGeofenceSettings(initialTrigger: false),
      androidSettings: const AndroidGeofenceSettings(
        initialTriggers: {},
        expiration: Duration(days: 3650),
        loiteringDelay: Duration(seconds: 30),
        notificationResponsiveness: Duration(seconds: 60),
      ),
    );
    await NativeGeofenceManager.instance.createGeofence(zone, onShopZone);
    await prefs.setString('geo_sig', sig);
  }
}
