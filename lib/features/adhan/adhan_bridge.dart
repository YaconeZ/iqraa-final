import 'dart:io' show Platform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class NativeStatus {
  final bool exactAllowed;
  final bool notificationsAllowed;
  final bool batteryUnrestricted;
  final bool fullScreenAllowed; // pantallas sobre el bloqueo (Android 14+: permiso especial)
  final bool overlayAllowed; // «mostrar sobre otras apps»: pantalla completa con el teléfono en uso
  const NativeStatus({
    this.exactAllowed = true,
    this.notificationsAllowed = true,
    this.batteryUnrestricted = true,
    this.fullScreenAllowed = true,
    this.overlayAllowed = true,
  });
}

/// Puente con el código nativo de Android (alarmas exactas, servicio de audio en primer plano
/// y notificaciones con botones). Fuera de Android todas las llamadas son inofensivas.
class AdhanBridge {
  static const MethodChannel _ch = MethodChannel('iqra/adhan');

  bool get supported => Platform.isAndroid;

  Future<T?> _call<T>(String method, [Object? args]) async {
    if (!supported) return null;
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Sustituye TODAS las alarmas programadas por [alarms]. Devuelve cuántas quedaron.
  Future<int> schedule(List<Map<String, Object?>> alarms) async => (await _call<int>('schedule', {'alarms': alarms})) ?? 0;

  Future<void> cancelAll() => _call<void>('cancelAll');

  /// Programa alarmas de PRUEBA (no tocan las reales).
  Future<void> scheduleTest(List<Map<String, Object?>> alarms) => _call<void>('scheduleTest', {'alarms': alarms});

  /// Cancela una alarma concreta y su notificación (p. ej. el seguimiento ya respondido en la app).
  Future<void> cancel(int id) => _call<void>('cancel', {'id': id});

  Future<NativeStatus> status() async {
    final m = await _call<Map>('status');
    if (m == null) return const NativeStatus();
    return NativeStatus(
      exactAllowed: m['exact'] as bool? ?? true,
      notificationsAllowed: m['notifications'] as bool? ?? true,
      batteryUnrestricted: m['battery'] as bool? ?? true,
      fullScreenAllowed: m['fullScreen'] as bool? ?? true,
      overlayAllowed: m['overlay'] as bool? ?? true,
    );
  }

  Future<void> openExactAlarmSettings() => _call<void>('openExactAlarmSettings');
  Future<void> openBatterySettings() => _call<void>('openBatterySettings');
  Future<void> openFullScreenSettings() => _call<void>('openFullScreenSettings');
  Future<void> openOverlaySettings() => _call<void>('openOverlaySettings');
  Future<void> openNotificationSettings() => _call<void>('openNotificationSettings');

  /// Respuestas dadas desde las notificaciones mientras la app estaba cerrada.
  Future<List<Map<String, dynamic>>> drainEvents() async {
    final l = await _call<List>('drainEvents');
    return [for (final e in l ?? const []) Map<String, dynamic>.from(e as Map)];
  }

  /// Demostración del Adhan (fuente: `file:/ruta` o `url:https://…`).
  Future<bool> preview(String source, String stream) async => (await _call<bool>('preview', {'source': source, 'stream': stream})) ?? false;

  Future<void> stopPreview() => _call<void>('stopPreview');

  void setHandler({required void Function() onEvents, required void Function(bool playing, bool error) onPreview}) {
    if (!supported) return;
    _ch.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'eventsAvailable':
          onEvents();
        case 'previewState':
          final a = Map<String, dynamic>.from(call.arguments as Map);
          onPreview(a['playing'] as bool? ?? false, a['error'] as bool? ?? false);
      }
      return null;
    });
  }
}

final adhanBridgeProvider = Provider<AdhanBridge>((ref) => AdhanBridge());
