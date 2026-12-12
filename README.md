# Iqra v0.4.1

Requisitos: Flutter >= 3.29 (Dart >= 3.7).

    flutter create . --org com.iqra --project-name iqra --platforms=android,ios
    python3 tool/apply_platform_config.py      # permisos, nombre "Iqra" y servidor local (Android/iOS)
    rm -f test/widget_test.dart                # si flutter create lo generó
    flutter pub get
    flutter gen-l10n
    flutter test
    flutter run

Permisos tras `flutter create`:
- Android (`android/app/src/main/AndroidManifest.xml`): ACCESS_COARSE_LOCATION, ACCESS_FINE_LOCATION
- iOS (`ios/Runner/Info.plist`): NSLocationWhenInUseUsageDescription

Implementado: tema negro/dorado; navegación inferior y deslizamiento entre secciones
(`swipeNavEnabledProvider` para desactivarlo en pantallas con gestos propios);
es/ar con RTL; horarios, cuenta atrás y progreso (paquete adhan); ubicación GPS o manual;
ajuste por oración; calendario Hijri (Umm al-Qura o civil + ajuste de ±2 días),
festividades, luna calculada; brújula Qibla; ajustes persistentes, tamaño de texto,
borrado de datos locales.

Pendiente: Corán, Hadices/Du'as, Adhan y notificaciones, audio, Drift, tema claro.

## Efecto liquid glass (v0.3)
- `lib/core/widgets/glass_surface.dart`: desenfoque + refracción y dispersión cromática en el borde
  (shader `shaders/liquid_glass.frag`) + borde de cristal. Se aplica a `AppCard` y a `GlassNavBar`.
- Requiere Impeller (por defecto en iOS y en Android moderno). Si el shader no carga o el motor no lo
  soporta, cae a desenfoque + borde de cristal sin refracción.
- Se puede desactivar en Ajustes (tarjetas sólidas) para ahorrar batería en móviles modestos.
- Intensidad: constantes `_kBlurSigma`, `_kBand`, `_kRefract`, `_kDisperse` en `glass_surface.dart`.

## Barra de navegación (v0.3.1)
Solo iconos. Toque = ir a la sección. Mantener pulsado y arrastrar = una lente de cristal sigue el dedo
y cambia de sección al pasar por cada icono (con vibración suave). Las secciones se deslizan al entrar.

## Onboarding (v0.4): nombre -> Tierra 3D -> región -> app
- `assets/earth/`: página con la Tierra 3D (three.js, texturas y fronteras del proyecto Earth-Only).
  Se sirve desde un servidor local dentro de la app (puerto 8734, sin Internet) en un WebView
  (`flutter_inappwebview`). Su pantalla de nombre, la ventana de cristal (país, hora, zona horaria,
  día y mes) y el botón Continuar son los de esa página.
- Al pulsar Continuar, la página avisa a Flutter (`iqraDone`); Flutter guarda nombre y región y entra a Inicio.
- Ajustes > Cambiar región reabre la Tierra (sin pedir el nombre). Borrar datos locales vuelve al onboarding.
- Cambios mínimos sobre el original: se quitó el bloque CSS que ocultaba la interfaz y el botón Continuar
  llama a Flutter en vez de abrir la mini-app web (`index-*.js`, una sola sustitución).
- Créditos de texturas/fronteras: ver `assets/earth/textures/ATTRIBUTION.md` y el diálogo "Información".
- La app pesa ~35 MB más por las texturas 8K y el GeoJSON.

## Rendimiento (v0.4.1)
Ver `PERFORMANCE.md`: auditoría, cambios, qué se midió y cómo medir en un móvil real.

## Fondos a pantalla completa (v0.4.2)
- Los fondos (vídeo de Inicio, imagen de Qibla) los dibuja `ShellBackdrop` en el shell, detrás de la barra
  superior, del contenido y de la barra de navegación; ya no quedan franjas vacías ni se mueven con el deslizamiento.
- `extendBodyBehindAppBar` + `pagePadding()` (`core/widgets/page_insets.dart`): el contenido se aparta de la barra
  superior y de la de navegación con los márgenes reales del dispositivo (muescas, gesto o 3 botones), sin cifras fijas.
- Modo edge-to-edge con barras del sistema transparentes (`main.dart`).
- El vídeo se pausa cuando Inicio no está visible o la app pasa a segundo plano.

## Ajustes (v0.4.3)
Rediseñados con el mismo estilo de cristal que el resto de la app. Solo hay opciones que funcionan hoy y se aplican al instante:
idioma (Sistema / Español / العربية), región (reabre la Tierra), ubicación (GPS o coordenadas manuales),
método y escuela de cálculo, ajuste por oración, calendario Hijri (método y ajuste de días), tamaño de texto y borrado de datos.
Sin opciones de funciones que aún no existen (Corán, audio, notificaciones, tema claro).
La visibilidad del cristal nativo de la barra se gestiona con `NativeNavGate` (cuenta de pantallas superpuestas).
Tras actualizar: `flutter gen-l10n` (los .dart generados ya incluyen las cadenas nuevas, pero conviene regenerarlos).

## Logotipo (v0.4.4)
`assets/images/iqra_logo.png` (caligrafía blanca, fondo transparente, 29 KB) se muestra siempre en la barra superior
(`core/widgets/iqra_logo.dart`) con estrellitas que centellean alrededor. Respeta "reducir animaciones" del sistema.
Para cambiarlo, sustituye el PNG (transparente) manteniendo el nombre.


## Corán

- **Mushaf (modos Visual y Audiovisual):** los .docx de KFGQPC Hafs V30 y Warsh V30 son Mushafs de 604 páginas, con
  15 líneas por página. `python3 tool/build_quran_data.py <carpeta con los .docx>` genera
  `assets/quran/mushaf_{hafs,warsh}.json` conservando páginas y líneas, y comprueba: 604 páginas, 114 suras,
  6236 (Hafs) / 6214 (Warsh) aleyas, recuento canónico de Hafs, numeración consecutiva por el propio marcador ۝N,
  e integridad carácter a carácter respecto al documento. No corrige ni reconstruye ninguna aleya.
- **Fuentes:** `assets/fonts/quran/` (una por recitación; se registran al cargar el Mushaf con `FontLoader`).
- **Audio:** API v3 de MP3Quran (`lib/features/quran/data/mp3quran_api.dart`). Solo se aceptan recitaciones cuyo
  nombre pertenece a la riwaya elegida (`Riwaya.matchesApiName`). El resaltado por aleya exige tiempos que cuadren
  exactamente con el texto; si no, se escucha sin resaltado.
- **Segundo plano:** `just_audio_background` (AndroidManifest + `MainActivity : AudioServiceActivity`).
- **Descargas:** `quran_audio/<moshaf>/<NNN>.mp3` en documentos de la app, con pausa/reanudación por `Range`.
- **Permisos:** `POST_NOTIFICATIONS` se pide en tiempo de ejecución (Android 13+) la primera vez que se pulsa
  reproducir, como mucho dos veces; es solo para mostrar la notificación. El servicio en primer plano
  (`FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_MEDIA_PLAYBACK`) no depende de él.
- **Pendiente:** API v4 de MP3Quran (solo está verificado `/v4/reciters`; falta leer `openapi.json`) y resaltado por
  palabra, que solo existe en la v4. Hasta entonces el resaltado es por aleya, con la API v3.

## v0.4.7
- **Menú del nombre** (`assets/earth/index.html`, solo la sección `.welcome`): degradados, arco inspirado en el icono, campo con icono, botón dorado con tick, sin `backdrop-filter`, se compacta con el teclado abierto. El JS del planeta no se tocó (mismos IDs/clases).
- **Botón Continuar** del planeta: tick en vez de flecha (misma caja y posición, el cristal nativo no cambia).
- **Deslizamiento entre secciones**: `PageView` en `core/navigation/app_router.dart` (sigue al dedo, secciones vivas, solo la visible con tickers activos). En el calendario, deslizar sobre la cuadrícula cambia de mes; fuera de ella cambia de sección.
- **Icono**: `tool/generate_app_icon.py` (fuente `tool/app_icon_source.png`) genera el icono clásico y el adaptativo. Pantalla de arranque oscura (sin destello blanco).
- Arranque: audio de fondo, shader y preferencias se inicializan en paralelo.

## v0.5 — Adhan, seguimiento de oraciones y flor (SIN COMPILAR NI PROBAR: ver «Estado de verificación»)

### Arquitectura (módulos, sin duplicar datos)
- **Almacén único de hábitos** — `lib/core/habits/` (`habit_models.dart`, `habits_provider.dart`). Un registro por día en
  SharedPreferences (`habits.day.<aaaa-mm-dd>` + índice `habits.days`) con las oraciones declaradas y las páginas leídas.
  Base para estadísticas diarias/semanales/mensuales (aún sin pantalla, a propósito).
- **Páginas leídas del Mushaf**: el proyecto NO tenía contador (solo la última página y el marcador). Se creó UNO, en el
  almacén de hábitos, enganchado a `mushaf_reader_screen.dart`: una página cuenta tras `pageReadDwellSeconds` (10 s) abierta,
  sin repetirse en el día. La flor lee de ahí; no hay otro contador.
- **Adhan** — `lib/features/adhan/` (Dart) + `android/.../Adhan*.kt` (nativo). Los horarios se calculan en el teléfono con
  el paquete `adhan` (ya usado), método/escuela/ajustes/ubicación de `settingsProvider`: sin horarios fijos y sin Internet.
  `AdhanScheduler.sync()` programa 14 días (alarmas absolutas, sin problemas de horario de verano) y se repite al abrir la app,
  al volver a ella y al cambiar cualquier ajuste, el Muezzin o las descargas.
- **Android nativo**: `AlarmManager.setExactAndAllowWhileIdle` → `AdhanAlarmReceiver` → `AdhanService` (primer plano,
  `mediaPlayback`, gestiona interrupciones de audio) | +10 min notificación «¿has rezado?» con botones («Sí, he rezado» /
  «Todavía no») que son `BroadcastReceiver` (no abren la app) → cola nativa → `drainEvents()` los pasa al almacén de hábitos.
  `AdhanBootReceiver` reprograma tras reiniciar, cambio de hora/zona o al conceder alarmas exactas. IDs de alarma estables
  (día+oración+tipo) y registro de disparos: sin duplicados.
- **Flor** — `lib/features/flower/`: `flower_engine.dart` (puntuación, Dart puro), `flower_identity.dart` (identidad
  cromática, Dart puro), `flower_painter.dart` (`CustomPainter` procedural), `flower_screen.dart`, `flower_provider.dart`.

### Puntuación de la flor (`FlowerConfig`, un único sitio para pesos y umbrales)
Valor del día = 0,7·oraciones (puntual 1,0 / posterior 0,55 / sin confirmar 0, «todavía no» 0, nada resta) + 0,3·lectura
(tope: 2 págs/día). Crecimiento: +3,57 por día perfecto, −0,6·(1−valor) (la mitad si no hubo ningún registro; no responder
≠ abandonar), nunca vuelve a semilla. Vitalidad: media móvil (vida media 5 días), baja ≤0,04/día y sube ≤0,10/día.
Hoy solo suma. `tool/sim/flower_sim.py` reproduce el algoritmo; los casos comprobados allí: 40 días de 5 oraciones → flor
plena; un día malo tras 20 buenos → vitalidad igual; 60 páginas tras 20 días inactivo → sigue semilla; 30 perfectos + 60
inactivos → marchitándose (aprox. desde el día 18 de abandono); +15 días constantes → recuperada.

### Identidad cromática de la flor
Misma especie y geometría para todos; el tallo, las hojas, el centro y la tierra son constantes en `flower_painter.dart`
(`kStemColor`, `kLeafBaseColor`…) y ningún parámetro de marchitamiento/vitalidad/identidad los toca. Solo cambian los pétalos:
24 colores → sólido / degradado de 2 / de 3 (orden oscuro→claro o inverso), 6 repartos (centro→exterior, base→punta, a lo
largo de la corola, borde, progresivo entre pétalos, alternado) y variaciones pequeñas y enteras (saturación ±4 %,
luminosidad ±2 %, intensidad, fuerza del degradado, posición del color medio). **Filtro de armonía** (`isHarmonious`): ΔE
mínima, tonos vecinos (≤55°), neutros (blanco, champán) y unas pocas parejas lejanas que existen en la naturaleza (violeta–
amarillo…); descarta complementarios y arcoíris. Resultado: 24 sólidos + 126 parejas + 316 tríos de 276/2.024 posibles
(`tool/sim/harmony.py`). El marchitamiento desatura como máximo un 60 % (la identidad nunca desaparece).
Identidad = clave canónica `kind:colores:variaciones` → id `fi_<hash>`; se genera una vez y se guarda (`flower.identity`).

### Estado de verificación (leer antes de fiarse)
Este código se escribió SIN Flutter SDK ni acceso a red ni dispositivo: **no se ha compilado, ejecutado ni probado en
Android**. Lo único comprobado: el algoritmo de la flor y el filtro de armonía (simulación en Python), balance de
llaves, y que los imports resuelven. Las pruebas `test/habits_test.dart`, `flower_engine_test.dart` y
`flower_identity_test.dart` están escritas pero NO se han ejecutado (el CI las ejecuta antes de compilar).
Pendiente de probar en un móvil real: Adhan con la app cerrada, alarmas exactas por versión de Android, ahorro de batería,
botones de la notificación, cambio de zona horaria, rendimiento y aspecto de la flor.

### Pendiente / limitaciones conocidas
- **Unicidad global y sincronización entre dispositivos: NO implementadas** (la app no tiene cuentas ni servidor). Hoy el
  registro es local (`LocalIdentityRegistry`, `isGlobal == false`): solo evita repetir identidades en ese dispositivo. Para
  cumplirlo hace falta un backend con clave única en `identity_key` y reserva atómica (interfaz `IdentityRegistry`), y
  guardar identidad + estado + registros por cuenta.
- **Audios de los muezzines: no hay ninguna fuente configurada** (no se pudo verificar autenticidad ni derechos de ninguna).
  Ver `assets/adhan/README.txt` y `lib/features/adhan/muezzin_catalog.dart`. Sin audio, suena el aviso del sistema.
- Sin imágenes de los muezzines (no hay fuente autorizada): se usan sus iniciales.
- Los avisos se programan 14 días; si no se abre la app en más tiempo, Android se queda sin alarmas. Cambiar de región sin
  abrir la app no actualiza los horarios hasta la siguiente apertura.
- `SCHEDULE_EXACT_ALARM` es concedible por el usuario (Android 14+: concedido por defecto solo en instalaciones antiguas);
  sin él las alarmas son aproximadas. Google Play restringe `USE_EXACT_ALARM`; no se usa.
- «Detalles dorados»: en este proyecto `AppColors.gold` es en realidad azul claro (#BFDDF4); se respetó la identidad real.

### Cómo probar
1. `flutter pub get && flutter test`, luego instalar en un Android real (≥13 para ver el permiso de notificaciones).
2. Ajustes › Adhan y notificaciones: conceder permisos; añadir un `assets/adhan/<id>.mp3` propio para tener audio.
3. Para ver el Adhan sin esperar: cambiar la hora del móvil a 1 min antes de una oración (Ajustes › Fecha), cerrar la app
   y esperar; +10 min debe llegar «¿has rezado?». Responder desde la notificación y abrir la app: la oración aparece en
   la hoja «Mis oraciones de hoy» (botón ✓ en la página de la flor).
4. Mushaf: abrir una página 10 s → la flor crece al volver a su página.
