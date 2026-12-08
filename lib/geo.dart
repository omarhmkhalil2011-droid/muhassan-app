// على الموبايل بنستخدم geo_io.dart، وعلى الويب geo_web.dart
export 'geo_io.dart' if (dart.library.js_interop) 'geo_web.dart';
