import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('es'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In es, this message translates to:
  /// **'Iqra'**
  String get appTitle;

  /// No description provided for @navHome.
  ///
  /// In es, this message translates to:
  /// **'Inicio'**
  String get navHome;

  /// No description provided for @navCalendar.
  ///
  /// In es, this message translates to:
  /// **'Calendario'**
  String get navCalendar;

  /// No description provided for @navQuran.
  ///
  /// In es, this message translates to:
  /// **'Corán'**
  String get navQuran;

  /// No description provided for @navHadith.
  ///
  /// In es, this message translates to:
  /// **'Hadices'**
  String get navHadith;

  /// No description provided for @navQibla.
  ///
  /// In es, this message translates to:
  /// **'Qibla'**
  String get navQibla;

  /// No description provided for @settings.
  ///
  /// In es, this message translates to:
  /// **'Ajustes'**
  String get settings;

  /// No description provided for @nextPrayer.
  ///
  /// In es, this message translates to:
  /// **'Próximo rezo'**
  String get nextPrayer;

  /// No description provided for @fajr.
  ///
  /// In es, this message translates to:
  /// **'Fajr'**
  String get fajr;

  /// No description provided for @dhuhr.
  ///
  /// In es, this message translates to:
  /// **'Dhuhr'**
  String get dhuhr;

  /// No description provided for @asr.
  ///
  /// In es, this message translates to:
  /// **'Asr'**
  String get asr;

  /// No description provided for @maghrib.
  ///
  /// In es, this message translates to:
  /// **'Maghrib'**
  String get maghrib;

  /// No description provided for @isha.
  ///
  /// In es, this message translates to:
  /// **'Isha'**
  String get isha;

  /// No description provided for @locationNeeded.
  ///
  /// In es, this message translates to:
  /// **'Se necesita tu ubicación para calcular los horarios de oración.'**
  String get locationNeeded;

  /// No description provided for @allowLocation.
  ///
  /// In es, this message translates to:
  /// **'Permitir ubicación'**
  String get allowLocation;

  /// No description provided for @enterLocationManually.
  ///
  /// In es, this message translates to:
  /// **'Introducir ubicación manualmente'**
  String get enterLocationManually;

  /// No description provided for @language.
  ///
  /// In es, this message translates to:
  /// **'Idioma'**
  String get language;

  /// No description provided for @calcMethod.
  ///
  /// In es, this message translates to:
  /// **'Método de cálculo'**
  String get calcMethod;

  /// No description provided for @asrSchool.
  ///
  /// In es, this message translates to:
  /// **'Escuela para Asr'**
  String get asrSchool;

  /// No description provided for @schoolShafi.
  ///
  /// In es, this message translates to:
  /// **'Shafi\'i, Maliki, Hanbali'**
  String get schoolShafi;

  /// No description provided for @schoolHanafi.
  ///
  /// In es, this message translates to:
  /// **'Hanafi'**
  String get schoolHanafi;

  /// No description provided for @moonPhase.
  ///
  /// In es, this message translates to:
  /// **'Fase lunar'**
  String get moonPhase;

  /// No description provided for @illumination.
  ///
  /// In es, this message translates to:
  /// **'Iluminación'**
  String get illumination;

  /// No description provided for @moonAgeDays.
  ///
  /// In es, this message translates to:
  /// **'Edad lunar: {days} días (aprox.)'**
  String moonAgeDays(String days);

  /// No description provided for @nextNewMoon.
  ///
  /// In es, this message translates to:
  /// **'Próxima luna nueva (aprox.)'**
  String get nextNewMoon;

  /// No description provided for @nextFullMoon.
  ///
  /// In es, this message translates to:
  /// **'Próxima luna llena (aprox.)'**
  String get nextFullMoon;

  /// No description provided for @calendarNote.
  ///
  /// In es, this message translates to:
  /// **'Fechas Hijri calculadas, no confirmadas por avistamiento lunar. Pueden diferir un día según tu país; usa el ajuste manual en Ajustes.'**
  String get calendarNote;

  /// No description provided for @calculatedDate.
  ///
  /// In es, this message translates to:
  /// **'Fecha calculada'**
  String get calculatedDate;

  /// No description provided for @eventsTitle.
  ///
  /// In es, this message translates to:
  /// **'Acontecimientos'**
  String get eventsTitle;

  /// No description provided for @noEvents.
  ///
  /// In es, this message translates to:
  /// **'Sin acontecimientos este día.'**
  String get noEvents;

  /// No description provided for @evNewYear.
  ///
  /// In es, this message translates to:
  /// **'Año Nuevo Hijri'**
  String get evNewYear;

  /// No description provided for @evAshura.
  ///
  /// In es, this message translates to:
  /// **'Día de Ashura'**
  String get evAshura;

  /// No description provided for @evMawlid.
  ///
  /// In es, this message translates to:
  /// **'Mawlid'**
  String get evMawlid;

  /// No description provided for @evRamadan.
  ///
  /// In es, this message translates to:
  /// **'Inicio de Ramadán'**
  String get evRamadan;

  /// No description provided for @evLaylat.
  ///
  /// In es, this message translates to:
  /// **'Laylat al-Qadr (noche 27, tradicional; la fecha exacta no se conoce)'**
  String get evLaylat;

  /// No description provided for @evEidFitr.
  ///
  /// In es, this message translates to:
  /// **'Eid al-Fitr'**
  String get evEidFitr;

  /// No description provided for @evArafah.
  ///
  /// In es, this message translates to:
  /// **'Día de Arafah'**
  String get evArafah;

  /// No description provided for @evEidAdha.
  ///
  /// In es, this message translates to:
  /// **'Eid al-Adha'**
  String get evEidAdha;

  /// No description provided for @qiblaDirection.
  ///
  /// In es, this message translates to:
  /// **'Dirección de la Qibla'**
  String get qiblaDirection;

  /// No description provided for @distanceToMecca.
  ///
  /// In es, this message translates to:
  /// **'Distancia a La Meca: {km} km'**
  String distanceToMecca(String km);

  /// No description provided for @compassUnavailable.
  ///
  /// In es, this message translates to:
  /// **'Este dispositivo no tiene brújula (magnetómetro).'**
  String get compassUnavailable;

  /// No description provided for @compassCalibrate.
  ///
  /// In es, this message translates to:
  /// **'Lecturas poco fiables. Mueve el teléfono dibujando un 8 para calibrar.'**
  String get compassCalibrate;

  /// No description provided for @qiblaAligned.
  ///
  /// In es, this message translates to:
  /// **'Estás orientado hacia la Qibla'**
  String get qiblaAligned;

  /// No description provided for @qiblaKaabaNote.
  ///
  /// In es, this message translates to:
  /// **'La qibla siempre señala hacia la Kaaba'**
  String get qiblaKaabaNote;

  /// No description provided for @compassNote.
  ///
  /// In es, this message translates to:
  /// **'La brújula usa el norte magnético; puede haber unos grados de error. Aléjate de metales e imanes.'**
  String get compassNote;

  /// No description provided for @pending.
  ///
  /// In es, this message translates to:
  /// **'Sección pendiente'**
  String get pending;

  /// No description provided for @pendingQuran.
  ///
  /// In es, this message translates to:
  /// **'El Corán se añadirá más adelante, cuando se integre una fuente coránica verificada y con licencia. No se muestra texto hasta entonces.'**
  String get pendingQuran;

  /// No description provided for @pendingHadith.
  ///
  /// In es, this message translates to:
  /// **'Hadices y Du\'as se añadirán más adelante a partir de colecciones verificadas. No se muestra contenido religioso sin verificar.'**
  String get pendingHadith;

  /// No description provided for @locationSection.
  ///
  /// In es, this message translates to:
  /// **'Ubicación'**
  String get locationSection;

  /// No description provided for @locGps.
  ///
  /// In es, this message translates to:
  /// **'GPS'**
  String get locGps;

  /// No description provided for @locManual.
  ///
  /// In es, this message translates to:
  /// **'Manual'**
  String get locManual;

  /// No description provided for @cityName.
  ///
  /// In es, this message translates to:
  /// **'Nombre de la ciudad (opcional)'**
  String get cityName;

  /// No description provided for @latitude.
  ///
  /// In es, this message translates to:
  /// **'Latitud'**
  String get latitude;

  /// No description provided for @longitude.
  ///
  /// In es, this message translates to:
  /// **'Longitud'**
  String get longitude;

  /// No description provided for @save.
  ///
  /// In es, this message translates to:
  /// **'Guardar'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In es, this message translates to:
  /// **'Guardado'**
  String get saved;

  /// No description provided for @invalidCoords.
  ///
  /// In es, this message translates to:
  /// **'Coordenadas no válidas'**
  String get invalidCoords;

  /// No description provided for @prayerAdjust.
  ///
  /// In es, this message translates to:
  /// **'Ajuste por oración (minutos)'**
  String get prayerAdjust;

  /// No description provided for @hijriSection.
  ///
  /// In es, this message translates to:
  /// **'Calendario Hijri'**
  String get hijriSection;

  /// No description provided for @hijriMethod.
  ///
  /// In es, this message translates to:
  /// **'Método'**
  String get hijriMethod;

  /// No description provided for @hijriUmmAlQura.
  ///
  /// In es, this message translates to:
  /// **'Umm al-Qura'**
  String get hijriUmmAlQura;

  /// No description provided for @hijriCivil.
  ///
  /// In es, this message translates to:
  /// **'Civil (tabular)'**
  String get hijriCivil;

  /// No description provided for @hijriAdjust.
  ///
  /// In es, this message translates to:
  /// **'Ajuste manual (días)'**
  String get hijriAdjust;

  /// No description provided for @textSize.
  ///
  /// In es, this message translates to:
  /// **'Tamaño de escritura'**
  String get textSize;

  /// No description provided for @privacy.
  ///
  /// In es, this message translates to:
  /// **'Privacidad'**
  String get privacy;

  /// No description provided for @privacyNote.
  ///
  /// In es, this message translates to:
  /// **'Sin registro ni cuentas. Los datos se guardan solo en este dispositivo y tu ubicación no se envía a ningún servidor.'**
  String get privacyNote;

  /// No description provided for @deleteData.
  ///
  /// In es, this message translates to:
  /// **'Eliminar datos locales'**
  String get deleteData;

  /// No description provided for @deleteConfirm.
  ///
  /// In es, this message translates to:
  /// **'¿Eliminar todos los ajustes guardados en este dispositivo?'**
  String get deleteConfirm;

  /// No description provided for @cancel.
  ///
  /// In es, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In es, this message translates to:
  /// **'Eliminar'**
  String get delete;

  /// No description provided for @about.
  ///
  /// In es, this message translates to:
  /// **'Información de la aplicación'**
  String get about;

  /// No description provided for @glassEffect.
  ///
  /// In es, this message translates to:
  /// **'Efecto cristal líquido'**
  String get glassEffect;

  /// No description provided for @greeting.
  ///
  /// In es, this message translates to:
  /// **'Hola, {name}'**
  String greeting(String name);

  /// No description provided for @changeRegion.
  ///
  /// In es, this message translates to:
  /// **'Cambiar región'**
  String get changeRegion;

  /// No description provided for @regionLoadError.
  ///
  /// In es, this message translates to:
  /// **'No se pudo cargar el selector de región.'**
  String get regionLoadError;

  /// No description provided for @retry.
  ///
  /// In es, this message translates to:
  /// **'Reintentar'**
  String get retry;

  /// No description provided for @sectionGeneral.
  ///
  /// In es, this message translates to:
  /// **'General'**
  String get sectionGeneral;

  /// No description provided for @sectionPrayer.
  ///
  /// In es, this message translates to:
  /// **'Cálculo de oración'**
  String get sectionPrayer;

  /// No description provided for @sectionAppearance.
  ///
  /// In es, this message translates to:
  /// **'Apariencia'**
  String get sectionAppearance;

  /// No description provided for @languageSystem.
  ///
  /// In es, this message translates to:
  /// **'Sistema'**
  String get languageSystem;

  /// No description provided for @methodMwl.
  ///
  /// In es, this message translates to:
  /// **'Liga Mundial Musulmana'**
  String get methodMwl;

  /// No description provided for @methodEgyptian.
  ///
  /// In es, this message translates to:
  /// **'Autoridad General Egipcia'**
  String get methodEgyptian;

  /// No description provided for @methodKarachi.
  ///
  /// In es, this message translates to:
  /// **'Universidad de Ciencias Islámicas de Karachi'**
  String get methodKarachi;

  /// No description provided for @methodUmmAlQura.
  ///
  /// In es, this message translates to:
  /// **'Umm al-Qura (La Meca)'**
  String get methodUmmAlQura;

  /// No description provided for @methodDubai.
  ///
  /// In es, this message translates to:
  /// **'Dubái'**
  String get methodDubai;

  /// No description provided for @methodQatar.
  ///
  /// In es, this message translates to:
  /// **'Catar'**
  String get methodQatar;

  /// No description provided for @methodKuwait.
  ///
  /// In es, this message translates to:
  /// **'Kuwait'**
  String get methodKuwait;

  /// No description provided for @methodSingapore.
  ///
  /// In es, this message translates to:
  /// **'Singapur'**
  String get methodSingapore;

  /// No description provided for @methodTurkey.
  ///
  /// In es, this message translates to:
  /// **'Turquía (Diyanet)'**
  String get methodTurkey;

  /// No description provided for @methodNorthAmerica.
  ///
  /// In es, this message translates to:
  /// **'Norteamérica (ISNA)'**
  String get methodNorthAmerica;

  /// No description provided for @adjustMinutes.
  ///
  /// In es, this message translates to:
  /// **'{value} min'**
  String adjustMinutes(String value);

  /// No description provided for @adjustDays.
  ///
  /// In es, this message translates to:
  /// **'{value} d'**
  String adjustDays(String value);

  /// No description provided for @textSample.
  ///
  /// In es, this message translates to:
  /// **'Así se verá el texto de la app.'**
  String get textSample;

  /// No description provided for @reset.
  ///
  /// In es, this message translates to:
  /// **'Restablecer'**
  String get reset;

  /// No description provided for @manualHint.
  ///
  /// In es, this message translates to:
  /// **'Escribe las coordenadas de tu ciudad (por ejemplo 40.4168 y -3.7038). Se usan para los horarios y la Qibla.'**
  String get manualHint;

  /// No description provided for @deleteSubtitle.
  ///
  /// In es, this message translates to:
  /// **'Borra ajustes, nombre y región de este dispositivo'**
  String get deleteSubtitle;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
