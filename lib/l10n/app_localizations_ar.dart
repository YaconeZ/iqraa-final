// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'إقرأ';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navCalendar => 'التقويم';

  @override
  String get navQuran => 'القرآن';

  @override
  String get navHadith => 'الأحاديث';

  @override
  String get navQibla => 'القبلة';

  @override
  String get settings => 'الإعدادات';

  @override
  String get nextPrayer => 'الصلاة القادمة';

  @override
  String get fajr => 'الفجر';

  @override
  String get dhuhr => 'الظهر';

  @override
  String get asr => 'العصر';

  @override
  String get maghrib => 'المغرب';

  @override
  String get isha => 'العشاء';

  @override
  String get locationNeeded => 'نحتاج إلى موقعك لحساب أوقات الصلاة.';

  @override
  String get allowLocation => 'السماح بالموقع';

  @override
  String get enterLocationManually => 'إدخال الموقع يدويًا';

  @override
  String get language => 'اللغة';

  @override
  String get calcMethod => 'طريقة الحساب';

  @override
  String get asrSchool => 'مذهب العصر';

  @override
  String get schoolShafi => 'الشافعي والمالكي والحنبلي';

  @override
  String get schoolHanafi => 'الحنفي';

  @override
  String get moonPhase => 'طور القمر';

  @override
  String get illumination => 'الإضاءة';

  @override
  String moonAgeDays(String days) {
    return 'عمر القمر: $days يومًا (تقريبًا)';
  }

  @override
  String get nextNewMoon => 'المحاق القادم (تقريبًا)';

  @override
  String get nextFullMoon => 'البدر القادم (تقريبًا)';

  @override
  String get calendarNote =>
      'التواريخ الهجرية محسوبة وليست مؤكدة بالرؤية، وقد تختلف بيوم بحسب بلدك؛ استخدم التعديل اليدوي في الإعدادات.';

  @override
  String get calculatedDate => 'تاريخ محسوب';

  @override
  String get eventsTitle => 'المناسبات';

  @override
  String get noEvents => 'لا مناسبات في هذا اليوم.';

  @override
  String get evNewYear => 'رأس السنة الهجرية';

  @override
  String get evAshura => 'يوم عاشوراء';

  @override
  String get evMawlid => 'المولد النبوي';

  @override
  String get evRamadan => 'بداية رمضان';

  @override
  String get evLaylat =>
      'ليلة القدر (ليلة 27 تقليديًا؛ التاريخ الدقيق غير معلوم)';

  @override
  String get evEidFitr => 'عيد الفطر';

  @override
  String get evArafah => 'يوم عرفة';

  @override
  String get evEidAdha => 'عيد الأضحى';

  @override
  String get qiblaDirection => 'اتجاه القبلة';

  @override
  String distanceToMecca(String km) {
    return 'المسافة إلى مكة: $km كم';
  }

  @override
  String get compassUnavailable => 'لا يحتوي هذا الجهاز على بوصلة.';

  @override
  String get compassCalibrate =>
      'القراءات غير دقيقة. حرّك الهاتف على شكل الرقم 8 للمعايرة.';

  @override
  String get qiblaAligned => 'أنت متجه نحو القبلة';

  @override
  String get qiblaKaabaNote => 'القبلة تشير دائمًا نحو الكعبة';

  @override
  String get compassNote =>
      'تستخدم البوصلة الشمال المغناطيسي وقد يوجد خطأ بضع درجات. ابتعد عن المعادن والمغناطيس.';

  @override
  String get pending => 'قسم قيد الإنجاز';

  @override
  String get pendingQuran =>
      'سيُضاف القرآن لاحقًا بعد اعتماد مصدر قرآني موثّق ومرخّص. لا يُعرض أي نص قبل ذلك.';

  @override
  String get pendingHadith =>
      'ستُضاف الأحاديث والأدعية لاحقًا من مجموعات موثّقة. لا يُعرض محتوى ديني غير موثّق.';

  @override
  String get locationSection => 'الموقع';

  @override
  String get locGps => 'GPS';

  @override
  String get locManual => 'يدوي';

  @override
  String get cityName => 'اسم المدينة (اختياري)';

  @override
  String get latitude => 'خط العرض';

  @override
  String get longitude => 'خط الطول';

  @override
  String get save => 'حفظ';

  @override
  String get saved => 'تم الحفظ';

  @override
  String get invalidCoords => 'إحداثيات غير صالحة';

  @override
  String get prayerAdjust => 'تعديل كل صلاة (بالدقائق)';

  @override
  String get hijriSection => 'التقويم الهجري';

  @override
  String get hijriMethod => 'الطريقة';

  @override
  String get hijriUmmAlQura => 'أم القرى';

  @override
  String get hijriCivil => 'مدني (جدولي)';

  @override
  String get hijriAdjust => 'تعديل يدوي (أيام)';

  @override
  String get textSize => 'حجم الخط';

  @override
  String get privacy => 'الخصوصية';

  @override
  String get privacyNote =>
      'بلا تسجيل ولا حسابات. تُحفظ البيانات على هذا الجهاز فقط ولا يُرسل موقعك إلى أي خادم.';

  @override
  String get deleteData => 'حذف البيانات المحلية';

  @override
  String get deleteConfirm =>
      'هل تريد حذف جميع الإعدادات المحفوظة على هذا الجهاز؟';

  @override
  String get cancel => 'إلغاء';

  @override
  String get delete => 'حذف';

  @override
  String get about => 'معلومات التطبيق';

  @override
  String get glassEffect => 'تأثير الزجاج السائل';

  @override
  String greeting(String name) {
    return 'مرحبًا، $name';
  }

  @override
  String get changeRegion => 'تغيير المنطقة';

  @override
  String get regionLoadError => 'تعذّر تحميل منتقي المنطقة.';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get sectionGeneral => 'عام';

  @override
  String get sectionPrayer => 'حساب الصلاة';

  @override
  String get sectionAppearance => 'المظهر';

  @override
  String get languageSystem => 'النظام';

  @override
  String get methodMwl => 'رابطة العالم الإسلامي';

  @override
  String get methodEgyptian => 'الهيئة المصرية العامة للمساحة';

  @override
  String get methodKarachi => 'جامعة العلوم الإسلامية بكراتشي';

  @override
  String get methodUmmAlQura => 'أم القرى (مكة المكرمة)';

  @override
  String get methodDubai => 'دبي';

  @override
  String get methodQatar => 'قطر';

  @override
  String get methodKuwait => 'الكويت';

  @override
  String get methodSingapore => 'سنغافورة';

  @override
  String get methodTurkey => 'تركيا (ديانت)';

  @override
  String get methodNorthAmerica => 'أمريكا الشمالية (ISNA)';

  @override
  String adjustMinutes(String value) {
    return '$value د';
  }

  @override
  String adjustDays(String value) {
    return '$value ي';
  }

  @override
  String get textSample => 'هكذا سيظهر نص التطبيق.';

  @override
  String get reset => 'إعادة ضبط';

  @override
  String get manualHint => 'اكتب إحداثيات مدينتك (مثل 40.4168 و -3.7038). تُستخدم لأوقات الصلاة والقبلة.';

  @override
  String get deleteSubtitle => 'يحذف الإعدادات والاسم والمنطقة من هذا الجهاز';
}
