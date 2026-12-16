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
Valor del día = 0,65·oraciones (puntual 1,0 / confirmada tarde 0,55 / sin responder 0) + 0,35·lectura (tope: 2 págs/día)
− 0,30·(oraciones declaradas «todavía no» y nunca confirmadas / 5). Sin responder no resta; declarar «todavía no» sí.
Crecimiento: +4,76 por día perfecto (≈21 días de constancia total hasta florecer), −0,6·(1−valor) (la mitad si no hubo
ningún registro); nunca vuelve a semilla. Vitalidad: media móvil (vida media 5 días) frente a un nivel «sano» de 0,8, baja
≤0,05/día y sube ≤0,10/día. Vitalidad < 0,38 → marchitándose; < 0,08 → **muerta** (sin pétalos). Se recupera con
constancia: oraciones a tiempo + lectura (8 días buenos tras estar muerta → de nuevo plena). Hoy solo suma.
Casos comprobados en `tool/sim/flower_sim.py` (y en las pruebas): 21 días perfectos → flor plena, vitalidad 1; rezar a
tiempo sin leer → viva pero más apagada (0,81); todo confirmado tarde → muy apagada (0,45); 15 días sin actividad →
marchitándose; ≥ 3 semanas → muerta; un día malo no cambia la vitalidad; 60 páginas en un día no compensan el abandono.

### Escena de la flor
Primer día: una **semilla** grande y con volumen que cae a la tierra (`plant`); brota a partir de ≈ el día 2 y crece con
los días. Cielo sincronizado con la hora del dispositivo (`sky.dart`, con el amanecer y atardecer reales de la ubicación si
se conocen; si no, 6:30/18:30): degradado día/noche, tonos cálidos al amanecer/atardecer, sol, luna creciente, estrellas,
nubes y colinas. Flor plena y sana: colores más intensos, brillo satinado, resplandor y destellos (no con «movimiento
reducido»). Mantener pulsado el icono (i): vista previa de crecimiento, vitalidad y hora del día (no se guarda).

### Pantallas nativas tipo alarma (Android)
`AdhanAlarmActivity`: al sonar el Adhan se abre sobre el bloqueo con la oración (árabe + idioma elegido), la hora y un botón
de auriculares tachados que lo silencia; se cierra sola al terminar el audio. `PrayerCheckActivity`: 10 min después,
pantalla con «هل صليت؟» + la pregunta en el idioma elegido y los botones «Sí, he rezado» / «Todavía no». Ambas se lanzan con
notificaciones de importancia alta + `fullScreenIntent` (permiso `USE_FULL_SCREEN_INTENT`; en Android 14+ es un permiso
especial que el usuario puede quitar: la tarjeta de permisos lo muestra). Con el teléfono desbloqueado Android las muestra
como notificación emergente con los mismos botones.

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
- **Audios de los muezzines**: fuente = colección pública `Kiwifu/adhan-mp3` (https://github.com/Kiwifu/adhan-mp3, se declara
  «de uso libre y gratuito» para apps islámicas; no se ha podido comprobar la autenticidad ni los derechos de las grabaciones
  originales). La app NO incluye audio en el APK: al elegir un muezzin (menú inicial o Ajustes) consulta la lista de archivos
  del repositorio (API de GitHub, caché de 24 h), elige por su nombre (latino y árabe) el Adhan normal y el de Fajr de ese
  muezzin, y los descarga al teléfono (suenan sin Internet). Si el repositorio cambia, no hay conexión o se agota el límite
  de la API de GitHub (60 consultas/hora por IP), la descarga falla con mensaje y reintento. Alternativas: elegir un archivo
  propio (Ajustes), o poner `assets/adhan/<id>.mp3` / `kMuezzinUrls` en `muezzin_catalog.dart`.
- Sin imágenes de los muezzines (no hay fuente autorizada): se usan sus iniciales.
- Los avisos se programan 14 días; si no se abre la app en más tiempo, Android se queda sin alarmas. Cambiar de región sin
  abrir la app no actualiza los horarios hasta la siguiente apertura.
- `SCHEDULE_EXACT_ALARM` es concedible por el usuario (Android 14+: concedido por defecto solo en instalaciones antiguas);
  sin él las alarmas son aproximadas. Google Play restringe `USE_EXACT_ALARM`; no se usa.
- «Detalles dorados»: en este proyecto `AppColors.gold` es en realidad azul claro (#BFDDF4); se respetó la identidad real.

### Menú inicial del muezzin
Tras elegir nombre y país en el planeta se abre `/muezzin-setup` (también en el siguiente arranque para quien ya hizo el
onboarding y aún no lo vio; la bandera es `adhan.setup_done`). Texto en el idioma del dispositivo (es/fr/en; cualquier otro,
p. ej. chino → inglés) y SIEMPRE su línea en árabe debajo; nombres de los muezzines en latino + árabe. Al continuar descarga
sus grabaciones con barra de progreso; si falla: reintentar o continuar sin audio. Se cambia luego en Ajustes › Adhan y
notificaciones (al elegir otro muezzin allí también se descarga). Textos en `setup_strings.dart`.

### Cómo probar
0. Ajustes › Adhan y notificaciones › «Probar el Adhan ahora»: el Adhan suena a los 10 s (con la app cerrada o el móvil
   bloqueado) y a los 25 s llega «¿has rezado?» con sus botones; la prueba no se registra. Mantener pulsado el icono (i)
   de la página de la flor abre una vista previa de etapas y marchitamiento (no se guarda).
1. `flutter pub get && flutter test`, luego instalar en un Android real (≥13 para ver el permiso de notificaciones).
2. Ajustes › Adhan y notificaciones: conceder permisos; añadir un `assets/adhan/<id>.mp3` propio para tener audio.
3. Para ver el Adhan sin esperar: cambiar la hora del móvil a 1 min antes de una oración (Ajustes › Fecha), cerrar la app
   y esperar; +10 min debe llegar «¿has rezado?». Responder desde la notificación y abrir la app: la oración aparece en
   la hoja «Mis oraciones de hoy» (botón ✓ en la página de la flor).
4. Mushaf: abrir una página 10 s → la flor crece al volver a su página.

### v0.8 — alarma a pantalla completa, permisos del primer arranque y arreglos
- **Alarma de verdad**: el Adhan y «¿has rezado?» ocupan toda la pantalla. Con el teléfono bloqueado o con la pantalla
  apagada: Activity lanzada por notificación de pantalla completa + se enciende la pantalla. Con el teléfono en uso (otra
  app abierta): ventana superpuesta a pantalla completa (`OverlayScreens`, permiso «Mostrar sobre otras apps»,
  `SYSTEM_ALERT_WINDOW`). Sin ese permiso, Android solo muestra una notificación emergente. Un teléfono apagado del todo
  no puede sonar. Android 14+/15 y algunos fabricantes (Xiaomi, Huawei…) pueden exigir permisos extra o restringir.
- **Permisos en el primer arranque** (`/permissions`): ubicación, notificaciones, alarmas exactas, pantalla sobre el
  bloqueo, mostrar sobre otras apps y batería sin restricciones; uno tras otro, abriendo la pantalla de Android cuando
  hace falta y esperando a que se vuelva. «Ahora no» los omite; siempre se pueden dar en Ajustes › Adhan y notificaciones.
- **Idioma**: las ventanas nuevas (permisos, menú del Muezzin, pantallas de alarma) muestran el árabe SOLO si el idioma
  elegido es el árabe (es/fr/en/ar; otro idioma → inglés).
- **Cristal líquido**: las pantallas de permisos y del Muezzin ya lo ocultan (`NativeNavGate`).
- **Planeta del primer arranque**: el servidor local ya no se cierra al salir, hay una pausa inicial, recarga automática
  (2 veces) si no carga y un redibujado tras cargar. No se pudo reproducir aquí: si falla, la pantalla muestra el motivo.

### v0.9 — rendimiento
Segunda pasada (flor a ~30 fps con capas en caché, Adhan sin bloquear la interfaz ni sondear el GPS de más, vídeo de
Inicio liberado al irse, secciones vecinas precalentadas). Detalle y límites en `PERFORMANCE.md`: no se ha medido nada.

### v0.10 — rediseño de las dos ventanas de alarma (solo diseño)
No cambia cuándo ni cómo se abren (mismos puntos de entrada: `AdhanAlarmActivity`, `PrayerCheckActivity`,
`OverlayScreens`, `ScreenViews.adhan/check`); solo el aspecto, en `AdhanScreens.kt`.
- **Adhan** — *mihrab de cristal*: un arco apuntado esmerilado sobre una noche azul, con ondas de sonido que se expanden
  desde el centro, brillos que derivan y estrellas; cabecera con media luna, oración, adorno de estrella de ocho puntas,
  hora en trazo fino y un botón de silencio de 62 dp (auriculares tachados) centrado abajo.
- **¿Has rezado?** — *tarjeta con medallón*: noche ciruela con brillos ámbar, una estrella de ocho puntas gigante que gira
  una vuelta por minuto y brasas que suben; tarjeta de cristal con un medallón de estrella que sobresale por arriba,
  pastilla de cristal con la oración y dos botones pequeños (píldoras) lado a lado y centrados.
- **Cristal**: relleno translúcido, brillo superior, borde con reflejo diagonal y halo. En Android 12+ el desenfoque es real:
  una copia desenfocada (`RenderEffect`) de la escena se recorta con la forma del cristal; y en la ventana sobre otra app
  se activa además el desenfoque de lo que hay detrás (`FLAG_BLUR_BEHIND`) si el sistema lo permite. En versiones
  anteriores queda el cristal translúcido sin desenfoque.
- Animaciones a ~30 fps y solo mientras la pantalla está a la vista. El árabe sigue mostrándose solo si el idioma es árabe.
No se ha visto en un dispositivo: usa «Probar el Adhan ahora» (Ajustes › Adhan y notificaciones) para verlas.
