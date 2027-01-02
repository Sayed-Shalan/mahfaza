import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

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
    Locale('en'),
  ];

  /// Application name shown in the app bar.
  ///
  /// In en, this message translates to:
  /// **'Mahfaza'**
  String get appTitle;

  /// No description provided for @languageMenuLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageMenuLabel;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageArabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @pinCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your PIN'**
  String get pinCreateTitle;

  /// No description provided for @pinConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm your PIN'**
  String get pinConfirmTitle;

  /// No description provided for @pinEnterTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN'**
  String get pinEnterTitle;

  /// Screen reader announcement for PIN entry progress.
  ///
  /// In en, this message translates to:
  /// **'{pinLength} digit PIN, {entered} entered'**
  String pinEntrySemantics(int pinLength, int entered);

  /// No description provided for @pinsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'PINs do not match. Try again.'**
  String get pinsDoNotMatch;

  /// No description provided for @wrongPin.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN'**
  String get wrongPin;

  /// No description provided for @unlockWithBiometrics.
  ///
  /// In en, this message translates to:
  /// **'Unlock with biometrics'**
  String get unlockWithBiometrics;

  /// No description provided for @deleteDigit.
  ///
  /// In en, this message translates to:
  /// **'Delete digit'**
  String get deleteDigit;

  /// Screen reader label for a PIN pad digit key.
  ///
  /// In en, this message translates to:
  /// **'Digit {digit}'**
  String digitKey(String digit);

  /// No description provided for @walletLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load the wallet: {error}'**
  String walletLoadError(String error);

  /// No description provided for @topUp.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get topUp;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @activity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activity;

  /// No description provided for @noTransactionsYet.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet. Top up to get started.'**
  String get noTransactionsYet;

  /// No description provided for @totalBalance.
  ///
  /// In en, this message translates to:
  /// **'Total balance'**
  String get totalBalance;

  /// Shows the mutable account holder name on the balance card.
  ///
  /// In en, this message translates to:
  /// **'Account holder: {name}'**
  String accountHolder(String name);

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Account holder'**
  String get profileTitle;

  /// No description provided for @editProfileTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit account holder'**
  String get editProfileTooltip;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Account holder updated'**
  String get profileSaved;

  /// Explains why the currency selector is disabled once the ledger has entries.
  ///
  /// In en, this message translates to:
  /// **'Fixed after the first transaction, so past amounts keep their currency.'**
  String get currencyLockedHint;

  /// No description provided for @profileSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the account holder: {error}'**
  String profileSaveFailed(String error);

  /// Title of the notice shown when a sync replaced a profile value this device held.
  ///
  /// In en, this message translates to:
  /// **'Account updated on another device'**
  String get profileConflictTitle;

  /// Names the value that is in force after a profile conflict was resolved.
  ///
  /// In en, this message translates to:
  /// **'A newer version from another device was kept, so the name on this account is now {ownerName}.'**
  String profileConflictBody(String ownerName);

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @profileSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reconcile the account profile: {error}'**
  String profileSyncFailed(String error);

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @neverSynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get neverSynced;

  /// No description provided for @lastSyncedAt.
  ///
  /// In en, this message translates to:
  /// **'Last synced {time}'**
  String lastSyncedAt(String time);

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync did not finish: {error}'**
  String syncFailed(String error);

  /// No description provided for @pullDivergedNotice.
  ///
  /// In en, this message translates to:
  /// **'The backend stored {count} entries differently than this device. Check the activity list.'**
  String pullDivergedNotice(int count);

  /// No description provided for @entryStoredDifferently.
  ///
  /// In en, this message translates to:
  /// **'The backend holds {remote}, this device has {local}'**
  String entryStoredDifferently(String remote, String local);

  /// No description provided for @uncountedEntries.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry is not counted in this balance: the backend did not accept it.} other{{count} entries are not counted in this balance: the backend did not accept them.}}'**
  String uncountedEntries(int count);

  /// No description provided for @acceptBackendAmount.
  ///
  /// In en, this message translates to:
  /// **'Use the backend\'s amount'**
  String get acceptBackendAmount;

  /// No description provided for @backendAmountAccepted.
  ///
  /// In en, this message translates to:
  /// **'The entry now matches the backend'**
  String get backendAmountAccepted;

  /// No description provided for @activityFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get activityFilterAll;

  /// No description provided for @activityFilterPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting to send'**
  String get activityFilterPending;

  /// No description provided for @activityFilterNeedsAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get activityFilterNeedsAttention;

  /// No description provided for @activityFilterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No entries match this filter'**
  String get activityFilterEmpty;

  /// No description provided for @monthFlow.
  ///
  /// In en, this message translates to:
  /// **'This month: {moneyIn} in, {moneyOut} out'**
  String monthFlow(String moneyIn, String moneyOut);

  /// No description provided for @entryCreatedAt.
  ///
  /// In en, this message translates to:
  /// **'Created {time}'**
  String entryCreatedAt(String time);

  /// No description provided for @entryUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Last changed {time}'**
  String entryUpdatedAt(String time);

  /// No description provided for @entryReplacedAmount.
  ///
  /// In en, this message translates to:
  /// **'It replaced {amount}'**
  String entryReplacedAmount(String amount);

  /// No description provided for @everythingSynced.
  ///
  /// In en, this message translates to:
  /// **'Everything is synced'**
  String get everythingSynced;

  /// No description provided for @syncSummary.
  ///
  /// In en, this message translates to:
  /// **'Synced {synced}, retrying {retried}, failed {failed}'**
  String syncSummary(int synced, int retried, int failed);

  /// No description provided for @kindTopUp.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get kindTopUp;

  /// No description provided for @kindSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get kindSent;

  /// No description provided for @kindReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get kindReceived;

  /// No description provided for @kindAdjustment.
  ///
  /// In en, this message translates to:
  /// **'Adjustment'**
  String get kindAdjustment;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get statusFailed;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @retryQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued for another attempt'**
  String get retryQueued;

  /// No description provided for @retryFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not queue another attempt'**
  String get retryFailed;

  /// No description provided for @sendMoneyTitle.
  ///
  /// In en, this message translates to:
  /// **'Send money'**
  String get sendMoneyTitle;

  /// No description provided for @availableBalance.
  ///
  /// In en, this message translates to:
  /// **'Available: {balance}'**
  String availableBalance(String balance);

  /// No description provided for @recipientLabel.
  ///
  /// In en, this message translates to:
  /// **'Recipient'**
  String get recipientLabel;

  /// No description provided for @recipientHint.
  ///
  /// In en, this message translates to:
  /// **'Who are you sending to?'**
  String get recipientHint;

  /// No description provided for @amountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amountLabel;

  /// No description provided for @noteOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get noteOptionalLabel;

  /// No description provided for @confirmTransfer.
  ///
  /// In en, this message translates to:
  /// **'Confirm transfer'**
  String get confirmTransfer;

  /// No description provided for @errorEnterRecipient.
  ///
  /// In en, this message translates to:
  /// **'Enter the recipient name'**
  String get errorEnterRecipient;

  /// No description provided for @errorInvalidAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get errorInvalidAmount;

  /// No description provided for @errorAmountPositive.
  ///
  /// In en, this message translates to:
  /// **'Amount must be greater than zero'**
  String get errorAmountPositive;

  /// No description provided for @errorInsufficientBalance.
  ///
  /// In en, this message translates to:
  /// **'Insufficient balance: you have {balance}'**
  String errorInsufficientBalance(String balance);

  /// No description provided for @errorTransferFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not record the transfer. Please try again.'**
  String get errorTransferFailed;

  /// No description provided for @confirmTopUp.
  ///
  /// In en, this message translates to:
  /// **'Confirm top up'**
  String get confirmTopUp;

  /// No description provided for @errorTopUpFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not record the top-up. Please try again.'**
  String get errorTopUpFailed;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your wallet'**
  String get setupTitle;

  /// No description provided for @ownerNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Owner name'**
  String get ownerNameLabel;

  /// No description provided for @ownerNameHint.
  ///
  /// In en, this message translates to:
  /// **'Name on the account'**
  String get ownerNameHint;

  /// No description provided for @currencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currencyLabel;

  /// No description provided for @createWallet.
  ///
  /// In en, this message translates to:
  /// **'Create wallet'**
  String get createWallet;

  /// No description provided for @errorEnterOwnerName.
  ///
  /// In en, this message translates to:
  /// **'Enter the account owner name'**
  String get errorEnterOwnerName;

  /// No description provided for @errorCreateWalletFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the wallet. Please try again.'**
  String get errorCreateWalletFailed;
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
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
