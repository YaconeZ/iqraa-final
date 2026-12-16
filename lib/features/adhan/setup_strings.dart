import 'dart:ui' as ui;

/// Un texto en el idioma elegido ([main]) y, aparte, su versión árabe ([ar]). Las pantallas muestran
/// el árabe solo si el idioma elegido es el árabe (entonces [main] == [ar]).
class SetupText {
  final String main;
  final String ar;
  const SetupText(this.main, this.ar);

  /// Si el idioma ya es el árabe no se repite la línea.
  bool get single => main == ar;
}

/// Textos del menú inicial de elección de muezzin: español, francés, inglés y árabe.
/// Cualquier otro idioma del dispositivo (p. ej. chino) usa inglés.
class SetupStrings {
  final String code; // es | fr | en | ar
  const SetupStrings._(this.code);

  static const supported = {'es', 'fr', 'en', 'ar'};

  /// [preferred] es el idioma elegido en Ajustes; si no hay, el del dispositivo.
  factory SetupStrings.resolve([String? preferred]) {
    final c = (preferred ?? ui.PlatformDispatcher.instance.locale.languageCode).toLowerCase();
    return SetupStrings._(supported.contains(c) ? c : 'en');
  }

  /// Para pruebas.
  factory SetupStrings.forCode(String code) => SetupStrings._(supported.contains(code) ? code : 'en');

  bool get isArabic => code == 'ar';

  SetupText _t(String es, String fr, String en, String ar) {
    final main = switch (code) {
      'es' => es,
      'fr' => fr,
      'ar' => ar,
      _ => en,
    };
    return SetupText(main, ar);
  }

  SetupText get title => _t('Elige tu Muezzin', 'Choisissez votre muezzin', 'Choose your muezzin', 'اختر مؤذّنك');
  SetupText get subtitle => _t(
        'Su voz llamará a la oración a cada hora. Podrás cambiarlo después en Ajustes.',
        'Sa voix appellera à la prière à chaque heure. Vous pourrez le changer plus tard dans les Réglages.',
        'Their voice will call you to prayer at each time. You can change it later in Settings.',
        'سيرفع صوته الأذان في كل وقت صلاة. يمكنك تغييره لاحقًا من الإعدادات.',
      );
  SetupText get cta => _t('Continuar', 'Continuer', 'Continue', 'متابعة');
  SetupText get downloading =>
      _t('Descargando el Adhan…', 'Téléchargement de l’Adhan…', 'Downloading the Adhan…', 'جارٍ تنزيل الأذان…');
  SetupText get note => _t(
        'Se guardará en tu teléfono para que suene sin Internet.',
        'Il sera enregistré sur votre téléphone pour sonner sans Internet.',
        'It will be saved on your phone so it plays without internet.',
        'سيُحفظ على هاتفك ليُسمَع دون إنترنت.',
      );
  SetupText get error => _t(
        'No se pudo descargar. Comprueba tu conexión.',
        'Échec du téléchargement. Vérifiez votre connexion.',
        'Download failed. Check your connection.',
        'تعذّر التنزيل. تحقق من اتصالك.',
      );
  SetupText get retry => _t('Reintentar', 'Réessayer', 'Try again', 'إعادة المحاولة');
  SetupText get skip => _t('Continuar sin audio', 'Continuer sans audio', 'Continue without audio', 'المتابعة بدون صوت');
}

/// Textos de la pantalla de permisos del primer arranque (es/fr/en/ar).
class PermissionStrings {
  final String code;
  const PermissionStrings._(this.code);

  factory PermissionStrings.resolve([String? preferred]) {
    final c = (preferred ?? ui.PlatformDispatcher.instance.locale.languageCode).toLowerCase();
    return PermissionStrings._(SetupStrings.supported.contains(c) ? c : 'en');
  }

  factory PermissionStrings.forCode(String code) =>
      PermissionStrings._(SetupStrings.supported.contains(code) ? code : 'en');

  bool get isArabic => code == 'ar';

  String _t(String es, String fr, String en, String ar) => switch (code) {
        'es' => es,
        'fr' => fr,
        'ar' => ar,
        _ => en,
      };

  String get title => _t('Permisos', 'Autorisations', 'Permissions', 'الأذونات');
  String get subtitle => _t(
        'Para que el Adhan suene a su hora y puedas confirmar tus oraciones, Iqra necesita estos permisos.',
        'Pour que l’Adhan sonne à l’heure et que vous puissiez confirmer vos prières, Iqra a besoin de ces autorisations.',
        'For the Adhan to sound on time and for you to confirm your prayers, Iqra needs these permissions.',
        'ليُرفع الأذان في وقته وتتمكن من تأكيد صلواتك، يحتاج إقرأ إلى هذه الأذونات.',
      );
  String get allow => _t('Permitir', 'Autoriser', 'Allow', 'السماح');
  String get cont => _t('Continuar', 'Continuer', 'Continue', 'متابعة');
  String get later => _t('Ahora no', 'Pas maintenant', 'Not now', 'ليس الآن');
  String get hint => _t(
        'Se abrirá una pantalla de Android: activa el permiso y vuelve a la app.',
        'Un écran Android va s’ouvrir : activez l’autorisation puis revenez à l’app.',
        'An Android screen will open: turn the permission on and come back to the app.',
        'ستفتح شاشة أندرويد: فعّل الإذن ثم عُد إلى التطبيق.',
      );

  String get locationTitle => _t('Ubicación', 'Localisation', 'Location', 'الموقع');
  String get locationWhy => _t(
        'Para calcular los horarios de oración de tu ciudad.',
        'Pour calculer les heures de prière de votre ville.',
        'To calculate the prayer times for your city.',
        'لحساب مواقيت الصلاة في مدينتك.',
      );
  String get notificationsTitle => _t('Notificaciones', 'Notifications', 'Notifications', 'الإشعارات');
  String get notificationsWhy => _t(
        'Para avisarte de la oración y preguntarte si has rezado.',
        'Pour vous avertir de la prière et vous demander si vous avez prié.',
        'To alert you at prayer time and ask whether you have prayed.',
        'لتنبيهك بوقت الصلاة وسؤالك هل صليت.',
      );
  String get exactTitle => _t('Alarmas exactas', 'Alarmes exactes', 'Exact alarms', 'المنبّهات الدقيقة');
  String get exactWhy => _t(
        'Para que el Adhan suene justo a la hora, con la app cerrada.',
        'Pour que l’Adhan sonne à la minute près, application fermée.',
        'So the Adhan sounds right on time, even with the app closed.',
        'ليُسمَع الأذان في وقته تمامًا ولو كان التطبيق مغلقًا.',
      );
  String get fullTitle => _t('Pantalla sobre el bloqueo', 'Écran sur le verrouillage', 'Screen over the lock screen', 'الشاشة فوق القفل');
  String get fullWhy => _t(
        'Para mostrar el Adhan y la pregunta como una alarma.',
        'Pour afficher l’Adhan et la question comme une alarme.',
        'To show the Adhan and the question like an alarm.',
        'لعرض الأذان والسؤال كما يُعرض المنبّه.',
      );
  String get overlayTitle => _t('Mostrar sobre otras apps', 'Affichage par-dessus les autres apps', 'Display over other apps', 'العرض فوق التطبيقات الأخرى');
  String get overlayWhy => _t(
        'Para que el Adhan ocupe toda la pantalla aunque estés usando otra app.',
        'Pour que l’Adhan occupe tout l’écran même si vous utilisez une autre app.',
        'So the Adhan fills the screen even while you use another app.',
        'ليملأ الأذان الشاشة كلها حتى أثناء استخدام تطبيق آخر.',
      );
  String get batteryTitle => _t('Batería sin restricciones', 'Batterie sans restriction', 'Unrestricted battery', 'البطارية دون قيود');
  String get batteryWhy => _t(
        'Para que Android no retrase ni cancele el Adhan.',
        'Pour qu’Android ne retarde ni n’annule l’Adhan.',
        'So Android does not delay or cancel the Adhan.',
        'حتى لا يؤخّر أندرويد الأذان أو يلغيه.',
      );
}
