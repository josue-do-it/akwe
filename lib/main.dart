import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core.dart';
import 'onboarding.dart';

const orange = Color(0xFFCC4400);

void main() => runApp(MaterialApp(
      title: 'Akwɛ',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          platform: TargetPlatform.iOS,
          colorScheme: ColorScheme.fromSeed(seedColor: orange).copyWith(primary: orange, surface: Colors.white),
          scaffoldBackgroundColor: const Color(0xFFF7F7F8)),
      home: const Start(),
    ));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  SharedPreferences? prefs;
  List<Tx> txs = [];
  int goal = 150000;
  bool smsOk = false, syncing = false;
  int tab = 0;
  String plan = 'Plan Akwɛ';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) sync();
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    txs = (jsonDecode(p.getString('txs') ?? '[]') as List).map((j) => Tx.fromJson(j)).toList();
    goal = p.getInt('goal') ?? 150000;
    prefs = p;
    plan = p.getString('plan') ?? 'Plan Akwɛ';
    await sync();
  }

  void save() {
    prefs!.setString('txs', jsonEncode(txs.map((t) => t.toJson()).toList()));
    prefs!.setInt('goal', goal);
    if (mounted) setState(() {});
  }

  Future<void> sync() async {
    if (prefs?.getString('start') == null || syncing) return;
    syncing = true;
    try {
      smsOk = (await Permission.sms.status).isGranted;
      if (smsOk) {
        final start = DateTime.parse(prefs!.getString('start')!);
        final list = await SmsQuery().querySms(kinds: [SmsQueryKind.inbox]);
        final known = txs.map((t) => t.id).toSet();
        for (final m in list) {
          final from = (m.address ?? '').toLowerCase();
          if (!from.contains('momo') && !from.contains('mobilemoney')) continue;
          final date = m.date;
          if (date == null || date.isBefore(start)) continue;
          final id = '${m.id}-${date.millisecondsSinceEpoch}';
          final r = parseSms(m.body ?? '');
          if (r != null && known.add(id)) txs.add(Tx(id, r.amount, date, r.label, null, plan));
        }
        txs.sort((a, b) => a.date.compareTo(b.date));
      }
    } finally {
      syncing = false;
    }
    save();
  }


  Future<String?> ask(String title, String initial, {bool number = true}) {
    var v = initial;
    return showCupertinoDialog<String>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
              title: Text(title),
              content: CupertinoTextFormFieldRow(
                  initialValue: initial,
                  keyboardType: number ? TextInputType.number : TextInputType.text,
                  onChanged: (x) => v = x),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
                CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(c, v.trim()), child: const Text('OK')),
              ],
            ));
  }

  Future<void> sheet(Widget Function(BuildContext, StateSetter) body) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (c) => StatefulBuilder(
          builder: (c, set) => Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
              child: SingleChildScrollView(child: body(c, set)))));

  void detail(Tx t) {
    final parts = Map<String, int>.from(t.parts);
    sheet((c, set) {
      final rest = -t.amount - parts.values.fold<int>(0, (a, b) => a + b);
      return Column(children: [
        Text('À quoi ont servi ${fcfa(-t.amount)} FCFA ?', style: bold),
        Text(rest == 0 ? 'Tout est réparti' : rest > 0 ? 'Reste ${fcfa(rest)}' : 'Trop de ${fcfa(-rest)}'),
        for (final cat in categories)
          Row(children: [
            Expanded(child: Text(cat)),
            SizedBox(
                width: 110,
                child: CupertinoTextFormFieldRow(
                    initialValue: parts[cat]?.toString() ?? '',
                    placeholder: '0',
                    textAlign: TextAlign.end,
                    keyboardType: TextInputType.number,
                    onChanged: (v) => set(() {
                          final n = int.tryParse(v) ?? 0;
                          n > 0 ? parts[cat] = n : parts.remove(cat);
                        }))),
          ]),
        button('Enregistrer', rest != 0 ? null : () {
          t.parts = parts;
          save();
          Navigator.pop(c);
        }),
      ]);
    });
  }

  void editPlan() {
    final v = Map<String, int>.from(pctOf(plan));
    sheet((c, set) {
      final total = v.values.fold(0, (a, b) => a + b);
      return Column(children: [
        Text('Mes pourcentages · total $total %', style: bold),
        for (final k in v.keys)
          Row(children: [
            Expanded(child: Text(k)),
            IconButton(onPressed: v[k]! > 0 ? () => set(() => v[k] = v[k]! - 5) : null, icon: const Icon(CupertinoIcons.minus_circle)),
            SizedBox(width: 52, child: Text('${v[k]} %', textAlign: TextAlign.center)),
            IconButton(onPressed: total < 100 ? () => set(() => v[k] = v[k]! + 5) : null, icon: const Icon(CupertinoIcons.plus_circle_fill)),
          ]),
        button('Enregistrer', total != 100 ? null : () {
          choose('p:${v.values.join(',')}');
          Navigator.pop(c);
        }),
      ]);
    });
  }

  void choose(String p) {
    plan = p;
    prefs!.setString('plan', p);
    setState(() {});
  }

  Widget button(String label, VoidCallback? onPressed) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(width: double.infinity, child: CupertinoButton.filled(onPressed: onPressed, child: Text(label))));

  Widget card(List<Widget> children, {Color color = Colors.white}) => Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      width: double.infinity,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(22)),
      child: Material(type: MaterialType.transparency, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children)));

  Widget row(IconData icon, String title, String sub, String end, [VoidCallback? onTap]) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(backgroundColor: const Color(0xFFFFF1E6), child: Icon(icon, color: orange, size: 22)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: sub.isEmpty ? null : Text(sub),
      trailing: Text(end, style: bold),
      onTap: onTap);

  Widget bar(double value, [Color color = orange, Color? back]) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => LinearProgressIndicator(
          value: v, minHeight: 6, color: color, backgroundColor: back ?? const Color(0xFFEFEFF1), borderRadius: BorderRadius.circular(3)));

  Widget txRow(Tx t) => row(
      t.amount > 0 ? CupertinoIcons.arrow_down_left : CupertinoIcons.arrow_up_right,
      t.label,
      '${t.date.day}/${t.date.month} · ${t.amount > 0 ? 'réparti' : t.parts.isEmpty ? 'à détailler' : t.parts.keys.join(', ')}',
      '${t.amount > 0 ? '+' : ''}${fcfa(t.amount)}',
      t.amount < 0 ? () => detail(t) : null);

  Iterable<Tx> month(DateTime m) => txs.where((t) => t.id != 'init' && t.date.year == m.year && t.date.month == m.month);
  int income(DateTime m) => month(m).where((t) => t.amount > 0).fold(0, (a, t) => a + t.amount);
  int spent(DateTime m) => month(m)
      .where((t) => t.amount < 0)
      .fold(0, (a, t) => a - t.amount - (t.parts[epargneOut] ?? 0) - (t.parts[dimeOut] ?? 0));

  Future<void> printReport() async {
    final now = DateTime.now();
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
        build: (_) => [
              pw.Header(text: 'Bilan Akwe'),
              pw.TableHelper.fromTextArray(data: [
                ['Mois', 'Revenus (FCFA)', 'Dépenses (FCFA)'],
                for (var i = 0; i < 3; i++)
                  [
                    '${DateTime(now.year, now.month - i).month}/${DateTime(now.year, now.month - i).year}',
                    '${income(DateTime(now.year, now.month - i))}',
                    '${spent(DateTime(now.year, now.month - i))}'
                  ]
              ]),
            ]));
    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }

  List<Widget> page() {
    final e = envelopes(txs);
    final now = DateTime.now();
    final p = pctOf(plan);
    final days = DateTime(now.year, now.month + 1, 0).day - now.day + 1;
    final dispo = e['Besoins']! + e['Plaisir']!;
    final inc = income(now);
    final missing = goal > inc ? goal - inc : 0;
    const icons = {'Besoins': CupertinoIcons.cart, 'Plaisir': CupertinoIcons.gift, 'Épargne': CupertinoIcons.lock, 'Dîme': CupertinoIcons.heart};
    switch (tab) {
      case 0:
        return [
          card(color: orange, [
            const Text('Disponible à dépenser', style: TextStyle(color: Colors.white)),
            TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: dispo.toDouble()),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => Text('${fcfa(v.round())} FCFA', style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800))),
            Text(dispo > 0 ? '≈ ${fcfa(dispo ~/ days)} FCFA par jour' : 'Tu as atteint ta limite', style: const TextStyle(color: Colors.white)),
          ]),
          if (!smsOk) card([row(CupertinoIcons.exclamationmark_triangle, 'Accès aux SMS refusé', 'Ouvrir les réglages', '', openAppSettings)]),
          card([for (final k in icons.keys) row(icons[k]!, k, '${p[k]} %', fcfa(e[k]!))]),
          if (txs.isNotEmpty) card([for (final t in txs.reversed.take(3)) txRow(t)]),
        ];
      case 1:
        return [
          card([
            for (final name in plans.keys)
              row(plan == name ? CupertinoIcons.checkmark_alt : CupertinoIcons.circle, name,
                  pctOf(name).entries.where((x) => x.value > 0).map((x) => '${x.key} ${x.value}').join(' · '), '', () => choose(name)),
            row(plan.startsWith('p:') ? CupertinoIcons.checkmark_alt : CupertinoIcons.slider_horizontal_3, 'Mon plan perso', 'Choisir mes pourcentages', '', editPlan),
          ]),
          const Text('Le plan s’applique aux prochaines entrées.'),
        ];
      case 2:
        return [
          card([
            Text('${fcfa(inc)} / ${fcfa(goal)} FCFA', style: bold),
            const SizedBox(height: 12),
            bar(inc / goal),
            const SizedBox(height: 12),
            Text(missing == 0 ? 'Objectif atteint. Bravo !' : 'Il manque ${fcfa(missing)} : ${fcfa((missing / days).ceil())} par jour, ${fcfa((missing * 7 / days).ceil().clamp(0, missing))} par semaine.'),
            button('Modifier mon objectif', () async {
              final g = int.tryParse(await ask('Objectif par mois', '$goal') ?? '');
              if (g != null && g > 0) {
                goal = g;
                save();
              }
            }),
          ]),
        ];
      case 3:
        return [card([if (txs.isEmpty) const Text('Tes prochains SMS MoMo apparaîtront ici.'), for (final t in txs.reversed) txRow(t)])];
      default:
        final cats = <String, int>{};
        for (final t in month(now)) {
          t.parts.forEach((k, v) => cats[k] = (cats[k] ?? 0) + v);
        }
        return [
          card([
            row(CupertinoIcons.person, prefs!.getString('name') ?? 'Mon prénom', 'Toucher pour modifier', '', () => edit('name', 'Ton prénom')),
            row(CupertinoIcons.briefcase, prefs!.getString('job') ?? 'Mon métier', 'Toucher pour modifier', '', () => edit('job', 'Ton métier')),
          ]),
          card([
            const Text('Bilan du mois', style: bold),
            row(CupertinoIcons.arrow_down_left, 'Revenus', '', fcfa(inc)),
            row(CupertinoIcons.arrow_up_right, 'Dépenses', '', fcfa(spent(now))),
            for (final c in cats.entries) ...[Text('${c.key} · ${fcfa(c.value)}'), bar(c.value / cats.values.fold(1, (a, b) => a > b ? a : b)), const SizedBox(height: 10)],
            button('Imprimer le bilan (PDF)', printReport),
          ]),
        ];
    }
  }

  Future<void> edit(String key, String title) async {
    final v = await ask(title, prefs!.getString(key) ?? '', number: false);
    if (v != null && v.isNotEmpty) {
      await prefs!.setString(key, v);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (prefs == null) return const Scaffold(body: Center(child: CupertinoActivityIndicator()));
    final name = prefs!.getString('name');
    final titles = [name == null ? 'Bonjour' : 'Bonjour, $name', 'Mon plan', 'Objectif', 'Journal', 'Profil'];
    final items = page();
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: sync,
          child: ListView(key: ValueKey(tab), physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(20), children: [
            Text(titles[tab], style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -.8)),
            const SizedBox(height: 16),
            for (var i = 0; i < items.length; i++)
              TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: Duration(milliseconds: 350 + i * 100),
                  curve: Curves.easeOutCubic,
                  child: items[i],
                  builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 20 * (1 - v)), child: child))),
          ]),
        ),
      ),
      bottomNavigationBar: CupertinoTabBar(
          currentIndex: tab,
          activeColor: orange,
          onTap: (i) => setState(() => tab = i),
          items: const [
            BottomNavigationBarItem(icon: Icon(CupertinoIcons.house_fill), label: 'Accueil'),
            BottomNavigationBarItem(icon: Icon(CupertinoIcons.chart_pie_fill), label: 'Plan'),
            BottomNavigationBarItem(icon: Icon(CupertinoIcons.flag_fill), label: 'Objectif'),
            BottomNavigationBarItem(icon: Icon(CupertinoIcons.list_bullet), label: 'Journal'),
            BottomNavigationBarItem(icon: Icon(CupertinoIcons.person_fill), label: 'Profil'),
          ]),
    );
  }
}

const bold = TextStyle(fontSize: 17, fontWeight: FontWeight.bold);
