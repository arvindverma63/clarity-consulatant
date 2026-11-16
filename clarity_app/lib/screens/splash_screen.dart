import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants.dart';
import '../services/api_service.dart';
import '../services/call_notification_service.dart';
import '../widgets/clarity_logo.dart';
import 'main_shell_screen.dart';
import 'login_screen.dart';

/// Brand splash. The mark sits exactly where Android's launch screen draws it
/// (centred, 112dp), so the handover from the native splash is seamless;
/// the wordmark and tagline then fade in underneath.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  // Matches the size Android 12+ draws the system splash icon, so the mark doesn't jump at handover.
  static const double _markSize = 136;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  late final Animation<double> _textFade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.25, 1, curve: Curves.easeOut),
  );
  late final Animation<Offset> _textSlide = Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(
    CurvedAnimation(parent: _controller, curve: const Interval(0.25, 1, curve: Curves.easeOutCubic)),
  );

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await Future.wait([
      ApiService().init(),
      Future.delayed(const Duration(milliseconds: 1000)),
    ]);
    if (!mounted) return;

    if (ApiService().currentUser == null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      return;
    }

    final pending = CallNotificationService().pendingLaunchResponse;
    if (pending != null) {
      CallNotificationService().consumePendingLaunchResponse();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainShellScreen()),
      );
      CallNotificationService().handleNotificationResponse(pending);
      return;
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, _, _) => const MainShellScreen(),
        transitionsBuilder: (context, animation, _, child) => FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppConstants.primary,
      ),
      child: Scaffold(
        backgroundColor: AppConstants.primary,
        body: Stack(
          children: [
            // Mark: dead centre, same as the native launch screen.
            const Center(child: ClarityLogo(size: _markSize, onBrand: true)),

            // Wordmark + tagline below the mark.
            Align(
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.only(top: _markSize + 40),
                child: FadeTransition(
                  opacity: _textFade,
                  child: SlideTransition(
                    position: _textSlide,
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Ank Talks',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.8,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Expert advice, face to face',
                          style: TextStyle(color: Colors.white70, fontSize: 15, letterSpacing: 0.2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Quiet progress indicator near the bottom.
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 48),
                  child: FadeTransition(
                    opacity: _textFade,
                    child: const SizedBox(
                      width: 120,
                      child: ClipRRect(
                        borderRadius: BorderRadius.all(Radius.circular(2)),
                        child: LinearProgressIndicator(
                          minHeight: 3,
                          color: Colors.white,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
