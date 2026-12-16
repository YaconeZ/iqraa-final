import 'package:flutter/widgets.dart';

/// Textos de la flor, el seguimiento de oraciones y Adhan (es/ar). Viven aquí, y no en los
/// .arb, igual que `QuranStrings`: así no hace falta regenerar `app_localizations*.dart`.
class HabitStrings {
  final bool ar;
  const HabitStrings._(this.ar);

  static HabitStrings of(BuildContext context) =>
      HabitStrings._(Localizations.localeOf(context).languageCode == 'ar');

  /// Para usar fuera de un widget (p. ej. los textos de las notificaciones).
  static HabitStrings forLanguage(String code) => HabitStrings._(code == 'ar');

  String _t(String es, String arabic) => ar ? arabic : es;

  // ------------------------------------------------------------------ flor
  String get navFlower => _t('Flor', 'الزهرة');
  String get introLine1 => _t('Todo crecimiento comienza con una pequeña semilla.', 'كل نموٍّ يبدأ ببذرة صغيرة.');
  String get introLine2 => _t(
      'Esta semilla representa el comienzo de tu camino. Así como una planta necesita agua, luz y cuidados para crecer, tu relación con la oración y el Corán necesita constancia y dedicación.',
      'هذه البذرة ترمز إلى بداية طريقك. فكما يحتاج النبات إلى الماء والضوء والعناية لينمو، فإن علاقتك بالصلاة والقرآن تحتاج إلى المداومة والاجتهاد.');
  String get introLine3 => _t(
      'Cada oración que realizas a tiempo y cada página que lees son pequeños cuidados que ayudan a tu flor a crecer.',
      'كل صلاة تؤدّيها في وقتها وكل صفحة تقرؤها هي عناية صغيرة تساعد زهرتك على النمو.');
  String get introLine4 => _t('Cuídala con constancia y observa cómo florece.', 'اعتنِ بها بالمداومة وشاهدها وهي تتفتّح.');
  String get introNote => _t(
      'Es una guía personal de constancia. No mide tu fe ni la aceptación de tus obras por Allah.',
      'هي أداة شخصية لمتابعة المداومة، ولا تقيس إيمانك ولا قبول أعمالك عند الله.');
  String get introStart => _t('Comenzar mi camino', 'ابدأ طريقي');
  String get introClose => _t('Entendido', 'فهمت');
  String get introTip => _t('Qué significa la semilla', 'معنى البذرة');
  String get todayTip => _t('Mis oraciones de hoy', 'صلواتي اليوم');

  String stageLabel(int stage) => switch (stage) {
        0 => _t('Semilla plantada', 'بذرة مغروسة'),
        1 => _t('Primer crecimiento', 'بداية النمو'),
        2 => _t('Brote', 'برعم'),
        3 => _t('Flor abriéndose', 'زهرة تتفتّح'),
        4 => _t('Flor en plenitud', 'زهرة متفتّحة'),
        5 => _t('Marchitándose: puede recuperarse', 'تذبل: يمكنها أن تتعافى'),
        _ => _t('Sin pétalos: vuelve con constancia', 'بلا بتلات: تعود بالمداومة'),
      };

  // ------------------------------------------------------------ seguimiento
  String get logTitle => _t('Mis oraciones de hoy', 'صلواتي اليوم');
  String get logNote => _t(
      'Lo que marcas es una declaración tuya; la app no puede verificar tu oración. Sin responder no significa que no hayas rezado.',
      'ما تُسجّله هو إقرارٌ منك؛ لا يستطيع التطبيق التحقق من صلاتك. وعدم الرد لا يعني أنك لم تصلِّ.');
  String get logNoLocation => _t(
      'Activa la ubicación (o elige una ciudad) para ver las oraciones de hoy.',
      'فعّل الموقع (أو اختر مدينة) لعرض صلوات اليوم.');
  String get statusUnconfirmed => _t('Sin confirmar', 'غير مؤكَّدة');
  String get statusNotYet => _t('Todavía no', 'ليس بعد');
  String get statusOnTime => _t('Confirmada a tiempo', 'مؤكَّدة في وقتها');
  String get statusLate => _t('Confirmada más tarde', 'مؤكَّدة لاحقًا');
  String get btnYes => _t('Sí, he rezado', 'نعم، صليت');
  String get btnNotYet => _t('Todavía no', 'ليس بعد');
  String get notTimeYet => _t('Aún no es la hora', 'لم يحن الوقت بعد');
  String confirmedAt(String time) => _t('a las $time', 'عند $time');

  String prayerName(int i) => ar
      ? const ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'][i]
      : const ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'][i];

  // ---------------------------------------------- textos de las notificaciones
  String get followTitle => _t('Recordatorio de oración', 'تذكير بالصلاة');
  String get followBody => _t('¿Has realizado tu oración?', 'هل صليت؟');
  String get actionYes => btnYes;
  String get actionNotYet => btnNotYet;
  String adhanTitle(String prayer) => _t('Es la hora de $prayer', 'حان وقت $prayer');
  String get adhanText => _t('Adhan', 'الأذان');
  String get adhanStop => _t('Detener', 'إيقاف');
  String get channelAdhan => _t('Adhan', 'الأذان');
  String get channelFollow => _t('Seguimiento de la oración', 'متابعة الصلاة');
  String get channelPrayerTime => _t('Hora de la oración', 'وقت الصلاة');

  // ---------------------------------------------------------- ajustes de Adhan
  String get settingsEntry => _t('Adhan y notificaciones', 'الأذان والإشعارات');
  String get settingsEntrySub => _t('Muezzin, horarios, permisos y seguimiento', 'المؤذّن والمواقيت والأذونات والمتابعة');
  String get secLocation => _t('Ubicación de los horarios', 'موقع المواقيت');
  String get locUnknown => _t('Sin ubicación todavía', 'لا يوجد موقع بعد');
  String get locGps => _t('Detectada por GPS', 'مُحدَّد عبر GPS');
  String get locManual => _t('Elegida manualmente', 'مختار يدويًا');
  String get searchCity => _t('Elegir ciudad y país', 'اختيار المدينة والبلد');
  String get searchCityHint => _t('Ej.: Argel, Argelia', 'مثال: الجزائر العاصمة، الجزائر');
  String get searchCityGo => _t('Buscar', 'بحث');
  String get cityNotFound => _t('No se encontró. Se necesita conexión para buscar ciudades.', 'لم يُعثر عليها. البحث عن المدن يحتاج إلى اتصال.');
  String get useGps => _t('Usar el GPS', 'استخدام GPS');
  String get refreshNow => _t('Actualizar horarios ahora', 'تحديث المواقيت الآن');
  String get methodRow => _t('Método de cálculo y escuela de Asr', 'طريقة الحساب ومذهب العصر');
  String get methodRowSub => _t('Se cambian en Ajustes › Cálculo de oración', 'تُغيَّر من الإعدادات › حساب الصلاة');
  String get secAdhan => _t('Adhan por oración', 'الأذان لكل صلاة');
  String get perPrayerMuezzin => _t('Muezzin distinto en cada oración', 'مؤذّن مختلف لكل صلاة');
  String get secMuezzin => _t('Muezzin', 'المؤذّن');
  String get muezzinDefault => _t('Por defecto', 'الافتراضي');
  String get selected => _t('Seleccionado', 'محدَّد');
  String get select => _t('Elegir', 'اختيار');
  String get play => _t('Escuchar', 'استماع');
  String get stop => _t('Parar', 'إيقاف');
  String get download => _t('Descargar', 'تنزيل');
  String get downloaded => _t('Descargado', 'تم التنزيل');
  String get delete => _t('Eliminar descarga', 'حذف التنزيل');
  String get needsConnection => _t(
      'Sin descargar: necesita conexión a Internet para sonar.',
      'غير منزَّل: يحتاج إلى اتصال بالإنترنت ليُسمَع.');
  String get noSource => _t(
      'Sin audio todavía: elige un archivo de audio (tu propia grabación de este muezzin) y sonará sin Internet.',
      'لا يوجد صوت بعد: اختر ملفًا صوتيًا (تسجيلك الخاص لهذا المؤذّن) وسيُسمَع دون إنترنت.');
  String get importAudio => _t('Elegir archivo de audio', 'اختيار ملف صوتي');
  String get replaceAudio => _t('Cambiar archivo', 'تغيير الملف');
  String get importError => _t('No se pudo usar ese archivo (¿es un audio válido?).', 'تعذّر استخدام هذا الملف (هل هو ملف صوتي صالح؟).');
  String get warnNoAudio => _t(
      'El muezzin elegido no tiene audio: a la hora de la oración solo se mostrará el aviso del sistema. Elige un archivo de audio abajo.',
      'المؤذّن المختار ليس لديه صوت: عند وقت الصلاة سيظهر تنبيه النظام فقط. اختر ملفًا صوتيًا في الأسفل.');
  String get audioCredit => _t(
      'Grabaciones: colección pública Kiwifu/adhan-mp3 (uso libre según su autor). Los derechos de las grabaciones originales son de sus autores.',
      'التسجيلات: مجموعة Kiwifu/adhan-mp3 العامة (استخدام حر بحسب صاحبها). حقوق التسجيلات الأصلية لأصحابها.');
  String get secTest => _t('Probar', 'تجربة');
  String get testTitle => _t('Probar el Adhan ahora', 'جرّب الأذان الآن');
  String get testSub => _t(
      'Bloquea el móvil: en 10 segundos suena el Adhan con su pantalla y, a los 25 s, aparece «¿has rezado?». La prueba no se registra.',
      'اقفل الهاتف: بعد 10 ثوانٍ يُسمَع الأذان بشاشته، وبعد 25 ثانية تظهر «هل صليت؟». لا تُسجَّل التجربة.');
  String get testStarted => _t('Programado: sonará en 10 segundos. Puedes bloquear el móvil.', 'تمت الجدولة: سيُسمَع بعد 10 ثوانٍ. يمكنك قفل الهاتف.');
  String get previewTitle => _t('Vista previa de etapas', 'معاينة المراحل');
  String get previewNote => _t('Solo para ver cómo se ve. No se guarda ni cambia tu flor.', 'للمعاينة فقط. لا يُحفظ ولا يغيّر زهرتك.');
  String get previewHour => _t('Hora del día', 'الساعة');
  String get previewGrowth => _t('Crecimiento', 'النمو');
  String get previewVitality => _t('Vitalidad', 'الحيوية');
  String get previewReset => _t('Volver a mi flor', 'العودة إلى زهرتي');
  String get downloadError => _t('No se pudo descargar. Revisa la conexión.', 'تعذّر التنزيل. تحقق من الاتصال.');
  String get playError => _t('No se pudo reproducir la demostración.', 'تعذّر تشغيل المقطع التجريبي.');
  String get secFollow => _t('Seguimiento', 'المتابعة');
  String get followToggle => _t('Preguntarme si he rezado', 'اسألني هل صليت');
  String get followToggleSub => _t('Diez minutos después de cada oración', 'بعد عشر دقائق من كل صلاة');
  String get secAudio => _t('Audio del Adhan', 'صوت الأذان');
  String get audioChannel => _t('Volumen que se usa', 'مستوى الصوت المستخدم');
  String get streamAlarm => _t('Alarma', 'المنبّه');
  String get streamMedia => _t('Multimedia', 'الوسائط');
  String get streamNotification => _t('Notificación', 'الإشعارات');
  String get audioNote => _t(
      'Se respeta el volumen del teléfono para ese canal. Con «Alarma» suena aunque el teléfono esté en silencio.',
      'يُحترم مستوى صوت الهاتف لتلك القناة. مع «المنبّه» يُسمع الأذان حتى لو كان الهاتف صامتًا.');
  String get secPermissions => _t('Permisos y fiabilidad', 'الأذونات والموثوقية');
  String get permNotifications => _t('Notificaciones', 'الإشعارات');
  String get permExact => _t('Alarmas exactas', 'المنبّهات الدقيقة');
  String get permOverlay => _t('Mostrar sobre otras apps', 'العرض فوق التطبيقات الأخرى');
  String get permFullScreen => _t('Mostrar el Adhan sobre el bloqueo', 'عرض الأذان فوق شاشة القفل');
  String get permBattery => _t('Sin restricciones de batería', 'بدون قيود البطارية');
  String get permGranted => _t('Permitido', 'مسموح');
  String get permMissing => _t('Falta permitirlo', 'يلزم السماح');
  String get permFix => _t('Abrir', 'فتح');
  String get permNote => _t(
      'Sin estos permisos Android puede retrasar u omitir el Adhan con la app cerrada, sobre todo con el ahorro de batería activado.',
      'بدون هذه الأذونات قد يؤخّر أندرويد الأذان أو يُسقطه عند إغلاق التطبيق، خاصةً مع تفعيل توفير البطارية.');
  String scheduledSummary(int n) => _t('$n avisos programados', 'عدد التنبيهات المجدولة: $n');
  String get androidOnly => _t('Los avisos en segundo plano solo están disponibles en Android.', 'التنبيهات في الخلفية متاحة على أندرويد فقط.');
}
