import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'cache.dart';
import 'telas.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Monitor de Enchentes',
        debugShowCheckedModeBanner: false,
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const Inicio(),
      );
}

class Inicio extends StatefulWidget {
  const Inicio({super.key});
  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  late final Future<(Fonte, SharedPreferences)> _preparo = _preparar();

  Future<(Fonte, SharedPreferences)> _preparar() async {
    final real = await ApiReal.carregar();
    final Fonte fonte = real == null ? ApiDemo() : FonteCache(real);
    return (fonte, await SharedPreferences.getInstance());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _preparo,
        builder: (context, s) {
          if (s.hasError) {
            return Scaffold(body: Center(child: Text('Falha ao iniciar: ${s.error}')));
          }
          if (!s.hasData) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          return Principal(fonte: s.data!.$1, prefs: s.data!.$2);
        },
      );
}
