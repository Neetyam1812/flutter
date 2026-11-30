import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reminder/services/alarm_service.dart';
import 'package:reminder/services/pref_service.dart';
import 'package:reminder/services/tts_service.dart';
import 'package:reminder/utils/holiday_util.dart';
import 'package:reminder/utils/repeat_util.dart';
import 'package:reminder/services/notification_service.dart';
import 'package:reminder/Screens/profile.dart';
import 'package:reminder/theme/app_theme.dart';
import 'package:reminder/services/history_service.dart';
import 'package:reminder/Screens/history.dart';

typedef DashboardScreen = HomeScreen;

class Reminder {
  String? id;
  String? userId;
  String title;
  String fullTitle;
  String description;
  String category;
  String priority;
  DateTime date;
  TimeOfDay time;
  String repeat;
  bool completed;
  String createdAt;
  String updatedAt;

  Reminder({
    this.id,
    this.userId,
    required this.title,
    String? fullTitle,
    required this.description,
    required this.category,
    required this.priority,
    required this.date,
    required this.time,
    this.repeat = 'None',
    this.completed = false,
    this.createdAt = '',
    this.updatedAt = '',
  }) : fullTitle = fullTitle ?? title;

  factory Reminder.fromMap(Map<String, dynamic> map) {
    final full = (map['fullTitle'] ?? map['Title'] ?? map['title'] ?? '').toString();
    final rawTitle = (map['title'] ?? map['Title'] ?? full).toString();
    final dateVal = map['date'] ?? map['Date'];
    final timeVal = map['time'] ?? map['Time'];
    final completedVal = map['completed'] ?? map['isCompleted'];
    final statusVal = map['status'] ?? map['Status'];

    return Reminder(
      id: (map['id'] ?? map['ReminderID'] ?? map['reminderId'] ?? map['ID'] ?? '').toString(),
      userId: (map['userId'] ?? map['UserID'] ?? map['userid'] ?? '').toString(),
      title: rawTitle.isNotEmpty ? rawTitle : full,
      fullTitle: full.isNotEmpty ? full : rawTitle,
      description: (map['description'] ?? map['Description'] ?? '').toString(),
      category: (map['category'] ?? map['Category'] ?? 'Personal').toString(),
      priority: (map['priority'] ?? map['Priority'] ?? 'Medium').toString(),
      date: _HomeScreenState.parseDate(dateVal),
      time: _HomeScreenState.parseTime(timeVal),
      repeat: (map['repeat'] ?? map['Repeat'] ?? 'None').toString(),
      completed: _HomeScreenState.parseCompleted(completedVal, statusVal),
      createdAt: (map['createdAt'] ?? map['CreatedAt'] ?? '').toString(),
      updatedAt: (map['updatedAt'] ?? map['UpdatedAt'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'fullTitle': fullTitle,
      'description': description,
      'category': category,
      'priority': priority,
      'date': '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
      'time': '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
      'repeat': repeat,
      'completed': completed,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }
}

class HomeScreen extends StatefulWidget {
  final List<Reminder>? initialReminders;
  const HomeScreen({super.key, this.initialReminders});

  static String formatDisplayDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final dayStr = d.day.toString().padLeft(2, '0');
    return '$dayStr ${months[d.month - 1]} ${d.year}';
  }

  static String formatDisplayTime(TimeOfDay t) {
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final min = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    final hourStr = hour.toString().padLeft(2, '0');
    return '$hourStr:$min $period';
  }

  static String formatTime(String rawTime) {
    final trimmed = rawTime.trim();
    if (trimmed.isEmpty) return rawTime;

    if (!trimmed.contains('1899') &&
        RegExp(r'\b(AM|PM)\b', caseSensitive: false).hasMatch(trimmed)) {
      return trimmed;
    }

    final match =
        RegExp(r'(\d{1,2}):(\d{2})(?::(\d{2}))?').firstMatch(trimmed);
    if (match != null) {
      int hour = int.parse(match.group(1)!);
      int minute = int.parse(match.group(2)!);
      final period = hour >= 12 ? 'PM' : 'AM';
      int displayHour = hour % 12;
      if (displayHour == 0) displayHour = 12;
      final displayMinute = minute.toString().padLeft(2, '0');
      return '$displayHour:$displayMinute $period';
    }

    return trimmed;
  }

  static List<Map<String, String>> generateDays(DateTime baseDate) {
    return List.generate(6, (index) {
      final offset = index - 2;
      final date = DateTime(
        baseDate.year,
        baseDate.month,
        baseDate.day + offset,
      );

      const names = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
      return {
        'day': names[date.weekday - 1],
        'date': date.day.toString(),
      };
    });
  }

  static String calculateGreeting(DateTime time) {
    final hour = time.hour;

    if (hour >= 5 && hour < 12) {
      return "Good Morning";
    } else if (hour >= 12 && hour < 17) {
      return "Good Afternoon";
    } else {
      return "Good Evening";
    }
  }

  static String formatCardDate(dynamic dateVal) {
    if (dateVal == null) return '';

    final value = dateVal.toString().trim();
    if (value.isEmpty) return '';
    if (value.toLowerCase() == 'today') return 'Today';

    if (dateVal is DateTime) {
      final now = DateTime.now();
      if (dateVal.year == now.year &&
          dateVal.month == now.month &&
          dateVal.day == now.day) {
        return 'Today';
      }
      return '${_monthAbbr(dateVal.month)} ${dateVal.day}';
    }

    try {
      final parsed = DateTime.parse(value);
      final now = DateTime.now();
      if (parsed.year == now.year &&
          parsed.month == now.month &&
          parsed.day == now.day) {
        return 'Today';
      }
      return '${_monthAbbr(parsed.month)} ${parsed.day}';
    } catch (_) {
      return value;
    }
  }

  static String _monthAbbr(int month) {
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return m[month - 1];
  }

  static String buildDateTimeDisplay(
    dynamic dateVal,
    String rawTime,
  ) {
    final formattedTime = formatTime(rawTime);
    final dateText = formatCardDate(dateVal);

    if (formattedTime.toLowerCase().startsWith('today • ')) {
      return formattedTime;
    }

    if (dateText.isEmpty) {
      return formattedTime;
    }

    if (formattedTime.isEmpty) {
      return dateText;
    }

    return '$dateText • $formattedTime';
  }

  static List<Holiday> getHolidaysForDate(DateTime date) =>
      HolidayUtil.getHolidaysForDate(date);

  static DateTime parseDate(dynamic dateVal) => _HomeScreenState.parseDate(dateVal);
  static TimeOfDay parseTime(dynamic timeVal) => _HomeScreenState.parseTime(timeVal);

  static _HomeScreenState? _activeState;
  static bool get hasActiveState => _activeState != null;

  static Future<void> refreshHistoryMissed() async {
    final state = _activeState;
    if (state != null && state.mounted) {
      await state._fetchReminders();
    }
  }

  static void openAddReminderWithPrefilled(
    BuildContext context, {
    required String title,
    String description = '',
    String category = 'Personal',
    String priority = 'Medium',
    String repeat = 'None',
  }) {
    final state = _activeState;
    if (state != null && state.mounted) {
      final prefilled = Reminder(
        id: null,
        title: title,
        fullTitle: title,
        description: description,
        category: category,
        priority: priority,
        date: DateTime.now(),
        time: TimeOfDay.now(),
        repeat: repeat,
        completed: false,
      );
      state.editReminder(prefilled, isAddAgain: true);
    }
  }

  /// Marks a specific occurrence (dateKey = yyyy-MM-dd) as done locally in SharedPreferences.
  static Future<void> markOccurrenceDone(String reminderId, String dateKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('done_occurrences_$reminderId') ?? [];
      if (!list.contains(dateKey)) {
        list.add(dateKey);
        await prefs.setStringList('done_occurrences_$reminderId', list);
      }
      _activeState?._doneOccurrenceKeys.add('$reminderId#$dateKey');
    } catch (e) {
      debugPrint('DEBUG: Error marking occurrence done: $e');
    }
  }

  /// Gets the set of done occurrence date strings (yyyy-MM-dd) for a reminder.
  static Future<Set<String>> getDoneOccurrences(String reminderId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('done_occurrences_$reminderId') ?? [];
      return list.toSet();
    } catch (e) {
      return {};
    }
  }

  /// Completes a reminder.
  /// For one-time reminders ('None'): marks completed, cancels all, records history, syncs backend in background.
  /// For repeating reminders: completes THIS occurrence only (stops ringing and snooze alarm, records history with occurrence time,
  /// saves done occurrence date, does NOT set completed = true, runs top-up for reminder).
  /// UI awaits the local phase; backend sync runs in background.
  static Future<void> completeReminder(
    String reminderId, {
    Reminder? reminder,
    void Function()? onInitialBackendFinished,
  }) async {
    if (reminderId.isEmpty) return;

    // (1) Stop TTS immediately
    await TtsService.stop();

    Reminder? target = reminder;
    final state = _activeState;
    if (target == null && state != null && state.mounted) {
      try {
        final index = state.reminders.indexWhere((r) => r.id == reminderId);
        if (index != -1) {
          target = state.reminders[index];
        }
        final allIndex = state.allUserReminders.indexWhere((r) => r.id == reminderId);
        if (allIndex != -1) {
          target ??= state.allUserReminders[allIndex];
        }
      } catch (e) {
        debugPrint('DEBUG: Error resolving reminder in-memory: $e');
      }
    }

    final uid = target?.userId ?? await PrefService.getUserId() ?? '';
    if (target == null && uid.isNotEmpty) {
      try {
        final cached = await PrefService.getCachedRemindersRaw(uid);
        for (final item in cached) {
          final itemId = (item['id'] ?? item['reminderId'] ?? '').toString();
          if (itemId == reminderId) {
            target = Reminder.fromMap(item);
            break;
          }
        }
      } catch (_) {}
    }

    final repeat = target?.repeat.trim() ?? 'None';
    final isRepeating = repeat.isNotEmpty && repeat.toLowerCase() != 'none';

    if (isRepeating) {
      // -----------------------------------------------------------------------
      // REPEATING REMINDER: "this occurrence is done"
      // -----------------------------------------------------------------------
      // Stop the ringing alarm and the snooze alarm
      await AlarmService.stopSnoozeAndRinging(reminderId);

      // Resolve scheduledAt from alarm metadata if available
      DateTime? scheduledDt;
      try {
        final activeAlarmId = AlarmService.activeRingAlarmId;
        if (activeAlarmId != null) {
          final meta = await AlarmService.getAlarmMetadata(activeAlarmId);
          if (meta['occurrence'] != null) {
            scheduledDt = DateTime.tryParse(meta['occurrence'].toString());
          }
        }
      } catch (_) {}

      if (scheduledDt == null) {
        final date = state?.selectedDate ?? (target?.date ?? DateTime.now());
        final time = target?.time ?? TimeOfDay.now();
        scheduledDt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
      }

      // Record Completed entry in HistoryService
      await HistoryService.instance.recordCompleted(
        reminderId: reminderId,
        userId: uid,
        title: target?.title ?? target?.fullTitle ?? 'Reminder',
        description: target?.description ?? '',
        category: target?.category ?? 'Personal',
        priority: target?.priority ?? 'Medium',
        repeat: target?.repeat ?? repeat,
        scheduledAt: scheduledDt.toIso8601String(),
        completedAt: DateTime.now(),
      );

      // Store done occurrences locally (SharedPreferences, reminderId -> set of yyyy-MM-dd)
      final dateKey = '${scheduledDt.year}-${scheduledDt.month.toString().padLeft(2, '0')}-${scheduledDt.day.toString().padLeft(2, '0')}';
      await markOccurrenceDone(reminderId, dateKey);

      // Refresh in-memory UI without setting completed = true
      if (state != null && state.mounted) {
        state.refreshUI();
      }

      // Run top-up for that reminder
      if (target != null) {
        await NotificationService.scheduleReminder(target);
      } else {
        await NotificationService.rescheduleReminderById(reminderId);
      }

      if (kDebugMode) {
        debugPrint('[AlarmFlow] complete local done: repeating occurrence for $reminderId at $dateKey');
      }

      onInitialBackendFinished?.call();
      return;
    }

    // -------------------------------------------------------------------------
    // NON-REPEATING REMINDER: Full completion
    // -------------------------------------------------------------------------
    // Build full self-contained payload snapshot BEFORE any cache removal
    Map<String, dynamic> fullPayload;
    if (target != null) {
      final dateStr = '${target.date.year}-${target.date.month.toString().padLeft(2, '0')}-${target.date.day.toString().padLeft(2, '0')}';
      final hour = target.time.hourOfPeriod == 0 ? 12 : target.time.hourOfPeriod;
      final min = target.time.minute.toString().padLeft(2, '0');
      final period = target.time.period == DayPeriod.am ? 'AM' : 'PM';
      final timeStr = '$hour:$min $period';

      fullPayload = {
        'id': target.id ?? reminderId,
        'userId': uid,
        'title': target.title,
        'fullTitle': target.fullTitle,
        'description': target.description,
        'category': target.category,
        'priority': target.priority,
        'date': dateStr,
        'time': timeStr,
        'repeat': target.repeat,
        'completed': true,
        'status': 'Completed',
        'createdAt': target.createdAt,
        'updatedAt': DateTime.now().toIso8601String(),
      };
    } else {
      final cached = uid.isNotEmpty ? await PrefService.getCachedRemindersRaw(uid) : <Map<String, dynamic>>[];
      final match = cached.firstWhere(
        (m) => (m['id'] ?? m['reminderId'] ?? '').toString() == reminderId,
        orElse: () => <String, dynamic>{},
      );
      if (match.isNotEmpty) {
        fullPayload = Map<String, dynamic>.from(match);
        fullPayload['completed'] = true;
        fullPayload['status'] = 'Completed';
        fullPayload['userId'] = uid;
      } else {
        fullPayload = {
          'id': reminderId,
          'userId': uid,
          'completed': true,
          'status': 'Completed',
        };
      }
    }

    // Save self-contained pending completion FIRST
    await PrefService.addPendingCompletion(reminderId, payload: fullPayload, userId: uid);

    if (target != null) {
      target.completed = true;
    }
    if (state != null && state.mounted) {
      try {
        final index = state.reminders.indexWhere((r) => r.id == reminderId);
        if (index != -1) {
          target ??= state.reminders[index];
          state.reminders[index].completed = true;
        }
        final allIndex = state.allUserReminders.indexWhere((r) => r.id == reminderId);
        if (allIndex != -1) {
          target ??= state.allUserReminders[allIndex];
          state.allUserReminders[allIndex].completed = true;
        }
      } catch (e) {
        debugPrint('DEBUG: Error updating in-memory state: $e');
      }
    }

    final scheduledDate = target?.date ?? DateTime.now();
    final scheduledTime = target?.time ?? TimeOfDay.now();
    final scheduledDt = DateTime(
      scheduledDate.year,
      scheduledDate.month,
      scheduledDate.day,
      scheduledTime.hour,
      scheduledTime.minute,
    );
    await HistoryService.instance.recordCompleted(
      reminderId: reminderId,
      userId: uid,
      title: target?.title ?? target?.fullTitle ?? 'Reminder',
      description: target?.description ?? '',
      category: target?.category ?? 'Personal',
      priority: target?.priority ?? 'Medium',
      repeat: target?.repeat ?? 'None',
      scheduledAt: scheduledDt.toIso8601String(),
      completedAt: DateTime.now(),
    );

    if (state != null && state.mounted) {
      try {
        final autoClear = await PrefService.getAutoDeleteCompleted();
        if (autoClear) {
          state.reminders.removeWhere((r) => r.id == reminderId);
        }
        state.refreshUI();
      } catch (e) {
        debugPrint('DEBUG: Error updating in-memory state: $e');
      }
    }

    final userId = target?.userId ?? uid;
    if (userId.isNotEmpty) {
      try {
        final cached = await PrefService.getCachedRemindersRaw(userId);
        final autoClear = await PrefService.getAutoDeleteCompleted();
        final updatedList = <Map<String, dynamic>>[];
        for (final item in cached) {
          final itemId = (item['id'] ?? item['reminderId'] ?? '').toString();
          if (itemId == reminderId) {
            target ??= Reminder.fromMap(item);
            target.completed = true;
            if (!autoClear) {
              item['completed'] = true;
              item['status'] = 'Completed';
              updatedList.add(item);
            }
          } else {
            updatedList.add(item);
          }
        }
        await PrefService.saveCachedRemindersRaw(uid, updatedList);
      } catch (e) {
        debugPrint('DEBUG: Error updating cache on complete: $e');
      }
    }

    // Cancel all alarms (0..99 including snooze & ringing) and notifications
    await NotificationService.cancelReminderNotifications(reminderId);
    await AlarmService.cancelAllForReminder(reminderId);

    if (state != null && state.mounted) {
      await state._saveCurrentRemindersToCache();
    }

    if (kDebugMode) {
      debugPrint('[AlarmFlow] complete local done: reminderId=$reminderId');
    }

    // Call the backend in background with retries (10s, 30s, 2min while alive)
    // First attempt runs immediately with 8s timeout; onInitialBackendFinished is called when 1st attempt finishes/times out
    unawaited(() async {
      const delays = [
        Duration.zero,
        Duration(seconds: 10),
        Duration(seconds: 30),
        Duration(minutes: 2),
      ];

      for (int attempt = 0; attempt < delays.length; attempt++) {
        if (attempt > 0) {
          if (kDebugMode) {
            debugPrint('[AlarmFlow] backend retry #$attempt for $reminderId in ${delays[attempt].inSeconds}s');
          }
          await Future.delayed(delays[attempt]);
        }

        final stillPending = await PrefService.isPendingCompletion(reminderId);
        if (!stillPending) {
          if (kDebugMode) {
            debugPrint('[AlarmFlow] reminder $reminderId is no longer pending; terminating retry loop');
          }
          break;
        }

        try {
          if (kDebugMode) {
            debugPrint('[AlarmFlow] backend call attempt #${attempt + 1} for $reminderId');
          }
          final res = await PrefService.updateReminderApi(reminder: fullPayload)
              .timeout(const Duration(seconds: 8));

          if (res['success'] == true) {
            await PrefService.removePendingCompletion(reminderId);
            if (kDebugMode) {
              debugPrint('[AlarmFlow] backend ok: reminder $reminderId completed on backend');
            }
            break;
          } else {
            if (kDebugMode) {
              debugPrint('[AlarmFlow] backend fail for $reminderId: ${res['message']}');
            }
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('[AlarmFlow] backend fail for $reminderId: $e');
          }
        } finally {
          if (attempt == 0) {
            try {
              onInitialBackendFinished?.call();
            } catch (_) {}
          }
        }
      }
    }());
  }

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  // ---------- COLORS (Theme tokens) ----------
  Color get purple => context.colors.primary;
  Color get bg => context.colors.background;
  Color get dark => context.colors.textPrimary;
  Color get grey => context.colors.textSecondary;

  // ---------- VARIABLES ----------
  int nav = 0;
  String filter = "All";
  String category = "All";
  String search = "";
  String _userName = 'Alex Morgan';
  String? _userId;

  DateTime selectedDate = DateTime.now();

  final searchController = TextEditingController();

  // ---------- REMINDERS ----------
  List<Reminder> reminders = [];
  List<Reminder> allUserReminders = [];
  bool _alarmModeEnabled = true;
  final Set<String> _doneOccurrenceKeys = {};

  Future<void> _loadDoneOccurrences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith('done_occurrences_')).toList();
      for (final k in keys) {
        final remId = k.replaceFirst('done_occurrences_', '');
        final dates = prefs.getStringList(k) ?? [];
        for (final d in dates) {
          _doneOccurrenceKeys.add('$remId#$d');
        }
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  bool isCardCompleted(Reminder r) {
    if (r.completed) return true;
    final repeat = r.repeat.trim();
    if (repeat.isNotEmpty && repeat.toLowerCase() != 'none') {
      final dateKey = '${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}';
      if (_doneOccurrenceKeys.contains('${r.id}#$dateKey')) return true;
    }
    return false;
  }

  Future<void> _loadAlarmMode() async {
    try {
      final enabled = await PrefService.getAlarmModeEnabled();
      if (mounted && _alarmModeEnabled != enabled) {
        setState(() {
          _alarmModeEnabled = enabled;
        });
      }
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HomeScreen._activeState = this;
    _loadAlarmMode();
    _loadDoneOccurrences();
    PrefService.syncPendingCompletions();
    final screenStopwatch = Stopwatch()..start();
    if (widget.initialReminders != null) {
      reminders = List.from(widget.initialReminders!);
      allUserReminders = List.from(widget.initialReminders!);
      for (final r in reminders) {
        if (!r.completed) {
          NotificationService.scheduleReminder(r);
        }
      }
    }
    _initDashboard();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (kDebugMode) {
        debugPrint('[LaunchTiming] HomeScreen is interactive: ${screenStopwatch.elapsedMilliseconds} ms');
      }
      // Request notification and exact alarm permissions after the home screen is shown
      NotificationService.requestAllPermissions();
    });
  }

  Future<void> _initDashboard() async {
    await _loadUserData();
    // Load and show cached reminders immediately so user never sees a blank screen
    await _loadCachedReminders();
    // Refresh from Google Apps Script backend in background
    _fetchReminders();
  }

  Future<void> _loadCachedReminders() async {
    try {
      final uid = _userId ?? await PrefService.getUserId();
      if (uid != null && uid.isNotEmpty) {
        final pendingIds = (await PrefService.getPendingCompletions())
            .map((item) => item['reminderId']?.toString() ?? '')
            .where((id) => id.isNotEmpty)
            .toSet();

        final cached = await PrefService.getCachedRemindersRaw(uid);
        if (cached.isNotEmpty && mounted) {
          final allCached = cached.map((m) {
            final r = Reminder.fromMap(m);
            if (pendingIds.contains(r.id)) {
              r.completed = true;
            }
            return r;
          }).toList();
          allUserReminders = allCached;
          await HistoryService.instance.syncDatabaseReminders(
            userId: uid,
            reminderList: allCached,
          );
          final autoClear = await PrefService.getAutoDeleteCompleted();
          final parsed = allCached.where((r) {
            if (autoClear && r.completed) {
              NotificationService.cancelReminderNotifications(r.id ?? '');
              return false;
            }
            return true;
          }).toList();
          if (mounted && (reminders.isEmpty || widget.initialReminders == null)) {
            setState(() {
              reminders = parsed;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('DEBUG: Error loading cached reminders: $e');
    }
  }

  Future<void> _saveCurrentRemindersToCache() async {
    try {
      final uid = _userId ?? await PrefService.getUserId();
      if (uid != null && uid.isNotEmpty) {
        final toSave = allUserReminders.isNotEmpty ? allUserReminders : reminders;
        await PrefService.saveCachedRemindersRaw(
          uid,
          toSave.map((r) => r.toMap()).toList(),
        );
      }
    } catch (e) {
      debugPrint('DEBUG: Error saving reminders to cache: $e');
    }
  }

  Future<void> _loadUserData() async {
    try {
      final name = await PrefService.getUserName();
      final uid = await PrefService.getUserId();
      if (!mounted) return;
      setState(() {
        if (name != null && name.trim().isNotEmpty) {
          _userName = name.trim();
        }
        _userId = uid;
        if (uid != null && uid.isNotEmpty) {
          reminders = reminders.where((r) {
            if (r.userId != null && r.userId!.isNotEmpty) {
              return r.userId == uid;
            }
            return true;
          }).toList();
          allUserReminders = allUserReminders.where((r) {
            if (r.userId != null && r.userId!.isNotEmpty) {
              return r.userId == uid;
            }
            return true;
          }).toList();
        }
      });
    } catch (_) {}
  }

  bool _isFetchingReminders = false;

  Future<void> _fetchReminders() async {
    if (_isFetchingReminders) {
      debugPrint('DEBUG: _fetchReminders already in progress, skipping duplicate call');
      return;
    }
    _isFetchingReminders = true;
    try {
      final uid = await PrefService.getUserId();
      if (!mounted) return;
      _userId = uid;

      if (uid == null || uid.isEmpty) {
        debugPrint('DEBUG: No logged-in userId found in SharedPreferences');
        return;
      }

      // Sync pending completions before fetch starts (with short 4s timeout)
      try {
        await PrefService.syncPendingCompletions(timeout: const Duration(seconds: 4));
      } catch (e) {
        debugPrint('DEBUG: Pre-fetch sync error: $e');
      }

      // Set of pending reminder ids BEFORE the network call
      final pendingBefore = (await PrefService.getPendingCompletions())
          .map((item) => item['reminderId']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();

      final backendList = await PrefService.getRemindersApi(userId: uid);
      if (!mounted) return;

      // Set of pending reminder ids AFTER the network call
      final pendingAfter = (await PrefService.getPendingCompletions())
          .map((item) => item['reminderId']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();

      // Union of pending sets: a reminder in either set is completed and must never get an alarm scheduled
      final pendingIds = pendingBefore.union(pendingAfter);

      // Return only reminders that belong to the logged-in user (where UserID == Logged-in User)
      final userReminders = <Reminder>[];
      for (final m in backendList) {
        if (m.userId.trim() == uid.trim() || m.userId.trim().isEmpty) {
          final isPending = pendingIds.contains(m.id);
          userReminders.add(
            Reminder(
              id: m.id,
              userId: uid,
              title: m.title.length > 25 ? '${m.title.substring(0, 22)}...' : m.title,
              fullTitle: m.title,
              description: m.description,
              category: m.category.isNotEmpty ? m.category : 'Personal',
              priority: m.priority.isNotEmpty ? m.priority : 'Medium',
              date: parseDate(m.date),
              time: parseTime(m.time),
              repeat: m.repeat.isNotEmpty ? m.repeat : 'None',
              completed: m.completed || isPending,
              createdAt: m.createdAt,
              updatedAt: m.updatedAt,
            ),
          );
        }
      }

      allUserReminders = List.from(userReminders);

      final autoClear = await PrefService.getAutoDeleteCompleted();
      final activeList = autoClear
          ? userReminders.where((r) => !r.completed).toList()
          : userReminders;

      // Update HistoryService with all latest reminders from database (both completed and missed past reminders)
      await HistoryService.instance.syncDatabaseReminders(
        userId: uid,
        reminderList: userReminders,
      );

      setState(() {
        if (userReminders.isNotEmpty || widget.initialReminders == null) {
          reminders = activeList;
        }
      });

      // Cache reminders in SharedPreferences
      await PrefService.saveCachedRemindersRaw(
        uid,
        userReminders.map((r) => r.toMap()).toList(),
      );

      // Synchronize notification scheduling for active/completed reminders
      for (final r in userReminders) {
        if (r.completed) {
          NotificationService.cancelReminderNotifications(r.id ?? '');
        } else {
          NotificationService.scheduleReminder(r);
        }
      }

      // Sync any pending completions to backend
      await PrefService.syncPendingCompletions();
    } catch (e) {
      debugPrint('DEBUG: Error fetching reminders: $e');
    } finally {
      _isFetchingReminders = false;
    }
  }

  Future<void> _syncCreateReminder(Reminder r) async {
    final uid = _userId ?? await PrefService.getUserId() ?? '';
    final dateStr = '${r.date.year}-${r.date.month.toString().padLeft(2, '0')}-${r.date.day.toString().padLeft(2, '0')}';
    final hour = r.time.hourOfPeriod == 0 ? 12 : r.time.hourOfPeriod;
    final min = r.time.minute.toString().padLeft(2, '0');
    final period = r.time.period == DayPeriod.am ? 'AM' : 'PM';
    final timeStr = '$hour:$min $period';

    bool saveSuccess = false;
    String? errorMessage;
    try {
      final res = await PrefService.addReminderApi(reminder: {
        'userId': uid,
        'title': r.title,
        'fullTitle': r.fullTitle,
        'description': r.description,
        'category': r.category,
        'priority': r.priority,
        'date': dateStr,
        'time': timeStr,
        'repeat': r.repeat,
        'completed': r.completed,
        'status': r.completed ? 'Completed' : 'Pending',
      });
      if (res['success'] == true) {
        saveSuccess = true;
        if (res['reminder'] != null) {
          final rMap = Map<String, dynamic>.from(res['reminder'] as Map);
          if (rMap['id'] != null && rMap['id'].toString().isNotEmpty) {
            r.id = rMap['id'].toString();
          } else if (rMap['ReminderID'] != null && rMap['ReminderID'].toString().isNotEmpty) {
            r.id = rMap['ReminderID'].toString();
          }
        }

        // If server response had no reminder ID, re-fetch reminders or assign stable local id
        if (r.id == null || r.id!.isEmpty) {
          debugPrint('WARNING: [home.dart] Server response had no reminder ID, re-fetching reminders...');
          await _fetchReminders();
          final match = reminders.where((item) =>
            item.title == r.title &&
            item.description == r.description &&
            item.category == r.category &&
            (item.id != null && item.id!.isNotEmpty)
          ).toList();
          if (match.isNotEmpty) {
            r.id = match.last.id;
            debugPrint('DEBUG: [home.dart] Found matching reminder from server with ID: ${r.id}');
          } else {
            r.id = 'loc_${DateTime.now().millisecondsSinceEpoch}';
            debugPrint('DEBUG: [home.dart] Assigned stable local ID: ${r.id}');
          }
        }
      } else {
        errorMessage = res['message']?.toString() ?? 'Failed to save reminder to server';
      }
    } catch (e) {
      errorMessage = e.toString();
      debugPrint('DEBUG: Error saving reminder: $e');
    }

    if (saveSuccess) {
      // Schedule notification for the saved reminder
      await NotificationService.scheduleReminder(r);
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Reminder saved successfully!'),
            backgroundColor: Color(0xFF10B981),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } else {
      // Revert optimistic addition if backend save failed
      if (mounted) {
        setState(() {
          reminders.removeWhere((item) => item.id == r.id);
        });
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage ?? 'Failed to save reminder to server.'),
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
    await _fetchReminders();
  }

  Future<void> _syncUpdateReminder(Reminder r) async {
    final uid = _userId ?? await PrefService.getUserId() ?? '';
    final dateStr = '${r.date.year}-${r.date.month.toString().padLeft(2, '0')}-${r.date.day.toString().padLeft(2, '0')}';
    final hour = r.time.hourOfPeriod == 0 ? 12 : r.time.hourOfPeriod;
    final min = r.time.minute.toString().padLeft(2, '0');
    final period = r.time.period == DayPeriod.am ? 'AM' : 'PM';
    final timeStr = '$hour:$min $period';

    bool updateSuccess = false;
    String? errorMessage;
    try {
      final res = await PrefService.updateReminderApi(reminder: {
        'id': r.id ?? '',
        'userId': uid,
        'title': r.title,
        'fullTitle': r.fullTitle,
        'description': r.description,
        'category': r.category,
        'priority': r.priority,
        'date': dateStr,
        'time': timeStr,
        'repeat': r.repeat,
        'completed': r.completed,
        'status': r.completed ? 'Completed' : 'Pending',
      });
      if (res['success'] == true) {
        updateSuccess = true;
      } else {
        errorMessage = res['message']?.toString();
      }
    } catch (e) {
      errorMessage = e.toString();
      debugPrint('DEBUG: Error updating reminder: $e');
    }

    if (updateSuccess) {
      // Reschedule or cancel notification
      if (r.completed) {
        await NotificationService.cancelReminderNotifications(r.id ?? '');
      } else {
        await NotificationService.scheduleReminder(r);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Reminder updated successfully!'),
            backgroundColor: Color(0xFF10B981),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } else if (errorMessage != null && mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 3),
        ),
      );
    }
    await _fetchReminders();
  }

  Future<void> _syncDeleteReminder(Reminder r) async {
    final uid = _userId ?? await PrefService.getUserId() ?? '';
    if (r.id != null && r.id!.isNotEmpty) {
      setState(() {
        allUserReminders.removeWhere((item) => item.id == r.id);
        reminders.removeWhere((item) => item.id == r.id);
      });
      await NotificationService.cancelReminderNotifications(r.id!);
      await HistoryService.instance.deleteItem(r.id!);
    }
    try {
      if (r.id != null && r.id!.isNotEmpty) {
        final res = await PrefService.deleteReminderApi(id: r.id!, userId: uid);
        if (res['success'] == true && mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Reminder deleted'),
              backgroundColor: Color(0xFF64748B),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('DEBUG: Error deleting reminder: $e');
    }
    await _fetchReminders();
  }

  Future<void> _toggleReminderStatus(Reminder r) async {
    final isDone = isCardCompleted(r);
    if (!isDone) {
      await HomeScreen.completeReminder(r.id ?? '', reminder: r);
    } else {
      final repeat = r.repeat.trim();
      final isRepeating = repeat.isNotEmpty && repeat.toLowerCase() != 'none';
      if (isRepeating) {
        final dateKey = '${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}';
        _doneOccurrenceKeys.remove('${r.id}#$dateKey');
        try {
          final prefs = await SharedPreferences.getInstance();
          final list = prefs.getStringList('done_occurrences_${r.id}') ?? [];
          list.remove(dateKey);
          await prefs.setStringList('done_occurrences_${r.id}', list);
        } catch (_) {}
        setState(() {});
      } else {
        setState(() {
          r.completed = false;
          final idx = allUserReminders.indexWhere((item) => item.id == r.id);
          if (idx != -1) {
            allUserReminders[idx].completed = false;
          }
          if (!reminders.any((item) => item.id == r.id)) {
            reminders.add(r);
          }
        });
        if (r.id != null && r.id!.isNotEmpty) {
          await HistoryService.instance.deleteItem(r.id!);
        }
        await PrefService.removePendingCompletion(r.id ?? '');
        await NotificationService.scheduleReminder(r);
        await _syncUpdateReminder(r);
        await _saveCurrentRemindersToCache();
      }
    }
  }

  static DateTime parseDate(dynamic dateVal) {
    if (dateVal == null) {
      debugPrint('DEBUG: [parseDate] Fallback to today used (input was null)');
      return DateTime.now();
    }
    if (dateVal is DateTime) return dateVal;
    final s = dateVal.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'today') {
      debugPrint('DEBUG: [parseDate] Fallback to today used (input was "$s")');
      return DateTime.now();
    }
    try {
      return DateTime.parse(s);
    } catch (_) {}

    final textMatch = RegExp(
      r'(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\s+(\d{1,2}),?\s+(\d{4})',
      caseSensitive: false,
    ).firstMatch(s);
    if (textMatch != null) {
      final mStr = textMatch.group(1)!.toLowerCase();
      final months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
      final mIndex = months.indexOf(mStr.substring(0, 3));
      if (mIndex != -1) {
        final day = int.parse(textMatch.group(2)!);
        final year = int.parse(textMatch.group(3)!);
        return DateTime(year, mIndex + 1, day);
      }
    }

    final parts = s.split(RegExp(r'[-/]'));
    if (parts.length == 3) {
      try {
        final y = int.parse(parts[0]);
        final m = int.parse(parts[1]);
        final d = int.parse(parts[2]);
        return DateTime(y, m, d);
      } catch (_) {}
    }
    debugPrint('DEBUG: [parseDate] Fallback to today used (unrecognized date: "$s")');
    return DateTime.now();
  }

  static TimeOfDay parseTime(dynamic timeVal) {
    if (timeVal == null) {
      debugPrint('DEBUG: [parseTime] Fallback to 10:00 AM used (input was null)');
      return const TimeOfDay(hour: 10, minute: 0);
    }
    if (timeVal is TimeOfDay) return timeVal;
    final s = timeVal.toString().trim();
    if (s.isEmpty) {
      debugPrint('DEBUG: [parseTime] Fallback to 10:00 AM used (input was empty)');
      return const TimeOfDay(hour: 10, minute: 0);
    }

    final amPmMatch = RegExp(r'(\d{1,2}):(\d{2})(?::\d{2})?\s*(AM|PM)', caseSensitive: false).firstMatch(s);
    if (amPmMatch != null) {
      int hour = int.parse(amPmMatch.group(1)!);
      final minute = int.parse(amPmMatch.group(2)!);
      final isPm = amPmMatch.group(3)!.toUpperCase() == 'PM';
      if (isPm && hour < 12) hour += 12;
      if (!isPm && hour == 12) hour = 0;
      return TimeOfDay(hour: hour, minute: minute);
    }

    final match24 = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(s);
    if (match24 != null) {
      final hour = int.parse(match24.group(1)!);
      final minute = int.parse(match24.group(2)!);
      return TimeOfDay(hour: hour, minute: minute);
    }

    debugPrint('DEBUG: [parseTime] Fallback to 10:00 AM used (unrecognized time: "$s")');
    return const TimeOfDay(hour: 10, minute: 0);
  }

  static bool parseCompleted(dynamic val, [dynamic statusVal]) {
    if (val is bool) return val;
    if (val is num) return val == 1;
    if (val != null) {
      final s = val.toString().toLowerCase().trim();
      if (s == 'true' || s == '1' || s == 'completed') return true;
      if (s == 'false' || s == '0' || s == 'pending') return false;
    }
    if (statusVal != null) {
      final s = statusVal.toString().toLowerCase().trim();
      return s == 'completed' || s == 'done';
    }
    return false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (HomeScreen._activeState == this) {
      HomeScreen._activeState = null;
    }
    searchController.dispose();
    super.dispose();
  }

  void refreshUI() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadAlarmMode();
      AlarmService.checkActiveAlarms();
      PrefService.syncPendingCompletions();
      NotificationService.rescheduleAllActiveReminders();
    }
  }

  // ---------- COUNTS ----------
  List<Reminder> get _allScopedReminders =>
      allUserReminders.isNotEmpty ? allUserReminders : reminders;

  int get completed =>
      _allScopedReminders.where((r) => r.completed).length;

  int get todayCount => _allScopedReminders.where((r) {
    final d = DateTime.now();
    return r.date.year == d.year &&
        r.date.month == d.month &&
        r.date.day == d.day;
  }).length;

  int get remaining =>
      _allScopedReminders.where((r) => !r.completed).length;

  // ---------- GREETING ----------
  String get greeting => HomeScreen.calculateGreeting(DateTime.now());

  // ---------- FILTER ----------
  List<Reminder> get filtered {
    final query = search.trim().toLowerCase();
    final source = (filter == "Completed" && allUserReminders.isNotEmpty)
        ? allUserReminders
        : reminders;
    return source.where((r) {
      bool text = query.isEmpty ||
          r.title.toLowerCase().contains(query) ||
          r.fullTitle.toLowerCase().contains(query) ||
          r.category.toLowerCase().contains(query) ||
          r.description.toLowerCase().contains(query);

      bool cat = category == "All" || r.category == category;

      bool status = filter == "All" ||
          (filter == "Completed" && r.completed) ||
          (filter == "Pending" && !r.completed) ||
          (filter == "High Priority" && r.priority == "High") ||
          (filter == "Today" &&
              r.date.year == DateTime.now().year &&
              r.date.month == DateTime.now().month &&
              r.date.day == DateTime.now().day);

      return text && cat && status;
    }).toList();
  }

  // ---------- MAIN BUILD ----------
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: IndexedStack(
          index: nav,
          children: [
            homePage(),
            calendarPage(),
            const HistoryScreen(),
          ],
        ),
      ),
      floatingActionButton: nav == 0 ? addButton() : null,
      bottomNavigationBar: bottomNav(),
    );
  }

  // =========================================================
  // HOME PAGE
  // =========================================================

  Widget homePage() {
    return RefreshIndicator(
      onRefresh: _fetchReminders,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header(),
            const SizedBox(height: 18),

            searchBar(),
            const SizedBox(height: 20),

            dateCard(),
            const SizedBox(height: 24),

            reminderSection(),

            const SizedBox(height: 90),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget header() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: context.colors.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.notifications,
                color: Colors.white,
                size: 25,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "SMART REMINDER",
                  style: TextStyle(
                    fontSize: 11,
                    color: context.colors.textSecondary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  "Home Reminders",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.colors.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
        Row(
          children: [
            IconButton(
              onPressed: () {
                setState(() => nav = 2);
              },
              icon: Icon(
                Icons.notifications_none_rounded,
                color: context.colors.textPrimary,
              ),
            ),
            avatar(),
          ],
        ),
      ],
    );
  }

  Widget avatar({double size = 40}) {
    final initial = _userName.isNotEmpty ? _userName[0].toUpperCase() : 'A';
    return GestureDetector(
      onTap: profile,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: context.colors.primarySoft,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Text(
            initial,
            style: TextStyle(
              color: purple,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  // =========================================================
  // SEARCH
  // =========================================================

  Widget searchBar() {
    final colors = context.colors;
    return Container(
      height: 55,
      decoration: cardDecoration(30),
      child: TextField(
        controller: searchController,
        style: TextStyle(color: colors.textPrimary),
        onChanged: (v) {
          setState(() => search = v);
        },
        decoration: InputDecoration(
          hintText: "Search reminders...",
          hintStyle: TextStyle(color: colors.textHint),
          prefixIcon: Icon(Icons.search, color: colors.textHint),
          suffixIcon: Icon(Icons.tune, color: colors.textHint),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(16),
        ),
      ),
    );
  }

  // =========================================================
  // STAT CARDS
  // =========================================================

  Widget stats() {
    return Row(
      children: [
        statCard(
          "All",
          _allScopedReminders.length,
          Icons.list_alt_rounded,
          "Total Reminders",
        ),
        const SizedBox(width: 10),
        statCard(
          "Today",
          todayCount,
          Icons.today_rounded,
          "Today's Reminders",
        ),
        const SizedBox(width: 10),
        statCard(
          "Completed",
          completed,
          Icons.check_circle_outline_rounded,
          "Completed Reminders",
        ),
      ],
    );
  }

  Widget statCard(
    String type,
    int number,
    IconData icon,
    String title,
  ) {
    bool selected = filter == type;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => filter = type),
        child: Container(
          height: 145,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? purple : context.colors.border,
              width: 2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: purple),
                  Text(
                    "$number",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: context.colors.textPrimary,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                title,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // DATE CARD
  // =========================================================

  Widget dateCard() {
    DateTime today = DateTime.now();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                onTap: () => setState(() => nav = 1),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_month,
                      color: purple,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "${weekday(selectedDate)}, ${selectedDate.day}",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: context.colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () {
                  setState(() {
                    selectedDate = today;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: context.colors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    "Today",
                    style: TextStyle(
                      color: purple,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Row(
            children: List.generate(6, (i) {
              DateTime d = today.add(
                Duration(days: i - 2),
              );

              final isSelected = sameDay(d, selectedDate);
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() => selectedDate = d);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (context.isDarkMode ? context.colors.primary : const Color(0xFF4338CA))
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          weekdayShort(d),
                          style: TextStyle(
                            color: isSelected
                                ? (context.isDarkMode ? Colors.white : Colors.white70)
                                : context.colors.textSecondary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          "${d.day}",
                          style: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : context.colors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // CATEGORIES
  // =========================================================

  Widget categories() {
    List<String> cats = [
      "Personal",
      "Work",
      "Study",
      "Health",
      "Medicine",
      "Shopping",
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Categories",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: context.colors.textPrimary,
              ),
            ),
            GestureDetector(
              onTap: () => setState(() => category = "All"),
              child: Text(
                "See All (5)",
                style: TextStyle(
                  color: purple,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        SizedBox(
          height: 124,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: cats.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              return GestureDetector(
                onTap: () {
                  setState(() {
                    category = category == cats[i] ? "All" : cats[i];
                  });
                },
                child: Container(
                  width: 130,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: category == cats[i]
                          ? purple
                          : context.colors.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(
                        categoryIcon(cats[i]),
                        color: purple,
                      ),
                      Text(
                        cats[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: context.colors.textPrimary,
                        ),
                      ),
                      Text(
                        "${reminders.where((r) => r.category == cats[i]).length} reminders",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.colors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // =========================================================
  // REMINDER LIST
  // =========================================================

  Widget reminderSection() {
    final list = filtered;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Today's Reminders",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: context.colors.textPrimary,
              ),
            ),
            Icon(Icons.sort, color: context.colors.textPrimary),
          ],
        ),

        const SizedBox(height: 12),

        if (list.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Text(
                'No reminders yet.\nTap the + button to create your first reminder.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.colors.textSecondary),
              ),
            ),
          )
        else
          ...list.map(reminderCard),
      ],
    );
  }

  Widget reminderCard(Reminder r) {
    final isDone = isCardCompleted(r);
    Color accent = isDone
        ? const Color(0xFFCBD5E1)
        : r.priority == "High"
            ? Colors.red
            : r.priority == "Medium"
                ? Colors.blue
                : Colors.green;

    final hour = r.time.hourOfPeriod == 0 ? 12 : r.time.hourOfPeriod;
    final min = r.time.minute.toString().padLeft(2, '0');
    final period = r.time.period == DayPeriod.am ? 'AM' : 'PM';
    final timeStr = '$hour:$min $period';
    final dateStr = '${r.date.year}-${r.date.month.toString().padLeft(2, '0')}-${r.date.day.toString().padLeft(2, '0')}';
    final displayTime = HomeScreen.buildDateTimeDisplay(dateStr, timeStr);

    final reminderDt = DateTime(
      r.date.year,
      r.date.month,
      r.date.day,
      r.time.hour,
      r.time.minute,
    );
    final isMissed = !isDone &&
        (r.repeat.isEmpty || r.repeat.toLowerCase() == 'none') &&
        DateTime.now().difference(reminderDt) > const Duration(hours: 1);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: cardDecoration(16),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 5,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                ),
              ),
            ),

            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => _toggleReminderStatus(r),
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDone
                                  ? purple
                                  : context.colors.surfaceAlt,
                              border: Border.all(
                                color: context.colors.border,
                              ),
                            ),
                            child: isDone
                                ? const Icon(
                                    Icons.check,
                                    color: Colors.white,
                                    size: 14,
                                  )
                                : null,
                          ),
                        ),

                        const SizedBox(width: 10),

                        Expanded(
                          child: Text(
                            r.title,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: isDone
                                  ? context.colors.textHint
                                  : context.colors.textPrimary,
                              decoration: isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),

                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.50,
                          ),
                          child: Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            alignment: WrapAlignment.end,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (isMissed)
                                missedBadge(),
                              badge(r.priority),
                              badge(r.category),
                              if (_alarmModeEnabled && !isDone && !isMissed)
                                alarmBadge(),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 5),

                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        r.description,
                        style: TextStyle(
                          color: context.colors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),

                    if (r.repeat.isNotEmpty && r.repeat != 'None') ...[
                      const SizedBox(height: 3),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Repeat: ${r.repeat}",
                          style: TextStyle(
                            color: context.colors.textHint,
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 10),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.access_time_rounded,
                                size: 14,
                                color: purple,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  displayTime,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: context.colors.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: context.colors.textHint,
                              ),
                              onPressed: () => editReminder(r),
                            ),
                            IconButton(
                              constraints: const BoxConstraints(),
                              padding: EdgeInsets.zero,
                              icon: Icon(
                                Icons.more_vert_rounded,
                                size: 18,
                                color: context.colors.textHint,
                              ),
                              onPressed: () => _showReminderMenu(r),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showReminderMenu(Reminder r) {
    final colors = context.colors;
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: Icon(
                isCardCompleted(r)
                    ? Icons.radio_button_unchecked
                    : Icons.check_circle_outline,
                color: purple,
              ),
              title: Text(
                isCardCompleted(r) ? "Mark Pending" : "Mark Completed",
                style: TextStyle(color: colors.textPrimary),
              ),
              onTap: () {
                Navigator.pop(context);
                _toggleReminderStatus(r);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: colors.danger),
              title: Text("Delete", style: TextStyle(color: colors.danger)),
              onTap: () {
                Navigator.pop(context);
                deleteReminder(r);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget badge(String text) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: colors.chipBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9,
          color: colors.chipText,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget alarmBadge() {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: colors.dangerSoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.alarm,
            size: 12,
            color: colors.danger,
          ),
          const SizedBox(width: 3),
          Text(
            'Alarm',
            style: TextStyle(
              fontSize: 9,
              color: colors.danger,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget missedBadge() {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: colors.dangerSoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 12,
            color: colors.danger,
          ),
          const SizedBox(width: 3),
          Text(
            'Missed',
            style: TextStyle(
              fontSize: 9,
              color: colors.danger,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // ADD / EDIT REMINDER
  // =========================================================

  void editReminder(Reminder? old, {bool isAddAgain = false}) async {
    final colors = context.colors;
    final title = TextEditingController(text: old?.title ?? "");
    final desc = TextEditingController(text: old?.description ?? "");

    DateTime date = old?.date ?? DateTime.now();
    TimeOfDay time = old?.time ?? TimeOfDay.now();

    final dateController = TextEditingController(
      text: HomeScreen.formatDisplayDate(date),
    );
    final timeController = TextEditingController(
      text: HomeScreen.formatDisplayTime(time),
    );

    final categoryOptions = [
      "Personal",
      "Work",
      "Study",
      "Health",
      "Medicine",
      "Shopping",
      "General",
    ];
    String rawCat = (old?.category ?? "Personal").trim();
    if (rawCat.isEmpty) rawCat = "Personal";
    String cat = categoryOptions.firstWhere(
      (c) => c.toLowerCase() == rawCat.toLowerCase(),
      orElse: () {
        categoryOptions.add(rawCat);
        return rawCat;
      },
    );

    final priorityOptions = ["High", "Medium", "Low"];
    final defaultPriority = await PrefService.getDefaultPriority();
    String rawPriority = (old?.priority ?? defaultPriority).trim();
    String priority = priorityOptions.firstWhere(
      (p) => p.toLowerCase() == rawPriority.toLowerCase(),
      orElse: () => "Medium",
    );

    final repeatOptions = ["None", "Daily", "Weekly", "Monthly", "Custom"];
    final bool isOldCustom = old != null && RepeatUtil.isCustomRepeat(old.repeat);
    String repeatMode = isOldCustom
        ? "Custom"
        : (old?.repeat != null && old!.repeat.isNotEmpty ? old.repeat : "None");

    if (!repeatOptions.contains(repeatMode)) {
      if (RepeatUtil.isCustomRepeat(repeatMode)) {
        repeatMode = "Custom";
      } else {
        repeatMode = "None";
      }
    }

    final Set<int> selectedDays = isOldCustom
        ? RepeatUtil.parseCustomRepeatDays(old.repeat).toSet()
        : <int>{};

    String? customDaysError;

    if (!mounted) return;
    final isDarkModal = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheet) {
        return StatefulBuilder(
          builder: (_, setModal) {
            Future<void> pickDate() async {
              final picked = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
                builder: (context, child) {
                  return Theme(
                    data: Theme.of(context).copyWith(
                      colorScheme: isDarkModal
                          ? ColorScheme.dark(
                              primary: colors.primary,
                              onPrimary: Colors.white,
                              surface: colors.surface,
                              onSurface: colors.textPrimary,
                            )
                          : ColorScheme.light(
                              primary: purple,
                              onPrimary: Colors.white,
                              surface: Colors.white,
                              onSurface: dark,
                            ),
                    ),
                    child: child!,
                  );
                },
              );
              if (picked != null) {
                setModal(() {
                  date = picked;
                  dateController.text = HomeScreen.formatDisplayDate(picked);
                });
              }
            }

            Future<void> pickTime() async {
              final picked = await showTimePicker(
                context: context,
                initialTime: time,
                builder: (context, child) {
                  return Theme(
                    data: Theme.of(context).copyWith(
                      colorScheme: isDarkModal
                          ? ColorScheme.dark(
                              primary: colors.primary,
                              onPrimary: Colors.white,
                              surface: colors.surface,
                              onSurface: colors.textPrimary,
                            )
                          : ColorScheme.light(
                              primary: purple,
                              onPrimary: Colors.white,
                              surface: Colors.white,
                              onSurface: dark,
                            ),
                    ),
                    child: child!,
                  );
                },
              );
              if (picked != null) {
                setModal(() {
                  time = picked;
                  timeController.text = HomeScreen.formatDisplayTime(picked);
                });
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      (old == null || isAddAgain) ? "Add New Reminder" : "Edit Reminder",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 15),
                    TextField(
                      controller: title,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: input("Title"),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: desc,
                      maxLines: 3,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: input("Description"),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: cat,
                      dropdownColor: colors.surface,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: input("Category"),
                      items: categoryOptions
                          .map((x) => DropdownMenuItem(value: x, child: Text(x, style: TextStyle(color: colors.textPrimary))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setModal(() => cat = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: priority,
                      dropdownColor: colors.surface,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: input("Priority"),
                      items: priorityOptions
                          .map((x) => DropdownMenuItem(value: x, child: Text(x, style: TextStyle(color: colors.textPrimary))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setModal(() => priority = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: dateController,
                      readOnly: true,
                      onTap: pickDate,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: input(
                        "Date",
                        suffixIcon: IconButton(
                          icon: Icon(
                            Icons.calendar_today_rounded,
                            color: purple,
                            size: 20,
                          ),
                          onPressed: pickDate,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: timeController,
                      readOnly: true,
                      onTap: pickTime,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: input(
                        "Time",
                        suffixIcon: IconButton(
                          icon: Icon(
                            Icons.access_time_rounded,
                            color: purple,
                            size: 20,
                          ),
                          onPressed: pickTime,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: repeatMode,
                      dropdownColor: colors.surface,
                      style: TextStyle(color: colors.textPrimary),
                      decoration: input("Repeat"),
                      items: repeatOptions
                          .map((x) => DropdownMenuItem(value: x, child: Text(x, style: TextStyle(color: colors.textPrimary))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModal(() {
                            repeatMode = val;
                            if (repeatMode == "Custom" && selectedDays.isEmpty) {
                              selectedDays.addAll(RepeatUtil.exampleDays);
                            }
                            customDaysError = null;
                          });
                        }
                      },
                    ),
                    if (repeatMode == "Custom") ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surfaceAlt,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: customDaysError != null
                                ? Colors.redAccent.withValues(alpha: 0.8)
                                : colors.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "Select Repeat Days",
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    setModal(() {
                                      selectedDays.clear();
                                      selectedDays.addAll(RepeatUtil.exampleDays);
                                      customDaysError = null;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: purple.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      "Example: Mon, Wed, Fri",
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: purple,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: RepeatUtil.allWeekdays.map((day) {
                                final isSelected = selectedDays.contains(day);
                                final dayLabel = RepeatUtil.shortWeekdayNames[day] ?? '';
                                return GestureDetector(
                                  onTap: () {
                                    setModal(() {
                                      if (isSelected) {
                                        selectedDays.remove(day);
                                      } else {
                                        selectedDays.add(day);
                                      }
                                      if (selectedDays.isNotEmpty) {
                                        customDaysError = null;
                                      }
                                    });
                                  },
                                  child: Container(
                                    width: 38,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: isSelected ? purple : colors.surface,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected ? purple : colors.border,
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      dayLabel,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                        color: isSelected ? Colors.white : colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            if (customDaysError != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                customDaysError!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ] else if (selectedDays.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                "Repeats every ${RepeatUtil.formatCustomRepeat(selectedDays).replaceFirst('Custom: ', '')}",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(sheet),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              side: BorderSide(color: colors.border),
                              foregroundColor: colors.textPrimary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text("Cancel"),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              backgroundColor: purple,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () {
                              final text = title.text.trim();
                              if (text.isEmpty) return;

                              if (repeatMode == "Custom" && selectedDays.isEmpty) {
                                setModal(() {
                                  customDaysError = "Please select at least one day for custom repeat";
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text("Please select at least one day for custom repeat"),
                                    backgroundColor: Colors.redAccent,
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                                return;
                              }

                              final finalRepeat = repeatMode == "Custom"
                                  ? RepeatUtil.formatCustomRepeat(selectedDays)
                                  : repeatMode;

                              if (old == null || isAddAgain) {
                                final newR = Reminder(
                                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                                  userId: _userId ?? '',
                                  title: text,
                                  fullTitle: text,
                                  description: desc.text.trim(),
                                  category: cat,
                                  priority: priority,
                                  date: date,
                                  time: time,
                                  repeat: finalRepeat,
                                  completed: false,
                                );
                                setState(() {
                                  reminders.add(newR);
                                });
                                Navigator.pop(sheet);
                                _syncCreateReminder(newR);
                              } else {
                                setState(() {
                                  old.title = text;
                                  old.fullTitle = text;
                                  old.description = desc.text.trim();
                                  old.category = cat;
                                  old.priority = priority;
                                  old.date = date;
                                  old.time = time;
                                  old.repeat = finalRepeat;
                                });
                                Navigator.pop(sheet);
                                _syncUpdateReminder(old);
                              }
                            },
                            child: Text((old == null || isAddAgain) ? "Create Reminder" : "Save Changes"),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  InputDecoration input(String label, {Widget? suffixIcon}) {
    final colors = context.colors;
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: colors.textSecondary),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: colors.inputFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
    );
  }

  // =========================================================
  // DELETE
  // =========================================================

  void deleteReminder(Reminder r) {
    final colors = context.colors;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          "Delete Reminder",
          style: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Delete "${r.title}"?',
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel", style: TextStyle(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.danger,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              setState(() => reminders.remove(r));
              Navigator.pop(context);
              _syncDeleteReminder(r);
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // HOLIDAY CARD
  // =========================================================

  Widget holidayCard(Holiday h, {DateTime? date}) {
    final datePrefix =
        date != null ? "${monthName(date.month)} ${date.day} • " : "";

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: cardDecoration(16),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 5,
              decoration: BoxDecoration(
                color: h.color,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: context.isDarkMode ? h.color.withValues(alpha: 0.18) : h.bgColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        h.icon,
                        color: h.color,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  h.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: context.colors.textPrimary,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: context.isDarkMode ? h.color.withValues(alpha: 0.18) : h.bgColor,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  "Holiday",
                                  style: TextStyle(
                                    color: h.color,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "$datePrefix${h.description}",
                            style: TextStyle(
                              color: context.colors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // CALENDAR PAGE
  // =========================================================

  Widget calendarPage() {
    DateTime first = DateTime(
      selectedDate.year,
      selectedDate.month,
      1,
    );

    int days = DateTime(
      selectedDate.year,
      selectedDate.month + 1,
      0,
    ).day;

    int start = first.weekday - 1;
    final now = DateTime.now();

    final monthHolidays = <MapEntry<DateTime, Holiday>>[];
    for (int d = 1; d <= days; d++) {
      final date = DateTime(selectedDate.year, selectedDate.month, d);
      final dayHolidays = HomeScreen.getHolidaysForDate(date);
      for (final h in dayHolidays) {
        monthHolidays.add(MapEntry(date, h));
      }
    }

    final selectedHolidays = HomeScreen.getHolidaysForDate(selectedDate);
    final calendarRemindersSource =
        allUserReminders.isNotEmpty ? allUserReminders : reminders;
    final selectedReminders =
        calendarRemindersSource.where((r) => sameDay(r.date, selectedDate)).toList()
          ..sort((a, b) {
            final aMinutes = a.time.hour * 60 + a.time.minute;
            final bMinutes = b.time.hour * 60 + b.time.minute;
            return aMinutes.compareTo(bMinutes);
          });

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () {
                      setState(() => nav = 0);
                    },
                    icon: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: purple,
                    ),
                  ),
                  Text(
                    "Calendar",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: context.colors.textPrimary,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () {
                  setState(() => selectedDate = now);
                },
                child: Text(
                  "Today",
                  style: TextStyle(
                    color: purple,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    selectedDate = DateTime(
                      selectedDate.year,
                      selectedDate.month - 1,
                      1,
                    );
                  });
                },
                icon: const Icon(Icons.chevron_left_rounded),
              ),

              Text(
                "${monthName(selectedDate.month)} ${selectedDate.year}",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: context.colors.textPrimary,
                ),
              ),

              IconButton(
                onPressed: () {
                  setState(() {
                    selectedDate = DateTime(
                      selectedDate.year,
                      selectedDate.month + 1,
                      1,
                    );
                  });
                },
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Row(
            children: const [
              'MON',
              'TUE',
              'WED',
              'THU',
              'FRI',
              'SAT',
              'SUN',
            ]
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),

          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: cardDecoration(20),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: start + days,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
              ),
              itemBuilder: (_, i) {
                if (i < start) return const SizedBox();

                int day = i - start + 1;

                DateTime d = DateTime(
                  selectedDate.year,
                  selectedDate.month,
                  day,
                );

                bool selected = sameDay(d, selectedDate);
                final dayHolidays = HomeScreen.getHolidaysForDate(d);
                final hasHoliday = dayHolidays.isNotEmpty;
                final hasReminder =
                    calendarRemindersSource.any((r) => sameDay(r.date, d));

                return GestureDetector(
                  onTap: () {
                    setState(() => selectedDate = d);
                  },
                  child: Container(
                    margin: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: selected ? purple : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "$day",
                          style: TextStyle(
                            color: selected ? Colors.white : context.colors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        if (hasHoliday || hasReminder) ...[
                          const SizedBox(height: 2),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (hasHoliday)
                                Container(
                                  width: 5,
                                  height: 5,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFFFDE68A)
                                        : const Color(0xFFF59E0B),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              if (hasReminder)
                                Container(
                                  width: 5,
                                  height: 5,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? Colors.white.withValues(alpha: 0.9)
                                        : purple,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF59E0B),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Holiday',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.colors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 24),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: purple,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Reminder',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.colors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 25),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Selected Date",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: context.colors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: sameDay(selectedDate, now)
                          ? purple.withValues(alpha: 0.15)
                          : (selectedDate.isBefore(DateTime(now.year, now.month, now.day))
                              ? context.colors.chipBg
                              : const Color(0xFF10B981).withValues(alpha: 0.15)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      sameDay(selectedDate, now)
                          ? "Today"
                          : (selectedDate.isBefore(DateTime(now.year, now.month, now.day))
                              ? "Past"
                              : "Upcoming"),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: sameDay(selectedDate, now)
                            ? purple
                            : (selectedDate.isBefore(DateTime(now.year, now.month, now.day))
                                ? context.colors.textSecondary
                                : const Color(0xFF10B981)),
                      ),
                    ),
                  ),
                ],
              ),
              if (selectedHolidays.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: context.isDarkMode ? const Color(0xFFF59E0B).withValues(alpha: 0.18) : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.celebration_rounded,
                        size: 14,
                        color: context.isDarkMode ? const Color(0xFFFCD34D) : const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        "${selectedHolidays.length} Holiday${selectedHolidays.length > 1 ? 's' : ''}",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: context.isDarkMode ? const Color(0xFFFCD34D) : const Color(0xFFD97706),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(height: 10),

          // Holidays for selected date
          ...selectedHolidays.map((h) => holidayCard(h, date: selectedDate)),

          // Reminders for selected date
          ...selectedReminders.map(reminderCard),

          // Empty state when neither holiday nor reminder exists
          if (selectedHolidays.isEmpty && selectedReminders.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: cardDecoration(16),
              child: Center(
                child: Text(
                  "No reminders or holidays on ${monthName(selectedDate.month)} ${selectedDate.day}",
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),

          const SizedBox(height: 24),

          // Indian Holidays this month
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  "Indian Holidays (${monthName(selectedDate.month)})",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: context.isDarkMode ? const Color(0xFFF59E0B).withValues(alpha: 0.18) : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  "${monthHolidays.length} in ${monthName(selectedDate.month)}",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: context.isDarkMode ? const Color(0xFFFCD34D) : const Color(0xFFD97706),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          if (monthHolidays.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: cardDecoration(16),
              child: Center(
                child: Text(
                  "No Indian holidays in ${monthName(selectedDate.month)} ${selectedDate.year}",
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            )
          else
            ...monthHolidays.map((entry) {
              final date = entry.key;
              final holiday = entry.value;
              return GestureDetector(
                onTap: () {
                  setState(() => selectedDate = date);
                },
                child: holidayCard(holiday, date: date),
              );
            }),

          const SizedBox(height: 80),
        ],
      ),
    );
  }

  // =========================================================
  // ADD BUTTON
  // =========================================================

  Widget addButton() {
    return FloatingActionButton.extended(
      onPressed: () => editReminder(null),
      backgroundColor: purple,
      foregroundColor: Colors.white,
      icon: const Icon(Icons.add_rounded),
      label: const Text(
        "Add Reminder",
        style: TextStyle(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // =========================================================
  // BOTTOM NAVIGATION
  // =========================================================

  Widget bottomNav() {
    final colors = context.colors;
    final isDark = context.isDarkMode;
    return Container(
      height: 70,
      decoration: BoxDecoration(
        color: colors.navBarBg,
        border: Border(
          top: BorderSide(color: colors.border),
        ),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: colors.shadow,
                  blurRadius: 15,
                ),
              ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          navItem(0, Icons.home_outlined, Icons.home_rounded, "Home"),
          navItem(1, Icons.calendar_month_outlined, Icons.calendar_month, "Calendar"),
          navItem(2, Icons.history, Icons.history_rounded, "History"),
          navItem(3, Icons.person_outline_rounded, Icons.person_rounded, "Profile"),
        ],
      ),
    );
  }

  Widget navItem(
    int index,
    IconData unselectedIcon,
    IconData selectedIcon,
    String title,
  ) {
    final bool selected = nav == index;
    final colors = context.colors;

    return GestureDetector(
      onTap: () {
        if (index == 3) {
          profile();
        } else {
          setState(() => nav = index);
        }
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            selected ? selectedIcon : unselectedIcon,
            color: selected ? colors.primary : colors.textHint,
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              color: selected ? colors.primary : colors.textHint,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // PROFILE
  // =========================================================

  void profile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ProfileScreen()),
    ).then((_) {
      _loadUserData();
    });
  }

  // =========================================================
  // HELPER FUNCTIONS
  // =========================================================

  BoxDecoration cardDecoration(double radius) {
    final colors = context.colors;
    final isDark = context.isDarkMode;
    return BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: colors.border),
      boxShadow: isDark
          ? []
          : [
              BoxShadow(
                color: colors.shadow,
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
    );
  }

  bool sameDay(DateTime a, DateTime b) {
    return a.year == b.year &&
        a.month == b.month &&
        a.day == b.day;
  }

  String weekday(DateTime d) {
    const names = [
      "Monday",
      "Tuesday",
      "Wednesday",
      "Thursday",
      "Friday",
      "Saturday",
      "Sunday"
    ];
    return names[d.weekday - 1];
  }

  String weekdayShort(DateTime d) {
    const names = [
      "MON",
      "TUE",
      "WED",
      "THU",
      "FRI",
      "SAT",
      "SUN"
    ];
    return names[d.weekday - 1];
  }

  String monthName(int month) {
    const months = [
      "January",
      "February",
      "March",
      "April",
      "May",
      "June",
      "July",
      "August",
      "September",
      "October",
      "November",
      "December"
    ];
    return months[month - 1];
  }

  IconData categoryIcon(String c) {
    switch (c) {
      case "Work":
        return Icons.work_outline;
      case "Study":
        return Icons.school_outlined;
      case "Health":
        return Icons.favorite_outline;
      case "Medicine":
        return Icons.medication_outlined;
      case "Shopping":
        return Icons.shopping_bag_outlined;
      default:
        return Icons.person_outline;
    }
  }
} 