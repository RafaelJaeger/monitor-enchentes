import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'api.dart';
import 'models.dart';

/// Guarda no SQLite as respostas da API e as usa quando a consulta falha.
/// Uma falha do banco nunca impede o uso dos dados recebidos pela rede.
class FonteCache implements Fonte {
  FonteCache(this.origem);
  final Fonte origem;
  Database? _db;

  /// Preenchidos somente quando os dados exibidos vieram do cache.
  DateTime? estacoesSalvasEm;
  final historicosSalvosEm = <String, DateTime>{};

  @override
  bool get demo => origem.demo;

  Future<Database> _banco() async => _db ??= await openDatabase(
        '${await getDatabasesPath()}/monitor.db',
        version: 1,
        onCreate: (db, _) => db.execute('CREATE TABLE cache ('
            'chave TEXT PRIMARY KEY, conteudo TEXT NOT NULL, '
            'salvo_em TEXT NOT NULL)'),
      );

  Future<void> _salvar(String chave, Object dados) async {
    try {
      await (await _banco()).insert(
          'cache',
          {
            'chave': chave,
            'conteudo': jsonEncode(dados),
            'salvo_em': agoraBrasilia().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {}
  }

  Future<(List<Map<String, dynamic>>, DateTime)?> _ler(String chave) async {
    try {
      final linhas = await (await _banco())
          .query('cache', where: 'chave = ?', whereArgs: [chave]);
      if (linhas.isEmpty) return null;
      final lista = jsonDecode(linhas.first['conteudo'] as String) as List;
      return (
        lista.map((m) => Map<String, dynamic>.from(m as Map)).toList(),
        DateTime.parse(linhas.first['salvo_em'] as String),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Estacao>> estacoes() async {
    try {
      final lista = await origem.estacoes();
      estacoesSalvasEm = null;
      await _salvar('estacoes', lista.map((e) => e.json).toList());
      return lista;
    } on ApiException {
      final salvo = await _ler('estacoes');
      if (salvo == null) rethrow;
      estacoesSalvasEm = salvo.$2;
      return salvo.$1.map(Estacao.new).toList();
    }
  }

  /// Períodos recentes são identificados pela duração; os demais, pelas datas.
  static String chaveHistorico(
      String codigo, DateTime inicio, DateTime fim, String intervalo) {
    final recente = agoraBrasilia().difference(fim).inMinutes < 5;
    final periodo = recente
        ? 'ultimos-${fim.difference(inicio).inHours}h'
        : '${formatoApi(inicio)}_${formatoApi(fim)}';
    return 'historico|$codigo|$intervalo|$periodo';
  }

  @override
  Future<List<Map<String, dynamic>>> historico(
      String codigo, DateTime inicio, DateTime fim, String intervalo) async {
    final chave = chaveHistorico(codigo, inicio, fim, intervalo);
    try {
      final itens = await origem.historico(codigo, inicio, fim, intervalo);
      historicosSalvosEm.remove(codigo);
      await _salvar(chave, itens);
      return itens;
    } on ApiException {
      final salvo = await _ler(chave);
      if (salvo == null) rethrow;
      historicosSalvosEm[codigo] = salvo.$2;
      return salvo.$1;
    }
  }
}
