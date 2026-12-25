// Règles de calcul et lecture des SMS (sans dépendance Flutter).
const besoins = ['Nourriture', 'Transport', 'Loyer', 'Santé', 'Famille', 'Communication'];
const plaisirs = ['Sortie', 'Cadeau', 'Imprévu'];
const epargneOut = 'Épargne mise à l’abri';
const dimeOut = 'Dîme versée';
const categories = [...besoins, ...plaisirs, epargneOut, dimeOut];
const pct = {'Dîme': 10, 'Épargne': 40, 'Besoins': 35, 'Plaisir': 15};
const plans = {
  'Plan Akwɛ': pct,
  'Temps durs': {'Dîme': 10, 'Épargne': 20, 'Besoins': 55, 'Plaisir': 15},
  '50/30/20': {'Dîme': 0, 'Épargne': 20, 'Besoins': 50, 'Plaisir': 30},
  'Se payer en premier': {'Dîme': 0, 'Épargne': 10, 'Besoins': 90, 'Plaisir': 0},
};
const offrande = 3000;

/// Un plan personnalisé s'écrit « p:dîme,épargne,besoins,plaisir ».
Map<String, int> pctOf(String plan) {
  if (!plan.startsWith('p:')) return plans[plan] ?? pct;
  final v = plan.substring(2).split(',').map(int.parse).toList();
  return {'Dîme': v[0], 'Épargne': v[1], 'Besoins': v[2], 'Plaisir': v[3]};
}

class Tx {
  Tx(this.id, this.amount, this.date, this.label, [Map<String, int>? p, this.plan = 'Plan Akwɛ']) : parts = p ?? {};
  final String id, label, plan;
  final int amount; // positif : entrée, négatif : sortie
  final DateTime date;
  Map<String, int> parts;
  Map<String, dynamic> toJson() =>
      {'id': id, 'a': amount, 'd': date.toIso8601String(), 'l': label, 'p': parts, 'n': plan};
  static Tx fromJson(Map<String, dynamic> j) => Tx(j['id'], j['a'],
      DateTime.parse(j['d']), j['l'], Map<String, int>.from(j['p']), j['n'] ?? 'Plan Akwɛ');
}

class Parsed {
  Parsed(this.amount, this.label);
  final int amount;
  final String label;
}

Parsed? parseSms(String body) {
  final t = body.toLowerCase();
  if (RegExp('echec|échec|échoué|insuffisant').hasMatch(t)) return null;
  final m = RegExp(r'(\d[\d .,\u00a0\u202f]*)\s*(?:fcfa|xof|f cfa)').firstMatch(t);
  if (m == null) return null;
  final raw = m.group(1)!.trim().replaceAll(RegExp(r'[.,]\d{1,2}$'), '');
  final n = int.tryParse(raw.replaceAll(RegExp(r'\D'), ''));
  if (n == null || n == 0) return null;
  if (RegExp(r're[cç]u de|avez re[cç]u|(transfert|paiement|d[eé]p[oô]t) re[cç]u|d[eé]p[oô]t')
      .hasMatch(t)) {
    return Parsed(n, 'Argent reçu');
  }
  if (t.contains('retrait') || t.contains('retiré')) return Parsed(-n, 'Retrait');
  if (RegExp('paiement|payé|achat').hasMatch(t)) return Parsed(-n, 'Paiement');
  if (RegExp('transfert|envoy').hasMatch(t)) return Parsed(-n, 'Transfert envoyé');
  return null;
}

/// Solde de chaque enveloppe. Une sortie non détaillée est prise sur les Besoins.
Map<String, int> envelopes(List<Tx> txs) {
  final e = {for (final k in pct.keys) k: 0};
  final months = <String>{};
  for (final t in txs) {
    if (t.amount > 0) {
      var rest = t.amount;
      for (final k in ['Dîme', 'Épargne', 'Plaisir']) {
        final part = t.amount * pctOf(t.plan)[k]! ~/ 100;
        e[k] = e[k]! + part;
        rest -= part;
      }
      e['Besoins'] = e['Besoins']! + rest;
      if (pctOf(t.plan)['Dîme']! > 0 && months.add('${t.date.year}-${t.date.month}')) {
        e['Plaisir'] = e['Plaisir']! - offrande;
      }
    } else {
      var left = -t.amount;
      t.parts.forEach((cat, v) {
        final k = cat == epargneOut
            ? 'Épargne'
            : cat == dimeOut
                ? 'Dîme'
                : plaisirs.contains(cat)
                    ? 'Plaisir'
                    : 'Besoins';
        e[k] = e[k]! - v;
        left -= v;
      });
      e['Besoins'] = e['Besoins']! - left;
    }
  }
  return e;
}

String fcfa(int n) {
  final s = n.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ' ');
  return n < 0 ? '−$s' : s;
}
