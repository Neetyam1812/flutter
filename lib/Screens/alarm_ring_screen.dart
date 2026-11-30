import 'dart:async';
import 'package:alarm/alarm.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../main.dart' show navigatorKey;
import '../services/alarm_service.dart';
import '../services/pref_service.dart';
import '../services/tts_service.dart';
import 'home.dart';
import 'login.dart';

class AlarmRingScreen extends StatefulWidget {
  final AlarmSettings alarmSettings;
  final String title;
  final String description;
  final String category;
  final String reminderId;
  final bool enableClockTimer;
  final bool? isColdStart;

  const AlarmRingScreen({
    super.key,
    required this.alarmSettings,
    required this.title,
    this.description = '',
    this.category = 'Medicine',
    this.reminderId = '',
    this.enableClockTimer = true,
    this.isColdStart,
  });

  @override
  State<AlarmRingScreen> createState() => _AlarmRingScreenState();
}

class _AlarmRingScreenState extends State<AlarmRingScreen>
    with WidgetsBindingObserver {
  late DateTime _currentTime;
  Timer? _clockTimer;
  final FocusNode _focusNode = FocusNode();
  bool _isActionTaken = false;

  static const MethodChannel _alarmControlChannel =
      MethodChannel('com.example.reminder/alarm_control');

  late DateTime _screenActivatedAt;
  DateTime _lastPowerPressTime = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastVolumePressTime = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    AlarmService.isRingScreenShowing = true;
    if (kDebugMode) {
      debugPrint('[AlarmFlow] ring screen shown for alarm ${widget.alarmSettings.id} (reminderId: ${widget.reminderId})');
    }
    WidgetsBinding.instance.addObserver(this);
    _currentTime = DateTime.now();
    _screenActivatedAt = DateTime.now();

    if (widget.enableClockTimer) {
      _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {
            _currentTime = DateTime.now();
          });
        }
      });
    }

    _initAlarmControlChannel();
  }

  void _initAlarmControlChannel() {
    try {
      _alarmControlChannel.invokeMethod('setRingScreenActive', {'active': true});
      _alarmControlChannel.setMethodCallHandler((call) async {
        if (call.method == 'onScreenOff') {
          // Guard against false triggers: ignore SCREEN_OFF within 1500 ms after ring screen becomes active
          if (DateTime.now().difference(_screenActivatedAt).inMilliseconds < 1500) {
            debugPrint('DEBUG: [AlarmRingScreen] Ignored SCREEN_OFF within 1500ms of activation');
            return;
          }
          // Debounce 1000ms
          if (DateTime.now().difference(_lastPowerPressTime).inMilliseconds < 1000) {
            return;
          }
          _lastPowerPressTime = DateTime.now();
          await _completeAlarm(fromTap: false);
        } else if (call.method == 'onVolumePressed') {
          // Debounce 1000ms
          if (DateTime.now().difference(_lastVolumePressTime).inMilliseconds < 1000) {
            return;
          }
          _lastVolumePressTime = DateTime.now();
          await _snoozeAlarm(fromTap: false);
        }
      });
    } catch (e) {
      debugPrint('DEBUG: [AlarmRingScreen] Error initializing alarm control channel: $e');
    }
  }

  @override
  void dispose() {
    AlarmService.isRingScreenShowing = false;
    if (AlarmService.activeRingAlarmId == widget.alarmSettings.id) {
      AlarmService.activeRingAlarmId = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _focusNode.dispose();
    try {
      _alarmControlChannel.invokeMethod('setRingScreenActive', {'active': false});
      _alarmControlChannel.setMethodCallHandler(null);
    } catch (_) {}
    TtsService.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Completion relies strictly on the native 'onScreenOff' channel callback.
    // Pausing/inactivating via Home, Recents, notification shade, or calls must NEVER complete a reminder.
  }

  Future<void> _completeAlarm({bool fromTap = false}) async {
    if (_isActionTaken) return;
    _isActionTaken = true;

    // Haptic feedback: one short vibration (~120ms) for Complete
    try {
      await _alarmControlChannel.invokeMethod('vibrateFeedback', {'type': 'complete'});
      HapticFeedback.mediumImpact();
    } catch (_) {}

    String remId = widget.reminderId;
    if (remId.isEmpty) {
      try {
        final meta = await AlarmService.getAlarmMetadata(widget.alarmSettings.id);
        remId = meta['reminderId']?.toString() ?? '';
      } catch (_) {}
    }

    try {
      // (1) Stop the alarm sound immediately & stop TTS
      await TtsService.stop();
      await AlarmService.stop(widget.alarmSettings.id);

      // (2) Call the unified completion logic (local phase is awaited)
      if (remId.isNotEmpty) {
        await HomeScreen.completeReminder(
          remId,
          onInitialBackendFinished: () async {
            try {
              await _alarmControlChannel.invokeMethod('releaseWakeLock');
            } catch (_) {}
          },
        );
      } else {
        try {
          await _alarmControlChannel.invokeMethod('releaseWakeLock');
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('DEBUG: [AlarmRingScreen] Error completing reminder: $e');
      try {
        await _alarmControlChannel.invokeMethod('releaseWakeLock');
      } catch (_) {}
    }

    if (fromTap) {
      // Tapping Complete navigates to Home with the root navigator from main.dart
      bool hasValidSession = false;
      try {
        final loggedIn = await PrefService.isLoggedIn();
        final userId = await PrefService.getUserId();
        hasValidSession = loggedIn && userId != null && userId.trim().isNotEmpty;
      } catch (_) {}

      final nav = navigatorKey.currentState ?? (mounted ? Navigator.of(context, rootNavigator: true) : null);
      nav?.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => hasValidSession ? const HomeScreen() : const LoginScreen(),
        ),
        (route) => false,
      );
    } else {
      // Screen-off completion keeps _exitScreen so Home is not shown over lockscreen
      _exitScreen();
    }
  }

  Future<void> _snoozeAlarm({bool fromTap = false}) async {
    if (_isActionTaken) return;
    _isActionTaken = true;

    // Haptic feedback: two short pulses for Snooze
    try {
      await _alarmControlChannel.invokeMethod('vibrateFeedback', {'type': 'snooze'});
      HapticFeedback.lightImpact();
      Future.delayed(const Duration(milliseconds: 100), () {
        HapticFeedback.lightImpact();
      });
    } catch (_) {}

    String remId = widget.reminderId;
    if (remId.isEmpty) {
      try {
        final meta = await AlarmService.getAlarmMetadata(widget.alarmSettings.id);
        remId = meta['reminderId']?.toString() ?? '';
      } catch (_) {}
    }

    try {
      await TtsService.stop();
      await AlarmService.snooze(
        widget.alarmSettings.id,
        5,
        reminderId: remId,
        title: widget.title,
        description: widget.description,
        category: widget.category,
      );
    } catch (e) {
      debugPrint('DEBUG: [AlarmRingScreen] Error snoozing alarm: $e');
    } finally {
      try {
        await _alarmControlChannel.invokeMethod('releaseWakeLock');
      } catch (_) {}
    }

    if (fromTap) {
      // Tapping Snooze navigates to user dashboard (HomeScreen)
      bool hasValidSession = false;
      try {
        final loggedIn = await PrefService.isLoggedIn();
        final userId = await PrefService.getUserId();
        hasValidSession = loggedIn && userId != null && userId.trim().isNotEmpty;
      } catch (_) {}

      final nav = navigatorKey.currentState ?? (mounted ? Navigator.of(context, rootNavigator: true) : null);
      nav?.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => hasValidSession ? const HomeScreen() : const LoginScreen(),
        ),
        (route) => false,
      );
    } else {
      _exitScreen();
    }
  }

  void _exitScreen() {
    final coldStart = widget.isColdStart ?? !HomeScreen.hasActiveState;
    if (coldStart) {
      SystemNavigator.pop();
    } else if (mounted) {
      Navigator.of(context, rootNavigator: true).maybePop();
    }
  }

  IconData _getCategoryIcon(String cat) {
    switch (cat.trim().toLowerCase()) {
      case 'work':
        return Icons.work_outline;
      case 'study':
        return Icons.school_outlined;
      case 'health':
        return Icons.favorite_outline;
      case 'medicine':
        return Icons.medication_outlined;
      case 'shopping':
        return Icons.shopping_bag_outlined;
      default:
        return Icons.person_outline;
    }
  }

  Color _getCategoryColor(String cat) {
    switch (cat.trim().toLowerCase()) {
      case 'medicine':
        return const Color(0xFFEF4444);
      case 'health':
        return const Color(0xFF10B981);
      case 'work':
        return const Color(0xFF3B82F6);
      case 'study':
        return const Color(0xFF6366F1);
      case 'shopping':
        return const Color(0xFFEC4899);
      default:
        return const Color(0xFF8B5CF6);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMedicine = widget.category.trim().toLowerCase() == 'medicine' ||
        widget.category.trim().toLowerCase() == 'medical';

    final subtitle = isMedicine
        ? 'Time to take your medicine'
        : 'Time for your reminder';

    final timeFormat = DateFormat('hh:mm a');
    final dateFormat = DateFormat('EEEE, MMMM d, y');
    final timeStr = timeFormat.format(_currentTime);
    final dateStr = dateFormat.format(_currentTime);

    final catColor = _getCategoryColor(widget.category);
    final catIcon = _getCategoryIcon(widget.category);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
      body: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (KeyEvent event) {
          if (event is KeyDownEvent) {
            // Volume button: snooze 5 min
            if (event.logicalKey == LogicalKeyboardKey.audioVolumeDown ||
                event.logicalKey == LogicalKeyboardKey.audioVolumeUp) {
              _snoozeAlarm();
            }
          }
        },
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              children: [
                const Spacer(flex: 1),

                // Category Chip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: catColor.withValues(alpha: 0.4), width: 1.2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(catIcon, color: catColor, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        widget.category,
                        style: TextStyle(
                          color: catColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // Pulsing Alarm Icon
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                    border: Border.all(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.3),
                      width: 2,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.alarm,
                      size: 48,
                      color: Color(0xFFEF4444),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Current Time
                Text(
                  timeStr,
                  style: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 6),

                // Current Date
                Text(
                  dateStr,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF94A3B8),
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 36),

                // Reminder Title
                Text(
                  widget.title.trim().isNotEmpty ? widget.title : 'Reminder',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),

                // Subtitle
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFFCBD5E1),
                    fontWeight: FontWeight.w500,
                  ),
                ),

                // Description (if present)
                if (widget.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      widget.description.trim(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                ],

                const Spacer(flex: 2),

                // Buttons: Snooze 5 min & Complete
                Row(
                  children: [
                    // Snooze 5 min Button
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _snoozeAlarm(fromTap: true),
                        icon: const Icon(Icons.snooze_rounded, size: 20),
                        label: const Text(
                          'Snooze 5 min',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF334155),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Complete Button
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _completeAlarm(fromTap: true),
                        icon: const Icon(Icons.alarm_off_rounded, size: 20),
                        label: const Text(
                          'Complete',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEF4444),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 4,
                          shadowColor: const Color(0x66EF4444),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Hardware button guidance hint
                const Text(
                  'Power button: Complete  |  Volume button: Snooze 5 min',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  }
}
