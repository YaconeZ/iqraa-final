# Iqra — auditoría y optimización (v0.4.1)

Tecnología real: Flutter/Dart (Android + iOS), Riverpod, go_router, shared_preferences,
WebView (flutter_inappwebview) solo para el onboarding de la Tierra 3D (three.js).
No existen todavía: Mushaf, audio, base de datos Drift, backend ni notificaciones, así que
las fases 3, 4, 7 y la parte de audio/notificaciones de la 5 no tienen nada que optimizar aún.

## Problemas encontrados (prioridad) y qué se hizo
| Prio | Problema | Solución |
|---|---|---|
| Alta | Texturas 8K de la Tierra: 3 × 8192×4096 ≈ 537 MB de GPU estimados (riesgo de cierre en gama media) | Reescaladas a 4096×2048: ≈ 134 MB estimados |
| Alta | Inicio: `setState` cada segundo reconstruía toda la pantalla y recalculaba 3 horarios por segundo | Horarios cacheados por día/ubicación/ajustes (`scheduleProvider`); el segundero solo reconstruye la tarjeta |
| Alta | Brújula: el stream del sensor reconstruía toda la pantalla ~50 veces/s y seguía activo con la pestaña oculta o la app en segundo plano | Suscripción solo con pestaña visible y app en primer plano; lecturas ≥50 ms y cambios ≥0,7°; solo se reconstruye el dial |
| Alta | El temporizador de Inicio seguía corriendo con la pestaña oculta o en segundo plano | Pausa automática (TickerMode + ciclo de vida) |
| Media | `MaterialApp` se reconstruía con cualquier ajuste | `select` solo de idioma y tamaño de texto |
| Media | Calendario: reconvertía ~30 fechas Hijri en cada toque | Caché del mes mostrado; instancia única del conversor |
| Media | GeoJSON de 14,6 MB | 6,0 MB (3 decimales, sin puntos duplicados, simplificación de 0,003°); 258 países, mismas propiedades y anillos, bbox desplazado ≤0,0023° |
| Media | Arranque lento esperando al GPS | Se usa la última posición conocida si existe |
| Baja | Servidor local del onboarding seguía abierto | Se cierra al salir del onboarding |

## Medido aquí (no en dispositivo)
- Tamaño de assets de la Tierra: 34 MB → 10,9 MB (`du -sb`).
- Texturas: day 4,6 → 0,9 MB; night 3,1 → 0,5 MB; clouds 11,6 → 2,5 MB.
- GeoJSON: 14,6 → 6,0 MB, 548 472 → 357 144 puntos.
- Memoria de textura: cálculo teórico (ancho × alto × 4 bytes × 1,33 de mipmaps), no medición.

## NO medido (requiere móvil real; no se afirma ninguna mejora)
Inicio en frío, FPS, RAM, CPU, batería, comportamiento sin red / red lenta, gama media.
Protocolo para medirlo antes/después:
    flutter run --profile --trace-startup          # build/start_up_info.json (arranque)
    flutter build apk --analyze-size               # tamaño por componente
    adb shell am start -W -n <paquete>/.MainActivity   # arranque en frío
    adb shell dumpsys meminfo <paquete>            # RAM (Home, Qibla, onboarding)
    adb shell dumpsys batterystats --reset ; (usar 30 min) ; adb shell dumpsys batterystats <paquete>
    DevTools > Performance (modo profile): jank en Inicio, Calendario y barra de navegación.
Cómo comparar: instalar la v0.4.0 y la v0.4.1 en el mismo móvil y repetir los mismos pasos.

## Pendiente / futuro
- Cuando existan: Mushaf (texto local, precarga de páginas vecinas, última posición), audio (caché,
  segundo plano, controles del sistema), Drift (índices, transacciones) y notificaciones nativas.
- Si el cristal va justo en gama baja: el interruptor de Ajustes lo desactiva; se puede añadir
  detección automática por rendimiento.
- Las texturas originales 8K no se incluyen; si se quieren dispositivos de gama alta con 8K, cargar
  la variante según memoria disponible.
