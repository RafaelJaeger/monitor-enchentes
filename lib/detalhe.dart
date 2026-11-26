import 'package:flutter/material.dart';

import 'api.dart';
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
  };

  int dias = 1;
  String variavel = 'rio_nivel';
  late Future<List<Map<String, dynamic>>> serie = _buscar();

  Future<List<Map<String, dynamic>>> _buscar() =>
      widget.fonte.historico(widget.estacao.codigo, dias, periodos[dias]!);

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
        linha('Chuva em 24 h', 'chuva.acumulado.h024', 'mm'),
        linha('Temperatura', 'temperatura.atual', '°C'),
        linha('Sensação térmica', 'senstermica.atual', '°C'),
        linha('Umidade', 'umidade.atual', '%'),
        linha('Pressão', 'pressaoatmos.atual', 'hPa'),
        linha('Vento médio', 'vento.velocidade_media', 'km/h'),
        linha('Radiação solar', 'radiacaosolar.atual', 'W/m²'),
        const Card(
          child: ListTile(
            title: Text('Risco de alagamento: indisponível'),
            subtitle: Text('Depende do cálculo no backend, não fornecido por esta '
                'API. A cor da estação indica apenas a classificação do rio. '
                'Limiares numéricos também não são fornecidos.'),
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
            return Grafico(pontos: pontos, unidade: variaveis[variavel]!.$2);
          },
        ),
      ]),
    );
  }
}
