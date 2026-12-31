import 'social_platform.dart';

enum PostStatus { draft, queued, reminded, publishedManually, failed }

enum Recurrence { none, daily, weekly, monthly }

int _idCounter = 0;

/// Locally-unique id; no server involved.
String newSchedulerId() =>
    '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';

Map<SocialPlatform, String> _overridesFromJson(Object? raw) {
  if (raw is! Map) return {};
  final out = <SocialPlatform, String>{};
  raw.forEach((k, v) {
    final p = SocialPlatform.fromName(k as String?);
    if (p != null && v is String && v.isNotEmpty) out[p] = v;
  });
  return out;
}

Map<String, String> _overridesToJson(Map<SocialPlatform, String> m) =>
    {for (final e in m.entries) e.key.name: e.value};

List<SocialPlatform> _platformsFromJson(Object? raw) {
  if (raw is! List) return [];
  return raw
      .map((e) => SocialPlatform.fromName(e as String?))
      .whereType<SocialPlatform>()
      .toList();
}

List<String> _stringsFromJson(Object? raw) =>
    raw is List ? raw.whereType<String>().toList() : <String>[];

T _enumFromName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

/// A platform account slot. [connectionStatus] is derived from real
/// configuration only — see [ConnectionStatus]. [displayName] is a
/// user-chosen label (e.g. page name), never fetched/faked.
class SocialAccount {
  const SocialAccount({
    required this.platform,
    this.displayName = '',
    this.connectionStatus = ConnectionStatus.notConnected,
  });

  final SocialPlatform platform;
  final String displayName;
  final ConnectionStatus connectionStatus;

  SocialAccount copyWith({
    String? displayName,
    ConnectionStatus? connectionStatus,
  }) =>
      SocialAccount(
        platform: platform,
        displayName: displayName ?? this.displayName,
        connectionStatus: connectionStatus ?? this.connectionStatus,
      );

  Map<String, dynamic> toJson() => {
        'platform': platform.name,
        'displayName': displayName,
        'connectionStatus': connectionStatus.name,
      };

  factory SocialAccount.fromJson(Map<String, dynamic> json) => SocialAccount(
        platform: SocialPlatform.fromName(json['platform'] as String?) ??
            SocialPlatform.facebook,
        displayName: (json['displayName'] as String?) ?? '',
        connectionStatus: _enumFromName(ConnectionStatus.values,
            json['connectionStatus'], ConnectionStatus.notConnected),
      );
}

class ScheduledPost {
  const ScheduledPost({
    required this.id,
    required this.caption,
    this.mediaPaths = const [],
    this.targetPlatforms = const [],
    this.captionOverrides = const {},
    this.scheduledAt,
    this.status = PostStatus.draft,
    this.recurrence = Recurrence.none,
    required this.createdAt,
    this.publishedAt,
  });

  final String id;
  final String caption;
  final List<String> mediaPaths;
  final List<SocialPlatform> targetPlatforms;

  /// Per-platform caption replacing [caption] for that platform.
  final Map<SocialPlatform, String> captionOverrides;
  final DateTime? scheduledAt;
  final PostStatus status;
  final Recurrence recurrence;
  final DateTime createdAt;
  final DateTime? publishedAt;

  String captionFor(SocialPlatform platform) =>
      captionOverrides[platform] ?? caption;

  bool get isUpcoming =>
      (status == PostStatus.queued || status == PostStatus.reminded) &&
      scheduledAt != null;

  ScheduledPost copyWith({
    String? id,
    String? caption,
    List<String>? mediaPaths,
    List<SocialPlatform>? targetPlatforms,
    Map<SocialPlatform, String>? captionOverrides,
    DateTime? scheduledAt,
    bool clearScheduledAt = false,
    PostStatus? status,
    Recurrence? recurrence,
    DateTime? createdAt,
    DateTime? publishedAt,
    bool clearPublishedAt = false,
  }) =>
      ScheduledPost(
        id: id ?? this.id,
        caption: caption ?? this.caption,
        mediaPaths: mediaPaths ?? this.mediaPaths,
        targetPlatforms: targetPlatforms ?? this.targetPlatforms,
        captionOverrides: captionOverrides ?? this.captionOverrides,
        scheduledAt:
            clearScheduledAt ? null : (scheduledAt ?? this.scheduledAt),
        status: status ?? this.status,
        recurrence: recurrence ?? this.recurrence,
        createdAt: createdAt ?? this.createdAt,
        publishedAt:
            clearPublishedAt ? null : (publishedAt ?? this.publishedAt),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'caption': caption,
        'mediaPaths': mediaPaths,
        'targetPlatforms': targetPlatforms.map((p) => p.name).toList(),
        'captionOverrides': _overridesToJson(captionOverrides),
        'scheduledAt': scheduledAt?.toIso8601String(),
        'status': status.name,
        'recurrence': recurrence.name,
        'createdAt': createdAt.toIso8601String(),
        'publishedAt': publishedAt?.toIso8601String(),
      };

  factory ScheduledPost.fromJson(Map<String, dynamic> json) => ScheduledPost(
        id: (json['id'] as String?) ?? newSchedulerId(),
        caption: (json['caption'] as String?) ?? '',
        mediaPaths: _stringsFromJson(json['mediaPaths']),
        targetPlatforms: _platformsFromJson(json['targetPlatforms']),
        captionOverrides: _overridesFromJson(json['captionOverrides']),
        scheduledAt: DateTime.tryParse((json['scheduledAt'] as String?) ?? ''),
        status:
            _enumFromName(PostStatus.values, json['status'], PostStatus.draft),
        recurrence: _enumFromName(
            Recurrence.values, json['recurrence'], Recurrence.none),
        createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        publishedAt: DateTime.tryParse((json['publishedAt'] as String?) ?? ''),
      );
}

/// An unscheduled work-in-progress post.
class Draft {
  const Draft({
    required this.id,
    required this.caption,
    this.mediaPaths = const [],
    this.targetPlatforms = const [],
    this.captionOverrides = const {},
    this.recurrence = Recurrence.none,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String caption;
  final List<String> mediaPaths;
  final List<SocialPlatform> targetPlatforms;
  final Map<SocialPlatform, String> captionOverrides;
  final Recurrence recurrence;
  final DateTime createdAt;
  final DateTime updatedAt;

  ScheduledPost toScheduledPost(DateTime at) => ScheduledPost(
        id: newSchedulerId(),
        caption: caption,
        mediaPaths: List.of(mediaPaths),
        targetPlatforms: List.of(targetPlatforms),
        captionOverrides: Map.of(captionOverrides),
        scheduledAt: at,
        status: PostStatus.queued,
        recurrence: recurrence,
        createdAt: DateTime.now(),
      );

  Draft copyWith({
    String? id,
    String? caption,
    List<String>? mediaPaths,
    List<SocialPlatform>? targetPlatforms,
    Map<SocialPlatform, String>? captionOverrides,
    Recurrence? recurrence,
    DateTime? updatedAt,
  }) =>
      Draft(
        id: id ?? this.id,
        caption: caption ?? this.caption,
        mediaPaths: mediaPaths ?? this.mediaPaths,
        targetPlatforms: targetPlatforms ?? this.targetPlatforms,
        captionOverrides: captionOverrides ?? this.captionOverrides,
        recurrence: recurrence ?? this.recurrence,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'caption': caption,
        'mediaPaths': mediaPaths,
        'targetPlatforms': targetPlatforms.map((p) => p.name).toList(),
        'captionOverrides': _overridesToJson(captionOverrides),
        'recurrence': recurrence.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Draft.fromJson(Map<String, dynamic> json) => Draft(
        id: (json['id'] as String?) ?? newSchedulerId(),
        caption: (json['caption'] as String?) ?? '',
        mediaPaths: _stringsFromJson(json['mediaPaths']),
        targetPlatforms: _platformsFromJson(json['targetPlatforms']),
        captionOverrides: _overridesFromJson(json['captionOverrides']),
        recurrence: _enumFromName(
            Recurrence.values, json['recurrence'], Recurrence.none),
        createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
      );
}

/// A weekly auto-schedule slot: [weekday] follows [DateTime.weekday]
/// (1 = Monday … 7 = Sunday), [hour]/[minute] are local time.
class AutoScheduleSlot {
  const AutoScheduleSlot({
    required this.id,
    required this.weekday,
    required this.hour,
    required this.minute,
  });

  final String id;
  final int weekday;
  final int hour;
  final int minute;

  Map<String, dynamic> toJson() =>
      {'id': id, 'weekday': weekday, 'hour': hour, 'minute': minute};

  factory AutoScheduleSlot.fromJson(Map<String, dynamic> json) =>
      AutoScheduleSlot(
        id: (json['id'] as String?) ?? newSchedulerId(),
        weekday: (json['weekday'] as num?)?.toInt() ?? DateTime.monday,
        hour: (json['hour'] as num?)?.toInt() ?? 9,
        minute: (json['minute'] as num?)?.toInt() ?? 0,
      );

  @override
  bool operator ==(Object other) =>
      other is AutoScheduleSlot &&
      weekday == other.weekday &&
      hour == other.hour &&
      minute == other.minute;

  @override
  int get hashCode => Object.hash(weekday, hour, minute);
}

/// Reusable caption text the user saves and inserts with one tap.
class CaptionTemplate {
  const CaptionTemplate({
    required this.id,
    required this.name,
    required this.body,
  });

  final String id;
  final String name;
  final String body;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'body': body};

  factory CaptionTemplate.fromJson(Map<String, dynamic> json) =>
      CaptionTemplate(
        id: (json['id'] as String?) ?? newSchedulerId(),
        name: (json['name'] as String?) ?? '',
        body: (json['body'] as String?) ?? '',
      );
}

/// A named set of hashtags, inserted into a caption with one tap.
class HashtagSet {
  const HashtagSet({
    required this.id,
    required this.name,
    required this.hashtags,
  });

  final String id;
  final String name;
  final List<String> hashtags;

  /// "#one #two" — adds the leading # where the user omitted it.
  String get insertText => hashtags
      .map((h) => h.trim())
      .where((h) => h.isNotEmpty)
      .map((h) => h.startsWith('#') ? h : '#$h')
      .join(' ');

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'hashtags': hashtags};

  factory HashtagSet.fromJson(Map<String, dynamic> json) => HashtagSet(
        id: (json['id'] as String?) ?? newSchedulerId(),
        name: (json['name'] as String?) ?? '',
        hashtags: _stringsFromJson(json['hashtags']),
      );
}
