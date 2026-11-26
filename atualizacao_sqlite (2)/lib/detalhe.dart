import 'package:flutter/material.dart';

import 'api.dart';
import 'cache.dart';
import 'grafico.dart';
import 'models.dart';

class Detalhe extends StatefulWidget {
  const Detalhe({super.key, required this.estacao, required this.fonte});
  final Estacao estacao;
  final Fonte fonte;
  @override
  State<Detalhe> createState() => _DetalheState();
}

class _DetalheState extends State<Detalhe> {
  // dias -> intervalo. 89 dias para ficar dentro do limite de 3 meses.
  static const periodos = {1: 'HOUR_1', 7: 'HOUR_3', 30: 'HOUR_6', 89: 'HOUR_12'};
  static const variaveis = {
    'rio_nivel': ('Nível do rio', 'm'),
    'chuva_mm': ('Chuva', 'mm'),
    'temp_media': ('Temperatura', '°C'),
    'sens_termica': ('Sensação térmica', '°C'),
    'umid_rel': ('Umidade', '%'),
    'pres_atmos': ('Pressão', 'hPa'),
    'vento_vel_med': ('Vento médio', 'km/h'),
    'vento_vel_max': ('Vento máximo', 'km/h'),
    'vento_dir': ('Direção do vento', '°'),
    'radiacao': ('Radiação solar', 'W/m²'),
    'rio_variacao': ('Variação do rio', 'm'),
    'chuva_taxa_med': ('Taxa média de chuva', 'mm/h'),
  };

  int? dias = 1; // null = período personalizado
  DateTimeRange? faixa;
  String variavel = 'rio_nivel';
  late Future<List<Map<String, dynamic>>> serie = _buscar();

  Future<List<Map<String, dynamic>>> _buscar() {
    final agora = agoraBrasilia();
    var inicio = agora.subtract(Duration(days: dias ?? 1));
    var fim = agora;
    var intervalo = periodos[dias] ?? 'HOUR_1';
    final f = faixa;
    if (dias == null && f != null) {
      inicio = f.start;
      fim = DateTime(f.end.year, f.end.month, f.end.day, 23, 59, 59);
      if (fim.isAfter(agora)) fim = agora;
      final total = fim.difference(inicio).inDays;
      intervalo = total > 30 ? 'HOUR_12' : total > 7 ? 'HOUR_6' : 'HOUR_1';
    }
    return widget.fonte
        .historico(widget.estacao.codigo, inicio, fim, intervalo);
  }

  Future<void> _escolherPeriodo() async {
    final hoje = agoraBrasilia();
    final f = await showDateRangePicker(
      context: context,
      firstDate: DateTime(hoje.year, hoje.month, hoje.day - 89),
      lastDate: DateTime(hoje.year, hoje.month, hoje.day),
    );
    if (f == null || !mounted) return;
    setState(() {
      faixa = f;
      dias = null;
      serie = _buscar();
    });
  }

  String _metros(double? v) =>
      v == null ? 'não informado pelo serviço' : '${v.toStringAsFixed(2)} m';

  Widget linha(String rotulo, String path, String unidade) {
    final v = widget.estacao.valor(path);
    if (v == null) return const SizedBox.shrink();
    return ListTile(
        dense: true, title: Text(rotulo), trailing: Text('$v $unidade'));
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.estacao;
    return Scaffold(
      appBar: AppBar(title: Text(e.nome)),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Card(
          child: ListTile(
            leading: Icon(Icons.circle, color: e.estado.cor),
            title: Text(e.estado.rotulo),
            subtitle: Text('${e.codigo} • ${e.regiao} • ${e.bacia}\n'
                'Medição: ${dataHora(e.atualizacao)} (Brasília)'
                '${e.atrasada ? '\nATENÇÃO: dados atrasados' : ''}'),
          ),
        ),
        linha('Nível do rio', 'rio.rio_nivel', 'm'),
        linha('Chuva em 1 h', 'chuva.acumulado.h001', 'mm'),
        for (final h in ['003', '006', '012', '024', '048', '168'])
          linha('Chuva em ${int.parse(h)} h', 'chuva.acumulado.h$h', 'mm'),
        linha('Vento máximo', 'vento.velocidade_maxima', 'km/h'),
        linha('Direção do vento', 'vento.direcao', '°'),
        linha('Temperatura', 'temperatura.atual', '°C'),
        linha('Sensação térmica', 'senstermica.atual', '°C'),
        linha('Umidade', 'umidade.atual', '%'),
        linha('Pressão', 'pressaoatmos.atual', 'hPa'),
        linha('Vento médio', 'vento.velocidade_media', 'km/h'),
        linha('Radiação solar', 'radiacaosolar.atual', 'W/m²'),
        Card(
          child: ListTile(
            title: const Text('Limiares do nível do rio'),
            subtitle: Text('Atenção: ${_metros(e.limiar('atencao'))}\n'
                'Alerta: ${_metros(e.limiar('alerta'))}\n'
                'Criticidade: ${_metros(e.limiar('criticidade'))}'),
          ),
        ),
        Card(
          child: ListTile(
            title: const Text('Potencial risco de alagamento'),
            subtitle: Text('${e.risco ?? 'Indisponível: o serviço não enviou o resultado.'}\n'
                'Indicativo, não é previsão garantida.'),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          for (final d in periodos.keys)
            ChoiceChip(
              label: Text(d == 1 ? '24 h' : '$d dias'),
              selected: dias == d,
              onSelected: (_) => setState(() {
                dias = d;
                serie = _buscar();
              }),
            ),
          ChoiceChip(
            label: const Text('Personalizado'),
            selected: dias == null,
            onSelected: (_) => _escolherPeriodo(),
          ),
        ]),
        DropdownButton<String>(
          isExpanded: true,
          value: variavel,
          items: [
            for (final v in variaveis.entries)
              DropdownMenuItem(
                  value: v.key, child: Text('${v.value.$1} (${v.value.$2})')),
          ],
          onChanged: (v) => setState(() => variavel = v!),
        ),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: serie,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.hasError) {
              return Column(children: [
                Text('${s.error}'),
                TextButton(
                    onPressed: () => setState(() {
                          serie = _buscar();
                        }),
                    child: const Text('Tentar novamente')),
              ]);
            }
            final pontos = <Ponto>[
              for (final item in s.data!)
                if (DateTime.tryParse('${item['ts']}') != null)
                  Ponto(DateTime.parse('${item['ts']}'), numero(item[variavel])),
            ];
            final fonte = widget.fonte;
            final salvoEm = fonte is FonteCache
                ? fonte.historicosSalvosEm[e.codigo]
                : null;
            return Column(children: [
              if (salvoEm != null)
                Text('Sem atualização: histórico salvo em ${dataHora(salvoEm)}.'),
              Grafico(pontos: pontos, unidade: variaveis[variavel]!.$2),
            ]);
          },
        ),
      ]),
    );
  }
}
