enum SessionStatus { pending, active, completed }

enum LockType { duration, schedule, appLimit }

class AppLimitSetting {
  final String appId;
  final String appName;
  final String iconEmoji;
  final int allowedMinutes; // 0 = 完全ブロック

  const AppLimitSetting({
    required this.appId,
    required this.appName,
    required this.iconEmoji,
    required this.allowedMinutes,
  });

  AppLimitSetting copyWith({int? allowedMinutes}) {
    return AppLimitSetting(
      appId: appId,
      appName: appName,
      iconEmoji: iconEmoji,
      allowedMinutes: allowedMinutes ?? this.allowedMinutes,
    );
  }

  String get allowedLabel {
    if (allowedMinutes == 0) return '完全ブロック';
    if (allowedMinutes < 60) return '$allowedMinutes分';
    final h = allowedMinutes ~/ 60;
    final m = allowedMinutes % 60;
    return m == 0 ? '$h時間' : '$h時間$m分';
  }

  Map<String, dynamic> toMap() => {
        'appId': appId,
        'appName': appName,
        'iconEmoji': iconEmoji,
        'allowedMinutes': allowedMinutes,
      };

  factory AppLimitSetting.fromMap(Map<String, dynamic> m) => AppLimitSetting(
        appId: m['appId'] as String,
        appName: m['appName'] as String,
        iconEmoji: m['iconEmoji'] as String,
        allowedMinutes: m['allowedMinutes'] as int,
      );
}

class Session {
  final String id;
  final String userId;
  final SessionStatus status;
  final LockType lockType;

  // --- 時間ロック用 ---
  final int durationMinutes;
  final DateTime createdAt;
  final DateTime expiresAt;

  // --- スケジュール用 ---
  final int? scheduleStartHour;
  final int? scheduleStartMinute;
  final int? scheduleEndHour;
  final int? scheduleEndMinute;

  // --- アプリ制限用 ---
  final List<AppLimitSetting>? appLimits;

  final String? message;
  final String? keyholderMessage;
  final String shareToken;

  Session({
    required this.id,
    required this.userId,
    required this.status,
    this.lockType = LockType.duration,
    required this.durationMinutes,
    required this.createdAt,
    required this.expiresAt,
    this.scheduleStartHour,
    this.scheduleStartMinute,
    this.scheduleEndHour,
    this.scheduleEndMinute,
    this.appLimits,
    this.message,
    this.keyholderMessage,
    required this.shareToken,
  });

  Session copyWith({
    String? id,
    String? userId,
    SessionStatus? status,
    LockType? lockType,
    int? durationMinutes,
    DateTime? createdAt,
    DateTime? expiresAt,
    int? scheduleStartHour,
    int? scheduleStartMinute,
    int? scheduleEndHour,
    int? scheduleEndMinute,
    List<AppLimitSetting>? appLimits,
    String? message,
    String? keyholderMessage,
    String? shareToken,
  }) {
    return Session(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      status: status ?? this.status,
      lockType: lockType ?? this.lockType,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      scheduleStartHour: scheduleStartHour ?? this.scheduleStartHour,
      scheduleStartMinute: scheduleStartMinute ?? this.scheduleStartMinute,
      scheduleEndHour: scheduleEndHour ?? this.scheduleEndHour,
      scheduleEndMinute: scheduleEndMinute ?? this.scheduleEndMinute,
      appLimits: appLimits ?? this.appLimits,
      message: message ?? this.message,
      keyholderMessage: keyholderMessage ?? this.keyholderMessage,
      shareToken: shareToken ?? this.shareToken,
    );
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Duration get remainingTime {
    final now = DateTime.now();
    if (now.isAfter(expiresAt)) return Duration.zero;
    return expiresAt.difference(now);
  }

  /// スケジュールの表示文字列
  String get scheduleLabel {
    if (lockType != LockType.schedule) return '';
    final sh = scheduleStartHour?.toString().padLeft(2, '0') ?? '??';
    final sm = scheduleStartMinute?.toString().padLeft(2, '0') ?? '??';
    final eh = scheduleEndHour?.toString().padLeft(2, '0') ?? '??';
    final em = scheduleEndMinute?.toString().padLeft(2, '0') ?? '??';
    return '$sh:$sm 〜 $eh:$em';
  }

  /// ロック種別の概要ラベル
  String get lockSummaryLabel {
    switch (lockType) {
      case LockType.duration:
        if (durationMinutes < 60) return '$durationMinutes分';
        final h = durationMinutes ~/ 60;
        final m = durationMinutes % 60;
        return m == 0 ? '$h時間' : '$h時間$m分';
      case LockType.schedule:
        return 'スケジュール: $scheduleLabel';
      case LockType.appLimit:
        final count = appLimits?.length ?? 0;
        return 'アプリ制限: $count個';
    }
  }
}
