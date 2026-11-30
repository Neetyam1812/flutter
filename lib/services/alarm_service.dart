import 'dart:async';
import 'dart:convert';
import 'package:alarm/alarm.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../Screens/alarm_ring_screen.dart';
import '../Screens/home.dart';
import '../main.dart' show navigatorKey;
import '../utils/repeat_util.dart';
import 'notification_service.dart';
import 'pref_service.dart';
import 'tts_service.dart';

class AlarmService {
  static bool _isInitialized = false;
  static bool get isInitialized => _isInitialized;
  static Completer<void>? _initCompleter;

  static bool isMockMode = false;
  static final List<AlarmSettings> mockScheduledAlarms = [];
  static final List<int> mockCancelledAlarmIds = [];

  static bool isRingScreenShowing = false;
  static int? activeRingAlarmId;

  /// Enables mock mode for unit tests without native Alarm channels
  static void enableMockMode() {
    isMockMode = true;
    _isInitialized = true;
    _initCompleter = Completer<void>()..complete();
    mockScheduledAlarms.clear();
    mockCancelledAlarmIds.clear();
    isRingScreenShowing = false;
    activeRingAlarmId = null;
  }

  /// Resets mock mode
  static void resetMock() {
    isMockMode = false;
    _isInitialized = false;
    _initCompleter = null;
    mockScheduledAlarms.clear();
    mockCancelledAlarmIds.clear();
    isRingScreenShowing = false;
    activeRingAlarmId = null;
  }

  static const String _keyAlarmMetaPrefix = 'alarm_meta_';
  static StreamSubscription<AlarmSettings>? _ringSubscription;

  /// Alarm ID calculation scheme fitting inside standard signed 32-bit integer.
  /// Slots 0..89 = scheduled occurrences, Slot 99 = the ONE snooze alarm of the reminder.
  static int alarmId(String reminderId, int slot) {
    final base = (NotificationService.getBaseNotificationId(reminderId).abs() % 20000000);
    return base * 100 + slot;
  }

  /// Ensures AlarmService is initialized before scheduling or snoozing
  static Future<void> ensureInitialized() async {
    if (_isInitialized) return;
    if (_initCompleter != null) {
      return _initCompleter!.future;
    }
    return initialize();
  }

  /// Initializes the Alarm plugin, listens to ringStream, and verifies cold-start alarms.
  static Future<void> initialize() async {
    if (_isInitialized) return;
    if (_initCompleter != null) return _initCompleter!.future;
    final completer = Completer<void>();
    _initCompleter = completer;

    try {
      if (!isMockMode) {
        await Alarm.init();
      }
      _isInitialized = true;
      debugPrint('[AlarmService] Initialized successfully');

      // Listen to alarm ring stream
      _ringSubscription?.cancel();
      _ringSubscription = Alarm.ringStream.stream.listen((alarmSettings) async {
        await _onAlarmRinging(alarmSettings);
      });

      // Check if any alarm is currently ringing on launch
      await checkActiveAlarms();

      // Top-up repeats after AlarmService initializes
      unawaited(NotificationService.rescheduleAllActiveReminders());

      completer.complete();
    } catch (e, stack) {
      debugPrint('ERROR: [AlarmService] Initialization failed: $e\n$stack');
      completer.completeError(e, stack);
      _initCompleter = null;
    }
  }

  /// Checks if any alarm is currently ringing or scheduled
  static Future<void> checkActiveAlarms() async {
    try {
      final alarms = await getAlarms();
      debugPrint('[AlarmService] Currently registered alarms: ${alarms.length}');
      for (final a in alarms) {
        if (await isRinging(a.id)) {
          debugPrint('[AlarmService] Found actively ringing alarm on launch: ${a.id}');
          await _onAlarmRinging(a);
          break;
        }
      }
    } catch (e) {
      debugPrint('DEBUG: [AlarmService] Error checking active alarms: $e');
    }
  }

  /// Handles an alarm ringing event
  static Future<void> _onAlarmRinging(AlarmSettings alarmSettings) async {
    try {
      if (kDebugMode) {
        debugPrint('[AlarmFlow] alarm rang: id=${alarmSettings.id}, time=${alarmSettings.dateTime}');
      }

      // Must not push a second ring screen for the same alarm (ringStream + checkActiveAlarms)
      if (isRingScreenShowing && activeRingAlarmId == alarmSettings.id) {
        debugPrint('[AlarmService] Ring screen already showing for alarm ${alarmSettings.id}; skipping duplicate push');
        return;
      }
      activeRingAlarmId = alarmSettings.id;

      final metadata = await getAlarmMetadata(alarmSettings.id);
      final reminderId = metadata['reminderId']?.toString() ?? '';
      final category = metadata['category']?.toString() ?? 'Medicine';
      final title = metadata['title']?.toString().isNotEmpty == true
          ? metadata['title'].toString()
          : (alarmSettings.notificationSettings.title.isNotEmpty
              ? alarmSettings.notificationSettings.title
              : 'Reminder');
      final desc = metadata['description']?.toString() ??
          alarmSettings.notificationSettings.body;

      final isMedicine = category.trim().toLowerCase() == 'medicine' ||
          category.trim().toLowerCase() == 'medical';

      // Spoken medicine reminder TTS announcement (stays for Medicine only)
      if (isMedicine) {
        final ttsEnabled = await PrefService.getMedicineTtsEnabled();
        if (ttsEnabled) {
          await TtsService.speakMedicineReminder(medicineTitle: title);
        }
      }

      // Top-up repeats for the single affected reminder
      if (reminderId.isNotEmpty) {
        unawaited(NotificationService.rescheduleReminderById(reminderId));
      }

      // If navigatorKey.currentState is null, retry every 250 ms for up to 5 s
      int waited = 0;
      while (navigatorKey.currentState == null && waited < 5000) {
        await Future.delayed(const Duration(milliseconds: 250));
        waited += 250;
      }

      if (navigatorKey.currentState == null) {
        debugPrint('ERROR: [AlarmService] navigatorKey.currentState is null after 5 s; cannot push ring screen');
        return;
      }

      // Guard splash navigation while push is happening
      isRingScreenShowing = true;

      // Open the AlarmRingScreen
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (context) => AlarmRingScreen(
            alarmSettings: alarmSettings,
            title: title,
            description: desc,
            category: category,
            reminderId: reminderId,
          ),
        ),
      );
    } catch (e, stack) {
      isRingScreenShowing = false;
      debugPrint('ERROR: [AlarmService] Error handling ringing alarm: $e\n$stack');
    }
  }

  /// Pure function calculating upcoming occurrences for a reminder at or after [now]
  /// and at or after the reminder's own start (r.date + r.time).
  /// Uses calendar arithmetic (DateTime(y, m, d + i, h, min)), never Duration(days: i).
  static List<DateTime> upcomingOccurrences(Reminder r, {DateTime? now}) {
    final effectiveNow = now ?? DateTime.now();
    final reminderStart = DateTime(
      r.date.year,
      r.date.month,
      r.date.day,
      r.time.hour,
      r.time.minute,
    );

    final repeat = r.repeat.trim();
    final lowerRepeat = repeat.toLowerCase();

    // One-time reminder ('None')
    if (lowerRepeat == 'none' || repeat.isEmpty) {
      if (!reminderStart.isBefore(effectiveNow)) {
        return [reminderStart];
      }
      return [];
    }

    // Daily: next 14 occurrences, starting on the first day whose time is still ahead and that is on/after the start date.
    if (lowerRepeat == 'daily') {
      final occurrences = <DateTime>[];
      final startDay = DateTime(r.date.year, r.date.month, r.date.day);
      final currentDay = DateTime(effectiveNow.year, effectiveNow.month, effectiveNow.day);

      DateTime firstDay;
      if (currentDay.isAfter(startDay)) {
        final todayCandidate = DateTime(
          effectiveNow.year,
          effectiveNow.month,
          effectiveNow.day,
          r.time.hour,
          r.time.minute,
        );
        if (todayCandidate.isBefore(effectiveNow)) {
          firstDay = DateTime(effectiveNow.year, effectiveNow.month, effectiveNow.day + 1);
        } else {
          firstDay = currentDay;
        }
      } else {
        // startDay is today or in the future
        final startCandidate = DateTime(
          startDay.year,
          startDay.month,
          startDay.day,
          r.time.hour,
          r.time.minute,
        );
        if (startCandidate.isBefore(effectiveNow)) {
          firstDay = DateTime(startDay.year, startDay.month, startDay.day + 1);
        } else {
          firstDay = startDay;
        }
      }

      for (int i = 0; i < 14; i++) {
        occurrences.add(
          DateTime(firstDay.year, firstDay.month, firstDay.day + i, r.time.hour, r.time.minute),
        );
      }
      return occurrences;
    }

    // Weekly: weekday of r.date, next 8 occurrences, 7 calendar days apart.
    if (lowerRepeat == 'weekly') {
      final occurrences = <DateTime>[];
      final targetWeekday = r.date.weekday;
      final startDay = r.date.isAfter(effectiveNow)
          ? DateTime(r.date.year, r.date.month, r.date.day)
          : DateTime(effectiveNow.year, effectiveNow.month, effectiveNow.day);

      int diff = targetWeekday - startDay.weekday;
      if (diff < 0) diff += 7;
      DateTime candidateDay = DateTime(startDay.year, startDay.month, startDay.day + diff);
      DateTime candidate = DateTime(
        candidateDay.year,
        candidateDay.month,
        candidateDay.day,
        r.time.hour,
        r.time.minute,
      );

      if (candidate.isBefore(effectiveNow) || candidate.isBefore(reminderStart)) {
        candidateDay = DateTime(candidateDay.year, candidateDay.month, candidateDay.day + 7);
      }

      for (int i = 0; i < 8; i++) {
        occurrences.add(
          DateTime(
            candidateDay.year,
            candidateDay.month,
            candidateDay.day + (i * 7),
            r.time.hour,
            r.time.minute,
          ),
        );
      }
      return occurrences;
    }

    // Monthly: next 6 months using day-of-month r.date.day, clamped to the month length each month
    // (31 -> 28/29/30 in short months, back to 31 afterwards).
    if (lowerRepeat == 'monthly') {
      final occurrences = <DateTime>[];
      final targetDay = r.date.day;

      final startRef = effectiveNow.isAfter(reminderStart) ? effectiveNow : reminderStart;
      int year = startRef.year;
      int month = startRef.month;

      while (occurrences.length < 6) {
        final lastDayOfMonth = DateTime(year, month + 1, 0).day;
        final clampedDay = targetDay > lastDayOfMonth ? lastDayOfMonth : targetDay;
        final candidate = DateTime(year, month, clampedDay, r.time.hour, r.time.minute);

        if (!candidate.isBefore(effectiveNow) && !candidate.isBefore(reminderStart)) {
          occurrences.add(candidate);
        }

        month++;
        if (month > 12) {
          year++;
          month = 1;
        }
      }
      return occurrences;
    }

    // Custom: parse days with RepeatUtil.parseCustomRepeatDays;
    // include every date in the next 28 days whose weekday is selected; cap 60.
    // If no day can be parsed, log a WARNING and schedule nothing.
    if (RepeatUtil.isCustomRepeat(repeat)) {
      final selectedWeekdays = RepeatUtil.parseCustomRepeatDays(repeat);
      if (selectedWeekdays.isEmpty) {
        debugPrint('WARNING: [AlarmService] No valid weekdays parsed for custom repeat "$repeat"');
        return [];
      }
      final selectedSet = selectedWeekdays.toSet();
      final occurrences = <DateTime>[];

      final startDay = effectiveNow.isAfter(reminderStart)
          ? DateTime(effectiveNow.year, effectiveNow.month, effectiveNow.day)
          : DateTime(r.date.year, r.date.month, r.date.day);

      final todayCand = DateTime(
        startDay.year,
        startDay.month,
        startDay.day,
        r.time.hour,
        r.time.minute,
      );
      final int startOffset = todayCand.isBefore(effectiveNow) || todayCand.isBefore(reminderStart) ? 1 : 0;

      for (int i = startOffset; i < startOffset + 28; i++) {
        final candDay = DateTime(startDay.year, startDay.month, startDay.day + i);
        if (selectedSet.contains(candDay.weekday)) {
          final cand = DateTime(
            candDay.year,
            candDay.month,
            candDay.day,
            r.time.hour,
            r.time.minute,
          );
          if (!cand.isBefore(effectiveNow) && !cand.isBefore(reminderStart)) {
            occurrences.add(cand);
            if (occurrences.length >= 60) break;
          }
        }
      }
      return occurrences;
    }

    return [];
  }

  /// Schedules a full-screen looping alarm for a reminder.
  /// Calls cancelScheduledOccurrences first and never touches slot 99.
  static Future<void> scheduleReminderAlarm(Reminder reminder) async {
    final id = reminder.id;
    if (id == null || id.isEmpty) return;

    // Do not schedule alarms if master notifications switch is disabled or reminder is completed
    final notifsEnabled = await PrefService.getNotificationsEnabled();
    if (!notifsEnabled || reminder.completed) {
      await cancelAllForReminder(id);
      return;
    }

    final alarmMode = await PrefService.getAlarmModeEnabled();
    if (!alarmMode) {
      await cancelAllForReminder(id);
      return;
    }

    try {
      await ensureInitialized();
    } catch (e) {
      debugPrint('ERROR: [AlarmService] ensureInitialized failed: $e');
    }

    if (!_isInitialized && !isMockMode) {
      debugPrint('ERROR: [AlarmService] Cannot schedule alarms: AlarmService failed to initialize');
      return;
    }

    // First cancel scheduled occurrences only (0..89); never touch slot 99 or ringing alarms
    await cancelScheduledOccurrences(id);

    final occurrences = upcomingOccurrences(reminder);
    if (occurrences.isEmpty) return;

    final vibrationEnabled = await PrefService.getVibrationEnabled();
    final rawTitle = reminder.fullTitle.isNotEmpty ? reminder.fullTitle : reminder.title;
    final title = rawTitle.trim().isNotEmpty ? rawTitle.trim() : 'Reminder';
    final desc = reminder.description.isNotEmpty
        ? reminder.description
        : (reminder.category.toLowerCase() == 'medicine'
            ? 'Time to take your scheduled medication'
            : 'Scheduled reminder alert');

    final category = reminder.category.isNotEmpty ? reminder.category : 'Personal';

    for (int slot = 0; slot < occurrences.length && slot < 90; slot++) {
      final occ = occurrences[slot];
      final aId = alarmId(id, slot);

      final settings = AlarmSettings(
        id: aId,
        dateTime: occ,
        assetAudioPath: 'assets/audio/medicine_alarm.wav',
        loopAudio: true,
        vibrate: vibrationEnabled,
        volume: 1.0,
        fadeDuration: 0.0,
        warningNotificationOnKill: false,
        androidFullScreenIntent: true,
        notificationSettings: NotificationSettings(
          title: title,
          body: desc,
          stopButton: 'Stop',
        ),
      );

      bool setSucceeded = false;
      try {
        if (isMockMode) {
          mockScheduledAlarms.removeWhere((a) => a.id == aId);
          mockScheduledAlarms.add(settings);
          setSucceeded = true;
        } else if (_isInitialized) {
          await Alarm.set(alarmSettings: settings);
          setSucceeded = true;
        }
      } catch (e, stack) {
        debugPrint('ERROR: [AlarmService] Failed to set alarm $aId: $e\n$stack');
      }

      if (setSucceeded) {
        await saveAlarmMetadata(aId, {
          'reminderId': id,
          'title': title,
          'description': desc,
          'category': category,
          'repeat': reminder.repeat,
          'repeatSlot': slot,
          'occurrence': occ.toIso8601String(),
          'time': '${reminder.time.hour}:${reminder.time.minute}',
        });
        if (kDebugMode) {
          debugPrint('[AlarmFlow] alarm scheduled: id=$aId, slot=$slot, time=$occ');
        }
        debugPrint(
          'DEBUG: [AlarmService] Scheduled alarm (id: $aId, slot: $slot) for "$title" at $occ',
        );
      } else {
        debugPrint('ERROR: [AlarmService] Alarm.set was not executed or failed for alarm $aId');
      }
    }

    // Enforce global cap 300 alarms for the whole app (soonest first)
    await _enforceGlobalAlarmCap();
  }

  /// Global cap of 300 alarms for the whole app (soonest first)
  static Future<void> _enforceGlobalAlarmCap() async {
    try {
      final allAlarms = await getAlarms();
      if (allAlarms.length <= 300) return;

      final sorted = List<AlarmSettings>.from(allAlarms)
        ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

      final excess = sorted.sublist(300);
      for (final a in excess) {
        final isSnooze = a.id % 100 == 99;
        if (isSnooze) continue;
        final ringing = await isRinging(a.id);
        if (ringing) continue;

        if (isMockMode) {
          mockScheduledAlarms.removeWhere((item) => item.id == a.id);
          mockCancelledAlarmIds.add(a.id);
        } else if (_isInitialized) {
          await Alarm.stop(a.id);
        }
        await clearAlarmMetadata(a.id);
      }
    } catch (e) {
      debugPrint('DEBUG: [AlarmService] Error enforcing global alarm cap: $e');
    }
  }

  /// Cancels slots 0..89 only. It must NOT cancel snooze slot 99 and must NOT stop an alarm
  /// that is currently ringing (check Alarm.isRinging(id) first and skip it).
  static Future<void> cancelScheduledOccurrences(String reminderId) async {
    if (reminderId.isEmpty) return;
    try {
      final minId = alarmId(reminderId, 0);
      final maxId = alarmId(reminderId, 89);

      if (isMockMode) {
        mockScheduledAlarms.removeWhere((a) {
          if (a.id >= minId && a.id <= maxId) {
            mockCancelledAlarmIds.add(a.id);
            return true;
          }
          return false;
        });
      } else {
        final alarms = await getAlarms();
        for (final a in alarms) {
          if (a.id >= minId && a.id <= maxId) {
            final ringing = await isRinging(a.id);
            if (!ringing) {
              await Alarm.stop(a.id);
            }
          }
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(_keyAlarmMetaPrefix)).toList();
      for (final k in keys) {
        final idStr = k.substring(_keyAlarmMetaPrefix.length);
        final aId = int.tryParse(idStr);
        if (aId != null && aId >= minId && aId <= maxId) {
          if (!isMockMode) {
            final ringing = await isRinging(aId);
            if (ringing) continue;
          }
          await prefs.remove(k);
        }
      }
    } catch (e) {
      debugPrint('DEBUG: [AlarmService] Error in cancelScheduledOccurrences for $reminderId: $e');
    }
  }

  /// Cancels slots 0..99 including snooze and ringing;
  /// Use it for delete, completing a NON-repeating reminder, master Notifications OFF,
  /// Alarm mode OFF, and logout.
  static Future<void> cancelAllForReminder(String reminderId) async {
    if (reminderId.isEmpty) return;
    try {
      final minId = alarmId(reminderId, 0);
      final maxId = alarmId(reminderId, 99);

      if (isMockMode) {
        mockScheduledAlarms.removeWhere((a) {
          if (a.id >= minId && a.id <= maxId) {
            mockCancelledAlarmIds.add(a.id);
            return true;
          }
          return false;
        });
      } else {
        final alarms = await getAlarms();
        for (final a in alarms) {
          if (a.id >= minId && a.id <= maxId) {
            await Alarm.stop(a.id);
          }
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(_keyAlarmMetaPrefix)).toList();
      for (final k in keys) {
        final idStr = k.substring(_keyAlarmMetaPrefix.length);
        final aId = int.tryParse(idStr);
        if (aId != null && aId >= minId && aId <= maxId) {
          await prefs.remove(k);
        }
      }
      if (kDebugMode) {
        debugPrint('[AlarmFlow] snooze cancelled for reminder $reminderId');
      }
    } catch (e) {
      debugPrint('DEBUG: [AlarmService] Error in cancelAllForReminder for $reminderId: $e');
    }
  }

  /// Compatibility alias for cancelAllForReminder
  static Future<void> cancelAlarm(String reminderId) async {
    await cancelAllForReminder(reminderId);
  }

  /// Stops snooze and any ringing alarm for a repeating reminder when an occurrence is completed.
  static Future<void> stopSnoozeAndRinging(String reminderId) async {
    if (reminderId.isEmpty) return;
    try {
      final snoozeId = alarmId(reminderId, 99);
      await stop(snoozeId);
      await clearAlarmMetadata(snoozeId);

      final minId = alarmId(reminderId, 0);
      final maxId = alarmId(reminderId, 89);
      final alarms = await getAlarms();
      for (final a in alarms) {
        if (a.id >= minId && a.id <= maxId) {
          final ringing = await isRinging(a.id);
          if (ringing) {
            await stop(a.id);
          }
        }
      }
      if (kDebugMode) {
        debugPrint('[AlarmFlow] snooze cancelled for reminder $reminderId');
      }
    } catch (e) {
      debugPrint('DEBUG: [AlarmService] Error in stopSnoozeAndRinging for $reminderId: $e');
    }
  }

  /// Stops all alarms associated with a specific reminderId immediately.
  static Future<void> stopByReminderId(String reminderId) async {
    await cancelAllForReminder(reminderId);
  }

  /// Cancels all alarms on the device.
  static Future<void> cancelAll() async {
    try {
      if (isMockMode) {
        mockCancelledAlarmIds.addAll(mockScheduledAlarms.map((a) => a.id));
        mockScheduledAlarms.clear();
      } else if (_isInitialized) {
        await Alarm.stopAll();
      }
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(_keyAlarmMetaPrefix)).toList();
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (e) {
      debugPrint('DEBUG: [AlarmService] Error in cancelAll: $e');
    }
  }

  /// Stops a specific alarm by ID.
  static Future<void> stop(int alarmId) async {
    try {
      if (isMockMode) {
        mockScheduledAlarms.removeWhere((a) => a.id == alarmId);
        mockCancelledAlarmIds.add(alarmId);
      } else if (_isInitialized) {
        await Alarm.stop(alarmId);
      }
      await TtsService.stop();
    } catch (e) {
      debugPrint('DEBUG: [AlarmService] Error stopping alarm $alarmId: $e');
    }
  }

  /// Snoozes an alarm by [minutes] (default 5 minutes).
  /// Stops the ringing alarm, resolves reminderId, sets snooze alarm with id alarmId(reminderId, 99) at now + 5 min.
  static Future<void> snooze(
    int alarmIdParam,
    int minutes, {
    String reminderId = '',
    String title = 'Reminder',
    String description = '',
    String category = 'Medicine',
  }) async {
    try {
      await ensureInitialized();
    } catch (e) {
      debugPrint('ERROR: [AlarmService] ensureInitialized failed: $e');
    }

    if (!_isInitialized && !isMockMode) {
      debugPrint('ERROR: [AlarmService] Cannot snooze: AlarmService failed to initialize');
      return;
    }

    try {
      // (1) Stop the ringing alarm
      await stop(alarmIdParam);

      // (2) Resolve reminderId (argument or metadata)
      final originalMeta = await getAlarmMetadata(alarmIdParam);
      String realReminderId = reminderId.isNotEmpty
          ? reminderId
          : (originalMeta['reminderId']?.toString() ?? '');

      if (realReminderId.isEmpty) {
        realReminderId = alarmIdParam.toString();
      }

      final snoozeAlarmId = alarmId(realReminderId, 99);
      // If the ringing alarm was the snooze alarm itself or another snooze exists, stop it before setting the new one
      await stop(snoozeAlarmId);

      final vibrationEnabled = await PrefService.getVibrationEnabled();
      final snoozeTime = DateTime.now().add(Duration(minutes: minutes));

      final titleToUse = title.isNotEmpty
          ? title
          : (originalMeta['title']?.toString() ?? 'Reminder');
      final descToUse = description.isNotEmpty
          ? description
          : (originalMeta['description']?.toString() ?? '');
      final catToUse = category.isNotEmpty
          ? category
          : (originalMeta['category']?.toString() ?? 'Medicine');

      final settings = AlarmSettings(
        id: snoozeAlarmId,
        dateTime: snoozeTime,
        assetAudioPath: 'assets/audio/medicine_alarm.wav',
        loopAudio: true,
        vibrate: vibrationEnabled,
        volume: 1.0,
        fadeDuration: 0.0,
        warningNotificationOnKill: false,
        androidFullScreenIntent: true,
        notificationSettings: NotificationSettings(
          title: '[Snoozed $minutes min] $titleToUse',
          body: descToUse,
          stopButton: 'Stop',
        ),
      );

      bool setSucceeded = false;
      try {
        if (isMockMode) {
          mockScheduledAlarms.removeWhere((a) => a.id == snoozeAlarmId);
          mockScheduledAlarms.add(settings);
          setSucceeded = true;
        } else if (_isInitialized) {
          await Alarm.set(alarmSettings: settings);
          setSucceeded = true;
        }
      } catch (e, stack) {
        debugPrint('ERROR: [AlarmService] Failed to set snooze alarm $snoozeAlarmId: $e\n$stack');
      }

      if (setSucceeded) {
        await saveAlarmMetadata(snoozeAlarmId, {
          'reminderId': realReminderId,
          'title': titleToUse,
          'description': descToUse,
          'category': catToUse,
          'isSnooze': true,
        });
        if (kDebugMode) {
          debugPrint('[AlarmFlow] snooze set: id=$snoozeAlarmId at $snoozeTime');
        }
        debugPrint(
          'DEBUG: [AlarmService] Snoozed reminder $realReminderId for $minutes minutes until $snoozeTime (alarmId: $snoozeAlarmId)',
        );
      } else {
        debugPrint('ERROR: [AlarmService] Alarm.set was not executed or failed for snooze alarm $snoozeAlarmId');
      }

      // Top-up repeats for the single affected reminder after snooze
      unawaited(NotificationService.rescheduleReminderById(realReminderId));
    } catch (e, stack) {
      debugPrint('ERROR: [AlarmService] Failed to snooze alarm $alarmIdParam: $e\n$stack');
    }
  }

  /// Checks if an alarm is currently ringing
  static Future<bool> isRinging(int alarmId) async {
    if (isMockMode || !_isInitialized) {
      return false;
    }
    try {
      return await Alarm.isRinging(alarmId);
    } catch (_) {
      return false;
    }
  }

  /// Returns all active alarms
  static Future<List<AlarmSettings>> getAlarms() async {
    if (isMockMode) {
      return List.unmodifiable(mockScheduledAlarms);
    }
    if (!_isInitialized) {
      return [];
    }
    try {
      return await Alarm.getAlarms();
    } catch (_) {
      return [];
    }
  }

  // ===========================================================================
  // METADATA PERSISTENCE
  // ===========================================================================

  static Future<void> saveAlarmMetadata(int alarmId, Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_keyAlarmMetaPrefix$alarmId', jsonEncode(data));
    } catch (e) {
      debugPrint('DEBUG: Error saving alarm metadata: $e');
    }
  }

  static Future<Map<String, dynamic>> getAlarmMetadata(int alarmId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('$_keyAlarmMetaPrefix$alarmId');
      if (str != null && str.isNotEmpty) {
        return jsonDecode(str) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('DEBUG: Error reading alarm metadata: $e');
    }
    return {};
  }

  static Future<void> clearAlarmMetadata(int alarmId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_keyAlarmMetaPrefix$alarmId');
    } catch (_) {}
  }
}
