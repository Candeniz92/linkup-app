import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiClient {
  static const String _tokenKey = 'auth_token';
  static const String _defaultBaseUrl = 'http://192.168.1.101:3000';

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  
  // Oturum durumunu tüm uygulamaya bildiren dinleyici
  static final ValueNotifier<bool> authStateNotifier = ValueNotifier<bool>(false);

  static final Dio dio = Dio(
    BaseOptions(
      baseUrl: _defaultBaseUrl,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 12),
      sendTimeout: const Duration(seconds: 12),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );

  static String? currentToken;

  static String get baseUrl => dio.options.baseUrl;
  static String? get accessToken => currentToken;

  static String? get currentUserId {
    if (currentToken == null || currentToken!.isEmpty) return null;
    try {
      final parts = currentToken!.split('.');
      if (parts.length != 3) return null;
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final data = jsonDecode(payload);
      return (data['sub'] ?? data['id'])?.toString();
    } catch (_) {
      return null;
    }
  }

  static String formatUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    String cleanPath = path.replaceAll('\\', '/').trim();
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

    if (cleanPath.startsWith('http://localhost:3000') || cleanPath.startsWith('http://127.0.0.1:3000')) {
      cleanPath = cleanPath.replaceAll(RegExp(r'http://(localhost|127\.0\.0\.1):3000'), base);
      return cleanPath;
    }

    if (cleanPath.startsWith('http://') || cleanPath.startsWith('https://')) {
      return cleanPath;
    }

    if (!cleanPath.startsWith('/')) {
      cleanPath = '/$cleanPath';
    }

    return '$base$cleanPath';
  }

  static Future<void> init({String? customBaseUrl}) async {
    if (customBaseUrl != null && customBaseUrl.isNotEmpty) {
      dio.options.baseUrl = customBaseUrl;
    }

    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_tokenKey);
    if (savedToken != null && savedToken.isNotEmpty) {
      currentToken = savedToken;
      dio.options.headers['Authorization'] = 'Bearer $savedToken';
      authStateNotifier.value = true;
    }

    dio.interceptors.clear();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (currentToken == null || currentToken!.isEmpty) {
            final p = await SharedPreferences.getInstance();
            currentToken = p.getString(_tokenKey);
          }
          if (currentToken != null && currentToken!.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $currentToken';
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          return handler.next(response);
        },
        onError: (DioException err, handler) async {
          if (err.type == DioExceptionType.connectionTimeout ||
              err.type == DioExceptionType.sendTimeout ||
              err.type == DioExceptionType.receiveTimeout ||
              err.type == DioExceptionType.connectionError) {
            debugPrint('⚠️ [Network Error]: ${err.message}');
          } else if (err.response?.statusCode == 401) {
            final errorData = err.response?.data;
            final message = (errorData is Map) ? (errorData['message']?.toString() ?? '') : '';
            final isBanned = message.toLowerCase().contains('askiya') || message.toLowerCase().contains('banned');

            debugPrint('⚠️ [Auth 401] Oturum sonlandırılıyor. Ban durumu: $isBanned');
            await clearToken();

            _handleForceLogout(isBanned: isBanned, customMessage: message);
          } else {
            debugPrint(
              '❌ API Hatası [${err.response?.statusCode}]: ${err.requestOptions.path} -> ${err.response?.data}',
            );
          }
          return handler.next(err);
        },
      ),
    );
  }

  static void _handleForceLogout({required bool isBanned, String? customMessage}) {
    // 1. Dinleyiciyi kapat -> main.dart anında AuthScreen'e geçer
    authStateNotifier.value = false;

    // 2. Eğer açıkta kalan alt rotalar varsa köke döner
    navigatorKey.currentState?.popUntil((route) => route.isFirst);

    // 3. Banlandıysa uyarı penceresi aç
    final navContext = navigatorKey.currentContext;
    if (navContext != null && isBanned) {
      showDialog(
        context: navContext,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Hesap Askıya Alındı', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Text(
            customMessage?.isNotEmpty == true
                ? customMessage!
                : 'Hesabınız topluluk kuralları ihlali nedeniyle askıya alınmıştır.',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Tamam', style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        ),
      );
    }
  }

  static Future<void> setToken(String token) async {
    currentToken = token;
    dio.options.headers['Authorization'] = 'Bearer $token';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    authStateNotifier.value = true;
  }

  static Future<void> clearToken() async {
    currentToken = null;
    dio.options.headers.remove('Authorization');
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    authStateNotifier.value = false;
  }
}
