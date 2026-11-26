import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import 'models.dart';

const endpoint = 'https://redehidrometeorologica.defesacivil.rs.gov.br/graphql';

class ApiException implements Exception {
  ApiException(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}

abstract class Fonte {
  bool get demo;
  Future<List<Estacao>> estacoes();
  Future<List<Map<String, dynamic>>> historico(
      String codigo, DateTime inicio, DateTime fim, String intervalo);
}

List<Estacao> lerEstacoes(Map<String, dynamic> corpo) {
  final lista = caminho(corpo, 'data.tags_data.qualle_meteorologia');
  if (lista is! List) throw ApiException('Resposta em formato inesperado.');
  return lista
      .whereType<Map>()
      .map((m) => Estacao(Map<String, dynamic>.from(m)))
      .toList();
}

String formatoApi(DateTime d) => d.toIso8601String().substring(0, 19).replaceFirst('T', ' ');

class ApiReal implements Fonte {
  ApiReal(this.consultaAtual, this.consultaHistorico);
  final String consultaAtual;
  final String consultaHistorico;

  @override
  bool get demo => false;

  /// Retorna null enquanto as consultas do guia não forem coladas nos assets.
  static Future<ApiReal?> carregar() async {
    final a = (await rootBundle.loadString('assets/tags_data.graphql')).trim();
    final h = (await rootBundle.loadString('assets/historic.graphql')).trim();
    if (a.isEmpty || h.isEmpty || a.startsWith('#') || h.startsWith('#')) {
      return null;
    }
    return ApiReal(a, h);
  }

  Future<Map<String, dynamic>> _post(String query,
      [Map<String, dynamic>? variaveis]) async {
    try {
      final r = await http
          .post(Uri.parse(endpoint),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'query': query,
                if (variaveis != null) 'variables': variaveis,
              }))
          .timeout(const Duration(seconds: 25));
      final corpo = jsonDecode(utf8.decode(r.bodyBytes));
      if (corpo is! Map<String, dynamic>) {
        throw ApiException('Resposta em formato inesperado.');
      }
      final erros = corpo['errors'];
      if (erros is List && erros.isNotEmpty) {
        throw ApiException('Erro da API: ${caminho(erros.first, 'message')}');
      }
      if (r.statusCode != 200) {
        throw ApiException('Serviço indisponível (HTTP ${r.statusCode}).');
      }
      return corpo;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Sem conexão ou serviço indisponível.');
    }
  }

  @override
  Future<List<Estacao>> estacoes() async =>
      lerEstacoes(await _post(consultaAtual));

  @override
  Future<List<Map<String, dynamic>>> historico(
      String codigo, DateTime inicio, DateTime fim, String intervalo) async {
    final corpo = await _post(consultaHistorico, {
      'stationCode': codigo,
      'startDate': formatoApi(inicio),
      'endDate': formatoApi(fim),
      'interval': intervalo,
    });
    final itens = caminho(corpo, 'data.historic.items');
    if (itens is! List) throw ApiException('Histórico em formato inesperado.');
    return itens
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
  }
}

/// Dados FICTÍCIOS, apenas para demonstrar as telas.
class ApiDemo implements Fonte {
  @override
  bool get demo => true;

  @override
  Future<List<Estacao>> estacoes() async {
    final agora = formatoApi(agoraBrasilia()).replaceFirst(' ', 'T');
    Estacao e(int i, String nome, String regiao, double lat, double lon,
            int status, double nivel, double chuva) =>
        Estacao({
          'codigo': 'DEMO-$i',
          'name': {'general': nome},
          'timestamp': agora,
          'limiares': {
            'atencao': nivel + (status >= 1 ? -0.3 : 0.5),
            'alerta': nivel + (status >= 2 ? -0.2 : 1.0),
            'criticidade': nivel + (status >= 3 ? -0.1 : 1.5),
          },
          'risco_alagamento': {
            'indicacao': status >= 2
                ? 'Potencial risco de alagamento (exemplo fictício)'
                : 'Sem indicação de risco (exemplo fictício)'
          },
          'position': {
            'municipio': 'Município fictício $i',
            'regiao': regiao,
            'bacia': 'Bacia fictícia',
            'latitude': lat,
            'longitude': lon,
          },
          'filter': {
            'relacao': {'tem_nivel_do_rio': true, 'tem_chuva_acumulada': true}
          },
          'data': {
            'rio': {
              'rio_nivel': {'value': nivel},
              'rio_alarmes': {
                'inundacao': {
                  'ativo': {'value': true},
                  'status': {'value': status},
                }
              }
            },
            'chuva': {
              'acumulado': {
                'h001': {'value': chuva},
                'h024': {'value': chuva * 6},
              }
            },
            'temperatura': {
              'atual': {'value': 19.5}
            },
            'umidade': {
              'atual': {'value': 82}
            },
          }
        });
    return [
      e(1, 'Estação fictícia A', 'Região Norte', -28.3, -52.4, 0, 2.1, 0.4),
      e(2, 'Estação fictícia B', 'Região Central', -29.5, -52.0, 1, 5.3, 4.2),
      e(3, 'Estação fictícia C', 'Região Metropolitana', -30.0, -51.2, 2, 3.4, 9.8),
      e(4, 'Estação fictícia D', 'Região Sul', -31.7, -52.3, 3, 4.9, 15.0),
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> historico(
      String codigo, DateTime inicio, DateTime fim, String intervalo) async {
    final passo = fim.difference(inicio).inSeconds ~/ 47;
    return List.generate(48, (i) {
      final t = inicio.add(Duration(seconds: i * passo));
      return {
        'ts': t.toIso8601String(),
        'codigo': codigo,
        'rio_nivel': 3 + sin(i / 7),
        'chuva_mm': max(0.0, 8 * sin(i / 5)),
        'temp_media': 19 + 4 * sin(i / 9),
        'sens_termica': 18 + 4 * sin(i / 9),
        'umid_rel': 75 + 10 * sin(i / 8),
        'pres_atmos': 1013 + 3 * sin(i / 11),
        'vento_vel_med': 10 + 4 * sin(i / 6),
      };
    });
  }
}
