import 'package:flutter/material.dart';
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
  bool busy = false;
  String? error;

  Future<void> _run(Future<void> Function() f) async {
    setState(() { busy = true; error = null; });
    try {
      await f();
    } on ApiError catch (e) {
      setState(() => error = e.message);
    } catch (_) {
      setState(() => error = 'تأكد إن النت شغّال وجرّب تاني');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _sendCode() => _run(() async {
        if (name.text.trim().isEmpty || phone.text.trim().length < 9) {
          setState(() => error = 'اكتب اسمك ورقم جوال صحيح');
          return;
        }
        await Api.requestOtp(phone.text.trim());
        setState(() => step = 2);
      });

  void _verify() => _run(() async {
        await Api.verifyOtp(phone.text.trim(), code.text.trim(), name.text.trim());
        setState(() => step = 3);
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

  Widget _dots() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(4, (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == step ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(color: i == step ? kMagenta : const Color(0xFFCCCCCC), borderRadius: BorderRadius.circular(4)),
            )),
      );

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      Column(children: [
        const SizedBox(height: 40),
        const MohsenLogo(size: 110),
        const SizedBox(height: 24),
        Text('أهلاً بك في مُحَسَّن', style: titleStyle(28)),
        const SizedBox(height: 10),
        const Text('كرت الولاء بتاع بيت الخبير للطباعة.\nاجمع ٥ أختام والطلب السادس عليك هدية 🎁',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Colors.black54)),
        const Spacer(),
        FilledButton(onPressed: () => setState(() => step = 1), child: const Text('يلا نبدأ')),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 20),
        Text('سجّل برقمك', style: titleStyle(26)),
        const SizedBox(height: 6),
        const Text('وخذ أول ختم هدية 🎁', style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 20),
        TextField(controller: name, decoration: const InputDecoration(hintText: 'اسمك'), textInputAction: TextInputAction.next),
        const SizedBox(height: 12),
        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(hintText: '05xxxxxxxx'),
        ),
        const SizedBox(height: 8),
        const Text('هنبعتلك رمز تحقق في رسالة. بتسجيلك بتوافق إن بيت الخبير يبعتلك رسايل عروض وتذكير.',
            style: TextStyle(fontSize: 13, color: Colors.black54)),
        const Spacer(),
        FilledButton(onPressed: busy ? null : _sendCode, child: Text(busy ? '...' : 'أرسل الرمز')),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 20),
        Text('اكتب الرمز', style: titleStyle(26)),
        const SizedBox(height: 6),
        Text('بعتناه على ${phone.text}', style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 20),
        TextField(
          controller: code,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 4,
          style: const TextStyle(fontSize: 28, letterSpacing: 12),
          decoration: const InputDecoration(hintText: '----', counterText: ''),
        ),
        TextButton(onPressed: busy ? null : _sendCode, child: const Text('ابعت الرمز تاني')),
        const Spacer(),
        FilledButton(onPressed: busy ? null : _verify, child: Text(busy ? '...' : 'تأكيد')),
      ]),
      Column(children: [
        const SizedBox(height: 30),
        const Text('📍', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 10),
        Text('خلّي محسن يفكّرك', style: titleStyle(26)),
        const SizedBox(height: 10),
        const Text(
          'لما تعدّي جنب بيت الخبير هنبعتلك رسالة بعدد الأختام الباقية على هديتك.\n\n'
          'عشان كده محتاجين إذن الموقع «طول الوقت». مش بنتابع مكانك — الجوال بس بيعرف لو دخلت الدايرة حوالين المحل.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: Colors.black54),
        ),
        const Spacer(),
        FilledButton(onPressed: busy ? null : () => _location(true), child: const Text('اسمح بالموقع')),
        TextButton(onPressed: busy ? null : () => _location(false), child: const Text('مش دلوقتي')),
      ]),
    ];

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
          child: Column(children: [
            Expanded(child: pages[step]),
            if (error != null)
              Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: kMagenta, fontWeight: FontWeight.w600))),
            const SizedBox(height: 14),
            _dots(),
          ]),
        ),
      ),
    );
  }
}
