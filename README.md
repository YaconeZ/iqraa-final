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
