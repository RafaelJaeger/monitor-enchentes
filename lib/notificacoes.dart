import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notificações locais do Android. Não há serviço externo de disparo (push):
/// são emitidas quando o app consulta os dados, ou pelo botão de teste.
class Notificacoes {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _iniciado = false;

  /// Retorna false se não houver permissão ou se o plugin falhar.
  static Future<bool> mostrar(int id, String titulo, String texto) async {
    try {
      if (!_iniciado) {
        await _plugin.initialize(const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher')));
        _iniciado = true;
      }
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final permitido = await android?.requestNotificationsPermission();
      if (permitido == false) return false;
      await _plugin.show(
          id,
          titulo,
          texto,
          const NotificationDetails(
              android: AndroidNotificationDetails('alertas', 'Alertas indicativos',
                  importance: Importance.high, priority: Priority.high)));
      return true;
    } catch (_) {
      return false;
    }
  }
}
