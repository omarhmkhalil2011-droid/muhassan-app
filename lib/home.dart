import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'api.dart';
import 'config.dart';
import 'geo.dart';
import 'main.dart';
import 'onboarding.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int tab = 0;
  Map<String, dynamic>? data;
  String? error;
  bool hasAlways = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.me();
      final s = d['shop'] as Map<String, dynamic>;
      // كل ما التطبيق يفتح بنحدّث الدايرة، عشان لو المحل غيّر المسافة أو الموقع
      await Geo.register((s['lat'] as num).toDouble(), (s['lng'] as num).toDouble(), (s['radius'] as num).toDouble());
      final always = await Geo.hasAlways();
      if (mounted) setState(() { data = d; error = null; hasAlways = always; });
    } on ApiError catch (e) {
      if (e.status == 401) return _logout();
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'مفيش نت — اسحب لتحت عشان تحدّث');
    }
  }

  Future<void> _logout() async {
    await Api.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const OnboardingScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final body = data == null
        ? Center(child: error == null ? const CircularProgressIndicator(color: kMagenta) : Text(error!))
        : [_card(), _offers(), _account()][tab];
    return Scaffold(
      body: SafeArea(child: RefreshIndicator(color: kMagenta, onRefresh: _load, child: body)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        indicatorColor: kMagenta.withValues(alpha: .12),
        destinations: const [
          NavigationDestination(icon: Text('💳', style: TextStyle(fontSize: 20)), label: 'كرتي'),
          NavigationDestination(icon: Text('🏷️', style: TextStyle(fontSize: 20)), label: 'العروض'),
          NavigationDestination(icon: Text('👤', style: TextStyle(fontSize: 20)), label: 'حسابي'),
        ],
      ),
    );
  }

  Widget _tile(Widget child) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: child,
      );

  Widget _card() {
    final c = data!['customer'] as Map<String, dynamic>;
    final stamps = c['stamps'] as int, goal = c['goal'] as int, left = c['left'] as int;
    final leftTxt = left == 1 ? 'طلب واحد' : left == 2 ? 'طلبين' : '$left طلبات';
    return ListView(padding: const EdgeInsets.all(18), children: [
      Text('أهلاً ${c['name']} 👋', style: titleStyle(24)),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(shopName, style: titleStyle(18).copyWith(color: Colors.white)),
            const SizedBox(width: 8),
            const Text(shopSub, style: TextStyle(color: Colors.white60, fontSize: 13)),
          ]),
          const SizedBox(height: 16),
          Row(
            children: List.generate(goal + 1, (j) {
              final gift = j == goal;
              final on = j < stamps || (gift && left == 0);
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: on ? (gift ? kYellow : kMagenta) : Colors.transparent,
                        border: on ? null : Border.all(color: gift ? kYellow : Colors.white38, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Text(gift ? '🎁' : '${j + 1}',
                          style: TextStyle(color: on ? (gift ? kInk : Colors.white) : (gift ? kYellow : Colors.white54), fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          Text(left > 0 ? 'باقي لك $leftTxt على الهدية' : 'مبروك! هديتك جاهزة في المحل 🎉',
              style: const TextStyle(color: Colors.white, fontSize: 15)),
        ]),
      ),
      _tile(Row(children: [
        Container(
          color: Colors.white,
          child: QrImageView(data: (c['phone'] as String), size: 96, padding: EdgeInsets.zero),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('كودك', style: titleStyle(17)),
            const Text('ورّه للكاشير مع كل طلب، أو قوله رقم جوالك', style: TextStyle(color: Colors.black54, fontSize: 13)),
            const SizedBox(height: 4),
            Text(c['phone'] as String, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
      ])),
      _tile(Text('🎁 ${(data!['shop'] as Map)['gift']}')),
      if (!hasAlways)
        _tile(Row(children: [
          const Expanded(child: Text('📍 فعّل الموقع «طول الوقت» عشان توصلك رسالة لما تقرب من المحل', style: TextStyle(fontSize: 14))),
          TextButton(onPressed: () async { await Geo.askPermissions(); _load(); }, child: const Text('فعّل')),
        ])),
    ]);
  }

  Widget _offers() {
    final offers = (data!['offers'] as List).cast<Map<String, dynamic>>();
    return ListView(padding: const EdgeInsets.all(18), children: [
      Text('العروض', style: titleStyle(24)),
      if (offers.isEmpty) const Padding(padding: EdgeInsets.only(top: 20), child: Text('مفيش عروض دلوقتي')),
      ...offers.map((o) => _tile(Row(children: [
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(color: kMagenta.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
              alignment: Alignment.center,
              child: Text('${o['icon']}', style: const TextStyle(fontSize: 24)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${o['title']}', style: titleStyle(16)),
              Text('${o['desc']}', style: const TextStyle(color: Colors.black54, fontSize: 13)),
            ])),
          ]))),
    ]);
  }

  Widget _account() {
    final c = data!['customer'] as Map<String, dynamic>;
    return ListView(padding: const EdgeInsets.all(18), children: [
      Text('حسابي', style: titleStyle(24)),
      _tile(Text('الاسم: ${c['name']}')),
      _tile(Row(children: [const Text('الجوال: '), Text('${c['phone']}', textDirection: TextDirection.ltr)])),
      _tile(Text('عدد زياراتك: ${c['visits']}')),
      _tile(Text(hasAlways ? '📍 الموقع: مفعّل طول الوقت' : '📍 الموقع: مش مفعّل طول الوقت')),
      const SizedBox(height: 20),
      OutlinedButton(onPressed: _logout, child: const Text('تسجيل خروج')),
    ]);
  }
}
