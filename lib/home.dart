import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'api.dart';
import 'config.dart';
import 'geo.dart';
import 'main.dart';
import 'onboarding.dart';

const _bg = Color(0xFFF6F1E8);
const _line = Color(0xFFE6DFD2);
const _muted = Color(0xFF8A8172);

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
      if (mounted) setState(() { data = d; error = null; });
      try {
        final s = d['shop'] as Map<String, dynamic>;
        // كل ما التطبيق يفتح بنحدّث الدايرة، عشان لو المحل غيّر المسافة أو الموقع
        await Geo.register((s['lat'] as num).toDouble(), (s['lng'] as num).toDouble(), (s['radius'] as num).toDouble());
        final always = await Geo.hasAlways();
        if (mounted) setState(() => hasAlways = always);
      } catch (_) {}
    } on ApiError catch (e) {
      if (e.status == 401) return _logout();
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'مفيش نت دلوقتي');
    }
  }

  Future<void> _logout() async {
    await Api.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const OnboardingScreen()));
  }

  Future<void> _askLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تسجيل خروج؟'),
        content: const Text('أختامك محفوظة على رقمك، وترجع تلاقيها لما تسجّل تاني.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('خروج', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok == true) _logout();
  }

  void _showCode() {
    final c = data!['customer'] as Map<String, dynamic>;
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('كودك', style: titleStyle(22)),
          const SizedBox(height: 4),
          const Text('ورّيه للكاشير وهو يصوّره ويحطلك الختم', style: TextStyle(color: _muted)),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: kMagenta, width: 3),
            ),
            child: QrImageView(data: c['phone'] as String, size: 220, padding: EdgeInsets.zero),
          ),
          const SizedBox(height: 14),
          Text(c['phone'] as String,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 2)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (data == null) {
      body = error == null
          ? const Center(child: CircularProgressIndicator(color: kMagenta))
          : _ErrorView(message: error!, onRetry: () { setState(() => error = null); _load(); });
    } else {
      body = AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: KeyedSubtree(key: ValueKey(tab), child: [_card(), _offers(), _account()][tab]),
      );
    }
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(child: RefreshIndicator(color: kMagenta, onRefresh: _load, child: body)),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        selectedIndex: tab,
        onDestinationSelected: (i) {
          HapticFeedback.selectionClick();
          setState(() => tab = i);
        },
        indicatorColor: kMagenta.withValues(alpha: .14),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.style_outlined), selectedIcon: Icon(Icons.style, color: kMagenta), label: 'كرتي'),
          NavigationDestination(icon: Icon(Icons.local_offer_outlined), selectedIcon: Icon(Icons.local_offer, color: kMagenta), label: 'العروض'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: kMagenta), label: 'حسابي'),
        ],
      ),
    );
  }

  // ===================== كرتي =====================
  Widget _card() {
    final c = data!['customer'] as Map<String, dynamic>;
    final shop = data!['shop'] as Map<String, dynamic>;
    final stamps = (c['stamps'] as num).toInt(), goal = (c['goal'] as num).toInt(), left = (c['left'] as num).toInt();
    final leftTxt = left == 1 ? 'طلب واحد' : left == 2 ? 'طلبين' : '$left طلبات';
    final name = '${c['name']}';
    return ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 24), children: [
      Row(children: [
        _Avatar(name: name, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('أهلًا $name 👋', style: titleStyle(22), overflow: TextOverflow.ellipsis),
            const Text('$shopName $shopSub', style: TextStyle(color: _muted, fontSize: 13)),
          ]),
        ),
        const MohsenLogo(size: 42),
      ]),
      const SizedBox(height: 18),
      // ---- كرت الأختام ----
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [Color(0xFFE6007E), Color(0xFFB0006A)],
          ),
          boxShadow: [BoxShadow(color: kMagenta.withValues(alpha: .35), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('كرت الأختام', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .18), borderRadius: BorderRadius.circular(20)),
              child: Text('$stamps / $goal', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 18),
          _StampsRow(stamps: stamps, goal: goal, ready: left == 0),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: goal == 0 ? 0 : (stamps / goal).clamp(0, 1).toDouble()),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 8,
                backgroundColor: Colors.white.withValues(alpha: .2),
                color: kYellow,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            left > 0 ? 'باقي لك $leftTxt وتاخد هديتك 🎁' : 'مبروك! هديتك جاهزة في المحل 🎉',
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      // ---- زرار الكود ----
      Material(
        color: kInk,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _showCode,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                child: QrImageView(data: c['phone'] as String, size: 46, padding: EdgeInsets.zero),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ورّي كودك للكاشير', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                  SizedBox(height: 2),
                  Text('دوس هنا يكبر عشان يصوّره', style: TextStyle(color: Colors.white60, fontSize: 13)),
                ]),
              ),
              const Icon(Icons.qr_code_2, color: kYellow, size: 30),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 12),
      // ---- الهدية ----
      _Tile(
        color: const Color(0xFFFFF4C2),
        child: Row(children: [
          const Text('🎁', style: TextStyle(fontSize: 30)),
          const SizedBox(width: 12),
          Expanded(child: Text('${shop['gift']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
        ]),
      ),
      if (!hasAlways)
        _Tile(
          child: Row(children: [
            const Icon(Icons.location_on, color: kMagenta),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('فعّل الموقع «طول الوقت» عشان يطلعلك إشعار لما تعدّي جنب المحل',
                  style: TextStyle(fontSize: 14)),
            ),
            TextButton(
              onPressed: () async {
                await Geo.askPermissions();
                _load();
              },
              child: const Text('فعّل', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      _Tile(
        child: const Row(children: [
          Icon(Icons.info_outline, color: _muted),
          SizedBox(width: 10),
          Expanded(
            child: Text('مع كل طلب من بيت الخبير بتاخد ختم.. ولما يكمل الكرت الطلب اللي بعده عليه هدية.',
                style: TextStyle(color: _muted, fontSize: 13)),
          ),
        ]),
      ),
    ]);
  }

  // ===================== العروض =====================
  Widget _offers() {
    final offers = (data!['offers'] as List).cast<Map<String, dynamic>>();
    const tints = [Color(0xFFFFE1F0), Color(0xFFDDF3FC), Color(0xFFFFF4C2)];
    return ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 24), children: [
      Text('العروض', style: titleStyle(26)),
      const Text('عروض بيت الخبير اللي شغالة دلوقتي', style: TextStyle(color: _muted)),
      const SizedBox(height: 8),
      if (offers.isEmpty)
        const _Empty(icon: Icons.local_offer_outlined, text: 'مفيش عروض دلوقتي.. أول ما ينزل عرض هتلاقيه هنا'),
      for (var i = 0; i < offers.length; i++)
        _FadeIn(
          delay: Duration(milliseconds: 80 * i),
          child: _Tile(
            child: Row(children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: tints[i % tints.length], borderRadius: BorderRadius.circular(16)),
                alignment: Alignment.center,
                child: Text('${offers[i]['icon']}', style: const TextStyle(fontSize: 26)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${offers[i]['title']}', style: titleStyle(16)),
                  const SizedBox(height: 2),
                  Text('${offers[i]['desc']}', style: const TextStyle(color: _muted, fontSize: 13)),
                ]),
              ),
            ]),
          ),
        ),
    ]);
  }

  // ===================== حسابي =====================
  Widget _account() {
    final c = data!['customer'] as Map<String, dynamic>;
    final name = '${c['name']}';
    return ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 24), children: [
      Text('حسابي', style: titleStyle(26)),
      const SizedBox(height: 14),
      Center(child: _Avatar(name: name, size: 84)),
      const SizedBox(height: 10),
      Center(child: Text(name, style: titleStyle(20))),
      Center(
        child: Text('${c['phone']}', textDirection: TextDirection.ltr, style: const TextStyle(color: _muted, fontSize: 15)),
      ),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: _Stat(value: '${c['visits']}', label: 'زيارة')),
        const SizedBox(width: 10),
        Expanded(child: _Stat(value: '${c['stamps']}', label: 'ختم معاك')),
        const SizedBox(width: 10),
        Expanded(child: _Stat(value: '${c['left']}', label: 'باقي للهدية')),
      ]),
      _Tile(
        child: Row(children: [
          Icon(Icons.location_on, color: hasAlways ? Colors.green : kMagenta),
          const SizedBox(width: 10),
          Expanded(child: Text(hasAlways ? 'تنبيه القرب من المحل شغّال' : 'تنبيه القرب من المحل مش شغّال')),
          if (!hasAlways)
            TextButton(
              onPressed: () async {
                await Geo.askPermissions();
                _load();
              },
              child: const Text('فعّل'),
            ),
        ]),
      ),
      const SizedBox(height: 22),
      OutlinedButton.icon(
        onPressed: _askLogout,
        icon: const Icon(Icons.logout, color: Colors.red),
        label: const Text('تسجيل خروج', style: TextStyle(color: Colors.red)),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          side: const BorderSide(color: _line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    ]);
  }
}

// ===================== عناصر مساعدة =====================

class _Tile extends StatelessWidget {
  final Widget child;
  final Color color;
  const _Tile({required this.child, this.color = Colors.white});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _line),
        ),
        child: child,
      );
}

class _Avatar extends StatelessWidget {
  final String name;
  final double size;
  const _Avatar({required this.name, required this.size});
  @override
  Widget build(BuildContext context) {
    final t = name.trim();
    final initial = t.isEmpty ? '؟' : t.characters.first;
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: kMagenta),
      alignment: Alignment.center,
      child: Text(initial, style: TextStyle(color: Colors.white, fontSize: size * .42, fontWeight: FontWeight.w800)),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _line),
        ),
        child: Column(children: [
          Text(value, style: titleStyle(24).copyWith(color: kMagenta)),
          Text(label, style: const TextStyle(color: _muted, fontSize: 13)),
        ]),
      );
}

class _Empty extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Empty({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Column(children: [
          Icon(icon, size: 56, color: _line),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: _muted)),
        ]),
      );
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(30),
        children: [
          const SizedBox(height: 80),
          const Icon(Icons.wifi_off_rounded, size: 64, color: _muted),
          const SizedBox(height: 14),
          Text(message, textAlign: TextAlign.center, style: titleStyle(18)),
          const SizedBox(height: 6),
          const Text('اتأكد إن النت شغال وجرّب تاني', textAlign: TextAlign.center, style: TextStyle(color: _muted)),
          const SizedBox(height: 20),
          FilledButton(onPressed: onRetry, child: const Text('جرّب تاني')),
        ],
      );
}

/// صف الأختام: بيتملى واحد ورا التاني لما الشاشة تفتح
class _StampsRow extends StatefulWidget {
  final int stamps;
  final int goal;
  final bool ready;
  const _StampsRow({required this.stamps, required this.goal, required this.ready});
  @override
  State<_StampsRow> createState() => _StampsRowState();
}

class _StampsRowState extends State<_StampsRow> with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: Duration(milliseconds: 300 + 160 * (widget.goal + 1)))..forward();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.goal + 1;
    return AnimatedBuilder(
      animation: c,
      builder: (_, __) => Row(
        children: List.generate(n, (j) {
          final gift = j == widget.goal;
          final filled = j < widget.stamps || (gift && widget.ready);
          final start = j / n, end = (j + 1) / n;
          final t = ((c.value - start) / (end - start)).clamp(0.0, 1.0);
          final scale = filled ? Curves.elasticOut.transform(t) : 1.0;
          final on = filled && t > 0;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: AspectRatio(
                aspectRatio: 1,
                child: Transform.scale(
                  scale: on ? 0.6 + 0.4 * scale : 1,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on ? (gift ? kYellow : Colors.white) : Colors.white.withValues(alpha: .08),
                      border: on ? null : Border.all(color: gift ? kYellow : Colors.white54, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: gift
                        ? Text('🎁', style: TextStyle(fontSize: 18, color: on ? null : Colors.white))
                        : on
                            ? const Icon(Icons.check_rounded, color: kMagenta, size: 22)
                            : Text('${j + 1}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// ظهور تدريجي بسيط للعناصر
class _FadeIn extends StatelessWidget {
  final Widget child;
  final Duration delay;
  const _FadeIn({required this.child, this.delay = Duration.zero});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 380) + delay,
        curve: Interval(delay.inMilliseconds / (380 + delay.inMilliseconds), 1, curve: Curves.easeOut),
        builder: (_, v, ch) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: ch)),
        child: child,
      );
}
