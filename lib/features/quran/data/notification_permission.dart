import 'dart:io';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Android 13+ exige POST_NOTIFICATIONS solo para MOSTRAR la notificación del reproductor.
/// NO es lo que permite iniciar el servicio en primer plano (eso lo cubren FOREGROUND_SERVICE
/// y FOREGROUND_SERVICE_MEDIA_PLAYBACK del manifiesto): si se deniega, el audio sigue sonando
/// con la pantalla apagada; solo falta la notificación con controles.
///
/// Se pide cuando el usuario pulsa reproducir por primera vez, nunca al abrir la app, y como
/// mucho dos veces en total para no insistir.
Future<void> requestNotificationPermissionIfNeeded(SharedPreferences prefs) async {
  if (!Platform.isAndroid) return;
  const key = 'quran.notifAsks';
  try {
    final status = await Permission.notification.status; // en Android < 13 ya viene concedido
    if (!status.isDenied) return; // concedido o bloqueado para siempre
    final asked = prefs.getInt(key) ?? 0;
    if (asked >= 2) return;
    await prefs.setInt(key, asked + 1);
    await Permission.notification.request();
  } catch (_) {/* sin permiso la reproducción funciona igual */}
}
