import 'package:flutter/material.dart';

/// Manual localization (no codegen step needed at build time).
/// Arabic is fully RTL via [Directionality] from the locale.
class AppLocalizations {
  AppLocalizations(this.locale);
  final Locale locale;

  static const supportedLocales = [Locale('en'), Locale('ar')];

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations)!;

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  bool get isArabic => locale.languageCode == 'ar';

  String _t(String key) => (isArabic ? _ar : _en)[key] ?? _en[key] ?? key;

  String get appName => _t('appName');
  String get tagline => _t('tagline');
  String get skip => _t('skip');
  String get next => _t('next');
  String get getStarted => _t('getStarted');
  String get home => _t('home');
  String get downloads => _t('downloads');
  String get library => _t('library');
  String get settings => _t('settings');
  String get pasteUrlHint => _t('pasteUrlHint');
  String get paste => _t('paste');
  String get analyze => _t('analyze');
  String get supportedPlatforms => _t('supportedPlatforms');
  String get recentDownloads => _t('recentDownloads');
  String get seeAll => _t('seeAll');
  String get noDownloadsYet => _t('noDownloadsYet');
  String get noDownloadsHint => _t('noDownloadsHint');
  String get premiumTitle => _t('premiumTitle');
  String get premiumSubtitle => _t('premiumSubtitle');
  String get upgrade => _t('upgrade');
  String get analyzing => _t('analyzing');
  String get analysisFailed => _t('analysisFailed');
  String get retry => _t('retry');
  String get download => _t('download');
  String get queuedForDownload => _t('queuedForDownload');
  String get videoFormats => _t('videoFormats');
  String get audioOnly => _t('audioOnly');
  String get limitationTitle => _t('limitationTitle');
  String get officialGuidance => _t('officialGuidance');
  String get active => _t('active');
  String get history => _t('history');
  String get pause => _t('pause');
  String get resume => _t('resume');
  String get cancel => _t('cancel');
  String get delete => _t('delete');
  String get share => _t('share');
  String get open => _t('open');
  String get play => _t('play');
  String get favorites => _t('favorites');
  String get all => _t('all');
  String get videos => _t('videos');
  String get music => _t('music');
  String get searchHint => _t('searchHint');
  String get sortByDate => _t('sortByDate');
  String get sortByName => _t('sortByName');
  String get sortBySize => _t('sortBySize');
  String get rename => _t('rename');
  String get info => _t('info');
  String get close => _t('close');
  String get save => _t('save');
  String get appearance => _t('appearance');
  String get dark => _t('dark');
  String get light => _t('light');
  String get system => _t('system');
  String get language => _t('language');
  String get english => _t('english');
  String get arabic => _t('arabic');
  String get wifiOnly => _t('wifiOnly');
  String get wifiOnlyDesc => _t('wifiOnlyDesc');
  String get downloadFolder => _t('downloadFolder');
  String get storage => _t('storage');
  String get storageDesc => _t('storageDesc');
  String get privacyPolicy => _t('privacyPolicy');
  String get terms => _t('terms');
  String get help => _t('help');
  String get about => _t('about');
  String get developer => _t('developer');
  String get contact => _t('contact');
  String get appVersionLabel => _t('appVersionLabel');
  String get contactCopied => _t('contactCopied');
  String get version => _t('version');
  String get notifications => _t('notifications');
  String get notificationsDesc => _t('notificationsDesc');
  String get restorePurchases => _t('restorePurchases');
  String get monthly => _t('monthly');
  String get annual => _t('annual');
  String get bestValue => _t('bestValue');
  String get free => _t('free');
  String get premium => _t('premium');
  String get choosePlan => _t('choosePlan');
  String get pendingVerification => _t('pendingVerification');
  String get storeUnavailable => _t('storeUnavailable');
  String get loadingPlans => _t('loadingPlans');
  String get premiumActive => _t('premiumActive');
  String get clipboardTitle => _t('clipboardTitle');
  String get clipboardBody => _t('clipboardBody');
  String get analyzeNow => _t('analyzeNow');
  String get notNow => _t('notNow');
  String get invalidUrl => _t('invalidUrl');
  String get clipboardEmpty => _t('clipboardEmpty');
  String get fileNotFound => _t('fileNotFound');
  String get renamed => _t('renamed');
  String get deleted => _t('deleted');
  String get deleteConfirm => _t('deleteConfirm');
  String get deleteFileToo => _t('deleteFileToo');
  String get unknownSize => _t('unknownSize');
  String get eta => _t('eta');
  String get source => _t('source');
  String get size => _t('size');
  String get date => _t('date');
  String get path => _t('path');
  String get clearCompleted => _t('clearCompleted');
  String get usedByDownloads => _t('usedByDownloads');
  String get filesCount => _t('filesCount');
  String get noResults => _t('noResults');
  String get wifiBlockedTitle => _t('wifiBlockedTitle');
  String get wifiBlockedBody => _t('wifiBlockedBody');
  String get downloadAnyway => _t('downloadAnyway');
  String get onboard1Title => _t('onboard1Title');
  String get onboard1Body => _t('onboard1Body');
  String get onboard2Title => _t('onboard2Title');
  String get onboard2Body => _t('onboard2Body');
  String get onboard3Title => _t('onboard3Title');
  String get onboard3Body => _t('onboard3Body');
  String get rightsNotice => _t('rightsNotice');

  String get fmFiles => _t('fmFiles');
  String get fmImages => _t('fmImages');
  String get fmDocuments => _t('fmDocuments');
  String get fmOther => _t('fmOther');
  String get fmStorageAnalysis => _t('fmStorageAnalysis');
  String get fmSafeFolder => _t('fmSafeFolder');
  String get fmBrowse => _t('fmBrowse');
  String get fmAppDownloads => _t('fmAppDownloads');
  String get fmAppDocuments => _t('fmAppDocuments');
  String get fmExternalStorage => _t('fmExternalStorage');
  String get fmSearchFiles => _t('fmSearchFiles');
  String get fmSortName => _t('fmSortName');
  String get fmSortSize => _t('fmSortSize');
  String get fmSortDate => _t('fmSortDate');
  String get fmAscending => _t('fmAscending');
  String get fmDescending => _t('fmDescending');
  String get fmGridView => _t('fmGridView');
  String get fmListView => _t('fmListView');
  String get fmMove => _t('fmMove');
  String get fmCopy => _t('fmCopy');
  String get fmDetails => _t('fmDetails');
  String get fmSendToScheduler => _t('fmSendToScheduler');
  String get fmAddFavorite => _t('fmAddFavorite');
  String get fmRemoveFavorite => _t('fmRemoveFavorite');
  String get fmMoveToSafe => _t('fmMoveToSafe');
  String get fmMoveOutSafe => _t('fmMoveOutSafe');
  String get fmSelect => _t('fmSelect');
  String get fmSelected => _t('fmSelected');
  String get fmDeleteSelectedConfirm => _t('fmDeleteSelectedConfirm');
  String get fmDeleteConfirmBody => _t('fmDeleteConfirmBody');
  String get fmChooseFolder => _t('fmChooseFolder');
  String get fmChooseHere => _t('fmChooseHere');
  String get fmNewName => _t('fmNewName');
  String get fmModified => _t('fmModified');
  String get fmType => _t('fmType');
  String get fmOperationFailed => _t('fmOperationFailed');
  String get fmDone => _t('fmDone');
  String get fmMediaPermissionTitle => _t('fmMediaPermissionTitle');
  String get fmMediaPermissionBody => _t('fmMediaPermissionBody');
  String get fmGrantPermission => _t('fmGrantPermission');
  String get fmOpenSettings => _t('fmOpenSettings');
  String get fmMediaLimited => _t('fmMediaLimited');
  String get fmTotalUsed => _t('fmTotalUsed');
  String get fmLargestFiles => _t('fmLargestFiles');
  String get fmDuplicates => _t('fmDuplicates');
  String get fmFindDuplicates => _t('fmFindDuplicates');
  String get fmScanning => _t('fmScanning');
  String get fmNoDuplicates => _t('fmNoDuplicates');
  String get fmWasted => _t('fmWasted');
  String get fmKeepOneDeleteRest => _t('fmKeepOneDeleteRest');
  String get fmCleanup => _t('fmCleanup');
  String get fmCleanupLarge => _t('fmCleanupLarge');
  String get fmCleanupOldDownloads => _t('fmCleanupOldDownloads');
  String get fmCleanupTemp => _t('fmCleanupTemp');
  String get fmCleanupEmptyFolders => _t('fmCleanupEmptyFolders');
  String get fmDeleteAllInSection => _t('fmDeleteAllInSection');
  String get fmNoCleanup => _t('fmNoCleanup');
  String get fmSetPin => _t('fmSetPin');
  String get fmEnterPin => _t('fmEnterPin');
  String get fmChangePin => _t('fmChangePin');
  String get fmCurrentPin => _t('fmCurrentPin');
  String get fmNewPin => _t('fmNewPin');
  String get fmConfirmPin => _t('fmConfirmPin');
  String get fmPinMismatch => _t('fmPinMismatch');
  String get fmPinTooShort => _t('fmPinTooShort');
  String get fmPinWrong => _t('fmPinWrong');
  String get fmUnlock => _t('fmUnlock');
  String get fmLock => _t('fmLock');
  String get fmSafeHonestNote => _t('fmSafeHonestNote');
  String get fmSafeEmpty => _t('fmSafeEmpty');
  String get fmScopedNote => _t('fmScopedNote');
  String get fmEmptyFolder => _t('fmEmptyFolder');
  String get fmUp => _t('fmUp');

  // On-device download engine + share handling
  String get downloaderEngine => _t('downloaderEngine');
  String get engineVersionLabel => _t('engineVersionLabel');
  String get engineVersionUnknown => _t('engineVersionUnknown');
  String get updateEngine => _t('updateEngine');
  String get updateEngineDesc => _t('updateEngineDesc');
  String get engineUpdating => _t('engineUpdating');
  String get engineUpdated => _t('engineUpdated');
  String get engineUpToDate => _t('engineUpToDate');
  String get engineUpdateFailed => _t('engineUpdateFailed');
  String get autoShareDownload => _t('autoShareDownload');
  String get autoShareDownloadDesc => _t('autoShareDownloadDesc');
  String get shareDownloadStarted => _t('shareDownloadStarted');
  String get shareAnalysisFailed => _t('shareAnalysisFailed');

  String statusLabel(String status) => _t('status_$status');
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales.any(
    (l) => l.languageCode == locale.languageCode,
  );

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  bool get isRtl => Directionality.of(this) == TextDirection.rtl;
}

const _en = <String, String>{
  'appName': 'Media Downloader Pro',
  'tagline':
      'Save media you own or have rights to — fast, in the quality you choose.',
  'skip': 'Skip',
  'next': 'Next',
  'getStarted': 'Get started',
  'home': 'Home',
  'downloads': 'Downloads',
  'library': 'Library',
  'settings': 'Settings',
  'pasteUrlHint': 'Paste a media URL here…',
  'paste': 'Paste',
  'analyze': 'Analyze',
  'supportedPlatforms': 'Supported platforms',
  'recentDownloads': 'Recent downloads',
  'seeAll': 'See all',
  'noDownloadsYet': 'No downloads yet',
  'noDownloadsHint': 'Paste a link above and tap Analyze to get started.',
  'premiumTitle': 'Go Premium',
  'premiumSubtitle':
      'No ads, faster queue, batch downloads and priority support.',
  'upgrade': 'Upgrade',
  'analyzing': 'Analyzing link…',
  'analysisFailed': 'Could not analyze this link',
  'retry': 'Retry',
  'download': 'Download',
  'queuedForDownload': 'Added to download queue',
  'videoFormats': 'Video formats',
  'audioOnly': 'Audio only',
  'limitationTitle': 'Direct download not available',
  'officialGuidance': 'Official way to save this content',
  'active': 'Active',
  'history': 'History',
  'pause': 'Pause',
  'resume': 'Resume',
  'cancel': 'Cancel',
  'delete': 'Delete',
  'share': 'Share',
  'open': 'Open',
  'play': 'Play',
  'favorites': 'Favorites',
  'all': 'All',
  'videos': 'Videos',
  'music': 'Music',
  'searchHint': 'Search your library…',
  'sortByDate': 'Newest first',
  'sortByName': 'Name A–Z',
  'sortBySize': 'Largest first',
  'rename': 'Rename',
  'info': 'Info',
  'close': 'Close',
  'save': 'Save',
  'appearance': 'Appearance',
  'dark': 'Dark',
  'light': 'Light',
  'system': 'System',
  'language': 'Language',
  'english': 'English',
  'arabic': 'العربية',
  'wifiOnly': 'Download on Wi-Fi only',
  'wifiOnlyDesc': 'Ask before downloading on mobile data.',
  'downloadFolder': 'Download folder',
  'storage': 'Storage management',
  'storageDesc': 'See space used by your downloads.',
  'privacyPolicy': 'Privacy policy',
  'terms': 'Terms of use',
  'help': 'Help & troubleshooting',
  'about': 'About',
  'developer': 'Developer',
  'contact': 'Contact',
  'appVersionLabel': 'App version',
  'contactCopied': 'Email address copied',
  'version': 'Version 1.0.0',
  'notifications': 'Download notifications',
  'notificationsDesc': 'Allow notifications for download progress.',
  'restorePurchases': 'Restore purchases',
  'monthly': 'Monthly',
  'annual': 'Annual',
  'bestValue': 'Best value',
  'free': 'Free',
  'premium': 'Premium',
  'choosePlan': 'Choose your plan',
  'pendingVerification': 'Purchase received. Premium activates after our server verifies it with Google Play — this can take a moment.',
  'storeUnavailable': 'Google Play Billing is unavailable or the plans are not configured yet. Check your connection and try again later.',
  'loadingPlans': 'Loading plans from Google Play…',
  'premiumActive': 'Premium is active on this account.',
  'clipboardTitle': 'Link detected',
  'clipboardBody': 'We found a media link in your clipboard. Analyze it now?',
  'analyzeNow': 'Analyze now',
  'notNow': 'Not now',
  'invalidUrl': 'Please enter a valid http(s) URL.',
  'clipboardEmpty': 'Clipboard is empty or has no text.',
  'fileNotFound': 'File not found on this device.',
  'renamed': 'Renamed',
  'deleted': 'Deleted',
  'deleteConfirm': 'Delete this item?',
  'deleteFileToo': 'Also delete the file from the device',
  'unknownSize': 'Unknown size',
  'eta': 'ETA',
  'source': 'Source',
  'size': 'Size',
  'date': 'Date',
  'path': 'Path',
  'clearCompleted': 'Delete all completed downloads',
  'usedByDownloads': 'Used by downloads',
  'filesCount': 'files',
  'noResults': 'Nothing here yet.',
  'wifiBlockedTitle': 'Wi-Fi only is on',
  'wifiBlockedBody':
      'You are not on Wi-Fi. Downloading now will use mobile data.',
  'downloadAnyway': 'Download anyway',
  'onboard1Title': 'Paste any supported link',
  'onboard1Body':
      'Copy a link, paste it here, and we detect the platform automatically.',
  'onboard2Title': 'Pick your quality',
  'onboard2Body': 'Choose video resolution or audio-only, see the file size before you download.',
  'onboard3Title': 'Your library, organized',
  'onboard3Body':
      'Play, share, favorite and manage everything you saved in one place.',
  'rightsNotice': 'Only download content you own or have permission to save. Some platforms restrict direct downloads; in those cases we show the official way to save.',
  'fmFiles': 'Files',
  'fmImages': 'Images',
  'fmDocuments': 'Documents',
  'fmOther': 'Other',
  'fmStorageAnalysis': 'Storage analysis',
  'fmSafeFolder': 'Safe folder',
  'fmBrowse': 'Browse folders',
  'fmAppDownloads': 'App downloads',
  'fmAppDocuments': 'App documents',
  'fmExternalStorage': 'App external storage',
  'fmSearchFiles': 'Search files by name…',
  'fmSortName': 'Name',
  'fmSortSize': 'Size',
  'fmSortDate': 'Date',
  'fmAscending': 'Ascending',
  'fmDescending': 'Descending',
  'fmGridView': 'Grid view',
  'fmListView': 'List view',
  'fmMove': 'Move',
  'fmCopy': 'Copy',
  'fmDetails': 'Details',
  'fmSendToScheduler': 'Send to scheduler',
  'fmAddFavorite': 'Add to favorites',
  'fmRemoveFavorite': 'Remove from favorites',
  'fmMoveToSafe': 'Move to safe folder',
  'fmMoveOutSafe': 'Move out to downloads',
  'fmSelect': 'Select',
  'fmSelected': 'selected',
  'fmDeleteSelectedConfirm':
      'Delete the selected items? This cannot be undone.',
  'fmDeleteConfirmBody':
      'This permanently deletes the file from the device. Continue?',
  'fmChooseFolder': 'Choose destination folder',
  'fmChooseHere': 'Move/copy here',
  'fmNewName': 'New name',
  'fmModified': 'Modified',
  'fmType': 'Type',
  'fmOperationFailed': 'That operation failed. The file may be outside the storage this app is allowed to change.',
  'fmDone': 'Done',
  'fmMediaPermissionTitle': 'Media permission needed',
  'fmMediaPermissionBody': 'To show videos, photos and music from across your device, Android needs your permission. Files inside this app are shown either way.',
  'fmGrantPermission': 'Grant permission',
  'fmOpenSettings': 'Open settings',
  'fmMediaLimited': 'Limited access: only the media you selected is visible.',
  'fmTotalUsed': 'Used by files this app can see',
  'fmLargestFiles': 'Largest files',
  'fmDuplicates': 'Duplicate files',
  'fmFindDuplicates': 'Find duplicates',
  'fmScanning': 'Scanning…',
  'fmNoDuplicates': 'No duplicates found.',
  'fmWasted': 'wasted',
  'fmKeepOneDeleteRest': 'Keep one, delete the rest',
  'fmCleanup': 'Cleanup suggestions',
  'fmCleanupLarge': 'Large files (100 MB+)',
  'fmCleanupOldDownloads': 'Old downloads (90+ days)',
  'fmCleanupTemp': 'Unfinished download temp files (.part)',
  'fmCleanupEmptyFolders': 'Empty folders',
  'fmDeleteAllInSection': 'Delete all in this section',
  'fmNoCleanup': 'Nothing to clean up. Nice.',
  'fmSetPin': 'Set a PIN for the safe folder',
  'fmEnterPin': 'Enter your PIN',
  'fmChangePin': 'Change PIN',
  'fmCurrentPin': 'Current PIN',
  'fmNewPin': 'New PIN (4+ digits)',
  'fmConfirmPin': 'Confirm PIN',
  'fmPinMismatch': 'PINs do not match.',
  'fmPinTooShort': 'PIN must be at least 4 digits.',
  'fmPinWrong': 'Wrong PIN.',
  'fmUnlock': 'Unlock',
  'fmLock': 'Lock',
  'fmSafeHonestNote': 'This is an app-level lock, not encryption. Files are moved into this app\'s private folder, which other apps cannot read, and the PIN gates opening them here. Anyone with access to this app\'s data (for example on a rooted device) could still read them. If you forget the PIN, there is no recovery.',
  'fmSafeEmpty': 'The safe folder is empty. Move a file here from its menu.',
  'fmScopedNote': 'Android scoped storage: this app can browse its own folders and, with your permission, device media. It cannot browse other apps\' private folders.',
  'fmEmptyFolder': 'This folder is empty.',
  'fmUp': 'Up one level',
  'downloaderEngine': 'Downloader engine',
  'engineVersionLabel': 'yt-dlp version',
  'engineVersionUnknown': 'Unknown',
  'updateEngine': 'Update downloader',
  'updateEngineDesc':
      'Downloads the latest yt-dlp. Use it when a site stops working.',
  'engineUpdating': 'Updating…',
  'engineUpdated': 'Downloader updated',
  'engineUpToDate': 'Already up to date',
  'engineUpdateFailed':
      'Could not update the downloader. Check the connection and try again.',
  'autoShareDownload': 'Download automatically on share',
  'autoShareDownloadDesc': 'When you share a link into the app, the best quality starts downloading right away.',
  'shareDownloadStarted': 'Reading the shared link…',
  'shareAnalysisFailed': 'Could not read that link',

  'status_queued': 'Queued',
  'status_downloading': 'Downloading',
  'status_paused': 'Paused',
  'status_completed': 'Completed',
  'status_failed': 'Failed',
  'status_canceled': 'Canceled',
};

const _ar = <String, String>{
  'appName': 'Media Downloader Pro',
  'tagline': 'احفظ الوسائط التي تملكها أو لديك حق حفظها — بسرعة وبالجودة التي تختارها.',
  'skip': 'تخطي',
  'next': 'التالي',
  'getStarted': 'ابدأ الآن',
  'home': 'الرئيسية',
  'downloads': 'التنزيلات',
  'library': 'المكتبة',
  'settings': 'الإعدادات',
  'pasteUrlHint': 'الصق رابط الوسائط هنا…',
  'paste': 'لصق',
  'analyze': 'تحليل',
  'supportedPlatforms': 'المنصات المدعومة',
  'recentDownloads': 'أحدث التنزيلات',
  'seeAll': 'عرض الكل',
  'noDownloadsYet': 'لا توجد تنزيلات بعد',
  'noDownloadsHint': 'الصق رابطًا في الأعلى واضغط «تحليل» للبدء.',
  'premiumTitle': 'اشترك في Premium',
  'premiumSubtitle':
      'بدون إعلانات، قائمة انتظار أسرع، تنزيلات جماعية ودعم أولوية.',
  'upgrade': 'ترقية',
  'analyzing': 'جارٍ تحليل الرابط…',
  'analysisFailed': 'تعذّر تحليل هذا الرابط',
  'retry': 'إعادة المحاولة',
  'download': 'تنزيل',
  'queuedForDownload': 'تمت الإضافة إلى قائمة التنزيل',
  'videoFormats': 'صيغ الفيديو',
  'audioOnly': 'صوت فقط',
  'limitationTitle': 'التنزيل المباشر غير متاح',
  'officialGuidance': 'الطريقة الرسمية لحفظ هذا المحتوى',
  'active': 'جارية',
  'history': 'السجل',
  'pause': 'إيقاف مؤقت',
  'resume': 'استئناف',
  'cancel': 'إلغاء',
  'delete': 'حذف',
  'share': 'مشاركة',
  'open': 'فتح',
  'play': 'تشغيل',
  'favorites': 'المفضلة',
  'all': 'الكل',
  'videos': 'فيديو',
  'music': 'موسيقى',
  'searchHint': 'ابحث في مكتبتك…',
  'sortByDate': 'الأحدث أولًا',
  'sortByName': 'الاسم أ–ي',
  'sortBySize': 'الأكبر أولًا',
  'rename': 'إعادة تسمية',
  'info': 'معلومات',
  'close': 'إغلاق',
  'save': 'حفظ',
  'appearance': 'المظهر',
  'dark': 'داكن',
  'light': 'فاتح',
  'system': 'حسب النظام',
  'language': 'اللغة',
  'english': 'English',
  'arabic': 'العربية',
  'wifiOnly': 'التنزيل عبر Wi-Fi فقط',
  'wifiOnlyDesc': 'السؤال قبل التنزيل عبر بيانات الهاتف.',
  'downloadFolder': 'مجلد التنزيل',
  'storage': 'إدارة التخزين',
  'storageDesc': 'اعرف المساحة التي تستخدمها تنزيلاتك.',
  'privacyPolicy': 'سياسة الخصوصية',
  'terms': 'شروط الاستخدام',
  'help': 'المساعدة واستكشاف الأخطاء',
  'about': 'حول التطبيق',
  'developer': 'المطوّر',
  'contact': 'للتواصل',
  'appVersionLabel': 'إصدار التطبيق',
  'contactCopied': 'تم نسخ الإيميل',
  'version': 'الإصدار 1.0.0',
  'notifications': 'إشعارات التنزيل',
  'notificationsDesc': 'السماح بالإشعارات لتقدّم التنزيل.',
  'restorePurchases': 'استعادة المشتريات',
  'monthly': 'شهري',
  'annual': 'سنوي',
  'bestValue': 'أفضل قيمة',
  'free': 'مجاني',
  'premium': 'Premium',
  'choosePlan': 'اختر خطتك',
  'pendingVerification': 'تم استلام الشراء. يتم تفعيل Premium بعد تحقق خادمنا منه مع Google Play — قد يستغرق ذلك لحظات.',
  'storeUnavailable': 'خدمة Google Play Billing غير متاحة أو الخطط غير مُعدّة بعد. تحقق من الاتصال وحاول لاحقًا.',
  'loadingPlans': 'جارٍ تحميل الخطط من Google Play…',
  'premiumActive': 'اشتراك Premium مفعّل على هذا الحساب.',
  'clipboardTitle': 'تم اكتشاف رابط',
  'clipboardBody': 'وجدنا رابط وسائط في الحافظة. هل تريد تحليله الآن؟',
  'analyzeNow': 'حلّل الآن',
  'notNow': 'ليس الآن',
  'invalidUrl': 'من فضلك أدخل رابط http(s) صحيحًا.',
  'clipboardEmpty': 'الحافظة فارغة أو لا تحتوي على نص.',
  'fileNotFound': 'الملف غير موجود على هذا الجهاز.',
  'renamed': 'تمت إعادة التسمية',
  'deleted': 'تم الحذف',
  'deleteConfirm': 'حذف هذا العنصر؟',
  'deleteFileToo': 'حذف الملف أيضًا من الجهاز',
  'unknownSize': 'حجم غير معروف',
  'eta': 'الوقت المتبقي',
  'source': 'المصدر',
  'size': 'الحجم',
  'date': 'التاريخ',
  'path': 'المسار',
  'clearCompleted': 'حذف كل التنزيلات المكتملة',
  'usedByDownloads': 'المساحة المستخدمة بالتنزيلات',
  'filesCount': 'ملف',
  'noResults': 'لا يوجد شيء هنا بعد.',
  'wifiBlockedTitle': 'وضع Wi-Fi فقط مفعّل',
  'wifiBlockedBody':
      'أنت غير متصل بـ Wi-Fi. التنزيل الآن سيستخدم بيانات الهاتف.',
  'downloadAnyway': 'التنزيل على أي حال',
  'onboard1Title': 'الصق أي رابط مدعوم',
  'onboard1Body': 'انسخ رابطًا والصقه هنا، وسنكتشف المنصة تلقائيًا.',
  'onboard2Title': 'اختر الجودة',
  'onboard2Body': 'اختر دقة الفيديو أو الصوت فقط، واعرف حجم الملف قبل التنزيل.',
  'onboard3Title': 'مكتبتك منظمة',
  'onboard3Body': 'شغّل وشارك وأضف للمفضلة وأدر كل ما حفظته في مكان واحد.',
  'rightsNotice': 'نزّل فقط المحتوى الذي تملكه أو لديك إذن بحفظه. بعض المنصات تقيّد التنزيل المباشر؛ وفي تلك الحالات نعرض الطريقة الرسمية للحفظ.',
  'fmFiles': 'الملفات',
  'fmImages': 'صور',
  'fmDocuments': 'مستندات',
  'fmOther': 'أخرى',
  'fmStorageAnalysis': 'تحليل التخزين',
  'fmSafeFolder': 'المجلد الآمن',
  'fmBrowse': 'تصفح المجلدات',
  'fmAppDownloads': 'تنزيلات التطبيق',
  'fmAppDocuments': 'مستندات التطبيق',
  'fmExternalStorage': 'تخزين التطبيق الخارجي',
  'fmSearchFiles': 'ابحث عن ملف بالاسم…',
  'fmSortName': 'الاسم',
  'fmSortSize': 'الحجم',
  'fmSortDate': 'التاريخ',
  'fmAscending': 'تصاعدي',
  'fmDescending': 'تنازلي',
  'fmGridView': 'عرض شبكي',
  'fmListView': 'عرض قائمة',
  'fmMove': 'نقل',
  'fmCopy': 'نسخ',
  'fmDetails': 'التفاصيل',
  'fmSendToScheduler': 'إرسال إلى المجدول',
  'fmAddFavorite': 'إضافة إلى المفضلة',
  'fmRemoveFavorite': 'إزالة من المفضلة',
  'fmMoveToSafe': 'نقل إلى المجلد الآمن',
  'fmMoveOutSafe': 'إخراج إلى التنزيلات',
  'fmSelect': 'تحديد',
  'fmSelected': 'محدد',
  'fmDeleteSelectedConfirm': 'حذف العناصر المحددة؟ لا يمكن التراجع عن هذا.',
  'fmDeleteConfirmBody': 'سيتم حذف الملف نهائيًا من الجهاز. هل تريد المتابعة؟',
  'fmChooseFolder': 'اختر مجلد الوجهة',
  'fmChooseHere': 'النقل/النسخ إلى هنا',
  'fmNewName': 'الاسم الجديد',
  'fmModified': 'آخر تعديل',
  'fmType': 'النوع',
  'fmOperationFailed':
      'فشلت العملية. قد يكون الملف خارج التخزين المسموح لهذا التطبيق بتعديله.',
  'fmDone': 'تم',
  'fmMediaPermissionTitle': 'يلزم إذن الوسائط',
  'fmMediaPermissionBody': 'لعرض الفيديوهات والصور والموسيقى من كل الجهاز، يحتاج أندرويد إلى إذنك. ملفات هذا التطبيق تظهر في كل الأحوال.',
  'fmGrantPermission': 'منح الإذن',
  'fmOpenSettings': 'فتح الإعدادات',
  'fmMediaLimited': 'وصول محدود: تظهر فقط الوسائط التي اخترتها.',
  'fmTotalUsed': 'المساحة المستخدمة بالملفات التي يراها التطبيق',
  'fmLargestFiles': 'أكبر الملفات',
  'fmDuplicates': 'الملفات المكررة',
  'fmFindDuplicates': 'البحث عن المكررات',
  'fmScanning': 'جارٍ الفحص…',
  'fmNoDuplicates': 'لا توجد ملفات مكررة.',
  'fmWasted': 'مهدرة',
  'fmKeepOneDeleteRest': 'الاحتفاظ بواحد وحذف الباقي',
  'fmCleanup': 'اقتراحات التنظيف',
  'fmCleanupLarge': 'ملفات كبيرة (100 ميجا فأكثر)',
  'fmCleanupOldDownloads': 'تنزيلات قديمة (90 يومًا فأكثر)',
  'fmCleanupTemp': 'ملفات تنزيل مؤقتة غير مكتملة (.part)',
  'fmCleanupEmptyFolders': 'مجلدات فارغة',
  'fmDeleteAllInSection': 'حذف الكل في هذا القسم',
  'fmNoCleanup': 'لا شيء لتنظيفه. أحسنت.',
  'fmSetPin': 'عيّن رمز PIN للمجلد الآمن',
  'fmEnterPin': 'أدخل رمز PIN',
  'fmChangePin': 'تغيير رمز PIN',
  'fmCurrentPin': 'رمز PIN الحالي',
  'fmNewPin': 'رمز PIN الجديد (4 أرقام فأكثر)',
  'fmConfirmPin': 'تأكيد رمز PIN',
  'fmPinMismatch': 'رمزا PIN غير متطابقين.',
  'fmPinTooShort': 'يجب أن يكون رمز PIN من 4 أرقام على الأقل.',
  'fmPinWrong': 'رمز PIN غير صحيح.',
  'fmUnlock': 'فتح',
  'fmLock': 'قفل',
  'fmSafeHonestNote': 'هذا قفل على مستوى التطبيق، وليس تشفيرًا. تُنقل الملفات إلى مجلد خاص بهذا التطبيق لا تستطيع التطبيقات الأخرى قراءته، ورمز PIN يمنع فتحها من هنا. لكن من يصل إلى بيانات هذا التطبيق (مثلًا على جهاز مروّت) قد يقرأها. إذا نسيت رمز PIN فلا توجد وسيلة لاستعادته.',
  'fmSafeEmpty': 'المجلد الآمن فارغ. انقل ملفًا إليه من قائمته.',
  'fmScopedNote': 'تخزين أندرويد المقيّد: يستطيع التطبيق تصفح مجلداته، وبإذنك وسائط الجهاز. لا يستطيع تصفح مجلدات التطبيقات الأخرى الخاصة.',
  'fmEmptyFolder': 'هذا المجلد فارغ.',
  'fmUp': 'لأعلى مستوى',
  'downloaderEngine': 'أداة التحميل',
  'engineVersionLabel': 'إصدار yt-dlp',
  'engineVersionUnknown': 'غير معروف',
  'updateEngine': 'تحديث أداة التحميل',
  'updateEngineDesc': 'بينزّل أحدث إصدار. استخدمه لو موقع بقى ما بينزلش.',
  'engineUpdating': 'بيحدّث…',
  'engineUpdated': 'تم تحديث أداة التحميل',
  'engineUpToDate': 'محدّثة بالفعل',
  'engineUpdateFailed':
      'مش قادر أحدّث أداة التحميل. اتأكد من الاتصال وجرب تاني.',
  'autoShareDownload': 'تنزيل تلقائي عند المشاركة',
  'autoShareDownloadDesc':
      'لما تشارك لينك على البرنامج، التحميل يبدأ على طول بأفضل جودة.',
  'shareDownloadStarted': 'بيقرأ اللينك المشارك…',
  'shareAnalysisFailed': 'مش قادر أقرأ اللينك ده',

  'status_queued': 'في الانتظار',
  'status_downloading': 'جارٍ التنزيل',
  'status_paused': 'متوقف مؤقتًا',
  'status_completed': 'اكتمل',
  'status_failed': 'فشل',
  'status_canceled': 'أُلغي',
};
