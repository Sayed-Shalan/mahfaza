// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'محفظة';

  @override
  String get languageMenuLabel => 'اللغة';

  @override
  String get languageSystem => 'لغة النظام';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get pinCreateTitle => 'أنشئ رقمك السري';

  @override
  String get pinConfirmTitle => 'أكّد رقمك السري';

  @override
  String get pinEnterTitle => 'أدخل رقمك السري';

  @override
  String pinEntrySemantics(int pinLength, int entered) {
    return 'رقم سري من $pinLength أرقام، تم إدخال $entered';
  }

  @override
  String get pinsDoNotMatch => 'الرقمان غير متطابقين. حاول مرة أخرى.';

  @override
  String get wrongPin => 'رقم سري غير صحيح';

  @override
  String get unlockWithBiometrics => 'افتح بالبصمة';

  @override
  String get deleteDigit => 'احذف رقمًا';

  @override
  String digitKey(String digit) {
    return 'الرقم $digit';
  }

  @override
  String walletLoadError(String error) {
    return 'تعذّر تحميل المحفظة: $error';
  }

  @override
  String get topUp => 'اشحن رصيدك';

  @override
  String get send => 'أرسل';

  @override
  String get activity => 'الحركات';

  @override
  String get noTransactionsYet => 'لا توجد معاملات بعد. اشحن رصيدك للبدء.';

  @override
  String get totalBalance => 'الرصيد الإجمالي';

  @override
  String accountHolder(String name) {
    return 'صاحب الحساب: $name';
  }

  @override
  String get profileTitle => 'صاحب الحساب';

  @override
  String get editProfileTooltip => 'تعديل صاحب الحساب';

  @override
  String get save => 'حفظ';

  @override
  String get profileSaved => 'تم تحديث بيانات صاحب الحساب';

  @override
  String get currencyLockedHint =>
      'ثابتة بعد أول حركة، حتى تحتفظ المبالغ السابقة بعملتها.';

  @override
  String profileSaveFailed(String error) {
    return 'تعذّر حفظ بيانات صاحب الحساب: $error';
  }

  @override
  String get profileConflictTitle => 'تم تحديث بيانات الحساب من جهاز آخر';

  @override
  String profileConflictBody(String ownerName) {
    return 'اعتُمدت نسخة أحدث من جهاز آخر، والاسم على هذا الحساب الآن: $ownerName.';
  }

  @override
  String get dismiss => 'إغلاق';

  @override
  String profileSyncFailed(String error) {
    return 'تعذّرت مطابقة بيانات الحساب: $error';
  }

  @override
  String get syncNow => 'زامن الآن';

  @override
  String get neverSynced => 'لم تتم المزامنة بعد';

  @override
  String lastSyncedAt(String time) {
    return 'آخر مزامنة: $time';
  }

  @override
  String syncFailed(String error) {
    return 'لم تكتمل المزامنة: $error';
  }

  @override
  String pullDivergedNotice(int count) {
    return 'خزّن الخادم $count من المدخلات بصيغة مختلفة عن هذا الجهاز. راجع قائمة النشاط.';
  }

  @override
  String entryStoredDifferently(String remote, String local) {
    return 'يحتفظ الخادم بـ $remote، بينما يحتفظ هذا الجهاز بـ $local';
  }

  @override
  String uncountedEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مدخلًا غير محسوب في هذا الرصيد: لم يقبلها الخادم.',
      few: '$count مدخلات غير محسوبة في هذا الرصيد: لم يقبلها الخادم.',
      two: 'مدخلان غير محسوبين في هذا الرصيد: لم يقبلهما الخادم.',
      one: 'مدخل واحد غير محسوب في هذا الرصيد: لم يقبله الخادم.',
    );
    return '$_temp0';
  }

  @override
  String get acceptBackendAmount => 'استخدم المبلغ المسجل في الخادم';

  @override
  String get backendAmountAccepted => 'أصبح المدخل مطابقًا للخادم';

  @override
  String get activityFilterAll => 'الكل';

  @override
  String get activityFilterPending => 'بانتظار الإرسال';

  @override
  String get activityFilterNeedsAttention => 'تحتاج مراجعة';

  @override
  String get activityFilterEmpty => 'لا توجد مدخلات مطابقة لهذا التصفية';

  @override
  String monthFlow(String moneyIn, String moneyOut) {
    return 'هذا الشهر: $moneyIn وارد، $moneyOut صادر';
  }

  @override
  String entryCreatedAt(String time) {
    return 'أُنشئ في $time';
  }

  @override
  String entryUpdatedAt(String time) {
    return 'آخر تغيير $time';
  }

  @override
  String entryReplacedAmount(String amount) {
    return 'استبدل $amount';
  }

  @override
  String get everythingSynced => 'كل شيء متزامن';

  @override
  String syncSummary(int synced, int retried, int failed) {
    return 'تمت مزامنة $synced، إعادة محاولة $retried، فشل $failed';
  }

  @override
  String get kindTopUp => 'شحن رصيد';

  @override
  String get kindSent => 'مُرسل';

  @override
  String get kindReceived => 'مستلم';

  @override
  String get kindAdjustment => 'تسوية';

  @override
  String get statusPending => 'قيد الانتظار';

  @override
  String get statusFailed => 'فشل';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get retryQueued => 'تمت الجدولة لمحاولة أخرى';

  @override
  String get retryFailed => 'تعذّرت جدولة محاولة أخرى';

  @override
  String get sendMoneyTitle => 'أرسل أموالًا';

  @override
  String availableBalance(String balance) {
    return 'المتاح: $balance';
  }

  @override
  String get recipientLabel => 'المستلم';

  @override
  String get recipientHint => 'لمن ترسل؟';

  @override
  String get amountLabel => 'المبلغ';

  @override
  String get noteOptionalLabel => 'ملاحظة (اختياري)';

  @override
  String get confirmTransfer => 'تأكيد التحويل';

  @override
  String get errorEnterRecipient => 'أدخل اسم المستلم';

  @override
  String get errorInvalidAmount => 'أدخل مبلغًا صالحًا';

  @override
  String get errorAmountPositive => 'يجب أن يكون المبلغ أكبر من صفر';

  @override
  String errorInsufficientBalance(String balance) {
    return 'رصيد غير كافٍ: لديك $balance';
  }

  @override
  String get errorTransferFailed => 'تعذّر تسجيل التحويل. حاول مرة أخرى.';

  @override
  String get confirmTopUp => 'تأكيد الشحن';

  @override
  String get errorTopUpFailed => 'تعذّر تسجيل الشحن. حاول مرة أخرى.';

  @override
  String get setupTitle => 'أعدّ محفظتك';

  @override
  String get ownerNameLabel => 'اسم المالك';

  @override
  String get ownerNameHint => 'الاسم على الحساب';

  @override
  String get currencyLabel => 'العملة';

  @override
  String get createWallet => 'أنشئ المحفظة';

  @override
  String get errorEnterOwnerName => 'أدخل اسم مالك الحساب';

  @override
  String get errorCreateWalletFailed => 'تعذّر إنشاء المحفظة. حاول مرة أخرى.';
}
