import 'package:flutter/widgets.dart';

/// Textos de la sección del Corán (es/ar). Viven aquí, y no en los .arb, para no
/// depender de regenerar app_localizations*.dart; pasarlos a los .arb es mecánico.
class QuranStrings {
  final bool ar;
  const QuranStrings._(this.ar);

  static QuranStrings of(BuildContext context) =>
      QuranStrings._(Localizations.localeOf(context).languageCode == 'ar');

  String _t(String es, String arabic) => ar ? arabic : es;

  // --- elección de recitación y modos ---
  String get chooseTitle => _t('Elige tu recitación', 'اختر الرواية');
  String get chooseBody => _t(
      'Es obligatoria para continuar. El texto, la fuente y el audio de los tres modos seguirán la recitación que elijas.',
      'الاختيار إلزامي للمتابعة. سيتبع النص والخط والصوت في الأوضاع الثلاثة الرواية التي تختارها.');
  String get changeLater =>
      _t('Podrás cambiarla en Ajustes cuando quieras.', 'يمكنك تغييرها من الإعدادات في أي وقت.');
  String get continueLabel => _t('Continuar', 'متابعة');
  String get recitation => _t('Recitación', 'الرواية');
  String get change => _t('Cambiar', 'تغيير');
  String get changeNote => _t(
      'Al cambiar, el Mushaf, la fuente y los audios de los tres modos pasan a la nueva recitación.',
      'عند التغيير يتحدّث المصحف والخط والصوت في الأوضاع الثلاثة إلى الرواية الجديدة.');
  String get modeVisual => _t('Visual', 'بصري');
  String get modeVisualDesc => _t('El Mushaf tradicional, solo para leer, en modo día o noche.',
      'المصحف التقليدي للقراءة فقط، بالوضع النهاري أو الليلي.');
  String get modeAudiovisual => _t('Audiovisual', 'سمعي بصري');
  String get modeAudiovisualDesc => _t(
      'El mismo Mushaf con audio: la aleya se resalta mientras se recita.',
      'المصحف نفسه مع الصوت، وتُظلَّل الآية أثناء التلاوة.');
  String get modeAudio => _t('Solo audio', 'صوت فقط');
  String get modeAudioDesc => _t('Las 114 suras para escuchar, también en segundo plano y sin conexión.',
      'السور الـ١١٤ للاستماع، في الخلفية وبدون اتصال أيضًا.');
  String get settingsTitle => _t('Recitación del Corán', 'رواية القرآن');
  String get settingsNone => _t('Sin elegir', 'لم تُحدَّد');

  // --- lector del Mushaf ---
  String get index => _t('Índice de suras', 'فهرس السور');
  String get goTo => _t('Ir a una aleya', 'انتقال إلى آية');
  String get sura => _t('Sura', 'السورة');
  String get ayah => _t('Aleya', 'الآية');
  String get go => _t('Ir', 'انتقال');
  String get page => _t('Página', 'الصفحة');
  String get nightMode => _t('Modo noche', 'الوضع الليلي');
  String get dayMode => _t('Modo día', 'الوضع النهاري');
  String get ayahs => _t('aleyas', 'آية');
  String invalidAyah(int max) => _t('Escribe un número entre 1 y $max.', 'اكتب رقمًا بين 1 و$max.');
  String get loadError => _t('No se pudo cargar el Mushaf.', 'تعذّر تحميل المصحف.');
  String get retry => _t('Reintentar', 'إعادة المحاولة');
  String get followPlayback => _t('Ir a la aleya que suena', 'الانتقال إلى الآية المقروءة');
  String get savePage => _t('Guardar esta página', 'حفظ هذه الصفحة');
  String get pageSaved => _t('Página guardada', 'تم حفظ الصفحة');

  // --- audio ---
  String get reciter => _t('Recitador', 'القارئ');
  String get chooseReciter => _t('Elegir recitador', 'اختيار القارئ');
  String get searchReciter => _t('Buscar recitador', 'ابحث عن قارئ');
  String get highlightHint => _t(
      '✦ = resalta la aleya mientras se recita. Los demás se escuchan sin resaltado.',
      '✦ = تُظلَّل الآية أثناء التلاوة. الآخرون بدون تظليل.');
  String get withHighlight => _t('Con resaltado', 'مع التظليل');
  String get noReciters => _t('No hay recitadores para esta recitación.', 'لا يوجد قرّاء لهذه الرواية.');
  String get recitersError => _t('No se pudo cargar la lista de recitadores. Revisa tu conexión.',
      'تعذّر تحميل قائمة القرّاء. تحقق من الاتصال.');
  String get playFromHere => _t('Reproducir desde esta aleya', 'تشغيل من هذه الآية');
  String get playOnly => _t('Solo esta aleya', 'هذه الآية فقط');
  String get continuous => _t('Reproducción continua', 'تشغيل متواصل');
  String get play => _t('Reproducir', 'تشغيل');
  String get pause => _t('Pausa', 'إيقاف مؤقت');
  String get prevAyah => _t('Aleya anterior', 'الآية السابقة');
  String get nextAyah => _t('Aleya siguiente', 'الآية التالية');
  String get stop => _t('Detener', 'إيقاف');
  String get suraNotAvailable =>
      _t('Este recitador no tiene esa sura.', 'هذا القارئ لا يملك هذه السورة.');
  String get noRecitationLoaded =>
      _t('Aún no hay recitador disponible.', 'لا يوجد قارئ متاح بعد.');
  String get offlineBadge => _t('Sin conexión', 'بدون اتصال');

  // --- solo audio / descargas ---
  String get tabSuras => _t('Suras', 'السور');
  String get tabDownloads => _t('Descargas', 'التنزيلات');
  String get notAvailable => _t('No disponible', 'غير متاح');
  String get download => _t('Descargar', 'تنزيل');
  String get downloaded => _t('Descargada', 'تم التنزيل');
  String get downloading => _t('Descargando…', 'جارٍ التنزيل…');
  String get paused => _t('En pausa', 'متوقف مؤقتًا');
  String get downloadError => _t('Error al descargar', 'خطأ في التنزيل');
  String get pauseDownload => _t('Pausar descarga', 'إيقاف التنزيل مؤقتًا');
  String get resumeDownload => _t('Reanudar descarga', 'استئناف التنزيل');
  String get cancelDownload => _t('Cancelar descarga', 'إلغاء التنزيل');
  String get retryDownload => _t('Reintentar descarga', 'إعادة التنزيل');
  String get deleteDownload => _t('Eliminar descarga', 'حذف التنزيل');
  String get nothingDownloaded => _t(
      'Aún no has descargado nada. Pulsa el icono de descarga junto a una sura.',
      'لم تنزّل شيئًا بعد. اضغط أيقونة التنزيل بجانب سورة.');
  String get nowPlaying => _t('Reproduciendo', 'قيد التشغيل');
  String get nothingPlaying => _t('No hay nada en reproducción.', 'لا شيء قيد التشغيل.');
  String get sleepTimer => _t('Temporizador', 'مؤقّت النوم');
  String get sleepOff => _t('Desactivado', 'إيقاف');
  String get sleepEndOfSura => _t('Al terminar la sura', 'عند انتهاء السورة');
  String minutes(int n) => _t('$n min', '$n د');
  String get speed => _t('Velocidad', 'السرعة');
  String get repeat => _t('Repetir', 'تكرار');
  String get repeatOff => _t('Sin repetir', 'بدون تكرار');
  String get repeatOne => _t('Repetir esta sura', 'تكرار هذه السورة');
  String get repeatAll => _t('Repetir todas', 'تكرار الكل');
  String get previous => _t('Anterior', 'السابق');
  String get next => _t('Siguiente', 'التالي');
  String get back10 => _t('Retroceder 10 s', 'رجوع ١٠ ث');
  String get forward10 => _t('Adelantar 10 s', 'تقديم ١٠ ث');
  String get streamingNote => _t('Se reproduce por internet; descarga para escuchar sin conexión.',
      'يُبثّ عبر الإنترنت؛ نزّل للاستماع بدون اتصال.');

  String modeName(String path) => switch (path) {
        'audiovisual' => modeAudiovisual,
        'audio' => modeAudio,
        _ => modeVisual,
      };
}
