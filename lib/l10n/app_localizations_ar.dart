// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'الملحقة — البطاقة الوطنية';

  @override
  String get tabScan => 'المسح';

  @override
  String get tabNfcCan => 'NFC CAN';

  @override
  String get tabAnnexe => 'الملحقة';

  @override
  String get tabLab => 'المختبر';

  @override
  String get titleScan => 'ماسح البطاقة الوطنية';

  @override
  String get titleNfcCan => 'المصادقة عبر CAN';

  @override
  String get titleAnnexe => 'خادم الملحقة (v1.2.0)';

  @override
  String get titleLab => 'التشخيص والمختبر';

  @override
  String get signOutTooltip => 'تسجيل الخروج';

  @override
  String get privacyTitle => 'الخصوصية والاستعمال المرخص فقط';

  @override
  String get privacyDescription =>
      'تبقى جميع معطيات الهوية محلية في الذاكرة المؤقتة، ولا تُرسل خارجياً ولا تُحفظ على الجهاز، مع حجب المعطيات الحساسة في سجلات التشخيص.';

  @override
  String get privacyConsentLabel =>
      'أؤكد أن صاحب البطاقة الوطنية وافق صراحةً على هذه العملية المحلية.';

  @override
  String get nfcHwChecking => 'جاري التحقق من NFC...';

  @override
  String get nfcHwEnabled => 'NFC مفعّل وجاهز';

  @override
  String get nfcHwDisabled => 'NFC غير مفعّل';

  @override
  String get nfcHwUnsupported => 'الجهاز لا يدعم NFC';

  @override
  String get nfcHwError => 'تعذر التحقق من NFC';

  @override
  String get nfcLinkIdle => 'جاهز';

  @override
  String get nfcLinkScanning => 'جاري الاستماع';

  @override
  String get nfcLinkDetected => 'تم رصد البطاقة';

  @override
  String get nfcLinkConnected => 'متصل (ISO-DEP)';

  @override
  String get nfcLinkError => 'خطأ في الاتصال';

  @override
  String get canStatusReady => 'جاهز';

  @override
  String get canStatusHwUnavailable => 'القراءة غير متوفرة بالجهاز';

  @override
  String get canStatusDisabled => 'اللاقط غير مفعّل';

  @override
  String get canStatusWaitingCard => 'ضع البطاقة خلف الهاتف';

  @override
  String get canStatusCardNotDetected => 'لم يتم التقاط البطاقة';

  @override
  String get canStatusInvalidCan => 'أدخل 6 أرقام صحيحة';

  @override
  String get canStatusProbing => 'جاري الاتصال بالبطاقة';

  @override
  String get canStatusUnsupported => 'البطاقة غير متوافقة';

  @override
  String get canStatusAuthRequired => 'يلزم تأكيد المواطن';

  @override
  String get canStatusAuthenticating => 'جاري قراءة البطاقة';

  @override
  String get canStatusAuthFailed => 'الرمز غير صحيح';

  @override
  String get canStatusSecureChannel => 'تم الاتصال بالبطاقة';

  @override
  String get canStatusRetrieved => 'تمت القراءة بنجاح';

  @override
  String get fieldStatusRetrieved => 'تم الاستخراج';

  @override
  String get fieldStatusProtected => 'محمي';

  @override
  String get fieldStatusUnsupported => 'غير متوفر';

  @override
  String get fieldStatusError => 'خطأ';

  @override
  String get originNfcVerified => 'شريحة موثّقة';

  @override
  String get originNfcChip => 'من الشريحة';

  @override
  String get originNfcOcrMatch => 'شريحة + كاميرا';

  @override
  String get originOcr => 'من الكاميرا';

  @override
  String get originManual => 'تعديل يدوي';

  @override
  String get genV1 => 'الجيل الأول (CNIE v1: 2008–2020)';

  @override
  String get genV2 => 'الجيل الثاني الإلكتروني (CNIE v2: 2020+)';

  @override
  String get genUnknown => 'الجيل غير محدد';

  @override
  String get scanCameraTitle => 'مسح البطاقة بالكاميرا';

  @override
  String get scanCameraSubtitle => 'زر واحد يلتقط الوجهين تلقائياً دون إنترنت';

  @override
  String cardsDoneBadge(int count) {
    return '$count منجزة';
  }

  @override
  String get scanBtnFirst => 'مسح البطاقة الوطنية (1/2)';

  @override
  String get scanBtnVerso => 'مسح الوجه الخلفي — Verso (2/2)';

  @override
  String get scanBtnRecto => 'مسح الوجه الأمامي — Recto (2/2)';

  @override
  String get scanBtnNext => 'مسح البطاقة التالية';

  @override
  String get importPhotos => 'استيراد صور';

  @override
  String get nextCard => 'البطاقة التالية';

  @override
  String get rectoLabel => 'الوجه الأمامي (Recto)';

  @override
  String get versoLabel => 'الوجه الخلفي (Verso)';

  @override
  String retakeTooltip(String side) {
    return 'إعادة التقاط $side';
  }

  @override
  String get scannedFallback => 'تم المسح';

  @override
  String get waitingLabel => 'في الانتظار...';

  @override
  String inconsistenciesTitle(int count) {
    return 'تضارب في المعطيات ($count)';
  }

  @override
  String validationWarningsTitle(int count) {
    return 'تنبيهات التحقق ($count)';
  }

  @override
  String identityFieldsTitle(String source) {
    return 'معطيات الهوية ($source)';
  }

  @override
  String get identityFieldsEmptySubtitle =>
      'امسح البطاقة أو استخدم NFC — الحقول غير المتوفرة تبقى فارغة (null)';

  @override
  String get fieldCin => 'رقم البطاقة الوطنية';

  @override
  String get fieldFirstNameFr => 'الاسم الشخصي (بالفرنسية)';

  @override
  String get fieldLastNameFr => 'الاسم العائلي (بالفرنسية)';

  @override
  String get fieldFirstNameAr => 'الاسم الشخصي (بالعربية)';

  @override
  String get fieldLastNameAr => 'الاسم العائلي (بالعربية)';

  @override
  String get fieldBirthDate => 'تاريخ الازدياد';

  @override
  String get fieldBirthPlaceFr => 'مكان الازدياد (بالفرنسية)';

  @override
  String get fieldBirthPlaceAr => 'مكان الازدياد (بالعربية)';

  @override
  String get fieldExpiryDate => 'تاريخ انتهاء الصلاحية';

  @override
  String get fieldNationality => 'الجنسية';

  @override
  String get fieldGender => 'الجنس';

  @override
  String get fieldAddress => 'العنوان';

  @override
  String get fieldFatherName => 'اسم الأب';

  @override
  String get fieldMotherName => 'اسم الأم';

  @override
  String get fieldMrz => 'شريط القراءة الآلية (MRZ TD1)';

  @override
  String correctFieldTitle(String label) {
    return 'تصحيح: $label';
  }

  @override
  String get leaveBlankNullHelper => 'اتركه فارغاً لتعيين القيمة إلى null.';

  @override
  String get cancel => 'إلغاء';

  @override
  String get setNull => 'مسح (null)';

  @override
  String get save => 'حفظ';

  @override
  String editTooltip(String label) {
    return 'تعديل $label';
  }

  @override
  String get confirmationJsonTitle => 'التأكيد وتوليد JSON الموحد';

  @override
  String get confirmationJsonSubtitle =>
      'يجب مراجعة وتأكيد المعطيات قبل النسخ أو التصدير (محلياً)';

  @override
  String get confirmedBadge => 'مؤكدة';

  @override
  String get unconfirmedBadge => 'غير مؤكدة';

  @override
  String get confirmExtractedCheckbox =>
      'لقد راجعت وأكدت صحة جميع معطيات البطاقة الوطنية المستخرجة.';

  @override
  String get copyJson => 'نسخ';

  @override
  String get exportJson => 'تصدير';

  @override
  String get wipeSessionData => 'مسح';

  @override
  String get jsonCopiedSnackbar => 'تم نسخ JSON المؤكد إلى الحافظة';

  @override
  String exportBlockedSnackbar(String error) {
    return 'التصدير محظور: $error';
  }

  @override
  String get nfcVerificationTitle => 'التحقق عبر شريحة NFC (PACE / BAC)';

  @override
  String get startNfcScanning => 'بدء المسح عبر NFC';

  @override
  String get stopNfcScanning => 'إيقاف المسح عبر NFC';

  @override
  String get enableNfcBtn => 'تفعيل';

  @override
  String get fillCanFromOcr => 'جلب CAN من الكاميرا';

  @override
  String get fillMrzFromOcr => 'جلب MRZ من الكاميرا';

  @override
  String get canInputShortLabel => 'رمز CAN من 6 أرقام (أسفل الوجه الأمامي)';

  @override
  String get mrzInputLabel => 'شريط MRZ من 3 أسطر (الوجه الخلفي)';

  @override
  String get readAuthorizedNfcChip => 'قراءة شريحة البطاقة المصرح بها';

  @override
  String get chipPortraitTitle => 'الصورة البيومترية (EF.DG2)';

  @override
  String get chipPortraitProtectedFallback =>
      'محمية — تتطلب جلسة PACE/BAC مصرح بها.';

  @override
  String get protocolLabel => 'البروتوكول';

  @override
  String get passiveAuthLabel => 'المصادقة السلبية (EF.SOD)';

  @override
  String get chipAuthLabel => 'أصالة الشريحة';

  @override
  String get unknownLabel => 'غير معروف';

  @override
  String get notRunLabel => 'لم يُنفّذ';

  @override
  String get notEvaluatedLabel => 'غير مقيّم';

  @override
  String get nfcCanHwCardTitle => 'عتاد NFC وحالة التفعيل';

  @override
  String get nfcCanHwCardSubtitle =>
      'حالة مستشعر NFC والاتصال اللاتلامسي ISO-DEP في الزمن الحقيقي';

  @override
  String get refreshNfcTooltip => 'تحديث حالة NFC';

  @override
  String get hwSupported => 'العتاد: مدعوم';

  @override
  String get hwUnavailable => 'العتاد: غير متوفر';

  @override
  String get hwChecking => 'العتاد: جاري الفحص';

  @override
  String get nfcActiveBadge => 'جاهز';

  @override
  String get nfcDisabledBadge => 'غير مفعّل';

  @override
  String linkBadge(String status) {
    return 'الاتصال: $status';
  }

  @override
  String get openNfcSettings => 'تفعيل القراءة عن بُعد';

  @override
  String get nfcCanCardTitle => 'قراءة البطاقة عن بُعد';

  @override
  String get nfcCanCardSubtitle =>
      'أدخل الأرقام الستة المطبوعة أسفل يمين البطاقة.';

  @override
  String digitsCounter(int count) {
    return '$count/6 أرقام';
  }

  @override
  String get canFieldLabel => 'الرمز السري (6 أرقام أسفل البطاقة)';

  @override
  String get canFieldHelper => '6 أرقام فقط.';

  @override
  String get clearCanTooltip => 'مسح';

  @override
  String get showCanTooltip => 'إظهار';

  @override
  String get hideCanTooltip => 'إخفاء';

  @override
  String get useOcrCan => 'جلب الرمز من الكاميرا';

  @override
  String get extractCanCameraOcr => 'مسح الرمز بالكاميرا';

  @override
  String get readCnieBtn => 'قراءة البطاقة';

  @override
  String get authenticatingCnieBtn => 'جاري القراءة...';

  @override
  String get cancelNfcScanBtn => 'إيقاف';

  @override
  String get canConsentRequiredSnack =>
      'يرجى تأكيد موافقة صاحب البطاقة الوطنية أولاً.';

  @override
  String get canAppliedFromOcrSnack =>
      'تم تطبيق رمز CAN من مسح الكاميرا (دون تسجيله).';

  @override
  String get canExtractedFromOcrSnack =>
      'تم استخراج رمز CAN بنجاح عبر الكاميرا.';

  @override
  String get canNotDetectedOcrSnack =>
      'لم يُرصد رمز CAN بالكاميرا. أدخله يدوياً من أسفل يمين الوجه الأمامي.';

  @override
  String get realtimeStatusTitle => 'حالة الاتصال والمصادقة في الزمن الحقيقي';

  @override
  String get realtimeStatusSubtitle =>
      'التحقق من البروتوكول، القناة المشفرة PACE، وتفاصيل الأخطاء';

  @override
  String get holdCardSteadyHint =>
      'ضع البطاقة الوطنية بشكل مستوٍ خلف الجهاز وحافظ على ثباتها حتى اكتمال القراءة.';

  @override
  String get efCardAccessLabel => 'ملف EF.CardAccess (011C)';

  @override
  String foundBytes(int bytes) {
    return 'متوفر ($bytes بايت)';
  }

  @override
  String notFoundSw(String sw) {
    return 'غير متوفر (SW $sw)';
  }

  @override
  String get paceSupportLabel => 'دعم بروتوكول PACE';

  @override
  String get noPaceProfile => 'لا يوجد ملف PACE معلن';

  @override
  String get icaoAppletLabel => 'تطبيق ICAO eMRTD';

  @override
  String get selected9000 => 'تم التحديد (9000)';

  @override
  String notSelectedSw(String sw) {
    return 'غير محدد ($sw)';
  }

  @override
  String get secureMessagingLabel => 'الاتصال المشفّر';

  @override
  String get dataGroupsReadLabel => 'مجموعات البيانات المقروءة';

  @override
  String liveApduTraceTitle(int count) {
    return 'تتبع APDU المباشر (محجوب — $count)';
  }

  @override
  String get copyTrace => 'نسخ التتبع';

  @override
  String get traceCopiedSnack =>
      'تم نسخ سجل تشخيص APDU المحجوب (دون CAN أو معطيات شخصية)';

  @override
  String get retrievedNfcDataTitle => 'معطيات الهوية المستخرجة (NFC)';

  @override
  String get retrievedNfcDataSubtitle =>
      'مستخرجة مباشرة من الشريحة المصادق عليها؛ الحقول غير المتوفرة تبقى فارغة';

  @override
  String get sourceNfcBadge => 'المصدر: NFC';

  @override
  String get openIdentityResults => 'عرض في شاشة نتائج الهوية';

  @override
  String get copyNfcJson => 'نسخ JSON (NFC)';

  @override
  String get exportNfcJson => 'تصدير JSON (NFC)';

  @override
  String get wipeSessionBtn => 'مسح الجلسة';

  @override
  String get nfcJsonCopiedSnack =>
      'تم نسخ JSON الخاص بـ NFC (\"source\": \"NFC\")';

  @override
  String get protocolScopeTitle => 'نطاق البروتوكول والترخيص الرسمي';

  @override
  String get protocolScopeSubtitle =>
      'المعايير الموثقة مقابل قيود المديرية العامة للأمن الوطني (DGSN)';

  @override
  String get protocolScopeBody =>
      '• يتحقق التطبيق من EF.CardAccess (011C) وتطبيق ICAO 9303 (A0000002471001) قبل المصادقة ولا يفترض سلوك جواز السفر (BAC).\n• يعتمد بروتوكول PACE (CAN) الموثق مع القناة الآمنة لقراءة EF.DG1 وEF.DG2 وEF.DG11 وEF.DG12.\n• بطاقات CNIE v1 أو التطبيقات الخاصة أو الحقول المحمية بـ EAC تتطلب ترخيصاً أو حزمة DGSN الرسمية ولا يتم تجاوز أي حماية.';

  @override
  String deskScannerTitle(int count) {
    return 'ماسح المكتب ($count)';
  }

  @override
  String get antiGlareTooltip => 'تقليل الوهج (-0.6 EV)';

  @override
  String get torchTooltip => 'المصباح';

  @override
  String get modeAuto => 'تلقائي';

  @override
  String get modeManual => 'يدوي';

  @override
  String get noCameraDetected => 'لم يتم العثور على كاميرا في هذا الجهاز.';

  @override
  String get cameraUnavailable => 'الكاميرا غير متوفرة';

  @override
  String get retryCamera => 'إعادة المحاولة';

  @override
  String get captureNow => 'التقاط الآن';

  @override
  String get readingCnie => 'جاري قراءة البطاقة…';

  @override
  String get hudPlaceCard => 'ضع أحد وجهي البطاقة الوطنية داخل الإطار.';

  @override
  String hudStepPlace(String step) {
    return '$step • ضع البطاقة داخل الإطار';
  }

  @override
  String hudStepFill(String step) {
    return '$step • املأ الإطار بالبطاقة';
  }

  @override
  String get hudGlare => 'تم رصد وهج — أمِل البطاقة قليلاً أو فعّل تقليل الوهج';

  @override
  String get hudLowLight => 'إضاءة ضعيفة — حسّن الإضاءة أو شغّل المصباح';

  @override
  String get hudFocusing => 'جاري التركيز… انقر على البطاقة لتثبيت البؤرة';

  @override
  String hudHoldSteady(int step) {
    return 'حافظ على الثبات… ($step/3)';
  }

  @override
  String get hudReadyTap => 'جاهز — اضغط التقاط';

  @override
  String get hudCapturing => 'جاري الالتقاط…';

  @override
  String get hudBothReady =>
      'تم التقاط الوجهين — أكّد المعطيات واضغط البطاقة التالية';

  @override
  String get hudFlipToVerso =>
      'تم حفظ الوجه الأمامي — اقلب البطاقة للوجه الخلفي';

  @override
  String get hudFlipToRecto =>
      'تم حفظ الوجه الخلفي — اقلب البطاقة للوجه الأمامي';

  @override
  String get hudStep1 => '1/2';

  @override
  String get hudStep2Verso => '2/2 الخلفي';

  @override
  String get hudStep2Recto => '2/2 الأمامي';

  @override
  String bannerBothCaptured(String layout, int ms) {
    return 'تم مسح الوجهين ($layout في $ms مللي ثانية). أكّد المعطيات واضغط التالية.';
  }

  @override
  String bannerRectoCaptured(String layout) {
    return 'تم التقاط الوجه الأمامي ($layout) — اقلب البطاقة للوجه الخلفي.';
  }

  @override
  String bannerVersoCaptured(String layout) {
    return 'تم التقاط الوجه الخلفي ($layout) — اقلب البطاقة للوجه الأمامي.';
  }

  @override
  String bannerCardComplete(int count) {
    return 'اكتملت البطاقة #$count — ضع البطاقة الوطنية التالية في الإطار.';
  }

  @override
  String get nfcChipVerifiedTitle => 'تم التحقق من شريحة NFC (CNIE v2)';

  @override
  String nfcArmedDeskBanner(String label) {
    return 'NFC جاهز ($label) — اختياري: قرّب البطاقة خلف الجهاز لقراءة الشريحة والصورة.';
  }

  @override
  String get retryNfcTooltip => 'إعادة محاولة NFC';

  @override
  String extractedCnieDataTitle(String source) {
    return 'المعطيات المستخرجة ($source)';
  }

  @override
  String get confirmExtractedShort => 'تأكيد المعطيات المستخرجة';

  @override
  String get confirmAndNextCard => 'تأكيد ومسح البطاقة التالية';

  @override
  String get editJsonDebugBtn => 'تعديل / JSON / تصحيح';

  @override
  String get resetBtn => 'إعادة تعيين';

  @override
  String get labCardInfo => 'البطاقة';

  @override
  String labApdu(int count) {
    return 'APDU ($count)';
  }

  @override
  String get labRoiDebug => 'تصحيح ROI';

  @override
  String get noCardDetectedTitle => 'لم يتم رصد أي بطاقة بعد';

  @override
  String get noCardDetectedSubtitle =>
      'ابدأ المسح عبر NFC في تبويب المسح أو NFC CAN وضع البطاقة الوطنية بثبات خلف الجهاز.';

  @override
  String get nfcTechProfileTitle => 'الملف التقني لـ NFC و ISO-DEP';

  @override
  String get nfcTechProfileSubtitle =>
      'المعطيات العتادية المباشرة من Android NfcAdapter';

  @override
  String get isoDepCompatible => 'متوافق مع ISO-DEP';

  @override
  String get noIsoDep => 'بدون ISO-DEP';

  @override
  String get tagUidLabel => 'معرف البطاقة (UID)';

  @override
  String get notExposedByCard => 'غير مكشوف من البطاقة';

  @override
  String get copyUidTooltip => 'نسخ UID';

  @override
  String get uidCopiedSnack => 'تم نسخ معرف البطاقة (UID)';

  @override
  String get yesIso14443 => 'نعم (ISO/IEC 14443-4)';

  @override
  String get noLabel => 'لا';

  @override
  String get rfModulationLabel => 'تعديل التردد (RF)';

  @override
  String get historicalBytesLabel => 'البايتات التاريخية (Type A)';

  @override
  String get hiLayerResponseLabel => 'استجابة الطبقة العليا (Type B)';

  @override
  String get maxTransceiveLabel => 'أقصى طول إرسال';

  @override
  String get isoDepTimeoutLabel => 'مهلة ISO-DEP';

  @override
  String get extendedApduLabel => 'دعم APDU الممتد';

  @override
  String get supportedLabel => 'مدعوم';

  @override
  String get notSupportedLabel => 'غير مدعوم';

  @override
  String get defaultLabel => 'افتراضي';

  @override
  String get notAvailableLabel => 'غير متوفر';

  @override
  String get nfcTechnologiesLabel => 'تقنيات NFC';

  @override
  String get noneReportedLabel => 'لا يوجد';

  @override
  String get protocolDiscoveryTitle => 'استكشاف البروتوكول الموثق للبطاقة';

  @override
  String get protocolDiscoverySubtitle =>
      'فحص غير تطفلي وفق ISO 7816-4 دون أي تجاوز للحماية';

  @override
  String get probeBtn => 'فحص';

  @override
  String get reProbeBtn => 'إعادة الفحص';

  @override
  String get probeHintIsoDep =>
      'حافظ على البطاقة خلف الجهاز واضغط فحص للتحقق من EF.CardAccess وتطبيق ICAO eMRTD.';

  @override
  String get probeHintNoIsoDep =>
      'يتطلب استكشاف البروتوكول بطاقة متوافقة مع ISO-DEP (ISO 14443-4).';

  @override
  String get isoDepLinkActive => 'رابط ISO-DEP نشط';

  @override
  String get noCardConnected => 'لا توجد بطاقة متصلة';

  @override
  String get exportRedacted => 'تصدير محجوب';

  @override
  String get clearApduLogTooltip => 'مسح سجل APDU';

  @override
  String get apduLogCopiedSnack => 'تم نسخ سجل APDU المحجوب إلى الحافظة';

  @override
  String get documentedCmdsTitle => 'أوامر القراءة الموثقة فقط';

  @override
  String get documentedCmdsSubtitle =>
      'أوامر ISO/IEC 7816-4 و ICAO 9303 آمنة لا تعدّل حالة البطاقة';

  @override
  String get customApduTitle => 'أمر APDU مخصص للقراءة فقط (Hex)';

  @override
  String get customApduSubtitle =>
      'مقتصر على تعليمات القراءة الآمنة (A4, B0, B1, B2, C0, CA, 84)';

  @override
  String get sendReadOnlyApdu => 'إرسال أمر APDU للقراءة فقط';

  @override
  String apduExchangeLogTitle(int count) {
    return 'سجل تبادل APDU ($count)';
  }

  @override
  String get apduExchangeLogSubtitle =>
      'سجل سداسي عشري C-APDU / R-APDU مع حجب المعطيات الحساسة';

  @override
  String get newestLabel => 'الأحدث';

  @override
  String get oldestLabel => 'الأقدم';

  @override
  String get noApduExchanged =>
      'لم يتم تبادل أي أوامر APDU بعد. قم بتوصيل بطاقة ISO-DEP وأرسل أمراً موثقاً.';

  @override
  String get roiDebugOverlayTitle => 'وضع تصحيح مناطق القراءة (ROI)';

  @override
  String get roiDebugOverlaySubtitle =>
      'امسح أو استورد بطاقة وطنية في تبويب المسح لمعاينة وضبط مناطق القراءة مباشرة.';

  @override
  String get resetAllTemplatesBtn => 'إعادة ضبط القوالب الأربعة للافتراضي';

  @override
  String get roiDebugHint =>
      'انقر على أي مربع لتحديده، اسحبه على البطاقة لتحريكه، أو استعمل أشرطة الضبط أدناه.';

  @override
  String get reRunRoiOcr => 'إعادة قراءة ROI';

  @override
  String get saveTemplate => 'حفظ القالب';

  @override
  String get extractedLabel => 'المستخرج';

  @override
  String get emptyParen => '(فارغ)';

  @override
  String annexeDemoWarning(String version) {
    return 'عقد التكامل $version • بيئة تجريبية فقط. لا ترسل أبداً معطيات مواطنين حقيقيين إلى الخادم التجريبي.';
  }

  @override
  String get serverTrustTitle => 'الخادم وشهادة CA الخاصة';

  @override
  String get serverTrustSubtitle =>
      'تحقق TLS صارم باستعمال الشهادة المدمجة annexe-ca.crt';

  @override
  String get untestedBadge => 'غير مختبر';

  @override
  String get reachableBadge => 'متاح';

  @override
  String get unreachableBadge => 'غير متاح';

  @override
  String get backendBaseUrlLabel => 'عنوان الخادم الأساسي';

  @override
  String get testTlsConnection => 'اختبار اتصال TLS (/api/auth/me)';

  @override
  String get mobileSignInTitle => 'تسجيل الدخول (تطبيق الهاتف)';

  @override
  String get mobileSignInSubtitle =>
      'POST /api/auth/login • يُحفظ رمز Bearer في Android Keystore';

  @override
  String get usernameLabel => 'اسم المستخدم';

  @override
  String get passwordLabel => 'كلمة المرور';

  @override
  String get signInBtn => 'تسجيل الدخول';

  @override
  String get pwdChangeTitle => 'تغيير كلمة المرور إلزامي';

  @override
  String get pwdChangeSubtitle =>
      'PUT /api/auth/password • مطلوب قبل الوصول لباقي الخدمات';

  @override
  String get requiredBadge => 'إلزامي';

  @override
  String get currentPwdLabel => 'كلمة المرور الحالية / المؤقتة';

  @override
  String get newPwdLabel => 'كلمة المرور الجديدة (10 أحرف على الأقل)';

  @override
  String get updatePwdBtn => 'تحديث كلمة المرور';

  @override
  String get signOutBtn => 'تسجيل الخروج';

  @override
  String get signedInSubtitle => 'متصل عبر رمز Bearer محفوظ في Keystore';

  @override
  String get userIdLabel => 'معرف المستخدم';

  @override
  String get officeLabel => 'الملحقة الإدارية';

  @override
  String get tokenExpiresLabel => 'انتهاء صلاحية الرمز';

  @override
  String get noneLabel => 'لا يوجد';

  @override
  String get governorHomeTitle => 'فضاء العامل';

  @override
  String get governorHomeSubtitle => 'دور عرض الملف الشخصي (العقد 1.1.0)';

  @override
  String get governorHomeDesc =>
      'تتيح حسابات العامل حالياً عرض الملف الشخصي وتغيير كلمة المرور وتسجيل الخروج فقط.';

  @override
  String get territoryTitle => 'النفوذ الترابي (مباشر)';

  @override
  String get reloadTerritoryTooltip => 'إعادة تحميل النفوذ الترابي';

  @override
  String get officesLoadedLabel => 'الملحقات المحمّلة';

  @override
  String get quartiersLoadedLabel => 'الأحياء المحمّلة';

  @override
  String get citizensLiveTitle => 'المواطنون — مسارات مباشرة';

  @override
  String get citizenIdLabel => 'معرف المواطن';

  @override
  String get loadBtn => 'تحميل';

  @override
  String get officeVersionLabel => 'الملحقة / الإصدار';

  @override
  String get newQuartierLabel => 'الحي الجديد (PATCH /api/citizens/:id)';

  @override
  String get newAddressFrLabel => 'العنوان الجديد (بالفرنسية)';

  @override
  String get newAddressArLabel => 'العنوان الجديد (بالعربية)';

  @override
  String patchAddressBtn(int version) {
    return 'تحديث العنوان (v$version)';
  }

  @override
  String get unassignedTitle => 'الطلبات غير المسندة (القائد)';

  @override
  String get noUnassignedRequests => 'لا توجد طلبات غير مسندة حالياً.';

  @override
  String get loadNextPage => 'تحميل الصفحة التالية';

  @override
  String get plannedSyncTitle => 'ربط البطاقة الوطنية بالخادم (v1.2.0)';

  @override
  String get plannedSyncSubtitle =>
      'يعمل مع Prism Mock (:4010)؛ الخادم المباشر يعيد 501 حتى نشر المرحلة';

  @override
  String get plannedBadge => 'مبرمج';

  @override
  String get localCnieSourceLabel => 'مصدر البطاقة المحلي';

  @override
  String get noCnieScannedYet => 'لم تُمسح أي بطاقة بعد';

  @override
  String get searchCitizensLabel => 'البحث عن مواطنين (GET /api/citizens?q=)';

  @override
  String get searchBtn => 'بحث';

  @override
  String kioskLookupBtn(String cin) {
    return 'بحث الكشك ($cin)';
  }

  @override
  String get optionalPhoneLabel => 'الهاتف اختياري (+2126...)';

  @override
  String get registerCitizenKiosk => 'تسجيل مواطن عبر الكشك (من البطاقة)';

  @override
  String get registerCitizenAgent => 'تسجيل مواطن جديد (من البطاقة)';

  @override
  String get kioskVisitLabel => 'زيارة الكشك';

  @override
  String get modeCamera => 'كاميرا';

  @override
  String get modeNfcCan => 'الشريحة';

  @override
  String get viewJsonBtn => 'معاينة';

  @override
  String get moreDetailsLabel =>
      'تفاصيل إضافية (العنوان، النسب، الحالة المدنية)';

  @override
  String get technicalDetailsLabel => 'معلومات تقنية';

  @override
  String get tapFieldToEditHint => 'انقر على أي معلومة لتصحيحها';

  @override
  String get privacyInfoTooltip => 'الخصوصية';

  @override
  String get consentConfirmedShort => 'تم تأكيد موافقة المواطن';

  @override
  String get consentRequiredShort => 'تأكيد موافقة المواطن للمتابعة';

  @override
  String get closeBtn => 'إغلاق';

  @override
  String get labToolsTooltip => 'الدعم والتشخيص';

  @override
  String get canStatusInvalidMrz => 'بيانات البطاقة غير صالحة';

  @override
  String get switchToPaceMrz => 'استخدام بيانات البطاقة';

  @override
  String get switchToBacMrz => 'استخدام النمط القديم';

  @override
  String get switchToPaceCan => 'استخدام رمز 6 أرقام';

  @override
  String get fillMrzFieldsFromOcr => 'جلب البيانات من الكاميرا';

  @override
  String get mrzFieldsFilledSnack => 'تم ملء البيانات من مسح الكاميرا.';

  @override
  String get mrzFieldsNotFoundSnack =>
      'لم تتوفر البيانات بعد من الكاميرا. أدخلها يدوياً.';

  @override
  String get mrzDocNumberLabel => 'رقم البطاقة';

  @override
  String get mrzBirthDateLabel => 'تاريخ الازدياد (YYYY-MM-DD)';

  @override
  String get mrzExpiryDateLabel => 'تاريخ الانتهاء (YYYY-MM-DD)';

  @override
  String get fieldAddressFr => 'العنوان (بالفرنسية)';

  @override
  String get fieldAddressAr => 'العنوان (بالعربية)';

  @override
  String get fieldFatherNameFr => 'اسم الأب (بالفرنسية)';

  @override
  String get fieldFatherNameAr => 'اسم الأب (بالعربية)';

  @override
  String get fieldMotherNameFr => 'اسم الأم (بالفرنسية)';

  @override
  String get fieldMotherNameAr => 'اسم الأم (بالعربية)';

  @override
  String get fieldCivilRegNumber => 'رقم الحالة المدنية';

  @override
  String get nfcModeCnieV2 => 'الجيل 2 (CAN / MRZ)';

  @override
  String get nfcModeAutoV1 => 'NFC تلقائي / الجيل 1';

  @override
  String get autoNfcTitle => 'فحص تلقائي عبر NFC / الجيل الأول (CNIE v1)';

  @override
  String get autoNfcSubtitle =>
      'كشف البطاقة وفحص البروتوكولات المدعومة دون طلب رمز CAN أو MRZ أو مسح ضوئي.';

  @override
  String get startAutoNfcBtn => 'بدء الفحص التلقائي عبر NFC';

  @override
  String get autoNfcWaitingHint =>
      'ضع البطاقة بثبات خلف الهاتف للفحص التلقائي (بدون رمز CAN أو MRZ)...';

  @override
  String get autoNfcReportTitle => 'تقرير الفحص التلقائي عبر NFC';

  @override
  String get autoNfcDiagNotIsoDep => 'بطاقة لا تدعم ISO-DEP';

  @override
  String get autoNfcDiagPaceRequired => 'CNIE v2 — يتطلب PACE (CAN أو MRZ)';

  @override
  String get autoNfcDiagBacRequired => 'بطاقة ICAO — يتطلب BAC (MRZ)';

  @override
  String get autoNfcDiagProprietaryV1 => 'CNIE v1 / تطبيق خاص بالبطاقة';

  @override
  String get autoNfcDiagPublicDg1 => 'ملف DG1 متاح للقراءة بدون مصادقة';

  @override
  String get autoNfcCredentialFreeLabel => 'مصادقة موثقة بدون رمز/باركود';

  @override
  String get autoNfcYes => 'نعم';

  @override
  String get autoNfcNo => 'لا';

  @override
  String get autoNfcRequiredLabel => 'المتطلب الرسمي أو حزمة التطوير';

  @override
  String get autoNfcTechnologiesLabel => 'تقنيات NFC';

  @override
  String get autoNfcIsoDepLabel => 'توافق ISO-DEP';

  @override
  String get autoNfcPublicInfoLabel => 'معلومات البطاقة العمومية';

  @override
  String get autoNfcCardAccessLabel => 'توفر EF.CardAccess';

  @override
  String get autoNfcProtocolsLabel => 'البروتوكولات المعلنة';

  @override
  String get autoNfcStatusWordsLabel => 'رموز الحالة (Status Words)';

  @override
  String get autoNfcCopyReportBtn => 'نسخ التقرير التشخيصي';

  @override
  String get autoNfcReportCopied =>
      'تم نسخ التقرير التشخيصي (بدون بيانات شخصية).';

  @override
  String get continueOfflineNfcBtn => 'وضع NFC بدون اتصال';

  @override
  String get offlineModeHint => 'مسح البطاقات محلياً بدون اتصال بالخادم';

  @override
  String get serverSettingsToggle => 'إعدادات الخادم';

  @override
  String get signInTooltip => 'تسجيل الدخول';
}
