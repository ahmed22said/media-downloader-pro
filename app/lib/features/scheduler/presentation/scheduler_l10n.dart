import 'package:flutter/material.dart';

/// Self-contained scheduler strings (en/ar), keyed off the app locale
/// so the module does not need to edit app_localizations.dart.
/// RTL comes from the app-level Directionality; layouts here use
/// start/end-aware widgets only.
class SchedulerStrings {
  const SchedulerStrings(this.isArabic);
  final bool isArabic;

  static SchedulerStrings of(BuildContext context) =>
      SchedulerStrings(Localizations.localeOf(context).languageCode == 'ar');

  String _t(String en, String ar) => isArabic ? ar : en;

  String get title => _t('Social Scheduler', 'جدولة المنشورات');
  String get queue => _t('Queue', 'القائمة');
  String get calendar => _t('Calendar', 'التقويم');
  String get drafts => _t('Drafts', 'المسودات');
  String get accounts => _t('Accounts', 'الحسابات');
  String get analytics => _t('Analytics', 'الإحصائيات');
  String get compose => _t('New post', 'منشور جديد');
  String get captionHint =>
      _t('Write your caption…', 'اكتب التعليق هنا…');
  String get platforms => _t('Platforms', 'المنصات');
  String get media => _t('Media', 'الوسائط');
  String get addFromLibrary =>
      _t('Add from downloads', 'إضافة من التنزيلات');
  String get addByPath => _t('Add file by path', 'إضافة ملف بالمسار');
  String get filePathHint => _t('/path/to/file.mp4', '/path/to/file.mp4');
  String get add => _t('Add', 'إضافة');
  String get noDownloads =>
      _t('No completed downloads with files yet.', 'لا توجد تنزيلات مكتملة بملفات بعد.');
  String get templates => _t('Caption templates', 'قوالب التعليقات');
  String get hashtagSets => _t('Hashtag sets', 'مجموعات الهاشتاج');
  String get newTemplate => _t('New template', 'قالب جديد');
  String get newHashtagSet => _t('New hashtag set', 'مجموعة هاشتاج جديدة');
  String get name => _t('Name', 'الاسم');
  String get templateBody => _t('Template text', 'نص القالب');
  String get hashtagsHint =>
      _t('hashtags separated by spaces', 'هاشتاجات مفصولة بمسافات');
  String get save => _t('Save', 'حفظ');
  String get cancel => _t('Cancel', 'إلغاء');
  String get delete => _t('Delete', 'حذف');
  String get edit => _t('Edit', 'تعديل');
  String get duplicate => _t('Duplicate', 'تكرار');
  String get schedule => _t('Schedule', 'جدولة');
  String get saveDraft => _t('Save draft', 'حفظ كمسودة');
  String get autoSchedule => _t('Auto-schedule', 'جدولة تلقائية');
  String get publishNow => _t('Publish now', 'انشر الآن');
  String get recurrence => _t('Repeat', 'التكرار');
  String get recurrenceNone => _t('Does not repeat', 'لا يتكرر');
  String get recurrenceDaily => _t('Daily', 'يوميًا');
  String get recurrenceWeekly => _t('Weekly', 'أسبوعيًا');
  String get recurrenceMonthly => _t('Monthly', 'شهريًا');
  String get customizePerPlatform =>
      _t('Customize per platform', 'تخصيص لكل منصة');
  String get useMainCaption =>
      _t('Leave empty to use the main caption', 'اتركه فارغًا لاستخدام التعليق الرئيسي');
  String get aiCaption => _t('AI caption', 'تعليق بالذكاء الاصطناعي');
  String get aiNotConfigured => _t(
        'AI captions need your own API key. Rebuild with --dart-define=AI_API_KEY=your_key to enable this.',
        'تعليقات الذكاء الاصطناعي تحتاج مفتاح API خاصًا بك. أعد البناء مع --dart-define=AI_API_KEY=your_key لتفعيلها.',
      );
  String get aiTopicHint =>
      _t('What is this post about?', 'ما موضوع هذا المنشور؟');
  String get generate => _t('Generate', 'إنشاء');
  String get aiFailed =>
      _t('AI request failed. Check the key and connection.', 'فشل طلب الذكاء الاصطناعي. تحقق من المفتاح والاتصال.');
  String get selectPlatformFirst =>
      _t('Select at least one platform.', 'اختر منصة واحدة على الأقل.');
  String get captionEmpty =>
      _t('Write a caption or add media first.', 'اكتب تعليقًا أو أضف وسائط أولًا.');
  String get overLimitWarning => _t(
        'Caption is over the limit for some platforms. Shorten it or customize per platform.',
        'التعليق أطول من الحد لبعض المنصات. قصّره أو خصّصه لكل منصة.',
      );
  String get scheduled => _t('Post scheduled', 'تمت جدولة المنشور');
  String get draftSaved => _t('Draft saved', 'تم حفظ المسودة');
  String get noSlots => _t(
        'No auto-schedule slots yet. Add weekly slots first.',
        'لا توجد مواعيد جدولة تلقائية بعد. أضف مواعيد أسبوعية أولًا.',
      );
  String get autoScheduleSlots =>
      _t('Auto-schedule slots', 'مواعيد الجدولة التلقائية');
  String get autoScheduleSlotsHint => _t(
        'Weekly times used by Auto-schedule. Each post takes the next free slot.',
        'أوقات أسبوعية تستخدمها الجدولة التلقائية. كل منشور يأخذ أقرب موعد متاح.',
      );
  String get addSlot => _t('Add slot', 'إضافة موعد');
  String get dueNow => _t('Ready to publish', 'جاهز للنشر');
  String get upcoming => _t('Upcoming', 'القادمة');
  String get queueEmpty => _t(
        'Nothing scheduled yet. Compose a post to get started.',
        'لا شيء مجدول بعد. أنشئ منشورًا للبدء.',
      );
  String get draftsEmpty =>
      _t('No drafts yet.', 'لا توجد مسودات بعد.');
  String get reschedule => _t('Reschedule', 'إعادة جدولة');
  String get cancelPost => _t('Cancel post', 'إلغاء المنشور');
  String get publish => _t('Publish', 'نشر');
  String get copyCaption => _t('Copy caption', 'نسخ التعليق');
  String get captionCopied => _t('Caption copied', 'تم نسخ التعليق');
  String get shareToPublish =>
      _t('Share to publish', 'المشاركة للنشر');
  String get markPublished =>
      _t('Mark as published', 'وضع علامة منشور');
  String get snoozeHour => _t('Remind me in 1 hour', 'ذكّرني بعد ساعة');
  String get publishHonestNote => _t(
        'Direct auto-posting needs connected official platform APIs. Until then, we remind you at the scheduled time and you publish in one tap via the share sheet.',
        'النشر التلقائي المباشر يحتاج ربط واجهات المنصات الرسمية. حتى ذلك الحين نذكّرك في الموعد وتنشر بضغطة واحدة عبر قائمة المشاركة.',
      );
  String get reminderTitle =>
      _t('Time to publish your post', 'حان وقت نشر منشورك');
  String get notConnected => _t('Not connected', 'غير متصل');
  String get oauthConfigured =>
      _t('OAuth configured — not connected yet', 'تم إعداد OAuth — غير متصل بعد');
  String get connected => _t('Connected', 'متصل');
  String get connect => _t('Connect', 'ربط');
  String get accountLabel =>
      _t('Account / page name (optional label)', 'اسم الحساب / الصفحة (تسمية اختيارية)');
  String get analyticsEmptyTitle =>
      _t('No platform analytics yet', 'لا توجد إحصائيات منصات بعد');
  String get analyticsEmptyBody => _t(
        'Reach, likes and follower stats come from the official platform APIs and need a connected account. We will never show invented numbers.',
        'إحصائيات الوصول والإعجاب والمتابعين تأتي من واجهات المنصات الرسمية وتحتاج حسابًا متصلًا. لن نعرض أرقامًا مختلقة أبدًا.',
      );
  String get localActivity =>
      _t('Your local activity (this device)', 'نشاطك المحلي (هذا الجهاز)');
  String get statScheduled => _t('Scheduled', 'مجدولة');
  String get statPublished => _t('Published manually', 'نُشرت يدويًا');
  String get statDrafts => _t('Drafts', 'مسودات');
  String get statDue => _t('Due now', 'مستحقة الآن');
  String get noPostsThisDay =>
      _t('No posts this day.', 'لا توجد منشورات في هذا اليوم.');
  String get today => _t('Today', 'اليوم');
  String get openBrowser => _t('Open in browser', 'فتح في المتصفح');
  String get pasteCode => _t('Paste authorization code', 'الصق رمز التفويض');
  String get close => _t('Close', 'إغلاق');
  String get nextLabel => _t('Next', 'التالي');
  String get charsLeft => _t('left', 'متبقٍ');
  String get overBy => _t('over by', 'زائد بمقدار');

  List<String> get weekdayNames => isArabic
      ? const ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد']
      : const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  List<String> get weekdayShort => isArabic
      ? const ['اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد']
      : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  List<String> get monthNames => isArabic
      ? const ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر']
      : const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

  String statusLabel(String status) => switch (status) {
        'draft' => _t('Draft', 'مسودة'),
        'queued' => _t('Queued', 'في الانتظار'),
        'reminded' => _t('Reminded', 'تم التذكير'),
        'publishedManually' => _t('Published', 'منشور'),
        'failed' => _t('Failed', 'فشل'),
        _ => status,
      };

  String connectSetupBody(String platform, String define, String portal) => _t(
        'To connect $platform officially:\n'
            '1. Register a developer app at $portal.\n'
            '2. Rebuild the app with --dart-define=$define=your_client_id and --dart-define=OAUTH_REDIRECT_URI=your_registered_redirect.\n'
            '3. A backend endpoint must exchange the OAuth code for tokens (client secrets cannot live in the app). That endpoint is not implemented yet.\n\n'
            'Until then, scheduling works with reminders + the share sheet — no fake connection.',
        'لربط $platform رسميًا:\n'
            '1. سجّل تطبيق مطوّر في $portal.\n'
            '2. أعد بناء التطبيق مع --dart-define=$define=your_client_id و --dart-define=OAUTH_REDIRECT_URI=your_registered_redirect.\n'
            '3. يجب أن يبدّل خادم رمز OAuth بتوكنات (لا يمكن وضع أسرار العميل داخل التطبيق). هذه النقطة غير منفذة بعد.\n\n'
            'حتى ذلك الحين تعمل الجدولة بالتذكيرات + قائمة المشاركة — بدون ربط وهمي.',
      );

  String oauthConfiguredBody(String platform) => _t(
        'A client id for $platform is configured. You can open the official authorization page, but completing the connection needs the backend token-exchange endpoint, which is not implemented yet — so the account is not connected and no auto-posting will happen.',
        'تم إعداد معرّف عميل لـ $platform. يمكنك فتح صفحة التفويض الرسمية، لكن إكمال الربط يحتاج نقطة تبديل التوكنات في الخادم، وهي غير منفذة بعد — لذا الحساب غير متصل ولن يحدث نشر تلقائي.',
      );

  String telegramBody(String define) => _t(
        'Telegram has no OAuth posting flow. Official automation uses a bot created with BotFather, and the bot token must live on a backend (never in the app). That backend endpoint is not implemented yet. You can record the bot username with --dart-define=$define=your_bot. Until then, publish via reminders + share sheet.',
        'تيليجرام ليس له تدفق OAuth للنشر. الأتمتة الرسمية تستخدم بوتًا يُنشأ عبر BotFather، ويجب أن يعيش توكن البوت على خادم (أبدًا داخل التطبيق). هذه النقطة غير منفذة بعد. يمكنك تسجيل اسم البوت مع --dart-define=$define=your_bot. حتى ذلك الحين انشر بالتذكيرات + قائمة المشاركة.',
      );
}

extension SchedulerL10nX on BuildContext {
  SchedulerStrings get sl10n => SchedulerStrings.of(this);
}
