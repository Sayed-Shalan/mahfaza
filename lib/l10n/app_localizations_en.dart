// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Mahfaza';

  @override
  String get languageMenuLabel => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get pinCreateTitle => 'Create your PIN';

  @override
  String get pinConfirmTitle => 'Confirm your PIN';

  @override
  String get pinEnterTitle => 'Enter your PIN';

  @override
  String pinEntrySemantics(int pinLength, int entered) {
    return '$pinLength digit PIN, $entered entered';
  }

  @override
  String get pinsDoNotMatch => 'PINs do not match. Try again.';

  @override
  String get wrongPin => 'Wrong PIN';

  @override
  String get unlockWithBiometrics => 'Unlock with biometrics';

  @override
  String get deleteDigit => 'Delete digit';

  @override
  String digitKey(String digit) {
    return 'Digit $digit';
  }

  @override
  String walletLoadError(String error) {
    return 'Could not load the wallet: $error';
  }

  @override
  String get topUp => 'Top up';

  @override
  String get send => 'Send';

  @override
  String get activity => 'Activity';

  @override
  String get noTransactionsYet => 'No transactions yet. Top up to get started.';

  @override
  String get totalBalance => 'Total balance';

  @override
  String accountHolder(String name) {
    return 'Account holder: $name';
  }

  @override
  String get profileTitle => 'Account holder';

  @override
  String get editProfileTooltip => 'Edit account holder';

  @override
  String get save => 'Save';

  @override
  String get profileSaved => 'Account holder updated';

  @override
  String get currencyLockedHint =>
      'Fixed after the first transaction, so past amounts keep their currency.';

  @override
  String profileSaveFailed(String error) {
    return 'Could not save the account holder: $error';
  }

  @override
  String get profileConflictTitle => 'Account updated on another device';

  @override
  String profileConflictBody(String ownerName) {
    return 'A newer version from another device was kept, so the name on this account is now $ownerName.';
  }

  @override
  String get dismiss => 'Dismiss';

  @override
  String profileSyncFailed(String error) {
    return 'Could not reconcile the account profile: $error';
  }

  @override
  String get syncNow => 'Sync now';

  @override
  String get neverSynced => 'Not synced yet';

  @override
  String lastSyncedAt(String time) {
    return 'Last synced $time';
  }

  @override
  String syncFailed(String error) {
    return 'Sync did not finish: $error';
  }

  @override
  String pullDivergedNotice(int count) {
    return 'The backend stored $count entries differently than this device. Check the activity list.';
  }

  @override
  String entryStoredDifferently(String remote, String local) {
    return 'The backend holds $remote, this device has $local';
  }

  @override
  String uncountedEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count entries are not counted in this balance: the backend did not accept them.',
      one:
          '1 entry is not counted in this balance: the backend did not accept it.',
    );
    return '$_temp0';
  }

  @override
  String get acceptBackendAmount => 'Use the backend\'s amount';

  @override
  String get backendAmountAccepted => 'The entry now matches the backend';

  @override
  String get activityFilterAll => 'All';

  @override
  String get activityFilterPending => 'Waiting to send';

  @override
  String get activityFilterNeedsAttention => 'Needs attention';

  @override
  String get activityFilterEmpty => 'No entries match this filter';

  @override
  String monthFlow(String moneyIn, String moneyOut) {
    return 'This month: $moneyIn in, $moneyOut out';
  }

  @override
  String entryCreatedAt(String time) {
    return 'Created $time';
  }

  @override
  String entryUpdatedAt(String time) {
    return 'Last changed $time';
  }

  @override
  String entryReplacedAmount(String amount) {
    return 'It replaced $amount';
  }

  @override
  String get everythingSynced => 'Everything is synced';

  @override
  String syncSummary(int synced, int retried, int failed) {
    return 'Synced $synced, retrying $retried, failed $failed';
  }

  @override
  String get kindTopUp => 'Top up';

  @override
  String get kindSent => 'Sent';

  @override
  String get kindReceived => 'Received';

  @override
  String get kindAdjustment => 'Adjustment';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusFailed => 'Failed';

  @override
  String get retry => 'Retry';

  @override
  String get retryQueued => 'Queued for another attempt';

  @override
  String get retryFailed => 'Could not queue another attempt';

  @override
  String get sendMoneyTitle => 'Send money';

  @override
  String availableBalance(String balance) {
    return 'Available: $balance';
  }

  @override
  String get recipientLabel => 'Recipient';

  @override
  String get recipientHint => 'Who are you sending to?';

  @override
  String get amountLabel => 'Amount';

  @override
  String get noteOptionalLabel => 'Note (optional)';

  @override
  String get confirmTransfer => 'Confirm transfer';

  @override
  String get errorEnterRecipient => 'Enter the recipient name';

  @override
  String get errorInvalidAmount => 'Enter a valid amount';

  @override
  String get errorAmountPositive => 'Amount must be greater than zero';

  @override
  String errorInsufficientBalance(String balance) {
    return 'Insufficient balance: you have $balance';
  }

  @override
  String get errorTransferFailed =>
      'Could not record the transfer. Please try again.';

  @override
  String get confirmTopUp => 'Confirm top up';

  @override
  String get errorTopUpFailed =>
      'Could not record the top-up. Please try again.';

  @override
  String get setupTitle => 'Set up your wallet';

  @override
  String get ownerNameLabel => 'Owner name';

  @override
  String get ownerNameHint => 'Name on the account';

  @override
  String get currencyLabel => 'Currency';

  @override
  String get createWallet => 'Create wallet';

  @override
  String get errorEnterOwnerName => 'Enter the account owner name';

  @override
  String get errorCreateWalletFailed =>
      'Could not create the wallet. Please try again.';
}
