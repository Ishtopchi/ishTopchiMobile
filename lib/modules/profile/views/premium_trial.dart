import 'package:flutter/material.dart';

const trialEnabled = bool.fromEnvironment('ISHTOPCHI_INTERNAL_TRIAL');

class PremiumTrial extends StatefulWidget {
  const PremiumTrial({super.key});
  @override
  State<PremiumTrial> createState() => _TrialState();
}

class _TrialState extends State<PremiumTrial> {
  final enabled = <String>{};
  static const options = [
    ('TOP', 'E’lon ro‘yxat boshida turadi.'),
    ('Rangli e’lon', 'Kartochka rang bilan ajratiladi.'),
    ('Premium profil', 'Kompaniya nomi yonida Premium belgisi chiqadi.'),
    ('Kompaniya tarifi', 'Bir nechta vakansiya birgalikda ko‘rinadi.'),
    ('Hududiy reklama', 'Tanlangan hudud uchun banner chiqadi.'),
    ('Xizmat reklamasi', 'Usta kartasi xizmatlar blokida ajratiladi.'),
  ];
  String area = 'Toshkent';
  @override
  Widget build(BuildContext context) {
    final company =
        enabled.contains('Premium profil')
            ? 'Namuna Market · Premium'
            : 'Namuna Market';
    final job = Card(
      color:
          enabled.contains('Rangli e’lon')
              ? Theme.of(context).colorScheme.primaryContainer
              : null,
      child: ListTile(
        title: Text(enabled.contains('TOP') ? 'TOP · Sotuvchi' : 'Sotuvchi'),
        subtitle: Text(company),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Premium · Sinov')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Faqat namuna. To‘lov olinmaydi. Boshqalarga ko‘rinmaydi.',
            ),
            for (final item in options)
              SwitchListTile.adaptive(
                title: Text(item.$1),
                subtitle: Text(item.$2),
                value: enabled.contains(item.$1),
                onChanged:
                    (v) => setState(() {
                      if (v) {
                        enabled.add(item.$1);
                      } else {
                        enabled.remove(item.$1);
                      }
                    }),
              ),
            if (enabled.contains('Hududiy reklama'))
              TextFormField(
                initialValue: area,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Hudud'),
                onChanged: (v) => setState(() => area = v),
              ),
            const Divider(),
            const Text('Namuna qanday ko‘rinadi'),
            if (enabled.contains('Hududiy reklama'))
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: ListTile(
                  title: Text('$area · Reklama'),
                  subtitle: const Text('Namuna Market jamoasiga qo‘shiling'),
                ),
              ),
            if (enabled.contains('TOP')) job,
            const Card(
              child: ListTile(
                title: Text('Kuryer'),
                subtitle: Text('Yetkazib berish xizmati'),
              ),
            ),
            if (!enabled.contains('TOP')) job,
            if (enabled.contains('Kompaniya tarifi'))
              Card(
                child: ListTile(
                  title: const Text('Kassir'),
                  subtitle: Text(company),
                ),
              ),
            if (enabled.contains('Xizmat reklamasi'))
              const Card(
                child: ListTile(
                  leading: Icon(Icons.handyman),
                  title: Text('Elektrik · Reklama'),
                  subtitle: Text('Xizmatlar'),
                ),
              ),
            TextButton(
              onPressed: () => setState(enabled.clear),
              child: const Text('Sinov sozlamalarini tozalash'),
            ),
          ],
        ),
      ),
    );
  }
}
