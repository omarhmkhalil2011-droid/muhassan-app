import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:native_geofence/native_geofence.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';

/// الدالة دي بتشتغل لوحدها في الخلفية — حتى لو التطبيق مقفول —
/// أول ما الجوال يدخل دايرة المحل. بتبلّغ السيرفر، والسيرفر يبعت الـ SMS.
@pragma('vm:entry-point')
Future<void> onShopZone(GeofenceCallbackParams params) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  if (params.event != GeofenceEvent.enter) return;
  try {
    await Api.enteredZone();
  } catch (_) {
    // لو مفيش نت وقتها، مش هنبعت — المرة الجاية اللي يعدّي فيها هتشتغل
  }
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
