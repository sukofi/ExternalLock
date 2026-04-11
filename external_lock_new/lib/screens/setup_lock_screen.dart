import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/auth_service.dart';
import '../services/session_service.dart';
import '../models/session.dart';

// デモ用アプリ一覧
const _availableApps = [
  AppLimitSetting(appId: 'instagram', appName: 'Instagram', iconEmoji: '📸', allowedMinutes: 0),
  AppLimitSetting(appId: 'twitter', appName: 'X (Twitter)', iconEmoji: '🐦', allowedMinutes: 0),
  AppLimitSetting(appId: 'tiktok', appName: 'TikTok', iconEmoji: '🎵', allowedMinutes: 0),
  AppLimitSetting(appId: 'youtube', appName: 'YouTube', iconEmoji: '▶️', allowedMinutes: 0),
  AppLimitSetting(appId: 'line', appName: 'LINE', iconEmoji: '💬', allowedMinutes: 0),
  AppLimitSetting(appId: 'facebook', appName: 'Facebook', iconEmoji: '👤', allowedMinutes: 0),
  AppLimitSetting(appId: 'games', appName: 'ゲーム全般', iconEmoji: '🎮', allowedMinutes: 0),
  AppLimitSetting(appId: 'news', appName: 'ニュース', iconEmoji: '📰', allowedMinutes: 0),
];

const _allowedMinuteOptions = [0, 15, 30, 60, 120];

class SetupLockScreen extends ConsumerStatefulWidget {
  const SetupLockScreen({super.key});

  @override
  ConsumerState<SetupLockScreen> createState() => _SetupLockScreenState();
}

class _SetupLockScreenState extends ConsumerState<SetupLockScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _messageController = TextEditingController();
  bool _isCreating = false;

  // --- 時間ロック ---
  int _selectedDurationMinutes = 60;
  final List<Map<String, dynamic>> _durationOptions = [
    {'label': '30分', 'minutes': 30},
    {'label': '1時間', 'minutes': 60},
    {'label': '2時間', 'minutes': 120},
    {'label': '3時間', 'minutes': 180},
    {'label': '4時間', 'minutes': 240},
    {'label': '6時間', 'minutes': 360},
    {'label': '8時間', 'minutes': 480},
    {'label': '12時間', 'minutes': 720},
    {'label': '24時間', 'minutes': 1440},
  ];

  // --- スケジュール ---
  TimeOfDay _scheduleStart = const TimeOfDay(hour: 22, minute: 0);
  TimeOfDay _scheduleEnd = const TimeOfDay(hour: 7, minute: 0);

  // --- アプリ制限 ---
  // appId -> allowedMinutes
  final Map<String, int> _appLimitMap = {};
  final Set<String> _selectedApps = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    // デフォルトの許容時間を設定
    for (final app in _availableApps) {
      _appLimitMap[app.appId] = 0;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  LockType get _currentLockType {
    switch (_tabController.index) {
      case 0: return LockType.duration;
      case 1: return LockType.schedule;
      case 2: return LockType.appLimit;
      default: return LockType.duration;
    }
  }

  Future<void> _createSession() async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    // バリデーション
    if (_currentLockType == LockType.appLimit && _selectedApps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('制限するアプリを1つ以上選択してください'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isCreating = true);

    try {
      final sessionService = ref.read(sessionServiceProvider);

      List<AppLimitSetting>? appLimits;
      if (_currentLockType == LockType.appLimit) {
        appLimits = _availableApps
            .where((a) => _selectedApps.contains(a.appId))
            .map((a) => a.copyWith(allowedMinutes: _appLimitMap[a.appId] ?? 0))
            .toList();
      }

      final session = await sessionService.createSession(
        userId: user.uid,
        durationMinutes: _selectedDurationMinutes,
        message: _messageController.text.trim().isEmpty
            ? null
            : _messageController.text.trim(),
        lockType: _currentLockType,
        scheduleStartHour: _currentLockType == LockType.schedule ? _scheduleStart.hour : null,
        scheduleStartMinute: _currentLockType == LockType.schedule ? _scheduleStart.minute : null,
        scheduleEndHour: _currentLockType == LockType.schedule ? _scheduleEnd.hour : null,
        scheduleEndMinute: _currentLockType == LockType.schedule ? _scheduleEnd.minute : null,
        appLimits: appLimits,
      );

      if (mounted) {
        context.go('/share/${session.id}', extra: {'shareToken': session.shareToken});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('作成に失敗しました: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => context.go('/home'),
        ),
        title: const Text(
          'ロックを設定',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        bottom: TabBar(
          controller: _tabController,
          onTap: (_) => setState(() {}),
          indicatorColor: const Color(0xFF5C6BC0),
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white38,
          tabs: const [
            Tab(icon: Icon(Icons.timer_outlined, size: 18), text: '時間'),
            Tab(icon: Icon(Icons.calendar_today_outlined, size: 18), text: 'スケジュール'),
            Tab(icon: Icon(Icons.apps_outlined, size: 18), text: 'アプリ制限'),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildDurationTab(),
                _buildScheduleTab(),
                _buildAppLimitTab(),
              ],
            ),
          ),
          _buildBottomSection(),
        ],
      ),
    );
  }

  // ===================== タブ1: 時間 =====================
  Widget _buildDurationTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInfoBanner('指定した時間が経過するか、キーホルダーが解除するまでロックします。'),
          const SizedBox(height: 24),
          const Text('ロック時間', style: _sectionLabel),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _durationOptions.map((opt) {
              final selected = _selectedDurationMinutes == opt['minutes'];
              return _DurationChip(
                label: opt['label'],
                selected: selected,
                onTap: () => setState(() => _selectedDurationMinutes = opt['minutes']),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          _buildConfirmCard([
            _ConfirmRow(Icons.timer_outlined, 'ロック時間',
                _durationOptions.firstWhere((o) => o['minutes'] == _selectedDurationMinutes)['label']),
            _ConfirmRow(Icons.calendar_today_outlined, '解除予定', _calcEndTime()),
          ]),
        ],
      ),
    );
  }

  // ===================== タブ2: スケジュール =====================
  Widget _buildScheduleTab() {
    final durationMin = _calcScheduleDurationMinutes();
    final durationLabel = _formatMinutes(durationMin);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInfoBanner('毎日特定の時間帯にスマホをロックします。日をまたぐ設定も可能です（例: 22:00〜07:00）。'),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _TimePickerCard(
                  label: 'ロック開始',
                  time: _scheduleStart,
                  icon: Icons.lock_outline,
                  color: Colors.orangeAccent,
                  onTap: () async {
                    final t = await showTimePicker(
                      context: context,
                      initialTime: _scheduleStart,
                      builder: (ctx, child) => _darkTimePicker(ctx, child),
                    );
                    if (t != null) setState(() => _scheduleStart = t);
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _TimePickerCard(
                  label: 'ロック解除',
                  time: _scheduleEnd,
                  icon: Icons.lock_open_outlined,
                  color: Colors.greenAccent,
                  onTap: () async {
                    final t = await showTimePicker(
                      context: context,
                      initialTime: _scheduleEnd,
                      builder: (ctx, child) => _darkTimePicker(ctx, child),
                    );
                    if (t != null) setState(() => _scheduleEnd = t);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildConfirmCard([
            _ConfirmRow(Icons.schedule_outlined, 'ロック時間帯',
                '${_timeLabel(_scheduleStart)} 〜 ${_timeLabel(_scheduleEnd)}'),
            _ConfirmRow(Icons.hourglass_bottom_outlined, 'ロック時間', durationLabel),
          ]),
        ],
      ),
    );
  }

  // ===================== タブ3: アプリ制限 =====================
  Widget _buildAppLimitTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildInfoBanner('制限するアプリを選び、1日に使用できる時間を設定します。0分は完全ブロックです。制限は翌日0時まで継続されます。'),
        const SizedBox(height: 20),
        const Text('制限するアプリを選択', style: _sectionLabel),
        const SizedBox(height: 12),
        ...(_availableApps.map((app) => _buildAppRow(app)).toList()),
        if (_selectedApps.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '${_selectedApps.length}個のアプリを制限',
            style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13),
          ),
        ],
      ],
    );
  }

  Widget _buildAppRow(AppLimitSetting app) {
    final isSelected = _selectedApps.contains(app.appId);
    final allowedMinutes = _appLimitMap[app.appId] ?? 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isSelected
            ? const Color(0xFF3949AB).withOpacity(0.15)
            : Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? const Color(0xFF5C6BC0).withOpacity(0.5)
              : Colors.white.withOpacity(0.08),
        ),
      ),
      child: Column(
        children: [
          ListTile(
            leading: Text(app.iconEmoji, style: const TextStyle(fontSize: 24)),
            title: Text(
              app.appName,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white70,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            trailing: Checkbox(
              value: isSelected,
              onChanged: (v) {
                setState(() {
                  if (v == true) {
                    _selectedApps.add(app.appId);
                  } else {
                    _selectedApps.remove(app.appId);
                  }
                });
              },
              activeColor: const Color(0xFF5C6BC0),
              checkColor: Colors.white,
              side: BorderSide(color: Colors.white.withOpacity(0.3)),
            ),
            onTap: () {
              setState(() {
                if (isSelected) {
                  _selectedApps.remove(app.appId);
                } else {
                  _selectedApps.add(app.appId);
                }
              });
            },
          ),
          if (isSelected)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '使用可能時間',
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.6), fontSize: 12),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: allowedMinutes == 0
                              ? Colors.red.withOpacity(0.2)
                              : Colors.blue.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          allowedMinutes == 0
                              ? '完全ブロック'
                              : _formatMinutes(allowedMinutes),
                          style: TextStyle(
                            color: allowedMinutes == 0
                                ? Colors.redAccent
                                : Colors.lightBlueAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: _allowedMinuteOptions.map((minutes) {
                      final sel = allowedMinutes == minutes;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(
                              () => _appLimitMap[app.appId] = minutes),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            decoration: BoxDecoration(
                              color: sel
                                  ? const Color(0xFF3949AB)
                                  : Colors.white.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: sel
                                    ? const Color(0xFF5C6BC0)
                                    : Colors.transparent,
                              ),
                            ),
                            child: Text(
                              minutes == 0
                                  ? 'OFF'
                                  : minutes < 60
                                      ? '${minutes}m'
                                      : '${minutes ~/ 60}h',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: sel ? Colors.white : Colors.white54,
                                fontSize: 11,
                                fontWeight: sel
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ===================== 下部共通セクション =====================
  Widget _buildBottomSection() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0D1A),
        border: Border(
          top: BorderSide(color: Colors.white.withOpacity(0.08)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('メッセージ（任意）', style: _sectionLabel),
          const SizedBox(height: 8),
          TextField(
            controller: _messageController,
            maxLines: 2,
            maxLength: 100,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: '例: 今日は18時まで集中したい',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 13),
              counterStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.white.withOpacity(0.12)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFF5C6BC0)),
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _isCreating ? null : _createSession,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3949AB),
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: _isCreating
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline, size: 18),
                      SizedBox(width: 8),
                      Text('次へ（リンクを共有）',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // ===================== ヘルパーウィジェット =====================
  Widget _buildInfoBanner(String text) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF3949AB).withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF3949AB).withOpacity(0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Color(0xFF7986CB), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.65),
                  fontSize: 13,
                  height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmCard(List<_ConfirmRow> rows) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: rows
            .expand((row) => [
                  Row(
                    children: [
                      Icon(row.icon, size: 16, color: const Color(0xFF7986CB)),
                      const SizedBox(width: 10),
                      Text(row.label,
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.55),
                              fontSize: 13)),
                      const Spacer(),
                      Text(row.value,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13)),
                    ],
                  ),
                  if (row != rows.last)
                    const Divider(color: Colors.white12, height: 16),
                ])
            .toList(),
      ),
    );
  }

  // ===================== ユーティリティ =====================
  String _calcEndTime() {
    final end = DateTime.now().add(Duration(minutes: _selectedDurationMinutes));
    return '${end.month}/${end.day} ${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';
  }

  String _timeLabel(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  int _calcScheduleDurationMinutes() {
    final startMin = _scheduleStart.hour * 60 + _scheduleStart.minute;
    final endMin = _scheduleEnd.hour * 60 + _scheduleEnd.minute;
    return endMin > startMin ? endMin - startMin : (24 * 60) - startMin + endMin;
  }

  String _formatMinutes(int minutes) {
    if (minutes < 60) return '$minutes分';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '$h時間' : '$h時間$m分';
  }

  Widget _darkTimePicker(BuildContext ctx, Widget? child) {
    return Theme(
      data: ThemeData.dark().copyWith(
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF5C6BC0),
          onPrimary: Colors.white,
          surface: Color(0xFF1A1A2E),
          onSurface: Colors.white,
        ),
      ),
      child: child!,
    );
  }
}

// ===================== サブウィジェット =====================
class _DurationChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DurationChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF3949AB)
              : Colors.white.withOpacity(0.07),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? const Color(0xFF5C6BC0)
                : Colors.white.withOpacity(0.12),
          ),
          boxShadow: selected
              ? [BoxShadow(color: const Color(0xFF3949AB).withOpacity(0.4), blurRadius: 8)]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white.withOpacity(0.7),
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

class _TimePickerCard extends StatelessWidget {
  final String label;
  final TimeOfDay time;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _TimePickerCard({
    required this.label,
    required this.time,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(color: color.withOpacity(0.8), fontSize: 12),
            ),
            const SizedBox(height: 6),
            Text(
              '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
              style: TextStyle(
                color: color,
                fontSize: 28,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'タップして変更',
              style: TextStyle(color: color.withOpacity(0.5), fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfirmRow {
  final IconData icon;
  final String label;
  final String value;
  const _ConfirmRow(this.icon, this.label, this.value);
}

const _sectionLabel = TextStyle(
  color: Colors.white,
  fontSize: 15,
  fontWeight: FontWeight.w600,
);
