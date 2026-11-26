import 'package:flutter_test/flutter_test.dart';
import 'package:monitor_enchentes/api.dart';
import 'package:monitor_enchentes/models.dart';

void main() {
  test('demo cobre os quatro estados', () async {
    final lista = await ApiDemo().estacoes();
    expect(lista.map((e) => e.estado).toList(),
        [Estado.normal, Estado.atencao, Estado.alerta, Estado.critico]);
  });

  test('estação sem dados não é tratada como normal', () {
    final e = Estacao({'codigo': 'X'});
    expect(e.estado, Estado.semDado);
    expect(e.atrasada, isTrue);
  });

  test('limiares e risco ausentes não são inventados', () {
    final e = Estacao({'codigo': 'X'});
    expect(e.limiar('atencao'), isNull);
    expect(e.risco, isNull);
  });

  test('resposta inválida gera erro tratado', () {
    expect(() => lerEstacoes({}), throwsA(isA<ApiException>()));
  });

  test('formato de data enviado à API', () {
    expect(formatoApi(DateTime(2026, 1, 2, 3, 4, 5)), '2026-01-02 03:04:05');
  });
}
