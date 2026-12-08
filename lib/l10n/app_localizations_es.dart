// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Iqra';

  @override
  String get navHome => 'Inicio';

  @override
  String get navCalendar => 'Calendario';

  @override
  String get navQuran => 'Corán';

  @override
  String get navHadith => 'Hadices';

  @override
  String get navQibla => 'Qibla';

  @override
  String get settings => 'Ajustes';

  @override
  String get nextPrayer => 'Próximo rezo';

  @override
  String get fajr => 'Fajr';

  @override
  String get dhuhr => 'Dhuhr';

  @override
  String get asr => 'Asr';

  @override
  String get maghrib => 'Maghrib';

  @override
  String get isha => 'Isha';

  @override
  String get locationNeeded =>
      'Se necesita tu ubicación para calcular los horarios de oración.';

  @override
  String get allowLocation => 'Permitir ubicación';

  @override
  String get enterLocationManually => 'Introducir ubicación manualmente';

  @override
  String get language => 'Idioma';

  @override
  String get calcMethod => 'Método de cálculo';

  @override
  String get asrSchool => 'Escuela para Asr';

  @override
  String get schoolShafi => 'Shafi\'i, Maliki, Hanbali';

  @override
  String get schoolHanafi => 'Hanafi';

  @override
  String get moonPhase => 'Fase lunar';

  @override
  String get illumination => 'Iluminación';

  @override
  String moonAgeDays(String days) {
    return 'Edad lunar: $days días (aprox.)';
  }

  @override
  String get nextNewMoon => 'Próxima luna nueva (aprox.)';

  @override
  String get nextFullMoon => 'Próxima luna llena (aprox.)';

  @override
  String get calendarNote =>
      'Fechas Hijri calculadas, no confirmadas por avistamiento lunar. Pueden diferir un día según tu país; usa el ajuste manual en Ajustes.';

  @override
  String get calculatedDate => 'Fecha calculada';

  @override
  String get eventsTitle => 'Acontecimientos';

  @override
  String get noEvents => 'Sin acontecimientos este día.';

  @override
  String get evNewYear => 'Año Nuevo Hijri';

  @override
  String get evAshura => 'Día de Ashura';

  @override
  String get evMawlid => 'Mawlid';

  @override
  String get evRamadan => 'Inicio de Ramadán';

  @override
  String get evLaylat =>
      'Laylat al-Qadr (noche 27, tradicional; la fecha exacta no se conoce)';

  @override
  String get evEidFitr => 'Eid al-Fitr';

  @override
  String get evArafah => 'Día de Arafah';

  @override
  String get evEidAdha => 'Eid al-Adha';

  @override
  String get qiblaDirection => 'Dirección de la Qibla';

  @override
  String distanceToMecca(String km) {
    return 'Distancia a La Meca: $km km';
  }

  @override
  String get compassUnavailable =>
      'Este dispositivo no tiene brújula (magnetómetro).';

  @override
  String get compassCalibrate =>
      'Lecturas poco fiables. Mueve el teléfono dibujando un 8 para calibrar.';

  @override
  String get qiblaAligned => 'Estás orientado hacia la Qibla';

  @override
  String get qiblaKaabaNote => 'La qibla siempre señala hacia la Kaaba';

  @override
  String get compassNote =>
      'La brújula usa el norte magnético; puede haber unos grados de error. Aléjate de metales e imanes.';

  @override
  String get pending => 'Sección pendiente';

  @override
  String get pendingQuran =>
      'El Corán se añadirá más adelante, cuando se integre una fuente coránica verificada y con licencia. No se muestra texto hasta entonces.';

  @override
  String get pendingHadith =>
      'Hadices y Du\'as se añadirán más adelante a partir de colecciones verificadas. No se muestra contenido religioso sin verificar.';

  @override
  String get locationSection => 'Ubicación';

  @override
  String get locGps => 'GPS';

  @override
  String get locManual => 'Manual';

  @override
  String get cityName => 'Nombre de la ciudad (opcional)';

  @override
  String get latitude => 'Latitud';

  @override
  String get longitude => 'Longitud';

  @override
  String get save => 'Guardar';

  @override
  String get saved => 'Guardado';

  @override
  String get invalidCoords => 'Coordenadas no válidas';

  @override
  String get prayerAdjust => 'Ajuste por oración (minutos)';

  @override
  String get hijriSection => 'Calendario Hijri';

  @override
  String get hijriMethod => 'Método';

  @override
  String get hijriUmmAlQura => 'Umm al-Qura';

  @override
  String get hijriCivil => 'Civil (tabular)';

  @override
  String get hijriAdjust => 'Ajuste manual (días)';

  @override
  String get textSize => 'Tamaño de escritura';

  @override
  String get privacy => 'Privacidad';

  @override
  String get privacyNote =>
      'Sin registro ni cuentas. Los datos se guardan solo en este dispositivo y tu ubicación no se envía a ningún servidor.';

  @override
  String get deleteData => 'Eliminar datos locales';

  @override
  String get deleteConfirm =>
      '¿Eliminar todos los ajustes guardados en este dispositivo?';

  @override
  String get cancel => 'Cancelar';

  @override
  String get delete => 'Eliminar';

  @override
  String get about => 'Información de la aplicación';

  @override
  String get glassEffect => 'Efecto cristal líquido';

  @override
  String greeting(String name) {
    return 'Hola, $name';
  }

  @override
  String get changeRegion => 'Cambiar región';

  @override
  String get regionLoadError => 'No se pudo cargar el selector de región.';

  @override
  String get retry => 'Reintentar';

  @override
  String get sectionGeneral => 'General';

  @override
  String get sectionPrayer => 'Cálculo de oración';

  @override
  String get sectionAppearance => 'Apariencia';

  @override
  String get languageSystem => 'Sistema';

  @override
  String get methodMwl => 'Liga Mundial Musulmana';

  @override
  String get methodEgyptian => 'Autoridad General Egipcia';

  @override
  String get methodKarachi => 'Universidad de Ciencias Islámicas de Karachi';

  @override
  String get methodUmmAlQura => 'Umm al-Qura (La Meca)';

  @override
  String get methodDubai => 'Dubái';

  @override
  String get methodQatar => 'Catar';

  @override
  String get methodKuwait => 'Kuwait';

  @override
  String get methodSingapore => 'Singapur';

  @override
  String get methodTurkey => 'Turquía (Diyanet)';

  @override
  String get methodNorthAmerica => 'Norteamérica (ISNA)';

  @override
  String adjustMinutes(String value) {
    return '$value min';
  }

  @override
  String adjustDays(String value) {
    return '$value d';
  }

  @override
  String get textSample => 'Así se verá el texto de la app.';

  @override
  String get reset => 'Restablecer';

  @override
  String get manualHint => 'Escribe las coordenadas de tu ciudad (por ejemplo 40.4168 y -3.7038). Se usan para los horarios y la Qibla.';

  @override
  String get deleteSubtitle => 'Borra ajustes, nombre y región de este dispositivo';
}
