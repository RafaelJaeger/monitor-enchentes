import 'package:flutter/material.dart';

enum Estado {
  normal('Normalidade', Colors.green),
  atencao('Atenção', Color(0xFFF9A825)),
  alerta('Alerta', Colors.deepOrange),
  critico('Criticidade (inundação)', Colors.red),
  semDado('Sem classificação', Colors.grey);

  const Estado(this.rotulo, this.cor);
  final String rotulo;
  final Color cor;
}

/// Navega com segurança em mapas aninhados do JSON.
dynamic caminho(dynamic json, String path) {
  dynamic atual = json;
  for (final parte in path.split('.')) {
    if (atual is! Map) return null;
    atual = atual[parte];
  }
  return atual;
}

double? numero(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

/// O guia indica horário de Brasília, sem fuso no texto.
String dataHora(DateTime? d) {
  if (d == null) return 'horário indisponível';
  String p(int n) => n.toString().padLeft(2, '0');
  return '${p(d.day)}/${p(d.month)}/${d.year} ${p(d.hour)}:${p(d.minute)}';
}

DateTime agoraBrasilia() {
  final u = DateTime.now().toUtc().subtract(const Duration(hours: 3));
  return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second);
}

class Estacao {
  Estacao(this.json);
  final Map<String, dynamic> json;

  String get codigo => '${json['codigo']}';

  String get nome {
    final n = json['name'];
    if (n is String) return n;
    final partes = ['prefix', 'general', 'local']
        .map((k) => caminho(json, 'name.$k'))
        .whereType<String>()
        .where((s) => s.trim().isNotEmpty);
    return partes.isEmpty ? codigo : partes.join(' - ');
  }

  String get regiao => '${caminho(json, 'position.regiao') ?? 'Não informada'}';
  String get bacia => '${caminho(json, 'position.bacia') ?? 'Não informada'}';
  double? get latitude => numero(caminho(json, 'position.latitude'));
  double? get longitude => numero(caminho(json, 'position.longitude'));

  /// Opcional: o filtro aparece somente se a fonte informar o município.
  String? get municipio => caminho(json, 'position.municipio') as String?;

  /// Contrato proposto ao backend (opcional). Não consta do resumo do guia.
  /// "limiares": {"atencao": m, "alerta": m, "criticidade": m}
  double? limiar(String nome) => numero(caminho(json, 'limiares.$nome'));

  /// Contrato proposto: "risco_alagamento": {"indicacao": "texto"}.
  /// O resultado vem pronto do serviço; o app não faz o cruzamento.
  String? get risco =>
      caminho(json, 'risco_alagamento.indicacao') as String?;

  bool get fluviometrica =>
      caminho(json, 'filter.relacao.tem_nivel_do_rio') == true;
  bool get meteorologica =>
      caminho(json, 'filter.relacao.tem_chuva_acumulada') == true;

  double? valor(String path) => numero(caminho(json, 'data.$path.value'));

  DateTime? get atualizacao => DateTime.tryParse('${json['timestamp']}');

  bool get atrasada {
    final t = atualizacao;
    return t == null || agoraBrasilia().difference(t).inMinutes > 20;
  }

  /// Usa somente a classificação enviada pela fonte; o app não calcula limiar.
  Estado get estado {
    const base = 'data.rio.rio_alarmes.inundacao';
    if (caminho(json, '$base.ativo.value') != true) return Estado.semDado;
    final s = numero(caminho(json, '$base.status.value'))?.toInt();
    if (s == null || s < 0 || s > 3) return Estado.semDado;
    return Estado.values[s];
  }
}

class Ponto {
  Ponto(this.quando, this.valor);
  final DateTime quando;
  final double? valor;
}
