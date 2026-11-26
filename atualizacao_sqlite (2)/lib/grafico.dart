import 'dart:math';

import 'package:flutter/material.dart';

import 'models.dart';

/// Gráfico de linha simples. Valores ausentes aparecem como interrupções.
class Grafico extends StatelessWidget {
  const Grafico({super.key, required this.pontos, required this.unidade});
  final List<Ponto> pontos;
  final String unidade;

  @override
  Widget build(BuildContext context) {
    final valores = pontos.map((p) => p.valor).whereType<double>().toList();
    if (valores.isEmpty) {
      return const SizedBox(
          height: 200, child: Center(child: Text('Sem dados no período.')));
    }
    final menor = valores.reduce(min);
    final maior = valores.reduce(max);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Máx.: ${maior.toStringAsFixed(2)} $unidade   '
          'Mín.: ${menor.toStringAsFixed(2)} $unidade'),
      const SizedBox(height: 8),
      SizedBox(
        height: 200,
        child: CustomPaint(
          painter: _Pintor(pontos, menor, maior,
              Theme.of(context).colorScheme.primary),
        ),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(dataHora(pontos.first.quando)),
        Text(dataHora(pontos.last.quando)),
      ]),
      const Text('Horário de Brasília', textAlign: TextAlign.center),
    ]);
  }
}

class _Pintor extends CustomPainter {
  _Pintor(this.pontos, this.menor, this.maior, this.cor);
  final List<Ponto> pontos;
  final double menor;
  final double maior;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final borda = Paint()
      ..color = Colors.grey
      ..style = PaintingStyle.stroke;
    canvas.drawRect(Offset.zero & size, borda);

    final inicio = pontos.first.quando.millisecondsSinceEpoch;
    final duracao = max(1, pontos.last.quando.millisecondsSinceEpoch - inicio);
    final faixa = maior - menor;
    final linha = Paint()
      ..color = cor
      ..strokeWidth = 2;

    Offset? anterior;
    for (final p in pontos) {
      final v = p.valor;
      if (v == null) {
        anterior = null;
        continue;
      }
      final x = (p.quando.millisecondsSinceEpoch - inicio) / duracao * size.width;
      final y = faixa == 0
          ? size.height / 2
          : size.height - 8 - (v - menor) / faixa * (size.height - 16);
      final atual = Offset(x, y);
      if (anterior != null) canvas.drawLine(anterior, atual, linha);
      canvas.drawCircle(atual, 1.5, linha);
      anterior = atual;
    }
  }

  @override
  bool shouldRepaint(_Pintor antigo) => antigo.pontos != pontos;
}
