import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';

class AuthScreen extends StatefulWidget {
  final VoidCallback onAuthSuccess;

  const AuthScreen({super.key, required this.onAuthSuccess});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  final emailCtrl = TextEditingController();
  final passwordCtrl = TextEditingController();
  final usernameCtrl = TextEditingController();
  final fullNameCtrl = TextEditingController();
  DateTime? selectedBirthDate;

  bool isLoading = false;
  String? errorMessage;

  Future<void> _submit() async {
    final email = emailCtrl.text.trim();
    final password = passwordCtrl.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() => errorMessage = 'Lütfen e-posta ve şifrenizi giriniz.');
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      if (isLogin) {
        debugPrint('🚀 [AuthScreen] /auth/login isteği gönderiliyor: $email');
        final res = await ApiClient.dio.post('/auth/login', data: {
          'email': email,
          'password': password,
        });

        debugPrint('✅ [AuthScreen] Giriş başarılı: ${res.data}');
        final token = res.data['accessToken'];
        if (token != null) {
          await ApiClient.setToken(token.toString());
        }

        widget.onAuthSuccess();
      } else {
        if (selectedBirthDate == null) {
          throw Exception('Lütfen doğum tarihinizi seçiniz.');
        }

        final res = await ApiClient.dio.post('/auth/register', data: {
          'email': email,
          'username': usernameCtrl.text.trim(),
          'fullName': fullNameCtrl.text.trim(),
          'password': password,
          'birthDate': selectedBirthDate!.toIso8601String().split('T')[0],
        });

        final token = res.data['accessToken'];
        if (token != null) {
          await ApiClient.setToken(token.toString());
        }

        widget.onAuthSuccess();
      }
    } on DioException catch (e) {
      debugPrint('❌ [AuthScreen Dio Error]: ${e.response?.statusCode} -> ${e.response?.data}');
      final msg = e.response?.data?['error']?['message'] ?? 
                  e.response?.data?['message'] ?? 
                  (e.type == DioExceptionType.connectionTimeout ? 'Sunucu bağlantı zaman aşımına uğradı.' : 'Sunucuya ulaşılamadı.');
      setState(() {
        errorMessage = msg is List ? msg.join('\n') : msg.toString();
      });
    } catch (e) {
      debugPrint('❌ [AuthScreen Genel Hata]: $e');
      setState(() {
        errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.connect_without_contact_rounded,
                  size: 72,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  'LinkUp',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  isLogin ? 'Tekrar hoş geldin!' : 'Yeni insanlarla tanışmaya başla',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 32),
                if (errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      errorMessage!,
                      style: const TextStyle(color: AppColors.error, fontSize: 13),
                    ),
                  ),
                if (!isLogin) ...[
                  TextField(
                    controller: fullNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ad Soyad',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: usernameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Kullanıcı Adı',
                      prefixIcon: Icon(Icons.alternate_email),
                    ),
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime(2000, 1, 1),
                        firstDate: DateTime(1940),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setState(() => selectedBirthDate = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Doğum Tarihi',
                        prefixIcon: Icon(Icons.calendar_today_outlined),
                      ),
                      child: Text(
                        selectedBirthDate == null
                            ? 'Tarih Seçiniz'
                            : '${selectedBirthDate!.day}.${selectedBirthDate!.month}.${selectedBirthDate!.year}',
                        style: TextStyle(
                          color: selectedBirthDate == null ? Colors.grey : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-posta',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: passwordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Şifre',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: isLoading ? null : _submit,
                  child: isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(isLogin ? 'Giriş Yap' : 'Kayıt Ol'),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () {
                    setState(() {
                      isLogin = !isLogin;
                      errorMessage = null;
                    });
                  },
                  child: Text(
                    isLogin
                        ? 'Hesabın yok mu? Kayıt Ol'
                        : 'Zaten hesabın var mı? Giriş Yap',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
