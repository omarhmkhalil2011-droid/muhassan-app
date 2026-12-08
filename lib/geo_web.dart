// نسخة الويب: مفيش تتبّع موقع في المتصفح، فكل الدوال دي بتعدّي من غير ما تعمل حاجة
class Geo {
  static Future<bool> askPermissions() async => false;
  static Future<bool> hasAlways() async => true;
  static Future<void> register(double lat, double lng, double radius) async {}
}
