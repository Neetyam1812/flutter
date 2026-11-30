import 'dart:async';
import 'package:flutter/material.dart';
import '../services/alarm_service.dart';
import '../services/pref_service.dart';
import 'home.dart';
import 'login.dart';

class SplashScreen extends StatefulWidget {
  final Duration delay;
  const SplashScreen({super.key, this.delay = const Duration(seconds: 3)});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;
  bool _hasNavigated = false;
  Future<bool>? _sessionCheckFuture;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  void _checkSession() {
    // Initiate session check concurrently during splash delay
    _sessionCheckFuture = _safeCheckSession();

    _timer = Timer(widget.delay, () async {
      await _navigate();
    });
  }

  Future<bool> _safeCheckSession() async {
    try {
      final loggedIn = await PrefService.isLoggedIn();
      final userId = await PrefService.getUserId();
      return loggedIn && userId != null && userId.trim().isNotEmpty;
    } catch (e) {
      debugPrint('DEBUG: [Splash] Error reading session from PrefService: $e');
      return false;
    }
  }

  Future<void> _navigate() async {
    if (!mounted || _hasNavigated) return;

    if (AlarmService.isRingScreenShowing || (ModalRoute.of(context)?.isCurrent != true)) {
      debugPrint('[Splash] Ring screen is showing or splash is not current; skipping navigation');
      _hasNavigated = true;
      return;
    }

    bool hasValidSession = false;
    try {
      if (_sessionCheckFuture != null) {
        hasValidSession = await _sessionCheckFuture!;
      } else {
        hasValidSession = await _safeCheckSession();
      }
    } catch (e) {
      debugPrint('DEBUG: [Splash] Error resolving session check: $e');
      hasValidSession = false;
    }

    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;

    try {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) =>
              hasValidSession ? const HomeScreen() : const LoginScreen(),
        ),
      );
    } catch (e) {
      debugPrint('DEBUG: [Splash] Navigation error: $e');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Bottom light purple wave background
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: size.height * 0.45,
            child: ClipPath(
              clipper: WaveClipper(),
              child: Container(
                color: const Color(0xFFEDEBFD),
              ),
            ),
          ),
          // Main content
          SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(flex: 3),

                  // Icon container with Bell & Checkmark badge
                  Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDDD8FF),
                      borderRadius: BorderRadius.circular(38),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x336C63FF),
                          blurRadius: 25,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Center(
                      child: SizedBox(
                        width: 78,
                        height: 78,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            const Icon(
                              Icons.notifications_rounded,
                              size: 72,
                              color: Colors.white,
                            ),
                            Positioned(
                              right: 4,
                              bottom: 6,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF6C63FF),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFFDDD8FF),
                                    width: 2.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),

                  // App Name
                  const Text(
                    'Smart Reminder',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Subtitle
                  const Text(
                    'Never miss what matters',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      color: Color(0xFF475569),
                      fontWeight: FontWeight.w400,
                    ),
                  ),

                  const Spacer(flex: 4),

                  // Subtle Progress Indicator
                  const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.8,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF6C63FF)),
                    ),
                  ),
                  const SizedBox(height: 48),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Wave clipper matching the screenshot design
class WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    Path path = Path();
    // Start on the left edge
    path.moveTo(0, size.height * 0.32);

    // Smooth cubic curve dipping slightly left and rising up to the right
    path.cubicTo(
      size.width * 0.28,
      size.height * 0.42,
      size.width * 0.60,
      size.height * 0.18,
      size.width,
      size.height * 0.04,
    );

    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}
