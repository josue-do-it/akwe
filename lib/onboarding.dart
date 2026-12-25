import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';

const slides = [
  (Icons.sms_outlined, 'Ton MoMo, enfin clair', 'Tes SMS MoMo sont lus et ton argent est réparti tout seul.'),
  (Icons.account_balance_wallet_outlined, 'Sache où tu en es', 'Ce que tu peux dépenser, et à quoi a servi chaque sortie.'),
  (Icons.flag_outlined, 'Vise plus haut', 'Fixe un objectif de revenus et suis-le jour après jour.'),
];

class Start extends StatefulWidget {
  const Start({super.key});
  @override
  State<Start> createState() => _StartState();
}

class _StartState extends State<Start> with WidgetsBindingObserver {
  int step = 0;
  bool loading = true, done = false, granted = false, ok = false;
  String solde = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) check();
  }

  Future<void> check() async {
    final p = await SharedPreferences.getInstance();
    final g = (await Permission.sms.status).isGranted;
    if (!mounted) return;
    setState(() {
      done = p.getString('start') != null;
      granted = g;
      loading = false;
    });
  }

  Future<void> finish() async {
    final p = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final n = int.tryParse(solde.replaceAll(RegExp(r'\D'), '')) ?? 0;
    if (n > 0) {
      await p.setString('txs', '[{"id":"init","a":$n,"d":"${now.toIso8601String()}","l":"Solde de départ","p":{}}]');
    }
    await p.setString('start', now.toIso8601String());
    setState(() => done = true);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold();
    if (done) return const Home();
    final last = step == 3;
    const title = TextStyle(fontSize: 28, fontWeight: FontWeight.w800);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    child: Column(key: ValueKey(step), children: last ? [
                      const Text('Derniers réglages', style: title),
                      const SizedBox(height: 16),
                      const Text('Akwɛ a besoin de lire tes SMS. Il ne retient que ceux de MoMo, et rien ne quitte ton téléphone.'),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                          onPressed: granted ? null : () async { await Permission.sms.request();
                            await Permission.notification.request(); await check(); },
                          icon: Icon(granted ? Icons.check : Icons.lock_open),
                          label: Text(granted ? 'SMS autorisés' : 'Autoriser les SMS')),
                      if (!granted) ...[
                        TextButton(onPressed: openAppSettings, child: const Text('Ouvrir les paramètres')),
                        const Text('Si c’est bloqué : menu ⋮ → Autoriser les paramètres restreints, puis Autorisations → SMS.', textAlign: TextAlign.center),
                      ],
                      const SizedBox(height: 16),
                      TextFormField(
                          initialValue: solde,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Solde MoMo actuel (FCFA)', border: OutlineInputBorder()),
                          onChanged: (v) => solde = v),
                      CheckboxListTile(
                          value: ok,
                          title: const Text('Je m’engage à suivre mon plan'),
                          onChanged: (v) => setState(() => ok = v!)),
                    ] : [
                      CircleAvatar(radius: 70, backgroundColor: const Color(0xFFFFF1E6), child: Icon(slides[step].$1, size: 64, color: orange)),
                      const SizedBox(height: 32),
                      Text(slides[step].$2, style: title, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      Text(slides[step].$3, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                    ]),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton(
                  onPressed: !last ? () => setState(() => step++) : (granted && ok ? finish : null),
                  child: Text(last ? 'Commencer' : 'Suivant')),
            ),
          ]),
        ),
      ),
    );
  }
}
