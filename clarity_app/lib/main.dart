import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'constants.dart';
import 'services/api_service.dart';
import 'services/firebase_signaling_service.dart';
import 'services/call_notification_service.dart';
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // 1. Core Backend API & Firebase
  await ApiService().init();
  await FirebaseSignalingService().init();

  // 2. Register Background FCM Message Handler (Wakes app & triggers notification when closed)
  try {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (e) {
    debugPrint('FCM background handler registration: $e');
  }

  // 3. Initialize System-level Call Notifications with sound, vibration & actions
  await CallNotificationService().init();

  runApp(const ClarityApp());
}

class ClarityApp extends StatelessWidget {
  const ClarityApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clarity Consultation',
      navigatorKey: CallNotificationService.navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: GoogleFonts.roboto().fontFamily,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppConstants.primary,
          primary: AppConstants.primary,
          secondary: AppConstants.secondary,
          surface: AppConstants.surface,
        ),
        scaffoldBackgroundColor: AppConstants.background,
        appBarTheme: AppBarTheme(
          centerTitle: false,
          elevation: 0,
          backgroundColor: Colors.white,
          foregroundColor: AppConstants.textPrimary,
          iconTheme: const IconThemeData(color: AppConstants.textPrimary),
          titleTextStyle: GoogleFonts.roboto(
            color: AppConstants.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            elevation: 1,
            textStyle: GoogleFonts.roboto(fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
