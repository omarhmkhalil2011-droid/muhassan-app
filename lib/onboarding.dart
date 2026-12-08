import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'geo.dart';
import 'home.dart';
import 'main.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int step = 0; // 0 ترحيب، 1 الاسم والرقم، 2 الرمز، 3 الموقع
  final name = TextEditingController();
  final phone = TextEditingController();
  final code = TextEditingController();
  final codeFocus = FocusNode();
  bool busy = false;
  String? error;
  int shakeKey = 0;
  int resendIn = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    name.addListener(() => setState(() {}));
    phone.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    name.dispose();
    phone.dispose();
    code.dispose();
    codeFocus.dispose();
    super.dispose();
  }

  bool get phoneOk => RegExp(r'^05\d{8}$').hasMatch(phone.text.trim());
  bool get nameOk => name.text.trim().length >= 2;

  void _go(int s) => setState(() {
        step = s;
        error = null;
      });

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await f();
    } on ApiError catch (e) {
      setState(() {
        error = e.message;
        shakeKey++;
      });
    } catch (_) {
      setState(() {
        error = 'تأكد إن النت شغّال وجرّب تاني';
        shakeKey++;
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => resendIn = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => resendIn--);
      if (resendIn <= 0) t.cancel();
    });
  }

  void _sendCode() => _run(() async {
        if (!nameOk || !phoneOk) {
          setState(() {
            error = 'اكتب اسمك ورقم جوال صحيح يبدأ بـ 05';
            shakeKey++;
          });
          return;
        }
        await Api.requestOtp(phone.text.trim());
        code.clear();
        _startTimer();
        _go(2);
        Future.delayed(const Duration(milliseconds: 350), () {
          if (mounted) codeFocus.requestFocus();
        });
      });

  void _verify() => _run(() async {
        await Api.verifyOtp(phone.text.trim(), code.text.trim(), name.text.trim());
        HapticFeedback.mediumImpact();
        _go(3);
      });

  void _location(bool allow) => _run(() async {
        if (allow) {
          await Geo.askPermissions();
          try {
            final me = await Api.me();
            final s = me['shop'] as Map<String, dynamic>;
            await Geo.register((s['lat'] as num).toDouble(), (s['lng'] as num).toDouble(), (s['radius'] as num).toDouble());
          } catch (_) {}
        }
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
      });

  // ---------- الشاشة ١: الترحيب ----------
  Widget _welcome() => Column(children: [
        const SizedBox(height: 30),
        const _BouncyLogo(),
        const SizedBox(height: 22),
        Text('أهلًا بك في مُحَسَّن', style: titleStyle(28)),
        const SizedBox(height: 8),
        const Text('اطبع عند بيت الخبير.. واجمع أختامك',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Colors.black54)),
        const SizedBox(height: 26),
        const _StampsDemo(),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: kYellow, borderRadius: BorderRadius.circular(30)),
          child: const Text('الختم السادس = هدية بقيمة ١٠ ريال 🎁',
              style: TextStyle(fontWeight: FontWeight.w700, color: kInk)),
        ),
        const Spacer(),
        _PrimaryButton(label: 'يلا نبدأ', onTap: () => _go(1)),
      ]);

  // ---------- الشاشة ٢: الاسم والرقم ----------
  Widget _details() {
    final initial = name.text.trim().isEmpty ? '؟' : name.text.trim().characters.first;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 16),
      Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: nameOk ? kMagenta : const Color(0xFFEDE7DD),
          ),
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Text(initial,
                key: ValueKey(initial),
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: nameOk ? Colors.white : Colors.black38)),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(nameOk ? 'أهلًا يا ${name.text.trim()} 👋' : 'سجّل في ثانية',
          textAlign: TextAlign.center, style: titleStyle(24)),
      const SizedBox(height: 4),
      const Text('وأول ختم علينا هدية 🎁', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 22),
      TextField(
        controller: name,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          hintText: 'اسمك',
          prefixIcon: const Icon(Icons.person_outline),
          suffixIcon: nameOk ? const Icon(Icons.check_circle, color: Colors.green) : null,
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: phone,
        keyboardType: TextInputType.phone,
        textDirection: TextDirection.ltr,
        maxLength: 10,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _sendCode(),
        decoration: InputDecoration(
          hintText: '05xxxxxxxx',
          counterText: '',
          prefixIcon: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('🇸🇦', style: TextStyle(fontSize: 22)),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
          suffixIcon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: phoneOk
                ? const Icon(Icons.check_circle, color: Colors.green, key: ValueKey(1))
                : Padding(
                    key: const ValueKey(2),
                    padding: const EdgeInsets.all(14),
                    child: Text('${phone.text.length}/10', style: const TextStyle(color: Colors.black38, fontSize: 12)),
                  ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      const Row(children: [
        Icon(Icons.lock_outline, size: 16, color: Colors.black38),
        SizedBox(width: 6),
        Expanded(
          child: Text('هنبعتلك رمز تحقق في رسالة. رقمك محفوظ ومش هيتشارك مع حد.',
              style: TextStyle(fontSize: 12.5, color: Colors.black54)),
        ),
      ]),
      const Spacer(),
      _PrimaryButton(
        label: busy ? '' : 'أرسل الرمز',
        busy: busy,
        enabled: nameOk && phoneOk,
        onTap: _sendCode,
      ),
    ]);
  }

  // ---------- الشاشة ٣: الرمز ----------
  Widget _otp() {
    final digits = code.text.split('');
    return Column(children: [
      const SizedBox(height: 20),
      const _PulseIcon(icon: Icons.sms_outlined),
      const SizedBox(height: 16),
      Text('اكتب الرمز', style: titleStyle(26)),
      const SizedBox(height: 6),
      Text('بعتناه في رسالة على ${phone.text}',
          textDirection: TextDirection.rtl, style: const TextStyle(color: Colors.black54)),
      TextButton(onPressed: () => _go(1), child: const Text('الرقم غلط؟ عدّله')),
      const SizedBox(height: 8),
      _Shake(
        key: ValueKey(shakeKey),
        child: GestureDetector(
          onTap: () => codeFocus.requestFocus(),
          child: Stack(alignment: Alignment.center, children: [
            Opacity(
              opacity: 0,
              child: SizedBox(
                width: 1,
                child: TextField(
                  controller: code,
                  focusNode: codeFocus,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (v) {
                    setState(() {});
                    if (v.length == 4 && !busy) _verify();
                  },
                ),
              ),
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (i) {
                  final filled = i < digits.length;
                  final active = i == digits.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    width: 58,
                    height: 66,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: filled ? kMagenta.withOpacity(0.08) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: error != null ? Colors.red : (active || filled ? kMagenta : const Color(0xFFE0D9CC)),
                        width: active ? 2.4 : 1.5,
                      ),
                    ),
                    child: AnimatedScale(
                      scale: filled ? 1 : 0.4,
                      duration: const Duration(milliseconds: 180),
                      child: Text(filled ? digits[i] : '',
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: kInk)),
                    ),
                  );
                }),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 18),
      resendIn > 0
          ? Text('تقدر تطلب رمز جديد بعد $resendIn ثانية', style: const TextStyle(color: Colors.black45))
          : TextButton.icon(
              onPressed: busy ? null : _sendCode,
              icon: const Icon(Icons.refresh),
              label: const Text('ابعت الرمز تاني'),
            ),
      const Spacer(),
      _PrimaryButton(
        label: busy ? '' : 'تأكيد',
        busy: busy,
        enabled: code.text.length == 4,
        onTap: _verify,
      ),
    ]);
  }

  // ---------- الشاشة ٤: الموقع ----------
  Widget _locationStep() => Column(children: [
        const SizedBox(height: 10),
        const SizedBox(height: 210, child: _Radar()),
        Text('خلّي مُحَسَّن يفكّرك 🔔', style: titleStyle(25)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: const Column(children: [
            _Bullet(icon: Icons.directions_walk, text: 'لما تعدّي على بُعد ١٠٠ متر من بيت الخبير'),
            SizedBox(height: 8),
            _Bullet(icon: Icons.sms_outlined, text: 'توصلك رسالة بعدد أختامك والباقي على هديتك'),
            SizedBox(height: 8),
            _Bullet(icon: Icons.shield_outlined, text: 'مش بنتابع مكانك.. الجوال بس بيعرف لو دخلت دايرة المحل'),
          ]),
        ),
        const SizedBox(height: 8),
        const Text('لما يسألك، اختار «السماح طوال الوقت»',
            style: TextStyle(fontSize: 13, color: kMagenta, fontWeight: FontWeight.w600)),
        const Spacer(),
        _PrimaryButton(label: busy ? '' : 'اسمح بالموقع', busy: busy, onTap: () => _location(true)),
        TextButton(onPressed: busy ? null : () => _location(false), child: const Text('مش دلوقتي')),
      ]);

  @override
  Widget build(BuildContext context) {
    final pages = [_welcome, _details, _otp, _locationStep];
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && step > 0 && step < 3) _go(step - 1);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F1E8),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
            child: Column(children: [
              _Progress(step: step),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(-0.15, 0), end: Offset.zero).animate(a),
                      child: c,
                    ),
                  ),
                  child: KeyedSubtree(key: ValueKey(step), child: pages[step]()),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: error == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
                      ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ===================== عناصر مساعدة =====================

class _PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool busy;
  final bool enabled;
  const _PrimaryButton({required this.label, required this.onTap, this.busy = false, this.enabled = true});
  @override
  Widget build(BuildContext context) {
    final on = enabled && !busy;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: 56,
      decoration: BoxDecoration(
        color: on ? kMagenta : const Color(0xFFE9C3D7),
        borderRadius: BorderRadius.circular(18),
        boxShadow: on ? [BoxShadow(color: kMagenta.withOpacity(0.35), blurRadius: 16, offset: const Offset(0, 6))] : [],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: on
              ? () {
                  HapticFeedback.lightImpact();
                  onTap();
                }
              : null,
          child: Center(
            child: busy
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
                : Text(label, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  final int step;
  const _Progress({required this.step});
  @override
  Widget build(BuildContext context) => Row(
        children: List.generate(4, (i) {
          return Expanded(
            child: Container(
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(color: const Color(0xFFE6DFD2), borderRadius: BorderRadius.circular(6)),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutCubic,
                  widthFactor: i <= step ? 1 : 0,
                  child: Container(decoration: BoxDecoration(color: kMagenta, borderRadius: BorderRadius.circular(6))),
                ),
              ),
            ),
          );
        }),
      );
}

class _BouncyLogo extends StatefulWidget {
  const _BouncyLogo();
  @override
  State<_BouncyLogo> createState() => _BouncyLogoState();
}

class _BouncyLogoState extends State<_BouncyLogo> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, -8 * Curves.easeInOut.transform(c.value)),
          child: Transform.rotate(angle: -0.06 + 0.12 * c.value, child: child),
        ),
        child: const MohsenLogo(size: 110),
      );
}

class _StampsDemo extends StatefulWidget {
  const _StampsDemo();
  @override
  State<_StampsDemo> createState() => _StampsDemoState();
}

class _StampsDemoState extends State<_StampsDemo> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, __) {
          final shown = (c.value * 7).floor().clamp(0, 6);
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(6, (i) {
              final gift = i == 5;
              final on = i < shown;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.elasticOut,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: on ? 44 : 40,
                height: on ? 44 : 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? (gift ? kYellow : kMagenta) : Colors.transparent,
                  border: on ? null : Border.all(color: gift ? kYellow : const Color(0xFFCFC6B6), width: 2),
                ),
                alignment: Alignment.center,
                child: Transform.rotate(
                  angle: on ? (i.isEven ? -0.2 : 0.15) : 0,
                  child: Text(gift ? '🎁' : (on ? 'م' : '${i + 1}'),
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: gift ? 18 : 16,
                          color: on ? Colors.white : const Color(0xFFB3AA99))),
                ),
              );
            }),
          );
        },
      );
}

class _PulseIcon extends StatefulWidget {
  final IconData icon;
  const _PulseIcon({required this.icon});
  @override
  State<_PulseIcon> createState() => _PulseIconState();
}

class _PulseIconState extends State<_PulseIcon> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 110,
        height: 110,
        child: AnimatedBuilder(
          animation: c,
          builder: (_, __) => Stack(alignment: Alignment.center, children: [
            Container(
              width: 70 + 40 * c.value,
              height: 70 + 40 * c.value,
              decoration: BoxDecoration(shape: BoxShape.circle, color: kMagenta.withOpacity(0.25 * (1 - c.value))),
            ),
            Container(
              width: 70,
              height: 70,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: kMagenta),
              child: Icon(widget.icon, color: Colors.white, size: 34),
            ),
          ]),
        ),
      );
}

class _Radar extends StatefulWidget {
  const _Radar();
  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, __) {
          final t = c.value;
          final walker = Offset(math.cos(t * 2 * math.pi) * 78, math.sin(t * 2 * math.pi) * 40 + 10);
          final near = walker.distance < 70;
          return Stack(alignment: Alignment.center, children: [
            for (final k in [0.0, 0.33, 0.66])
              Builder(builder: (_) {
                final v = (t + k) % 1;
                return Container(
                  width: 60 + 140 * v,
                  height: 60 + 140 * v,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: kMagenta.withOpacity(0.5 * (1 - v)), width: 2),
                  ),
                );
              }),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: kMagenta, borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.storefront, color: Colors.white, size: 32),
            ),
            Transform.translate(
              offset: walker,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: near ? kYellow : Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6)],
                ),
                child: Icon(near ? Icons.notifications_active : Icons.person, size: 20, color: kInk),
              ),
            ),
          ]);
        },
      );
}

class _Bullet extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Bullet({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: kMagenta.withOpacity(0.1), shape: BoxShape.circle),
          child: Icon(icon, size: 18, color: kMagenta),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
      ]);
}

class _Shake extends StatelessWidget {
  final Widget child;
  const _Shake({super.key, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 450),
        builder: (_, v, c) => Transform.translate(
          offset: Offset(math.sin(v * math.pi * 6) * 10 * (1 - v), 0),
          child: c,
        ),
        child: child,
      );
}
