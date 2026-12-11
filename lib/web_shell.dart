import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'api.dart';
import 'geo.dart';

/// التطبيق بيعرض نفس شكل اللينك بالظبط (أي تعديل في اللينك يظهر هنا على طول)
/// وفي الخلفية بيشغّل إشعار «قرّبت من المحل».
const String kWebApp = 'https://omarhmkhalil2011-droid.github.io/muhassan-cashier/app/';
const String kWebHost = 'omarhmkhalil2011-droid.github.io';

class WebShell extends StatefulWidget {
  const WebShell({super.key});
  @override
  State<WebShell> createState() => _WebShellState();
}

class _WebShellState extends State<WebShell> with WidgetsBindingObserver {
  late final WebViewController _c;
  Timer? _timer;
  String? _lastTok;
  bool _asked = false;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFF5F0EA))
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (r) {
          final u = Uri.tryParse(r.url);
          if (u == null || u.host == kWebHost || u.scheme == 'about' || u.scheme == 'data') {
            return NavigationDecision.navigate;
          }
          // واتساب / اتصال / خرايط: تفتح في تطبيقاتها
          launchUrl(u, mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
          _seed();
        },
        onWebResourceError: (e) {
          if (e.isForMainFrame == true && mounted) setState(() => _failed = true);
        },
      ))
      ..loadRequest(Uri.parse(kWebApp));
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _sync());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _registerZone();
  }

  /// لو الزبون كان مسجّل في النسخة القديمة، ندخّله على طول من غير ما يسجّل تاني
  Future<void> _seed() async {
    try {
      final t = await Api.token();
      if (t == null || t.isEmpty) return;
      await _c.runJavaScript(
          "if(!localStorage.getItem('token')){localStorage.setItem('token',${jsonEncode(t)});location.reload();}");
    } catch (_) {}
  }

  /// بنقرا تسجيل الدخول من الصفحة ونحفظه عشان إشعار المحل يشتغل في الخلفية
  Future<void> _sync() async {
    try {
      final r = await _c.runJavaScriptReturningResult("localStorage.getItem('token')||''");
      var tok = r.toString();
      if (tok.startsWith('"')) tok = jsonDecode(tok) as String;
      if (tok.isEmpty) {
        if (_lastTok != null) {
          _lastTok = null;
          await Api.logout();
        }
        return;
      }
      if (tok == _lastTok) return;
      _lastTok = tok;
      await Api.saveToken(tok);
      if (!_asked) {
        _asked = true;
        await Geo.askPermissions();
      }
      await _registerZone();
    } catch (_) {}
  }

  Future<void> _registerZone() async {
    try {
      if (await Api.token() == null) return;
      final me = await Api.me();
      final s = me['shop'] as Map<String, dynamic>;
      await Geo.register((s['lat'] as num).toDouble(), (s['lng'] as num).toDouble(),
          (s['radius'] as num).toDouble());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _c.canGoBack()) {
          await _c.goBack();
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F0EA),
        body: SafeArea(
          child: _failed
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('📶', style: TextStyle(fontSize: 48)),
                      const SizedBox(height: 10),
                      const Text('مفيش نت دلوقتي', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () {
                          setState(() {
                            _failed = false;
                            _loading = true;
                          });
                          _c.loadRequest(Uri.parse(kWebApp));
                        },
                        child: const Text('جرّب تاني'),
                      ),
                    ]),
                  ),
                )
              : Stack(children: [
                  WebViewWidget(controller: _c),
                  if (_loading)
                    const Center(child: CircularProgressIndicator(color: Color(0xFFE6007E))),
                ]),
        ),
      ),
    );
  }
}
