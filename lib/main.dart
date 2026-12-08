import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'api.dart';
import 'home.dart';
import 'onboarding.dart';

const kMagenta = Color(0xFFE6007E);
const kCyan = Color(0xFF00A3E0);
const kYellow = Color(0xFFFFD400);
const kInk = Color(0xFF111114);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // لو حصل أي خطأ في شاشة، يظهر مكتوب بدل شاشة رمادي فاضية
  ErrorWidget.builder = (d) => Material(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Text('حصل خطأ، صوّر الشاشة دي:\n\n${d.exceptionAsString()}',
                textDirection: TextDirection.rtl, style: const TextStyle(color: Colors.red, fontSize: 14)),
          ),
        ),
      );
  bool loggedIn = false;
  try {
    loggedIn = await Api.token() != null;
  } catch (_) {}
  runApp(MohsenApp(loggedIn: loggedIn));
}

class MohsenApp extends StatelessWidget {
  final bool loggedIn;
  const MohsenApp({super.key, required this.loggedIn});

  @override
  Widget build(BuildContext context) {
    final text = GoogleFonts.ibmPlexSansArabicTextTheme();
    return MaterialApp(
      title: 'محسن',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: kMagenta, primary: kMagenta),
        scaffoldBackgroundColor: const Color(0xFFF2F3F6),
        textTheme: text,
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: kMagenta,
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: GoogleFonts.readexPro(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFD5D6DC))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFD5D6DC))),
        ),
      ),
      home: loggedIn ? const HomeScreen() : const OnboardingScreen(),
    );
  }
}

TextStyle titleStyle([double size = 24]) =>
    GoogleFonts.readexPro(fontSize: size, fontWeight: FontWeight.w700, color: kInk);

/// أيقونة محسن: دايرة CMYK وجواها «م»
class MohsenLogo extends StatelessWidget {
  final double size;
  const MohsenLogo({super.key, this.size = 90});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(size * .23)),
      alignment: Alignment.center,
      child: Container(
        width: size * .78,
        height: size * .78,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(colors: [kCyan, kCyan, kMagenta, kMagenta, kYellow, kYellow, Colors.white, Colors.white],
              stops: [0, .25, .25, .5, .5, .75, .75, 1]),
        ),
        alignment: Alignment.center,
        child: Container(
          width: size * .64,
          height: size * .64,
          decoration: const BoxDecoration(color: kInk, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text('م', style: GoogleFonts.readexPro(color: Colors.white, fontSize: size * .38, fontWeight: FontWeight.w700, height: 1)),
        ),
      ),
    );
  }
}
