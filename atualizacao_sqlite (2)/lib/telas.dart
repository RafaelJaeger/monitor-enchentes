import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'cache.dart';
import 'detalhe.dart';
import 'models.dart';
import 'notificacoes.dart';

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
  String? municipio;
  final avisados = <String>{};
  String tipo = 'Todas';
  DateTime? ultimaConsulta;

  @override
  void initState() {
    super.initState();
    atualizar();
    // A fonte atualiza a cada 5 minutos. Vale somente com o app em execução.
    relogio = Timer.periodic(const Duration(minutes: 5), (_) {
      if (!carregando) atualizar();
    });
  }

  Timer? relogio;

  @override
  void dispose() {
    relogio?.cancel();
    super.dispose();
  }

  String? get avisoCache {
    final f = widget.fonte;
    if (f is! FonteCache || f.estacoesSalvasEm == null) return null;
    return 'SEM ATUALIZAÇÃO: exibindo dados salvos no celular em '
        '${dataHora(f.estacoesSalvasEm)} (Brasília).';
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
        if (avisoCache == null) ultimaConsulta = agoraBrasilia();
      });
      _avisarFavoritas();
    } catch (e) {
      if (mounted) setState(() => erro = '$e');
    } finally {
      if (mounted) setState(() => carregando = false);
    }
  }

  /// Notifica cada favorita uma vez por estado enquanto o app está aberto.
  Future<void> _avisarFavoritas() async {
    final alertas = estacoes
        .where((e) =>
            favoritas.contains(e.codigo) &&
            !e.atrasada &&
            e.estado != Estado.normal &&
            e.estado != Estado.semDado)
        .toList();
    for (final e in alertas) {
      final chave = '${e.codigo}:${e.estado.name}';
      if (avisados.contains(chave)) continue;
      final ok = await Notificacoes.mostrar(
          e.codigo.hashCode & 0x7fffffff,
          '${widget.fonte.demo ? '[FICTÍCIO] ' : ''}${e.estado.rotulo}: ${e.nome}',
          'Alerta indicativo, não oficial. Consulte a Defesa Civil.');
      if (ok) avisados.add(chave);
    }
    if (alertas.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${alertas.length} favorita(s) fora da normalidade. '
              'Consulte a Defesa Civil.')));
    }
  }

  Future<void> testarNotificacao() async {
    final ok = await Notificacoes.mostrar(
        0, 'Notificação de TESTE', 'Teste local. Não é um alerta real.');
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Não foi possível notificar. Verifique a permissão.')));
    }
  }

  void favoritar(String codigo) {
    setState(() {
      if (!favoritas.remove(codigo)) favoritas.add(codigo);
    });
    widget.prefs.setStringList('favoritas', favoritas.toList());
    _avisarFavoritas();
  }

  void abrir(Estacao e) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => Detalhe(estacao: e, fonte: widget.fonte)));

  List<Estacao> get filtradas => estacoes.where((e) {
        final texto = '${e.nome} ${e.codigo} ${e.municipio ?? ''}'.toLowerCase();
        return texto.contains(busca.toLowerCase()) &&
            (regiao == null || e.regiao == regiao) &&
            (municipio == null || e.municipio == municipio) &&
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
    final municipios = estacoes.map((e) => e.municipio).whereType<String>().toSet().toList()
      ..sort();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(children: [
        TextFormField(
          initialValue: busca,
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search), labelText: 'Buscar estação'),
          onChanged: (v) => setState(() => busca = v),
        ),
        if (municipios.isNotEmpty)
          DropdownButton<String?>(
            isExpanded: true,
            value: municipios.contains(municipio) ? municipio : null,
            items: [
              const DropdownMenuItem(value: null, child: Text('Todos os municípios')),
              for (final m in municipios)
                DropdownMenuItem(value: m, child: Text(m)),
            ],
            onChanged: (v) => setState(() => municipio = v),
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

  Widget sobre() => ListView(padding: const EdgeInsets.all(16), children: [
        FilledButton.icon(
            onPressed: testarNotificacao,
            icon: const Icon(Icons.notifications),
            label: const Text('Enviar notificação de teste')),
        const SizedBox(height: 16),
        ...const [
        Text('Fonte dos dados',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text('Rede Hidrometeorológica, Defesa Civil do Rio Grande do Sul / '
            'Casa Militar. Informações providas por MKS. No modo demonstração, '
            'todos os dados são fictícios.'),
        SizedBox(height: 16),
        Text('Limites dos indicadores',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text('As cores refletem a classificação de inundação enviada pela fonte. '
            'O app não define limiares nem calcula risco: os valores e a '
            'indicação de alagamento só aparecem se o serviço os enviar. '
            'Notificações são locais e emitidas ao consultar os dados; não há '
            'envio com o app fechado. Leituras com mais de 20 minutos são marcadas como '
            'atrasadas.'),
        SizedBox(height: 16),
        Text('Aviso',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text('Este aplicativo não é oficial nem garante previsão de enchentes. '
            'Não substitui os comunicados da Defesa Civil. Em emergência, '
            'ligue 199 (Defesa Civil) ou 193 (Bombeiros).'),
        ],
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
        if (avisoCache != null)
          Container(
              width: double.infinity,
              color: Colors.orange.shade200,
              padding: const EdgeInsets.all(8),
              child: Text(avisoCache!,
                  style: const TextStyle(color: Colors.black))),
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
