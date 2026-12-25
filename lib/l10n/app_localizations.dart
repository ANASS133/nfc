import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_fr.dart';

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

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('fr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In ar, this message translates to:
  /// **'الملحقة — البطاقة الوطنية'**
  String get appTitle;

  /// No description provided for @tabScan.
  ///
  /// In ar, this message translates to:
  /// **'المسح'**
  String get tabScan;

  /// No description provided for @tabNfcCan.
  ///
  /// In ar, this message translates to:
  /// **'NFC CAN'**
  String get tabNfcCan;

  /// No description provided for @tabAnnexe.
  ///
  /// In ar, this message translates to:
  /// **'الملحقة'**
  String get tabAnnexe;

  /// No description provided for @tabLab.
  ///
  /// In ar, this message translates to:
  /// **'المختبر'**
  String get tabLab;

  /// No description provided for @titleScan.
  ///
  /// In ar, this message translates to:
  /// **'ماسح البطاقة الوطنية'**
  String get titleScan;

  /// No description provided for @titleNfcCan.
  ///
  /// In ar, this message translates to:
  /// **'المصادقة عبر CAN'**
  String get titleNfcCan;

  /// No description provided for @titleAnnexe.
  ///
  /// In ar, this message translates to:
  /// **'خادم الملحقة (v1.2.0)'**
  String get titleAnnexe;

  /// No description provided for @titleLab.
  ///
  /// In ar, this message translates to:
  /// **'التشخيص والمختبر'**
  String get titleLab;

  /// No description provided for @signOutTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get signOutTooltip;

  /// No description provided for @privacyTitle.
  ///
  /// In ar, this message translates to:
  /// **'الخصوصية والاستعمال المرخص فقط'**
  String get privacyTitle;

  /// No description provided for @privacyDescription.
  ///
  /// In ar, this message translates to:
  /// **'تبقى جميع معطيات الهوية محلية في الذاكرة المؤقتة، ولا تُرسل خارجياً ولا تُحفظ على الجهاز، مع حجب المعطيات الحساسة في سجلات التشخيص.'**
  String get privacyDescription;

  /// No description provided for @privacyConsentLabel.
  ///
  /// In ar, this message translates to:
  /// **'أؤكد أن صاحب البطاقة الوطنية وافق صراحةً على هذه العملية المحلية.'**
  String get privacyConsentLabel;

  /// No description provided for @nfcHwChecking.
  ///
  /// In ar, this message translates to:
  /// **'جاري التحقق من NFC...'**
  String get nfcHwChecking;

  /// No description provided for @nfcHwEnabled.
  ///
  /// In ar, this message translates to:
  /// **'NFC مفعّل وجاهز'**
  String get nfcHwEnabled;

  /// No description provided for @nfcHwDisabled.
  ///
  /// In ar, this message translates to:
  /// **'NFC غير مفعّل'**
  String get nfcHwDisabled;

  /// No description provided for @nfcHwUnsupported.
  ///
  /// In ar, this message translates to:
  /// **'الجهاز لا يدعم NFC'**
  String get nfcHwUnsupported;

  /// No description provided for @nfcHwError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر التحقق من NFC'**
  String get nfcHwError;

  /// No description provided for @nfcLinkIdle.
  ///
  /// In ar, this message translates to:
  /// **'جاهز'**
  String get nfcLinkIdle;

  /// No description provided for @nfcLinkScanning.
  ///
  /// In ar, this message translates to:
  /// **'جاري الاستماع'**
  String get nfcLinkScanning;

  /// No description provided for @nfcLinkDetected.
  ///
  /// In ar, this message translates to:
  /// **'تم رصد البطاقة'**
  String get nfcLinkDetected;

  /// No description provided for @nfcLinkConnected.
  ///
  /// In ar, this message translates to:
  /// **'متصل (ISO-DEP)'**
  String get nfcLinkConnected;

  /// No description provided for @nfcLinkError.
  ///
  /// In ar, this message translates to:
  /// **'خطأ في الاتصال'**
  String get nfcLinkError;

  /// No description provided for @canStatusReady.
  ///
  /// In ar, this message translates to:
  /// **'جاهز'**
  String get canStatusReady;

  /// No description provided for @canStatusHwUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'القراءة غير متوفرة بالجهاز'**
  String get canStatusHwUnavailable;

  /// No description provided for @canStatusDisabled.
  ///
  /// In ar, this message translates to:
  /// **'اللاقط غير مفعّل'**
  String get canStatusDisabled;

  /// No description provided for @canStatusWaitingCard.
  ///
  /// In ar, this message translates to:
  /// **'ضع البطاقة خلف الهاتف'**
  String get canStatusWaitingCard;

  /// No description provided for @canStatusCardNotDetected.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم التقاط البطاقة'**
  String get canStatusCardNotDetected;

  /// No description provided for @canStatusInvalidCan.
  ///
  /// In ar, this message translates to:
  /// **'أدخل 6 أرقام صحيحة'**
  String get canStatusInvalidCan;

  /// No description provided for @canStatusProbing.
  ///
  /// In ar, this message translates to:
  /// **'جاري الاتصال بالبطاقة'**
  String get canStatusProbing;

  /// No description provided for @canStatusUnsupported.
  ///
  /// In ar, this message translates to:
  /// **'البطاقة غير متوافقة'**
  String get canStatusUnsupported;

  /// No description provided for @canStatusAuthRequired.
  ///
  /// In ar, this message translates to:
  /// **'يلزم تأكيد المواطن'**
  String get canStatusAuthRequired;

  /// No description provided for @canStatusAuthenticating.
  ///
  /// In ar, this message translates to:
  /// **'جاري قراءة البطاقة'**
  String get canStatusAuthenticating;

  /// No description provided for @canStatusAuthFailed.
  ///
  /// In ar, this message translates to:
  /// **'الرمز غير صحيح'**
  String get canStatusAuthFailed;

  /// No description provided for @canStatusSecureChannel.
  ///
  /// In ar, this message translates to:
  /// **'تم الاتصال بالبطاقة'**
  String get canStatusSecureChannel;

  /// No description provided for @canStatusRetrieved.
  ///
  /// In ar, this message translates to:
  /// **'تمت القراءة بنجاح'**
  String get canStatusRetrieved;

  /// No description provided for @fieldStatusRetrieved.
  ///
  /// In ar, this message translates to:
  /// **'تم الاستخراج'**
  String get fieldStatusRetrieved;

  /// No description provided for @fieldStatusProtected.
  ///
  /// In ar, this message translates to:
  /// **'محمي'**
  String get fieldStatusProtected;

  /// No description provided for @fieldStatusUnsupported.
  ///
  /// In ar, this message translates to:
  /// **'غير متوفر'**
  String get fieldStatusUnsupported;

  /// No description provided for @fieldStatusError.
  ///
  /// In ar, this message translates to:
  /// **'خطأ'**
  String get fieldStatusError;

  /// No description provided for @originNfcVerified.
  ///
  /// In ar, this message translates to:
  /// **'شريحة موثّقة'**
  String get originNfcVerified;

  /// No description provided for @originNfcChip.
  ///
  /// In ar, this message translates to:
  /// **'من الشريحة'**
  String get originNfcChip;

  /// No description provided for @originNfcOcrMatch.
  ///
  /// In ar, this message translates to:
  /// **'شريحة + كاميرا'**
  String get originNfcOcrMatch;

  /// No description provided for @originOcr.
  ///
  /// In ar, this message translates to:
  /// **'من الكاميرا'**
  String get originOcr;

  /// No description provided for @originManual.
  ///
  /// In ar, this message translates to:
  /// **'تعديل يدوي'**
  String get originManual;

  /// No description provided for @genV1.
  ///
  /// In ar, this message translates to:
  /// **'الجيل الأول (CNIE v1: 2008–2020)'**
  String get genV1;

  /// No description provided for @genV2.
  ///
  /// In ar, this message translates to:
  /// **'الجيل الثاني الإلكتروني (CNIE v2: 2020+)'**
  String get genV2;

  /// No description provided for @genUnknown.
  ///
  /// In ar, this message translates to:
  /// **'الجيل غير محدد'**
  String get genUnknown;

  /// No description provided for @scanCameraTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسح البطاقة بالكاميرا'**
  String get scanCameraTitle;

  /// No description provided for @scanCameraSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'زر واحد يلتقط الوجهين تلقائياً دون إنترنت'**
  String get scanCameraSubtitle;

  /// No description provided for @cardsDoneBadge.
  ///
  /// In ar, this message translates to:
  /// **'{count} منجزة'**
  String cardsDoneBadge(int count);

  /// No description provided for @scanBtnFirst.
  ///
  /// In ar, this message translates to:
  /// **'مسح البطاقة الوطنية (1/2)'**
  String get scanBtnFirst;

  /// No description provided for @scanBtnVerso.
  ///
  /// In ar, this message translates to:
  /// **'مسح الوجه الخلفي — Verso (2/2)'**
  String get scanBtnVerso;

  /// No description provided for @scanBtnRecto.
  ///
  /// In ar, this message translates to:
  /// **'مسح الوجه الأمامي — Recto (2/2)'**
  String get scanBtnRecto;

  /// No description provided for @scanBtnNext.
  ///
  /// In ar, this message translates to:
  /// **'مسح البطاقة التالية'**
  String get scanBtnNext;

  /// No description provided for @importPhotos.
  ///
  /// In ar, this message translates to:
  /// **'استيراد صور'**
  String get importPhotos;

  /// No description provided for @nextCard.
  ///
  /// In ar, this message translates to:
  /// **'البطاقة التالية'**
  String get nextCard;

  /// No description provided for @rectoLabel.
  ///
  /// In ar, this message translates to:
  /// **'الوجه الأمامي (Recto)'**
  String get rectoLabel;

  /// No description provided for @versoLabel.
  ///
  /// In ar, this message translates to:
  /// **'الوجه الخلفي (Verso)'**
  String get versoLabel;

  /// No description provided for @retakeTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إعادة التقاط {side}'**
  String retakeTooltip(String side);

  /// No description provided for @scannedFallback.
  ///
  /// In ar, this message translates to:
  /// **'تم المسح'**
  String get scannedFallback;

  /// No description provided for @waitingLabel.
  ///
  /// In ar, this message translates to:
  /// **'في الانتظار...'**
  String get waitingLabel;

  /// No description provided for @inconsistenciesTitle.
  ///
  /// In ar, this message translates to:
  /// **'تضارب في المعطيات ({count})'**
  String inconsistenciesTitle(int count);

  /// No description provided for @validationWarningsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات التحقق ({count})'**
  String validationWarningsTitle(int count);

  /// No description provided for @identityFieldsTitle.
  ///
  /// In ar, this message translates to:
  /// **'معطيات الهوية ({source})'**
  String identityFieldsTitle(String source);

  /// No description provided for @identityFieldsEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'امسح البطاقة أو استخدم NFC — الحقول غير المتوفرة تبقى فارغة (null)'**
  String get identityFieldsEmptySubtitle;

  /// No description provided for @fieldCin.
  ///
  /// In ar, this message translates to:
  /// **'رقم البطاقة الوطنية'**
  String get fieldCin;

  /// No description provided for @fieldFirstNameFr.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الشخصي (بالفرنسية)'**
  String get fieldFirstNameFr;

  /// No description provided for @fieldLastNameFr.
  ///
  /// In ar, this message translates to:
  /// **'الاسم العائلي (بالفرنسية)'**
  String get fieldLastNameFr;

  /// No description provided for @fieldFirstNameAr.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الشخصي (بالعربية)'**
  String get fieldFirstNameAr;

  /// No description provided for @fieldLastNameAr.
  ///
  /// In ar, this message translates to:
  /// **'الاسم العائلي (بالعربية)'**
  String get fieldLastNameAr;

  /// No description provided for @fieldBirthDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الازدياد'**
  String get fieldBirthDate;

  /// No description provided for @fieldBirthPlaceFr.
  ///
  /// In ar, this message translates to:
  /// **'مكان الازدياد (بالفرنسية)'**
  String get fieldBirthPlaceFr;

  /// No description provided for @fieldBirthPlaceAr.
  ///
  /// In ar, this message translates to:
  /// **'مكان الازدياد (بالعربية)'**
  String get fieldBirthPlaceAr;

  /// No description provided for @fieldExpiryDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ انتهاء الصلاحية'**
  String get fieldExpiryDate;

  /// No description provided for @fieldNationality.
  ///
  /// In ar, this message translates to:
  /// **'الجنسية'**
  String get fieldNationality;

  /// No description provided for @fieldGender.
  ///
  /// In ar, this message translates to:
  /// **'الجنس'**
  String get fieldGender;

  /// No description provided for @fieldAddress.
  ///
  /// In ar, this message translates to:
  /// **'العنوان'**
  String get fieldAddress;

  /// No description provided for @fieldFatherName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الأب'**
  String get fieldFatherName;

  /// No description provided for @fieldMotherName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الأم'**
  String get fieldMotherName;

  /// No description provided for @fieldMrz.
  ///
  /// In ar, this message translates to:
  /// **'شريط القراءة الآلية (MRZ TD1)'**
  String get fieldMrz;

  /// No description provided for @correctFieldTitle.
  ///
  /// In ar, this message translates to:
  /// **'تصحيح: {label}'**
  String correctFieldTitle(String label);

  /// No description provided for @leaveBlankNullHelper.
  ///
  /// In ar, this message translates to:
  /// **'اتركه فارغاً لتعيين القيمة إلى null.'**
  String get leaveBlankNullHelper;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @setNull.
  ///
  /// In ar, this message translates to:
  /// **'مسح (null)'**
  String get setNull;

  /// No description provided for @save.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get save;

  /// No description provided for @editTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تعديل {label}'**
  String editTooltip(String label);

  /// No description provided for @confirmationJsonTitle.
  ///
  /// In ar, this message translates to:
  /// **'التأكيد وتوليد JSON الموحد'**
  String get confirmationJsonTitle;

  /// No description provided for @confirmationJsonSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'يجب مراجعة وتأكيد المعطيات قبل النسخ أو التصدير (محلياً)'**
  String get confirmationJsonSubtitle;

  /// No description provided for @confirmedBadge.
  ///
  /// In ar, this message translates to:
  /// **'مؤكدة'**
  String get confirmedBadge;

  /// No description provided for @unconfirmedBadge.
  ///
  /// In ar, this message translates to:
  /// **'غير مؤكدة'**
  String get unconfirmedBadge;

  /// No description provided for @confirmExtractedCheckbox.
  ///
  /// In ar, this message translates to:
  /// **'لقد راجعت وأكدت صحة جميع معطيات البطاقة الوطنية المستخرجة.'**
  String get confirmExtractedCheckbox;

  /// No description provided for @copyJson.
  ///
  /// In ar, this message translates to:
  /// **'نسخ'**
  String get copyJson;

  /// No description provided for @exportJson.
  ///
  /// In ar, this message translates to:
  /// **'تصدير'**
  String get exportJson;

  /// No description provided for @wipeSessionData.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get wipeSessionData;

  /// No description provided for @jsonCopiedSnackbar.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ JSON المؤكد إلى الحافظة'**
  String get jsonCopiedSnackbar;

  /// No description provided for @exportBlockedSnackbar.
  ///
  /// In ar, this message translates to:
  /// **'التصدير محظور: {error}'**
  String exportBlockedSnackbar(String error);

  /// No description provided for @nfcVerificationTitle.
  ///
  /// In ar, this message translates to:
  /// **'التحقق عبر شريحة NFC (PACE / BAC)'**
  String get nfcVerificationTitle;

  /// No description provided for @startNfcScanning.
  ///
  /// In ar, this message translates to:
  /// **'بدء المسح عبر NFC'**
  String get startNfcScanning;

  /// No description provided for @stopNfcScanning.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف المسح عبر NFC'**
  String get stopNfcScanning;

  /// No description provided for @enableNfcBtn.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل'**
  String get enableNfcBtn;

  /// No description provided for @fillCanFromOcr.
  ///
  /// In ar, this message translates to:
  /// **'جلب CAN من الكاميرا'**
  String get fillCanFromOcr;

  /// No description provided for @fillMrzFromOcr.
  ///
  /// In ar, this message translates to:
  /// **'جلب MRZ من الكاميرا'**
  String get fillMrzFromOcr;

  /// No description provided for @canInputShortLabel.
  ///
  /// In ar, this message translates to:
  /// **'رمز CAN من 6 أرقام (أسفل الوجه الأمامي)'**
  String get canInputShortLabel;

  /// No description provided for @mrzInputLabel.
  ///
  /// In ar, this message translates to:
  /// **'شريط MRZ من 3 أسطر (الوجه الخلفي)'**
  String get mrzInputLabel;

  /// No description provided for @readAuthorizedNfcChip.
  ///
  /// In ar, this message translates to:
  /// **'قراءة شريحة البطاقة المصرح بها'**
  String get readAuthorizedNfcChip;

  /// No description provided for @chipPortraitTitle.
  ///
  /// In ar, this message translates to:
  /// **'الصورة البيومترية (EF.DG2)'**
  String get chipPortraitTitle;

  /// No description provided for @chipPortraitProtectedFallback.
  ///
  /// In ar, this message translates to:
  /// **'محمية — تتطلب جلسة PACE/BAC مصرح بها.'**
  String get chipPortraitProtectedFallback;

  /// No description provided for @protocolLabel.
  ///
  /// In ar, this message translates to:
  /// **'البروتوكول'**
  String get protocolLabel;

  /// No description provided for @passiveAuthLabel.
  ///
  /// In ar, this message translates to:
  /// **'المصادقة السلبية (EF.SOD)'**
  String get passiveAuthLabel;

  /// No description provided for @chipAuthLabel.
  ///
  /// In ar, this message translates to:
  /// **'أصالة الشريحة'**
  String get chipAuthLabel;

  /// No description provided for @unknownLabel.
  ///
  /// In ar, this message translates to:
  /// **'غير معروف'**
  String get unknownLabel;

  /// No description provided for @notRunLabel.
  ///
  /// In ar, this message translates to:
  /// **'لم يُنفّذ'**
  String get notRunLabel;

  /// No description provided for @notEvaluatedLabel.
  ///
  /// In ar, this message translates to:
  /// **'غير مقيّم'**
  String get notEvaluatedLabel;

  /// No description provided for @nfcCanHwCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'عتاد NFC وحالة التفعيل'**
  String get nfcCanHwCardTitle;

  /// No description provided for @nfcCanHwCardSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'حالة مستشعر NFC والاتصال اللاتلامسي ISO-DEP في الزمن الحقيقي'**
  String get nfcCanHwCardSubtitle;

  /// No description provided for @refreshNfcTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تحديث حالة NFC'**
  String get refreshNfcTooltip;

  /// No description provided for @hwSupported.
  ///
  /// In ar, this message translates to:
  /// **'العتاد: مدعوم'**
  String get hwSupported;

  /// No description provided for @hwUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'العتاد: غير متوفر'**
  String get hwUnavailable;

  /// No description provided for @hwChecking.
  ///
  /// In ar, this message translates to:
  /// **'العتاد: جاري الفحص'**
  String get hwChecking;

  /// No description provided for @nfcActiveBadge.
  ///
  /// In ar, this message translates to:
  /// **'جاهز'**
  String get nfcActiveBadge;

  /// No description provided for @nfcDisabledBadge.
  ///
  /// In ar, this message translates to:
  /// **'غير مفعّل'**
  String get nfcDisabledBadge;

  /// No description provided for @linkBadge.
  ///
  /// In ar, this message translates to:
  /// **'الاتصال: {status}'**
  String linkBadge(String status);

  /// No description provided for @openNfcSettings.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل القراءة عن بُعد'**
  String get openNfcSettings;

  /// No description provided for @nfcCanCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'قراءة البطاقة عن بُعد'**
  String get nfcCanCardTitle;

  /// No description provided for @nfcCanCardSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل الأرقام الستة المطبوعة أسفل يمين البطاقة.'**
  String get nfcCanCardSubtitle;

  /// No description provided for @digitsCounter.
  ///
  /// In ar, this message translates to:
  /// **'{count}/6 أرقام'**
  String digitsCounter(int count);

  /// No description provided for @canFieldLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرمز السري (6 أرقام أسفل البطاقة)'**
  String get canFieldLabel;

  /// No description provided for @canFieldHelper.
  ///
  /// In ar, this message translates to:
  /// **'6 أرقام فقط.'**
  String get canFieldHelper;

  /// No description provided for @clearCanTooltip.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get clearCanTooltip;

  /// No description provided for @showCanTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إظهار'**
  String get showCanTooltip;

  /// No description provided for @hideCanTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء'**
  String get hideCanTooltip;

  /// No description provided for @useOcrCan.
  ///
  /// In ar, this message translates to:
  /// **'جلب الرمز من الكاميرا'**
  String get useOcrCan;

  /// No description provided for @extractCanCameraOcr.
  ///
  /// In ar, this message translates to:
  /// **'مسح الرمز بالكاميرا'**
  String get extractCanCameraOcr;

  /// No description provided for @readCnieBtn.
  ///
  /// In ar, this message translates to:
  /// **'قراءة البطاقة'**
  String get readCnieBtn;

  /// No description provided for @authenticatingCnieBtn.
  ///
  /// In ar, this message translates to:
  /// **'جاري القراءة...'**
  String get authenticatingCnieBtn;

  /// No description provided for @cancelNfcScanBtn.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف'**
  String get cancelNfcScanBtn;

  /// No description provided for @canConsentRequiredSnack.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تأكيد موافقة صاحب البطاقة الوطنية أولاً.'**
  String get canConsentRequiredSnack;

  /// No description provided for @canAppliedFromOcrSnack.
  ///
  /// In ar, this message translates to:
  /// **'تم تطبيق رمز CAN من مسح الكاميرا (دون تسجيله).'**
  String get canAppliedFromOcrSnack;

  /// No description provided for @canExtractedFromOcrSnack.
  ///
  /// In ar, this message translates to:
  /// **'تم استخراج رمز CAN بنجاح عبر الكاميرا.'**
  String get canExtractedFromOcrSnack;

  /// No description provided for @canNotDetectedOcrSnack.
  ///
  /// In ar, this message translates to:
  /// **'لم يُرصد رمز CAN بالكاميرا. أدخله يدوياً من أسفل يمين الوجه الأمامي.'**
  String get canNotDetectedOcrSnack;

  /// No description provided for @realtimeStatusTitle.
  ///
  /// In ar, this message translates to:
  /// **'حالة الاتصال والمصادقة في الزمن الحقيقي'**
  String get realtimeStatusTitle;

  /// No description provided for @realtimeStatusSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'التحقق من البروتوكول، القناة المشفرة PACE، وتفاصيل الأخطاء'**
  String get realtimeStatusSubtitle;

  /// No description provided for @holdCardSteadyHint.
  ///
  /// In ar, this message translates to:
  /// **'ضع البطاقة الوطنية بشكل مستوٍ خلف الجهاز وحافظ على ثباتها حتى اكتمال القراءة.'**
  String get holdCardSteadyHint;

  /// No description provided for @efCardAccessLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملف EF.CardAccess (011C)'**
  String get efCardAccessLabel;

  /// No description provided for @foundBytes.
  ///
  /// In ar, this message translates to:
  /// **'متوفر ({bytes} بايت)'**
  String foundBytes(int bytes);

  /// No description provided for @notFoundSw.
  ///
  /// In ar, this message translates to:
  /// **'غير متوفر (SW {sw})'**
  String notFoundSw(String sw);

  /// No description provided for @paceSupportLabel.
  ///
  /// In ar, this message translates to:
  /// **'دعم بروتوكول PACE'**
  String get paceSupportLabel;

  /// No description provided for @noPaceProfile.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد ملف PACE معلن'**
  String get noPaceProfile;

  /// No description provided for @icaoAppletLabel.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق ICAO eMRTD'**
  String get icaoAppletLabel;

  /// No description provided for @selected9000.
  ///
  /// In ar, this message translates to:
  /// **'تم التحديد (9000)'**
  String get selected9000;

  /// No description provided for @notSelectedSw.
  ///
  /// In ar, this message translates to:
  /// **'غير محدد ({sw})'**
  String notSelectedSw(String sw);

  /// No description provided for @secureMessagingLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاتصال المشفّر'**
  String get secureMessagingLabel;

  /// No description provided for @dataGroupsReadLabel.
  ///
  /// In ar, this message translates to:
  /// **'مجموعات البيانات المقروءة'**
  String get dataGroupsReadLabel;

  /// No description provided for @liveApduTraceTitle.
  ///
  /// In ar, this message translates to:
  /// **'تتبع APDU المباشر (محجوب — {count})'**
  String liveApduTraceTitle(int count);

  /// No description provided for @copyTrace.
  ///
  /// In ar, this message translates to:
  /// **'نسخ التتبع'**
  String get copyTrace;

  /// No description provided for @traceCopiedSnack.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ سجل تشخيص APDU المحجوب (دون CAN أو معطيات شخصية)'**
  String get traceCopiedSnack;

  /// No description provided for @retrievedNfcDataTitle.
  ///
  /// In ar, this message translates to:
  /// **'معطيات الهوية المستخرجة (NFC)'**
  String get retrievedNfcDataTitle;

  /// No description provided for @retrievedNfcDataSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مستخرجة مباشرة من الشريحة المصادق عليها؛ الحقول غير المتوفرة تبقى فارغة'**
  String get retrievedNfcDataSubtitle;

  /// No description provided for @sourceNfcBadge.
  ///
  /// In ar, this message translates to:
  /// **'المصدر: NFC'**
  String get sourceNfcBadge;

  /// No description provided for @openIdentityResults.
  ///
  /// In ar, this message translates to:
  /// **'عرض في شاشة نتائج الهوية'**
  String get openIdentityResults;

  /// No description provided for @copyNfcJson.
  ///
  /// In ar, this message translates to:
  /// **'نسخ JSON (NFC)'**
  String get copyNfcJson;

  /// No description provided for @exportNfcJson.
  ///
  /// In ar, this message translates to:
  /// **'تصدير JSON (NFC)'**
  String get exportNfcJson;

  /// No description provided for @wipeSessionBtn.
  ///
  /// In ar, this message translates to:
  /// **'مسح الجلسة'**
  String get wipeSessionBtn;

  /// No description provided for @nfcJsonCopiedSnack.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ JSON الخاص بـ NFC (\"source\": \"NFC\")'**
  String get nfcJsonCopiedSnack;

  /// No description provided for @protocolScopeTitle.
  ///
  /// In ar, this message translates to:
  /// **'نطاق البروتوكول والترخيص الرسمي'**
  String get protocolScopeTitle;

  /// No description provided for @protocolScopeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'المعايير الموثقة مقابل قيود المديرية العامة للأمن الوطني (DGSN)'**
  String get protocolScopeSubtitle;

  /// No description provided for @protocolScopeBody.
  ///
  /// In ar, this message translates to:
  /// **'• يتحقق التطبيق من EF.CardAccess (011C) وتطبيق ICAO 9303 (A0000002471001) قبل المصادقة ولا يفترض سلوك جواز السفر (BAC).\n• يعتمد بروتوكول PACE (CAN) الموثق مع القناة الآمنة لقراءة EF.DG1 وEF.DG2 وEF.DG11 وEF.DG12.\n• بطاقات CNIE v1 أو التطبيقات الخاصة أو الحقول المحمية بـ EAC تتطلب ترخيصاً أو حزمة DGSN الرسمية ولا يتم تجاوز أي حماية.'**
  String get protocolScopeBody;

  /// No description provided for @deskScannerTitle.
  ///
  /// In ar, this message translates to:
  /// **'ماسح المكتب ({count})'**
  String deskScannerTitle(int count);

  /// No description provided for @antiGlareTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تقليل الوهج (-0.6 EV)'**
  String get antiGlareTooltip;

  /// No description provided for @torchTooltip.
  ///
  /// In ar, this message translates to:
  /// **'المصباح'**
  String get torchTooltip;

  /// No description provided for @modeAuto.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي'**
  String get modeAuto;

  /// No description provided for @modeManual.
  ///
  /// In ar, this message translates to:
  /// **'يدوي'**
  String get modeManual;

  /// No description provided for @noCameraDetected.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على كاميرا في هذا الجهاز.'**
  String get noCameraDetected;

  /// No description provided for @cameraUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرا غير متوفرة'**
  String get cameraUnavailable;

  /// No description provided for @retryCamera.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get retryCamera;

  /// No description provided for @captureNow.
  ///
  /// In ar, this message translates to:
  /// **'التقاط الآن'**
  String get captureNow;

  /// No description provided for @readingCnie.
  ///
  /// In ar, this message translates to:
  /// **'جاري قراءة البطاقة…'**
  String get readingCnie;

  /// No description provided for @hudPlaceCard.
  ///
  /// In ar, this message translates to:
  /// **'ضع أحد وجهي البطاقة الوطنية داخل الإطار.'**
  String get hudPlaceCard;

  /// No description provided for @hudStepPlace.
  ///
  /// In ar, this message translates to:
  /// **'{step} • ضع البطاقة داخل الإطار'**
  String hudStepPlace(String step);

  /// No description provided for @hudStepFill.
  ///
  /// In ar, this message translates to:
  /// **'{step} • املأ الإطار بالبطاقة'**
  String hudStepFill(String step);

  /// No description provided for @hudGlare.
  ///
  /// In ar, this message translates to:
  /// **'تم رصد وهج — أمِل البطاقة قليلاً أو فعّل تقليل الوهج'**
  String get hudGlare;

  /// No description provided for @hudLowLight.
  ///
  /// In ar, this message translates to:
  /// **'إضاءة ضعيفة — حسّن الإضاءة أو شغّل المصباح'**
  String get hudLowLight;

  /// No description provided for @hudFocusing.
  ///
  /// In ar, this message translates to:
  /// **'جاري التركيز… انقر على البطاقة لتثبيت البؤرة'**
  String get hudFocusing;

  /// No description provided for @hudHoldSteady.
  ///
  /// In ar, this message translates to:
  /// **'حافظ على الثبات… ({step}/3)'**
  String hudHoldSteady(int step);

  /// No description provided for @hudReadyTap.
  ///
  /// In ar, this message translates to:
  /// **'جاهز — اضغط التقاط'**
  String get hudReadyTap;

  /// No description provided for @hudCapturing.
  ///
  /// In ar, this message translates to:
  /// **'جاري الالتقاط…'**
  String get hudCapturing;

  /// No description provided for @hudBothReady.
  ///
  /// In ar, this message translates to:
  /// **'تم التقاط الوجهين — أكّد المعطيات واضغط البطاقة التالية'**
  String get hudBothReady;

  /// No description provided for @hudFlipToVerso.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الوجه الأمامي — اقلب البطاقة للوجه الخلفي'**
  String get hudFlipToVerso;

  /// No description provided for @hudFlipToRecto.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الوجه الخلفي — اقلب البطاقة للوجه الأمامي'**
  String get hudFlipToRecto;

  /// No description provided for @hudStep1.
  ///
  /// In ar, this message translates to:
  /// **'1/2'**
  String get hudStep1;

  /// No description provided for @hudStep2Verso.
  ///
  /// In ar, this message translates to:
  /// **'2/2 الخلفي'**
  String get hudStep2Verso;

  /// No description provided for @hudStep2Recto.
  ///
  /// In ar, this message translates to:
  /// **'2/2 الأمامي'**
  String get hudStep2Recto;

  /// No description provided for @bannerBothCaptured.
  ///
  /// In ar, this message translates to:
  /// **'تم مسح الوجهين ({layout} في {ms} مللي ثانية). أكّد المعطيات واضغط التالية.'**
  String bannerBothCaptured(String layout, int ms);

  /// No description provided for @bannerRectoCaptured.
  ///
  /// In ar, this message translates to:
  /// **'تم التقاط الوجه الأمامي ({layout}) — اقلب البطاقة للوجه الخلفي.'**
  String bannerRectoCaptured(String layout);

  /// No description provided for @bannerVersoCaptured.
  ///
  /// In ar, this message translates to:
  /// **'تم التقاط الوجه الخلفي ({layout}) — اقلب البطاقة للوجه الأمامي.'**
  String bannerVersoCaptured(String layout);

  /// No description provided for @bannerCardComplete.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت البطاقة #{count} — ضع البطاقة الوطنية التالية في الإطار.'**
  String bannerCardComplete(int count);

  /// No description provided for @nfcChipVerifiedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم التحقق من شريحة NFC (CNIE v2)'**
  String get nfcChipVerifiedTitle;

  /// No description provided for @nfcArmedDeskBanner.
  ///
  /// In ar, this message translates to:
  /// **'NFC جاهز ({label}) — اختياري: قرّب البطاقة خلف الجهاز لقراءة الشريحة والصورة.'**
  String nfcArmedDeskBanner(String label);

  /// No description provided for @retryNfcTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إعادة محاولة NFC'**
  String get retryNfcTooltip;

  /// No description provided for @extractedCnieDataTitle.
  ///
  /// In ar, this message translates to:
  /// **'المعطيات المستخرجة ({source})'**
  String extractedCnieDataTitle(String source);

  /// No description provided for @confirmExtractedShort.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد المعطيات المستخرجة'**
  String get confirmExtractedShort;

  /// No description provided for @confirmAndNextCard.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد ومسح البطاقة التالية'**
  String get confirmAndNextCard;

  /// No description provided for @editJsonDebugBtn.
  ///
  /// In ar, this message translates to:
  /// **'تعديل / JSON / تصحيح'**
  String get editJsonDebugBtn;

  /// No description provided for @resetBtn.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تعيين'**
  String get resetBtn;

  /// No description provided for @labCardInfo.
  ///
  /// In ar, this message translates to:
  /// **'البطاقة'**
  String get labCardInfo;

  /// No description provided for @labApdu.
  ///
  /// In ar, this message translates to:
  /// **'APDU ({count})'**
  String labApdu(int count);

  /// No description provided for @labRoiDebug.
  ///
  /// In ar, this message translates to:
  /// **'تصحيح ROI'**
  String get labRoiDebug;

  /// No description provided for @noCardDetectedTitle.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم رصد أي بطاقة بعد'**
  String get noCardDetectedTitle;

  /// No description provided for @noCardDetectedSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ المسح عبر NFC في تبويب المسح أو NFC CAN وضع البطاقة الوطنية بثبات خلف الجهاز.'**
  String get noCardDetectedSubtitle;

  /// No description provided for @nfcTechProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'الملف التقني لـ NFC و ISO-DEP'**
  String get nfcTechProfileTitle;

  /// No description provided for @nfcTechProfileSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'المعطيات العتادية المباشرة من Android NfcAdapter'**
  String get nfcTechProfileSubtitle;

  /// No description provided for @isoDepCompatible.
  ///
  /// In ar, this message translates to:
  /// **'متوافق مع ISO-DEP'**
  String get isoDepCompatible;

  /// No description provided for @noIsoDep.
  ///
  /// In ar, this message translates to:
  /// **'بدون ISO-DEP'**
  String get noIsoDep;

  /// No description provided for @tagUidLabel.
  ///
  /// In ar, this message translates to:
  /// **'معرف البطاقة (UID)'**
  String get tagUidLabel;

  /// No description provided for @notExposedByCard.
  ///
  /// In ar, this message translates to:
  /// **'غير مكشوف من البطاقة'**
  String get notExposedByCard;

  /// No description provided for @copyUidTooltip.
  ///
  /// In ar, this message translates to:
  /// **'نسخ UID'**
  String get copyUidTooltip;

  /// No description provided for @uidCopiedSnack.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ معرف البطاقة (UID)'**
  String get uidCopiedSnack;

  /// No description provided for @yesIso14443.
  ///
  /// In ar, this message translates to:
  /// **'نعم (ISO/IEC 14443-4)'**
  String get yesIso14443;

  /// No description provided for @noLabel.
  ///
  /// In ar, this message translates to:
  /// **'لا'**
  String get noLabel;

  /// No description provided for @rfModulationLabel.
  ///
  /// In ar, this message translates to:
  /// **'تعديل التردد (RF)'**
  String get rfModulationLabel;

  /// No description provided for @historicalBytesLabel.
  ///
  /// In ar, this message translates to:
  /// **'البايتات التاريخية (Type A)'**
  String get historicalBytesLabel;

  /// No description provided for @hiLayerResponseLabel.
  ///
  /// In ar, this message translates to:
  /// **'استجابة الطبقة العليا (Type B)'**
  String get hiLayerResponseLabel;

  /// No description provided for @maxTransceiveLabel.
  ///
  /// In ar, this message translates to:
  /// **'أقصى طول إرسال'**
  String get maxTransceiveLabel;

  /// No description provided for @isoDepTimeoutLabel.
  ///
  /// In ar, this message translates to:
  /// **'مهلة ISO-DEP'**
  String get isoDepTimeoutLabel;

  /// No description provided for @extendedApduLabel.
  ///
  /// In ar, this message translates to:
  /// **'دعم APDU الممتد'**
  String get extendedApduLabel;

  /// No description provided for @supportedLabel.
  ///
  /// In ar, this message translates to:
  /// **'مدعوم'**
  String get supportedLabel;

  /// No description provided for @notSupportedLabel.
  ///
  /// In ar, this message translates to:
  /// **'غير مدعوم'**
  String get notSupportedLabel;

  /// No description provided for @defaultLabel.
  ///
  /// In ar, this message translates to:
  /// **'افتراضي'**
  String get defaultLabel;

  /// No description provided for @notAvailableLabel.
  ///
  /// In ar, this message translates to:
  /// **'غير متوفر'**
  String get notAvailableLabel;

  /// No description provided for @nfcTechnologiesLabel.
  ///
  /// In ar, this message translates to:
  /// **'تقنيات NFC'**
  String get nfcTechnologiesLabel;

  /// No description provided for @noneReportedLabel.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد'**
  String get noneReportedLabel;

  /// No description provided for @protocolDiscoveryTitle.
  ///
  /// In ar, this message translates to:
  /// **'استكشاف البروتوكول الموثق للبطاقة'**
  String get protocolDiscoveryTitle;

  /// No description provided for @protocolDiscoverySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'فحص غير تطفلي وفق ISO 7816-4 دون أي تجاوز للحماية'**
  String get protocolDiscoverySubtitle;

  /// No description provided for @probeBtn.
  ///
  /// In ar, this message translates to:
  /// **'فحص'**
  String get probeBtn;

  /// No description provided for @reProbeBtn.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الفحص'**
  String get reProbeBtn;

  /// No description provided for @probeHintIsoDep.
  ///
  /// In ar, this message translates to:
  /// **'حافظ على البطاقة خلف الجهاز واضغط فحص للتحقق من EF.CardAccess وتطبيق ICAO eMRTD.'**
  String get probeHintIsoDep;

  /// No description provided for @probeHintNoIsoDep.
  ///
  /// In ar, this message translates to:
  /// **'يتطلب استكشاف البروتوكول بطاقة متوافقة مع ISO-DEP (ISO 14443-4).'**
  String get probeHintNoIsoDep;

  /// No description provided for @isoDepLinkActive.
  ///
  /// In ar, this message translates to:
  /// **'رابط ISO-DEP نشط'**
  String get isoDepLinkActive;

  /// No description provided for @noCardConnected.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد بطاقة متصلة'**
  String get noCardConnected;

  /// No description provided for @exportRedacted.
  ///
  /// In ar, this message translates to:
  /// **'تصدير محجوب'**
  String get exportRedacted;

  /// No description provided for @clearApduLogTooltip.
  ///
  /// In ar, this message translates to:
  /// **'مسح سجل APDU'**
  String get clearApduLogTooltip;

  /// No description provided for @apduLogCopiedSnack.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ سجل APDU المحجوب إلى الحافظة'**
  String get apduLogCopiedSnack;

  /// No description provided for @documentedCmdsTitle.
  ///
  /// In ar, this message translates to:
  /// **'أوامر القراءة الموثقة فقط'**
  String get documentedCmdsTitle;

  /// No description provided for @documentedCmdsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أوامر ISO/IEC 7816-4 و ICAO 9303 آمنة لا تعدّل حالة البطاقة'**
  String get documentedCmdsSubtitle;

  /// No description provided for @customApduTitle.
  ///
  /// In ar, this message translates to:
  /// **'أمر APDU مخصص للقراءة فقط (Hex)'**
  String get customApduTitle;

  /// No description provided for @customApduSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مقتصر على تعليمات القراءة الآمنة (A4, B0, B1, B2, C0, CA, 84)'**
  String get customApduSubtitle;

  /// No description provided for @sendReadOnlyApdu.
  ///
  /// In ar, this message translates to:
  /// **'إرسال أمر APDU للقراءة فقط'**
  String get sendReadOnlyApdu;

  /// No description provided for @apduExchangeLogTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل تبادل APDU ({count})'**
  String apduExchangeLogTitle(int count);

  /// No description provided for @apduExchangeLogSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل سداسي عشري C-APDU / R-APDU مع حجب المعطيات الحساسة'**
  String get apduExchangeLogSubtitle;

  /// No description provided for @newestLabel.
  ///
  /// In ar, this message translates to:
  /// **'الأحدث'**
  String get newestLabel;

  /// No description provided for @oldestLabel.
  ///
  /// In ar, this message translates to:
  /// **'الأقدم'**
  String get oldestLabel;

  /// No description provided for @noApduExchanged.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم تبادل أي أوامر APDU بعد. قم بتوصيل بطاقة ISO-DEP وأرسل أمراً موثقاً.'**
  String get noApduExchanged;

  /// No description provided for @roiDebugOverlayTitle.
  ///
  /// In ar, this message translates to:
  /// **'وضع تصحيح مناطق القراءة (ROI)'**
  String get roiDebugOverlayTitle;

  /// No description provided for @roiDebugOverlaySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'امسح أو استورد بطاقة وطنية في تبويب المسح لمعاينة وضبط مناطق القراءة مباشرة.'**
  String get roiDebugOverlaySubtitle;

  /// No description provided for @resetAllTemplatesBtn.
  ///
  /// In ar, this message translates to:
  /// **'إعادة ضبط القوالب الأربعة للافتراضي'**
  String get resetAllTemplatesBtn;

  /// No description provided for @roiDebugHint.
  ///
  /// In ar, this message translates to:
  /// **'انقر على أي مربع لتحديده، اسحبه على البطاقة لتحريكه، أو استعمل أشرطة الضبط أدناه.'**
  String get roiDebugHint;

  /// No description provided for @reRunRoiOcr.
  ///
  /// In ar, this message translates to:
  /// **'إعادة قراءة ROI'**
  String get reRunRoiOcr;

  /// No description provided for @saveTemplate.
  ///
  /// In ar, this message translates to:
  /// **'حفظ القالب'**
  String get saveTemplate;

  /// No description provided for @extractedLabel.
  ///
  /// In ar, this message translates to:
  /// **'المستخرج'**
  String get extractedLabel;

  /// No description provided for @emptyParen.
  ///
  /// In ar, this message translates to:
  /// **'(فارغ)'**
  String get emptyParen;

  /// No description provided for @annexeDemoWarning.
  ///
  /// In ar, this message translates to:
  /// **'عقد التكامل {version} • بيئة تجريبية فقط. لا ترسل أبداً معطيات مواطنين حقيقيين إلى الخادم التجريبي.'**
  String annexeDemoWarning(String version);

  /// No description provided for @serverTrustTitle.
  ///
  /// In ar, this message translates to:
  /// **'الخادم وشهادة CA الخاصة'**
  String get serverTrustTitle;

  /// No description provided for @serverTrustSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تحقق TLS صارم باستعمال الشهادة المدمجة annexe-ca.crt'**
  String get serverTrustSubtitle;

  /// No description provided for @untestedBadge.
  ///
  /// In ar, this message translates to:
  /// **'غير مختبر'**
  String get untestedBadge;

  /// No description provided for @reachableBadge.
  ///
  /// In ar, this message translates to:
  /// **'متاح'**
  String get reachableBadge;

  /// No description provided for @unreachableBadge.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح'**
  String get unreachableBadge;

  /// No description provided for @backendBaseUrlLabel.
  ///
  /// In ar, this message translates to:
  /// **'عنوان الخادم الأساسي'**
  String get backendBaseUrlLabel;

  /// No description provided for @testTlsConnection.
  ///
  /// In ar, this message translates to:
  /// **'اختبار اتصال TLS (/api/auth/me)'**
  String get testTlsConnection;

  /// No description provided for @mobileSignInTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول (تطبيق الهاتف)'**
  String get mobileSignInTitle;

  /// No description provided for @mobileSignInSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'POST /api/auth/login • يُحفظ رمز Bearer في Android Keystore'**
  String get mobileSignInSubtitle;

  /// No description provided for @usernameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم'**
  String get usernameLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور'**
  String get passwordLabel;

  /// No description provided for @signInBtn.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get signInBtn;

  /// No description provided for @pwdChangeTitle.
  ///
  /// In ar, this message translates to:
  /// **'تغيير كلمة المرور إلزامي'**
  String get pwdChangeTitle;

  /// No description provided for @pwdChangeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'PUT /api/auth/password • مطلوب قبل الوصول لباقي الخدمات'**
  String get pwdChangeSubtitle;

  /// No description provided for @requiredBadge.
  ///
  /// In ar, this message translates to:
  /// **'إلزامي'**
  String get requiredBadge;

  /// No description provided for @currentPwdLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الحالية / المؤقتة'**
  String get currentPwdLabel;

  /// No description provided for @newPwdLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور الجديدة (10 أحرف على الأقل)'**
  String get newPwdLabel;

  /// No description provided for @updatePwdBtn.
  ///
  /// In ar, this message translates to:
  /// **'تحديث كلمة المرور'**
  String get updatePwdBtn;

  /// No description provided for @signOutBtn.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get signOutBtn;

  /// No description provided for @signedInSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'متصل عبر رمز Bearer محفوظ في Keystore'**
  String get signedInSubtitle;

  /// No description provided for @userIdLabel.
  ///
  /// In ar, this message translates to:
  /// **'معرف المستخدم'**
  String get userIdLabel;

  /// No description provided for @officeLabel.
  ///
  /// In ar, this message translates to:
  /// **'الملحقة الإدارية'**
  String get officeLabel;

  /// No description provided for @tokenExpiresLabel.
  ///
  /// In ar, this message translates to:
  /// **'انتهاء صلاحية الرمز'**
  String get tokenExpiresLabel;

  /// No description provided for @noneLabel.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد'**
  String get noneLabel;

  /// No description provided for @governorHomeTitle.
  ///
  /// In ar, this message translates to:
  /// **'فضاء العامل'**
  String get governorHomeTitle;

  /// No description provided for @governorHomeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'دور عرض الملف الشخصي (العقد 1.1.0)'**
  String get governorHomeSubtitle;

  /// No description provided for @governorHomeDesc.
  ///
  /// In ar, this message translates to:
  /// **'تتيح حسابات العامل حالياً عرض الملف الشخصي وتغيير كلمة المرور وتسجيل الخروج فقط.'**
  String get governorHomeDesc;

  /// No description provided for @territoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'النفوذ الترابي (مباشر)'**
  String get territoryTitle;

  /// No description provided for @reloadTerritoryTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تحميل النفوذ الترابي'**
  String get reloadTerritoryTooltip;

  /// No description provided for @officesLoadedLabel.
  ///
  /// In ar, this message translates to:
  /// **'الملحقات المحمّلة'**
  String get officesLoadedLabel;

  /// No description provided for @quartiersLoadedLabel.
  ///
  /// In ar, this message translates to:
  /// **'الأحياء المحمّلة'**
  String get quartiersLoadedLabel;

  /// No description provided for @citizensLiveTitle.
  ///
  /// In ar, this message translates to:
  /// **'المواطنون — مسارات مباشرة'**
  String get citizensLiveTitle;

  /// No description provided for @citizenIdLabel.
  ///
  /// In ar, this message translates to:
  /// **'معرف المواطن'**
  String get citizenIdLabel;

  /// No description provided for @loadBtn.
  ///
  /// In ar, this message translates to:
  /// **'تحميل'**
  String get loadBtn;

  /// No description provided for @officeVersionLabel.
  ///
  /// In ar, this message translates to:
  /// **'الملحقة / الإصدار'**
  String get officeVersionLabel;

  /// No description provided for @newQuartierLabel.
  ///
  /// In ar, this message translates to:
  /// **'الحي الجديد (PATCH /api/citizens/:id)'**
  String get newQuartierLabel;

  /// No description provided for @newAddressFrLabel.
  ///
  /// In ar, this message translates to:
  /// **'العنوان الجديد (بالفرنسية)'**
  String get newAddressFrLabel;

  /// No description provided for @newAddressArLabel.
  ///
  /// In ar, this message translates to:
  /// **'العنوان الجديد (بالعربية)'**
  String get newAddressArLabel;

  /// No description provided for @patchAddressBtn.
  ///
  /// In ar, this message translates to:
  /// **'تحديث العنوان (v{version})'**
  String patchAddressBtn(int version);

  /// No description provided for @unassignedTitle.
  ///
  /// In ar, this message translates to:
  /// **'الطلبات غير المسندة (القائد)'**
  String get unassignedTitle;

  /// No description provided for @noUnassignedRequests.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد طلبات غير مسندة حالياً.'**
  String get noUnassignedRequests;

  /// No description provided for @loadNextPage.
  ///
  /// In ar, this message translates to:
  /// **'تحميل الصفحة التالية'**
  String get loadNextPage;

  /// No description provided for @plannedSyncTitle.
  ///
  /// In ar, this message translates to:
  /// **'ربط البطاقة الوطنية بالخادم (v1.2.0)'**
  String get plannedSyncTitle;

  /// No description provided for @plannedSyncSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'يعمل مع Prism Mock (:4010)؛ الخادم المباشر يعيد 501 حتى نشر المرحلة'**
  String get plannedSyncSubtitle;

  /// No description provided for @plannedBadge.
  ///
  /// In ar, this message translates to:
  /// **'مبرمج'**
  String get plannedBadge;

  /// No description provided for @localCnieSourceLabel.
  ///
  /// In ar, this message translates to:
  /// **'مصدر البطاقة المحلي'**
  String get localCnieSourceLabel;

  /// No description provided for @noCnieScannedYet.
  ///
  /// In ar, this message translates to:
  /// **'لم تُمسح أي بطاقة بعد'**
  String get noCnieScannedYet;

  /// No description provided for @searchCitizensLabel.
  ///
  /// In ar, this message translates to:
  /// **'البحث عن مواطنين (GET /api/citizens?q=)'**
  String get searchCitizensLabel;

  /// No description provided for @searchBtn.
  ///
  /// In ar, this message translates to:
  /// **'بحث'**
  String get searchBtn;

  /// No description provided for @kioskLookupBtn.
  ///
  /// In ar, this message translates to:
  /// **'بحث الكشك ({cin})'**
  String kioskLookupBtn(String cin);

  /// No description provided for @optionalPhoneLabel.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف اختياري (+2126...)'**
  String get optionalPhoneLabel;

  /// No description provided for @registerCitizenKiosk.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل مواطن عبر الكشك (من البطاقة)'**
  String get registerCitizenKiosk;

  /// No description provided for @registerCitizenAgent.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل مواطن جديد (من البطاقة)'**
  String get registerCitizenAgent;

  /// No description provided for @kioskVisitLabel.
  ///
  /// In ar, this message translates to:
  /// **'زيارة الكشك'**
  String get kioskVisitLabel;

  /// No description provided for @modeCamera.
  ///
  /// In ar, this message translates to:
  /// **'كاميرا'**
  String get modeCamera;

  /// No description provided for @modeNfcCan.
  ///
  /// In ar, this message translates to:
  /// **'الشريحة'**
  String get modeNfcCan;

  /// No description provided for @viewJsonBtn.
  ///
  /// In ar, this message translates to:
  /// **'معاينة'**
  String get viewJsonBtn;

  /// No description provided for @moreDetailsLabel.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل إضافية (العنوان، النسب، الحالة المدنية)'**
  String get moreDetailsLabel;

  /// No description provided for @technicalDetailsLabel.
  ///
  /// In ar, this message translates to:
  /// **'معلومات تقنية'**
  String get technicalDetailsLabel;

  /// No description provided for @tapFieldToEditHint.
  ///
  /// In ar, this message translates to:
  /// **'انقر على أي معلومة لتصحيحها'**
  String get tapFieldToEditHint;

  /// No description provided for @privacyInfoTooltip.
  ///
  /// In ar, this message translates to:
  /// **'الخصوصية'**
  String get privacyInfoTooltip;

  /// No description provided for @consentConfirmedShort.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد موافقة المواطن'**
  String get consentConfirmedShort;

  /// No description provided for @consentRequiredShort.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد موافقة المواطن للمتابعة'**
  String get consentRequiredShort;

  /// No description provided for @closeBtn.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get closeBtn;

  /// No description provided for @labToolsTooltip.
  ///
  /// In ar, this message translates to:
  /// **'الدعم والتشخيص'**
  String get labToolsTooltip;

  /// No description provided for @canStatusInvalidMrz.
  ///
  /// In ar, this message translates to:
  /// **'بيانات البطاقة غير صالحة'**
  String get canStatusInvalidMrz;

  /// No description provided for @switchToPaceMrz.
  ///
  /// In ar, this message translates to:
  /// **'استخدام بيانات البطاقة'**
  String get switchToPaceMrz;

  /// No description provided for @switchToBacMrz.
  ///
  /// In ar, this message translates to:
  /// **'استخدام النمط القديم'**
  String get switchToBacMrz;

  /// No description provided for @switchToPaceCan.
  ///
  /// In ar, this message translates to:
  /// **'استخدام رمز 6 أرقام'**
  String get switchToPaceCan;

  /// No description provided for @fillMrzFieldsFromOcr.
  ///
  /// In ar, this message translates to:
  /// **'جلب البيانات من الكاميرا'**
  String get fillMrzFieldsFromOcr;

  /// No description provided for @mrzFieldsFilledSnack.
  ///
  /// In ar, this message translates to:
  /// **'تم ملء البيانات من مسح الكاميرا.'**
  String get mrzFieldsFilledSnack;

  /// No description provided for @mrzFieldsNotFoundSnack.
  ///
  /// In ar, this message translates to:
  /// **'لم تتوفر البيانات بعد من الكاميرا. أدخلها يدوياً.'**
  String get mrzFieldsNotFoundSnack;

  /// No description provided for @mrzDocNumberLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم البطاقة'**
  String get mrzDocNumberLabel;

  /// No description provided for @mrzBirthDateLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الازدياد (YYYY-MM-DD)'**
  String get mrzBirthDateLabel;

  /// No description provided for @mrzExpiryDateLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانتهاء (YYYY-MM-DD)'**
  String get mrzExpiryDateLabel;

  /// No description provided for @fieldAddressFr.
  ///
  /// In ar, this message translates to:
  /// **'العنوان (بالفرنسية)'**
  String get fieldAddressFr;

  /// No description provided for @fieldAddressAr.
  ///
  /// In ar, this message translates to:
  /// **'العنوان (بالعربية)'**
  String get fieldAddressAr;

  /// No description provided for @fieldFatherNameFr.
  ///
  /// In ar, this message translates to:
  /// **'اسم الأب (بالفرنسية)'**
  String get fieldFatherNameFr;

  /// No description provided for @fieldFatherNameAr.
  ///
  /// In ar, this message translates to:
  /// **'اسم الأب (بالعربية)'**
  String get fieldFatherNameAr;

  /// No description provided for @fieldMotherNameFr.
  ///
  /// In ar, this message translates to:
  /// **'اسم الأم (بالفرنسية)'**
  String get fieldMotherNameFr;

  /// No description provided for @fieldMotherNameAr.
  ///
  /// In ar, this message translates to:
  /// **'اسم الأم (بالعربية)'**
  String get fieldMotherNameAr;

  /// No description provided for @fieldCivilRegNumber.
  ///
  /// In ar, this message translates to:
  /// **'رقم الحالة المدنية'**
  String get fieldCivilRegNumber;

  /// No description provided for @nfcModeCnieV2.
  ///
  /// In ar, this message translates to:
  /// **'الجيل 2 (CAN / MRZ)'**
  String get nfcModeCnieV2;

  /// No description provided for @nfcModeAutoV1.
  ///
  /// In ar, this message translates to:
  /// **'NFC تلقائي / الجيل 1'**
  String get nfcModeAutoV1;

  /// No description provided for @autoNfcTitle.
  ///
  /// In ar, this message translates to:
  /// **'فحص تلقائي عبر NFC / الجيل الأول (CNIE v1)'**
  String get autoNfcTitle;

  /// No description provided for @autoNfcSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'كشف البطاقة وفحص البروتوكولات المدعومة دون طلب رمز CAN أو MRZ أو مسح ضوئي.'**
  String get autoNfcSubtitle;

  /// No description provided for @startAutoNfcBtn.
  ///
  /// In ar, this message translates to:
  /// **'بدء الفحص التلقائي عبر NFC'**
  String get startAutoNfcBtn;

  /// No description provided for @autoNfcWaitingHint.
  ///
  /// In ar, this message translates to:
  /// **'ضع البطاقة بثبات خلف الهاتف للفحص التلقائي (بدون رمز CAN أو MRZ)...'**
  String get autoNfcWaitingHint;

  /// No description provided for @autoNfcReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقرير الفحص التلقائي عبر NFC'**
  String get autoNfcReportTitle;

  /// No description provided for @autoNfcDiagNotIsoDep.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة لا تدعم ISO-DEP'**
  String get autoNfcDiagNotIsoDep;

  /// No description provided for @autoNfcDiagPaceRequired.
  ///
  /// In ar, this message translates to:
  /// **'CNIE v2 — يتطلب PACE (CAN أو MRZ)'**
  String get autoNfcDiagPaceRequired;

  /// No description provided for @autoNfcDiagBacRequired.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة ICAO — يتطلب BAC (MRZ)'**
  String get autoNfcDiagBacRequired;

  /// No description provided for @autoNfcDiagProprietaryV1.
  ///
  /// In ar, this message translates to:
  /// **'CNIE v1 / تطبيق خاص بالبطاقة'**
  String get autoNfcDiagProprietaryV1;

  /// No description provided for @autoNfcDiagPublicDg1.
  ///
  /// In ar, this message translates to:
  /// **'ملف DG1 متاح للقراءة بدون مصادقة'**
  String get autoNfcDiagPublicDg1;

  /// No description provided for @autoNfcCredentialFreeLabel.
  ///
  /// In ar, this message translates to:
  /// **'مصادقة موثقة بدون رمز/باركود'**
  String get autoNfcCredentialFreeLabel;

  /// No description provided for @autoNfcYes.
  ///
  /// In ar, this message translates to:
  /// **'نعم'**
  String get autoNfcYes;

  /// No description provided for @autoNfcNo.
  ///
  /// In ar, this message translates to:
  /// **'لا'**
  String get autoNfcNo;

  /// No description provided for @autoNfcRequiredLabel.
  ///
  /// In ar, this message translates to:
  /// **'المتطلب الرسمي أو حزمة التطوير'**
  String get autoNfcRequiredLabel;

  /// No description provided for @autoNfcTechnologiesLabel.
  ///
  /// In ar, this message translates to:
  /// **'تقنيات NFC'**
  String get autoNfcTechnologiesLabel;

  /// No description provided for @autoNfcIsoDepLabel.
  ///
  /// In ar, this message translates to:
  /// **'توافق ISO-DEP'**
  String get autoNfcIsoDepLabel;

  /// No description provided for @autoNfcPublicInfoLabel.
  ///
  /// In ar, this message translates to:
  /// **'معلومات البطاقة العمومية'**
  String get autoNfcPublicInfoLabel;

  /// No description provided for @autoNfcCardAccessLabel.
  ///
  /// In ar, this message translates to:
  /// **'توفر EF.CardAccess'**
  String get autoNfcCardAccessLabel;

  /// No description provided for @autoNfcProtocolsLabel.
  ///
  /// In ar, this message translates to:
  /// **'البروتوكولات المعلنة'**
  String get autoNfcProtocolsLabel;

  /// No description provided for @autoNfcStatusWordsLabel.
  ///
  /// In ar, this message translates to:
  /// **'رموز الحالة (Status Words)'**
  String get autoNfcStatusWordsLabel;

  /// No description provided for @autoNfcCopyReportBtn.
  ///
  /// In ar, this message translates to:
  /// **'نسخ التقرير التشخيصي'**
  String get autoNfcCopyReportBtn;

  /// No description provided for @autoNfcReportCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ التقرير التشخيصي (بدون بيانات شخصية).'**
  String get autoNfcReportCopied;

  /// No description provided for @continueOfflineNfcBtn.
  ///
  /// In ar, this message translates to:
  /// **'وضع NFC بدون اتصال'**
  String get continueOfflineNfcBtn;

  /// No description provided for @offlineModeHint.
  ///
  /// In ar, this message translates to:
  /// **'مسح البطاقات محلياً بدون اتصال بالخادم'**
  String get offlineModeHint;

  /// No description provided for @serverSettingsToggle.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات الخادم'**
  String get serverSettingsToggle;

  /// No description provided for @signInTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get signInTooltip;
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
      <String>['ar', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
