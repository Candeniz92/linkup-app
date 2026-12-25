import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'core/theme/app_theme.dart';
import 'core/api/api_client.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/auth/auth_screen.dart';
import 'features/main/main_navigation_screen.dart';
import 'firebase_options.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint("Arka planda bildirim yakalandı: ${message.messageId}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (!kIsWeb) {
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    }
  } catch (e) {
    debugPrint("Firebase başlatma hatası: $e");
  }

  bool hasSeenOnboarding = false;
  try {
    await ApiClient.init();
    final prefs = await SharedPreferences.getInstance();
    hasSeenOnboarding = prefs.getBool('has_seen_onboarding') ?? false;
  } catch (e) {
    debugPrint("Lokal depolama yükleme hatası: $e");
  }

  runApp(
    ProviderScope(
      child: LinkUpApp(initialHasSeenOnboarding: hasSeenOnboarding),
    ),
  );
}

Future<void> requestNotificationPermission() async {
  try {
    FirebaseMessaging messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
  } catch (e) {
    debugPrint("Bildirim izni istenirken hata: $e");
  }
}

Future<void> getAndRegisterFcmToken() async {
  try {
    FirebaseMessaging messaging = FirebaseMessaging.instance;
    String? token = await messaging.getToken();

    if (token == null) {
      debugPrint("FCM Token alınamadı (null)");
      return;
    }

    debugPrint("FCM Token: $token");

    if (ApiClient.currentToken != null && ApiClient.currentToken!.isNotEmpty) {
      try {
        await ApiClient.dio.patch(
          '/users/fcm-token',
          data: {'fcmToken': token},
        );
        debugPrint("FCM Token başarıyla backend'e kaydedildi!");
      } catch (e) {
        debugPrint("Token backend'e gönderilirken hata oluştu: $e");
      }
    }
  } catch (e) {
    debugPrint("Token işlemleri genel hata: $e");
  }
}

class LinkUpApp extends StatefulWidget {
  final bool initialHasSeenOnboarding;

  const LinkUpApp({super.key, required this.initialHasSeenOnboarding});

  @override
  State<LinkUpApp> createState() => _LinkUpAppState();
}

class _LinkUpAppState extends State<LinkUpApp> {
  late bool hasCompletedOnboarding;

  @override
  void initState() {
    super.initState();
    hasCompletedOnboarding = widget.initialHasSeenOnboarding;
    requestNotificationPermission();
  }

  Future<void> _completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_seen_onboarding', true);
    setState(() {
      hasCompletedOnboarding = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: ApiClient.navigatorKey,
      title: 'LinkUp',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: ValueListenableBuilder<bool>(
        valueListenable: ApiClient.authStateNotifier,
        builder: (context, isAuthenticated, _) {
          if (!hasCompletedOnboarding) {
            return OnboardingScreen(onFinish: _completeOnboarding);
          }

          if (!isAuthenticated) {
            return AuthScreen(
              onAuthSuccess: () {
                getAndRegisterFcmToken();
              },
            );
          }

          return MainNavigationScreen(
            onLogout: () async {
              await ApiClient.clearToken();
            },
          );
        },
      ),
    );
  }
}
