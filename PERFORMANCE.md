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

---

# v0.9 — segunda pasada de rendimiento (sin medir en dispositivo)

> Igual que la v0.4.1, esto sale de **leer el código**: aquí no hay Flutter ni móvil, así que no hay cifras
> de fotogramas ni de RAM. Cada cambio tiene un motivo concreto, pero hay que comprobarlo con DevTools
> (Performance + Memory) en un móvil real, mejor en modo *profile*.

## Qué se cambió y por qué

| Zona | Problema (por lectura de código) | Cambio |
|---|---|---|
| Flor · repintado | La escena ambiental se repintaba a 60 fps | `AnimationController` a 60 pero solo repinta 1 de cada 2 fotogramas (≈30 fps): ~mitad de CPU/GPU en esa pantalla |
| Flor · trabajo estático | Tierra (~400 trazos), colinas, luna y sombra se reconstruían en cada fotograma; la sombra usaba `MaskFilter.blur` | Tierra en `ui.Picture` en caché (se recalcula solo al cambiar el tamaño o mientras cae la semilla); colinas y luna en caché; sombra con 3 óvalos translúcidos (sin desenfoque); hierba 70→44 briznas |
| Flor · temporizador | Un `Timer` de 30 s despertaba la app aunque la página estuviera oculta | Solo hace `setState` si la página está a la vista (`TickerMode`) |
| Adhan · hilo de la interfaz | Programar ~140 alarmas (JSON + AlarmManager) se hacía en el hilo principal de Android | Se hace en un hilo de trabajo y se responde al terminar |
| Adhan · batería | Cada vez que se volvía a la app se consultaba el GPS (hasta 8 s) y se recalculaba todo | Si se sincronizó hace <15 min no se hace nada; la ubicación usa primero la última conocida (<2 h) y solo enciende el GPS si no hay; la sincronización de arranque espera 3 s para no competir con el primer fotograma. Los cambios de ajustes siguen forzando la reprogramación y no se pierden si ya hay una en curso |
| Vídeo de Inicio | El decodificador de vídeo seguía en memoria aunque se estuviera en otra pestaña o en segundo plano (solo se pausaba) | Se crea solo cuando Inicio está a la vista y se **libera a los 45 s** de estar fuera (en segundo plano o en otra sección); al volver se recrea (mientras, se ve el fondo base) |
| Secciones (PageView) | Al deslizar por primera vez a una sección vecina, su página se construía *durante* la animación | Tras 1,5 s del arranque las vecinas se construyen en reposo (`allowImplicitScrolling`). El arranque sigue construyendo solo la visible |
| Planeta | La v0.8 había quitado el cierre del servidor local (deshacía una mejora de la v0.4.1) | Vuelve a cerrarse, pero solo **al terminar** el onboarding y con 3 s de retraso, no en cada salida (cerrarlo y reabrirlo seguido dejaba el puerto ocupado) |

## Ya estaba bien (no se tocó)
Texturas de la Tierra, segundero de Inicio, brújula, GeoJSON, `RepaintBoundary` por sección, `TickerMode` por sección
y la pausa del vídeo al ocultarse (v0.4.1).

## Cómo comprobarlo
1. `flutter run --profile` + DevTools › Performance: abrir la pestaña de la flor, comparar tiempo de raster/UI por fotograma.
2. DevTools › Memory: ir a Inicio, salir a otra sección o a otra app 1 min y ver que baja la memoria nativa (vídeo).
3. Deslizar entre secciones por primera vez tras 2 s: no debe haber tirón al construir la página.
4. Android Studio › Profiler (energía/CPU) al volver a la app varias veces: sin picos de GPS.

## Pendiente (no hecho, por riesgo sin poder medir)
- Reducir a 15 fps la escena de la flor cuando no hay destellos ni cielo cambiante.
- Descargar de memoria secciones lejanas (hoy `AutomaticKeepAlive` las conserva todas tras visitarlas).
- Convertir los fondos PNG a WebP y el vídeo a menor resolución.
