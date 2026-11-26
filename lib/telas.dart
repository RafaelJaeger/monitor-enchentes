import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'detalhe.dart';
import 'models.dart';

class Principal extends StatefulWidget {
  const Principal({super.key, required this.fonte, required this.prefs});
  final Fonte fonte;
  final SharedPreferences prefs;
  @override
  State<Principal> createState() => _PrincipalState();
}

class _PrincipalState extends State<Principal> {
  List<Estacao> estacoes = [];
  late Set<String> favoritas =
      (widget.prefs.getStringList('favoritas') ?? []).toSet();
  bool carregando = true;
  String? erro;
  int aba = 0;
  String busca = '';
  String? regiao;
  String tipo = 'Todas';
  DateTime? ultimaConsulta;

  @override
  void initState() {
    super.initState();
    atualizar();
  }

  Future<void> atualizar() async {
    setState(() {
      carregando = true;
      erro = null;
    });
    try {
      final lista = await widget.fonte.estacoes();
      if (!mounted) return;
      setState(() {
        estacoes = lista;
        ultimaConsulta = DateTime.now();
      });
      _avisarFavoritas();
    } catch (e) {
      if (mounted) setState(() => erro = '$e');
    } finally {
      if (mounted) setState(() => carregando = false);
    }
  }

  /// Aviso dentro do app (não é notificação do sistema).
  void _avisarFavoritas() {
    final n = estacoes
        .where((e) =>
            favoritas.contains(e.codigo) &&
            !e.atrasada &&
            e.estado != Estado.normal &&
            e.estado != Estado.semDado)
        .length;
    if (n > 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('$n estação(ões) favorita(s) fora da normalidade. '
              'Consulte a Defesa Civil.')));
    }
  }

  void favoritar(String codigo) {
    setState(() {
      if (!favoritas.remove(codigo)) favoritas.add(codigo);
    });
    widget.prefs.setStringList('favoritas', favoritas.toList());
  }

  void abrir(Estacao e) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => Detalhe(estacao: e, fonte: widget.fonte)));

  List<Estacao> get filtradas => estacoes.where((e) {
        final texto = '${e.nome} ${e.codigo}'.toLowerCase();
        return texto.contains(busca.toLowerCase()) &&
            (regiao == null || e.regiao == regiao) &&
            (tipo == 'Todas' ||
                (tipo == 'Fluviométrica' && e.fluviometrica) ||
                (tipo == 'Meteorológica' && e.meteorologica));
      }).toList();

  Widget cartao(Estacao e) => Card(
        child: ListTile(
          leading: Icon(Icons.circle, color: e.estado.cor),
          title: Text(e.nome),
          subtitle: Text('${e.estado.rotulo} • ${e.regiao}\n'
              '${e.atrasada ? 'DADOS ATRASADOS • ' : ''}${dataHora(e.atualizacao)}'),
          isThreeLine: true,
          trailing: IconButton(
            tooltip: 'Favoritar',
            icon: Icon(favoritas.contains(e.codigo)
                ? Icons.star
                : Icons.star_border),
            onPressed: () => favoritar(e.codigo),
          ),
          onTap: () => abrir(e),
        ),
      );

  Widget resumo() {
    final fav = estacoes.where((e) => favoritas.contains(e.codigo)).toList();
    return RefreshIndicator(
      onRefresh: atualizar,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in Estado.values)
            Chip(
              avatar: Icon(Icons.circle, color: s.cor),
              label: Text(
                  '${s.rotulo}: ${estacoes.where((e) => e.estado == s && !e.atrasada).length}'),
            ),
          Chip(label: Text('Atrasadas: ${estacoes.where((e) => e.atrasada).length}')),
        ]),
        const SizedBox(height: 16),
        Text('Estações acompanhadas',
            style: Theme.of(context).textTheme.titleLarge),
        if (fav.isEmpty)
          const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Toque na estrela de uma estação, na aba Estações.')),
        ...fav.map(cartao),
      ]),
    );
  }

  Widget filtros() {
    final regioes = estacoes.map((e) => e.regiao).toSet().toList()..sort();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(children: [
        TextFormField(
          initialValue: busca,
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search), labelText: 'Buscar estação'),
          onChanged: (v) => setState(() => busca = v),
        ),
        Row(children: [
          Expanded(
            child: DropdownButton<String?>(
              isExpanded: true,
              value: regioes.contains(regiao) ? regiao : null,
              items: [
                const DropdownMenuItem(value: null, child: Text('Todas as regiões')),
                for (final r in regioes)
                  DropdownMenuItem(value: r, child: Text(r)),
              ],
              onChanged: (v) => setState(() => regiao = v),
            ),
          ),
          const SizedBox(width: 12),
          DropdownButton<String>(
            value: tipo,
            items: [
              for (final t in ['Todas', 'Fluviométrica', 'Meteorológica'])
                DropdownMenuItem(value: t, child: Text(t)),
            ],
            onChanged: (v) => setState(() => tipo = v ?? 'Todas'),
          ),
        ]),
      ]),
    );
  }

  Widget lista() {
    final itens = filtradas;
    return Column(children: [
      filtros(),
      Expanded(
        child: itens.isEmpty
            ? const Center(child: Text('Nenhuma estação encontrada.'))
            : ListView.builder(
                itemCount: itens.length,
                itemBuilder: (_, i) => cartao(itens[i])),
      ),
    ]);
  }

  /// Usa os mesmos filtros da aba Estações.
  Widget mapa() => FlutterMap(
        options: const MapOptions(
            initialCenter: LatLng(-30.0, -53.0), initialZoom: 6),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'br.com.exemplo.monitor_enchentes',
          ),
          MarkerLayer(markers: [
            for (final e in filtradas)
              if (e.latitude != null && e.longitude != null)
                Marker(
                  point: LatLng(e.latitude!, e.longitude!),
                  width: 44,
                  height: 44,
                  child: GestureDetector(
                    onTap: () => abrir(e),
                    child: Icon(Icons.location_on,
                        size: 36,
                        color: e.atrasada ? Colors.grey : e.estado.cor),
                  ),
                ),
          ]),
          const SimpleAttributionWidget(
              source: Text('OpenStreetMap contributors')),
        ],
      );

  Widget sobre() => ListView(padding: const EdgeInsets.all(16), children: const [
        Text('Fonte dos dados',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text('Rede Hidrometeorológica, Defesa Civil do Rio Grande do Sul / '
            'Casa Militar. Informações providas por MKS. No modo demonstração, '
            'todos os dados são fictícios.'),
        SizedBox(height: 16),
        Text('Limites dos indicadores',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text('As cores refletem a classificação de inundação enviada pela fonte. '
            'O app não define limiares. Os valores numéricos dos limiares não '
            'são fornecidos pelas consultas usadas. A indicação de risco de '
            'alagamento por nível e chuva depende de um backend que ainda não '
            'está disponível. Leituras com mais de 20 minutos são marcadas como '
            'atrasadas.'),
        SizedBox(height: 16),
        Text('Aviso',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text('Este aplicativo não é oficial nem garante previsão de enchentes. '
            'Não substitui os comunicados da Defesa Civil. Em emergência, '
            'ligue 199 (Defesa Civil) ou 193 (Bombeiros).'),
      ]);

  @override
  Widget build(BuildContext context) {
    final Widget corpo;
    if (aba == 3) {
      corpo = sobre();
    } else if (carregando && estacoes.isEmpty) {
      corpo = const Center(child: CircularProgressIndicator());
    } else if (estacoes.isEmpty) {
      corpo = Center(child: Text(erro ?? 'Dados ausentes.'));
    } else {
      corpo = [resumo, lista, mapa][aba]();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Monitor de Enchentes'), actions: [
        IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: carregando ? null : atualizar),
      ]),
      body: Column(children: [
        if (widget.fonte.demo)
          Container(
              width: double.infinity,
              color: Colors.amber.shade200,
              padding: const EdgeInsets.all(8),
              child: const Text('MODO DEMONSTRAÇÃO: dados fictícios',
                  style: TextStyle(color: Colors.black))),
        if (carregando) const LinearProgressIndicator(),
        if (erro != null && estacoes.isNotEmpty)
          Text('$erro Exibindo a última consulta (${dataHora(ultimaConsulta)}).'),
        Expanded(child: corpo),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: aba,
        onDestinationSelected: (i) => setState(() => aba = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'Resumo'),
          NavigationDestination(icon: Icon(Icons.list), label: 'Estações'),
          NavigationDestination(icon: Icon(Icons.map), label: 'Mapa'),
          NavigationDestination(icon: Icon(Icons.info), label: 'Sobre'),
        ],
      ),
    );
  }
}
